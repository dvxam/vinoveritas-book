# Automatisation de la configuration avec Ansible

> **Mise à jour (1er novembre 2026).** Le dépôt n'est plus `vinoveritas-infra` dans WSL : Ansible vit dans `ansible/` du dépôt `~/Code/vinoveritas-lab` (hors iCloud). OVS est déjà configuré depuis le Mac, avec Ansible installé par Homebrew. Ansible est installé sur le serveur (paquet `ansible` 12.0.0, pour les tests) et sur ADMIN01 (pour la démonstration du rapport) : les deux points de lancement sont retenus. Le lancement depuis ADMIN01 n'est pas encore en place (voir « À faire » dans `NOTES.md`). Le serveur est une Debian 13 avec libvirt, pas Proxmox ; les adresses réelles sont dans `NETWORK.md`. Les sections ci-dessous qui parlent de WSL, de `vinoveritas-infra` ou de Proxmox sont dépassées.

Note de travail, pas du contenu de rapport. À valider avec le prof avant d'en faire un élément du rapport.

## Décisions prises

- **Outil : Ansible.** Il n'a pas besoin d'agent ni de serveur : il se connecte aux machines et applique la configuration. Chef, Puppet et Salt sont écartés (serveur + agents, trop lourd pour 6 machines). PowerShell DSC ne gère pas bien Debian. Terraform crée les VM mais ne configure pas l'intérieur.
- **Lancé depuis ADMIN01** (Debian), le poste d'administration. Ansible ne tourne pas en natif sous Windows, et ADMIN01 est cohérent avec la zone ADMIN de la mission 2 : les playbooks passent par les flux prévus (F11, F14, F21, F22).
- **Écrit sur le PC, dans WSL.** Le dépôt est dans WSL (`~/code/vinoveritas-infra`), pas dans iCloud : git et iCloud se gênent (conflits, fichiers en double) et les droits des fichiers posent problème à SSH et à Ansible. Pendant la construction, les fichiers sont copiés sur ADMIN01 par un lien temporaire (voir plus bas).
- **Les scripts sont dans un dépôt GitHub**, avec un fichier (playbook) par serveur. Une fois le lien temporaire retiré, ADMIN01 récupère les mises à jour en clonant le dépôt (F18).
- **Installation de base des VM à la main** : OS, IP fixe, compte admin, accès à distance activé. Tout le reste passe par Ansible.
- **Ce qui reste à la main** :
  - **pfSense** : configuration à la main, export de `config.xml` rangé dans le dépôt ;
  - **OVS** : rien, sauf la copie de la clé SSH d'ADMIN01 (`ssh-copy-id`). Le premier passage d'`ovs.yml` passe par la carte NAT temporaire d'OVS (voir plus bas) ;
  - **GPO** : créées une fois à la main, sauvegardées (`Backup-GPO`), réimportées par le script (`Import-GPO`).
- **Mots de passe chiffrés avec Ansible Vault.** Le mot de passe du Vault reste seulement sur ADMIN01, jamais dans le dépôt.
- **Ordre de lancement** : pfSense (à la main), ADMIN01 (installé à la main, avec Ansible), OVS (`ovs.yml`), puis DC01, puis FS01 et CLIENT01, puis BACKUP01. SIEM01 : à placer (voir les points à trancher).

## Travailler depuis le PC : lien temporaire vers ADMIN01

- **Le lien** : ADMIN01 garde sa carte NAT d'installation (VMnet8 : `192.168.206.0/24` sur ce PC, l'hôte en `.1`). D'abord en DHCP, le temps d'installer les paquets ; ensuite, adresse fixe `192.168.206.10/24`, **sans passerelle** : ADMIN01 ne sort plus par là, le reste de son trafic passe par pfSense.
- **Il sert aussi à la première configuration d'OVS.** ADMIN01 joint OVS par `mgmt`, mais c'est `ovs.yml` qui crée `mgmt`. OVS garde donc lui aussi sa carte NAT (`nat`) jusqu'au premier passage, qu'ADMIN01 lance vers cette adresse : `ansible-playbook ovs.yml -K -e ansible_host=<IP NAT d'OVS>`. Les passages suivants se font par `10.50.10.2` (F14). Pas de script à lancer à la main sur OVS.
- **Les autres machines** sont configurées depuis ADMIN01, à travers pfSense : les playbooks testent les vraies règles. Leurs cartes NAT d'installation sont retirées dès l'installation finie : tant qu'elles existent, ADMIN01 pourrait les joindre directement par VMnet8. Les playbooks n'utilisent que les adresses `10.50.x.x`, donc ils passent quand même par pfSense.
- **Côté WSL** :
  - une entrée `admin01` dans `~/.ssh/config` (adresse `192.168.206.10`, compte d'ADMIN01) ;
  - si WSL ne joint pas `192.168.206.10`, passer WSL en `networkingMode=mirrored` (fichier `%USERPROFILE%\.wslconfig`, section `[wsl2]`, puis `wsl --shutdown`). Attention : ce réglage touche aussi Docker Desktop.
- **Boucle de travail** : modifier dans WSL, puis
  ```bash
  rsync -a --delete --exclude .git ./ admin01:vinoveritas-infra/
  ssh -t admin01 'cd vinoveritas-infra && ansible-playbook ovs.yml -K'
  ```
  `rsync` doit être installé des deux côtés.
- **À la fin** : retirer les cartes NAT d'ADMIN01 et d'OVS dans VMware, relancer `ovs.yml` (DNS vers pfSense), puis vérifier depuis le PC qu'ADMIN01 n'est plus joignable (test T22 de la mission 3).
- **Pourquoi pas une carte temporaire sur chaque VM** : le trafic contournerait pfSense, chaque VM aurait deux passerelles par défaut, DC01 inscrirait l'adresse temporaire dans le DNS, et il faudrait remettre ces cartes à chaque relance des playbooks (test d'idempotence, reconstruction en mission 5).
- **Pourquoi pas Ansible sur la VM OVS elle-même** pour le premier passage : il faudrait y installer Ansible et copier le dépôt, ce qui met un outil d'administration complet sur un actif réseau (A5) et en fait un deuxième poste d'administration. **Ni depuis WSL** : il y aurait deux postes qui lancent Ansible (clés, coffre, versions), et la première configuration d'OVS ne partirait pas d'ADMIN01.

## Comment le montrer dans le rapport

Pour chaque mesure :
1. un extrait court du playbook (la tâche concernée, le reste en annexe) ;
2. une capture de l'exécution (`ok` / `changed`) ;
3. **une capture du résultat dans la machine** (console AD, propriétés du partage, test d'accès refusé depuis CLIENT01). C'est le plus important.

Bonus :
- relancer le playbook et obtenir tout en `ok`, ce qui sert de test ;
- reconstruire un serveur depuis un snapshot vierge, ce qui sert pour la mission sauvegarde et restauration.

Question à poser au prof :

> « Est-ce que je peux configurer les serveurs avec des scripts Ansible lancés depuis le poste d'administration, à condition de montrer dans le rapport le script, son exécution et le résultat dans les consoles Windows ? Ou vous préférez que la configuration soit faite à la main ? »

## Organisation du dépôt

```
vinoveritas-infra/
├── README.md              mise en route, ordre de lancement
├── ansible.cfg
├── inventaire.yml
├── group_vars/
│   ├── windows.yml
│   └── coffre.yml         chiffré avec Ansible Vault
├── host_vars/
│   └── ovs.yml            cartes de la VM OVS : nom, MAC, VLAN
├── bootstrap/
│   └── windows.ps1        active l'accès à distance, lancé une fois à la main
├── modeles/               fichiers générés par les playbooks (.link, interfaces)
├── ovs.yml
├── dc01.yml
├── fs01.yml
├── client01.yml
├── backup01.yml
└── fichiers/
    ├── gpo/
    └── pfsense/config.xml
```

Déjà écrits : `README.md`, `ansible.cfg`, `inventaire.yml`, `host_vars/ovs.yml`, `modeles/`, `ovs.yml`.

## Exemples par machine

### Inventaire

```yaml
# inventaire.yml
windows:
  hosts:
    dc01:     { ansible_host: 10.50.20.10 }
    fs01:     { ansible_host: 10.50.20.20 }
    client01: { ansible_host: client01.vinoveritas.local }   # en DHCP
debian:
  hosts:
    ovs:      { ansible_host: 10.50.10.2 }
    siem01:   { ansible_host: 10.50.20.30 }
    backup01: { ansible_host: 10.50.40.10 }
```

```yaml
# group_vars/windows.yml : WinRM sur HTTPS, comme le flux F11
ansible_connection: winrm
ansible_port: 5986
ansible_winrm_transport: ntlm
ansible_user: Administrateur
ansible_password: "{{ coffre_mdp_admin }}"
```

> IP reprises du plan d'adressage de la mission 2. CLIENT01 est en DHCP : il est joint par son nom DNS, une fois inscrit dans le domaine. Pour sa première configuration, passer son IP du moment en ligne de commande, ou lui réserver une adresse dans le DHCP de pfSense.

### DC01 : AD et DNS

```yaml
- hosts: dc01
  tasks:
    - name: Rôle AD DS
      ansible.windows.win_feature:
        name: AD-Domain-Services
        include_management_tools: true

    - name: Création du domaine, DNS compris
      microsoft.ad.domain:
        dns_domain_name: vinoveritas.local
        safe_mode_password: "{{ coffre_mdp_restauration_ad }}"
        install_dns: true
        reboot: true

    - name: Unités d'organisation des services
      microsoft.ad.ou:
        name: "{{ item }}"
        path: "DC=vinoveritas,DC=local"
      loop: [Direction, RH, Comptabilite, Informatique, Commercial, Logistique]

    - name: Groupe de la comptabilité
      microsoft.ad.group:
        name: GG_Compta
        scope: global
        path: "OU=Comptabilite,DC=vinoveritas,DC=local"

    - name: Redirecteur DNS vers pfSense (pas de module dédié)
      ansible.windows.win_powershell:
        script: Set-DnsServerForwarder -IPAddress 10.50.20.1
```

À faire avant, à la main : DC01 doit utiliser sa propre IP comme serveur DNS.

### FS01 : partages et droits

```yaml
- hosts: fs01
  tasks:
    - name: Jonction au domaine
      microsoft.ad.membership:
        dns_domain_name: vinoveritas.local
        domain_admin_user: VINOVERITAS\Administrateur
        domain_admin_password: "{{ coffre_mdp_admin }}"
        state: domain
        reboot: true

    - name: Dossier de la comptabilité
      ansible.windows.win_file:
        path: D:\Partages\Compta
        state: directory

    - name: Partage Compta
      ansible.windows.win_share:
        name: Compta
        path: D:\Partages\Compta
        full: VINOVERITAS\GG_Compta

    - name: Droits NTFS (modification pour la comptabilité)
      ansible.windows.win_acl:
        path: D:\Partages\Compta
        user: VINOVERITAS\GG_Compta
        rights: Modify
        type: allow
```

Les quotas (FSRM) n'ont pas de module : une tâche `win_powershell` avec `New-FsrmQuota`.

### CLIENT01 : jonction et retrait des droits admin

```yaml
- hosts: client01
  tasks:
    - name: Jonction au domaine
      microsoft.ad.membership:
        dns_domain_name: vinoveritas.local
        domain_admin_user: VINOVERITAS\Administrateur
        domain_admin_password: "{{ coffre_mdp_admin }}"
        state: domain
        reboot: true

    - name: Les utilisateurs du domaine ne sont plus admins du poste
      ansible.windows.win_group_membership:
        name: Administrateurs
        members: [VINOVERITAS\Utilisateurs du domaine]
        state: absent
```

### BACKUP01 : sauvegarde en pull

```yaml
- hosts: backup01
  become: true
  tasks:
    - name: Outils de sauvegarde
      ansible.builtin.apt:
        name: [borgbackup, cifs-utils]
        update_cache: true

    - name: Sauvegarde nocturne des partages de FS01
      ansible.builtin.cron:
        name: sauvegarde-fs01
        hour: "2"
        minute: "0"
        job: /usr/local/bin/sauvegarde-fs01.sh
```

### OVS : cartes et VLAN

Les cartes de la VM OVS portent le nom de leur segment VMware (`seg-trunk`, `seg-admin`, `seg-dc`…) : un fichier `.link` par carte associe l'adresse MAC au nom. Le tableau des cartes est dans `host_vars/ovs.yml` :

```yaml
ovs_acces:
  - { nom: seg-admin, mac: "00:0c:29:b1:fd:5a", vlan: 10 }   # ADMIN01
  - { nom: seg-dc,    mac: "00:0c:29:b1:fd:64", vlan: 20 }   # DC01
```

`ovs.yml` en déduit les fichiers `.link`, les ports OVS et `/etc/network/interfaces.d/ovs` :

```yaml
    - name: Ports d'accès, un par machine
      openvswitch.openvswitch.openvswitch_port:
        bridge: br0
        port: "{{ item.nom }}"
        tag: "{{ item.vlan | string }}"
      loop: "{{ ovs_acces }}"
```

Il fait aussi : nom de la machine (`ovs`), SSH par clé uniquement et sans `root` (mission 3, section 5), DNS vers pfSense une fois la carte NAT retirée. Il redémarre la VM quand la configuration réseau change : c'est aussi le test « la configuration survit au redémarrage ».

> Adresses MAC générées par VMware (`00:0c:29:…`) : elles changent si la VM est copiée. Pour une reconstruction à l'identique, les fixer dans le `.vmx` (`ethernetN.addressType = "static"`, plage `00:50:56:00:00:00`–`00:50:56:3F:FF:FF`), puis mettre à jour `host_vars/ovs.yml`.

## Accès Internet d'ADMIN01

Le flux F18 existe déjà (ADMIN → Internet, HTTPS seulement, pour les mises à jour Debian). Il suffit de le restreindre :

- **Alias pfSense** « SORTIE_ADMIN » avec les seuls noms autorisés : `deb.debian.org`, `security.debian.org`, `github.com`, `packages.wazuh.com` (agent Wazuh d'ADMIN01 et d'OVS). La règle F18 n'autorise que le 443 vers cet alias.
- **Pas besoin d'Ansible Galaxy** : le paquet Debian `ansible` contient déjà les collections utilisées (`ansible.windows`, `microsoft.ad`, `community.windows`, `openvswitch.openvswitch`, `ansible.posix`). Donc `apt install ansible python3-winrm rsync` : `python3-winrm` sert à WinRM, `rsync` au lien temporaire. Tout vient des dépôts Debian, sans autre téléchargement.
- **Clone en HTTPS** (pas en SSH, pour ne pas ouvrir le port 22 vers Internet). Si le dépôt est privé, utiliser un jeton GitHub en lecture seule, limité à ce dépôt.
- **Pas de navigation** depuis ADMIN01 : il ne sert qu'à administrer.
- Limite : les noms de domaine qui passent par un CDN changent souvent d'IP. pfSense met à jour les alias toutes les 5 minutes, ce qui suffit en général. Sinon, laisser la règle désactivée et ne l'activer que le temps d'une mise à jour.

## Points à trancher (impact sur la mission 2)

> Reporté dans le brouillon de la mission 2 : F21 (ADMIN → POSTES, WinRM 5986), F22 (ADMIN01 → BACKUP01, SSH 22, exception à X7), GitHub dans F18. F21, F22 et l'accès à GitHub sont des **règles temporaires**, désactivées par défaut et activées le temps d'une intervention.

- **CLIENT01 n'est pas joignable depuis ADMIN** : la matrice n'a pas de flux ADMIN → POSTES. Il faut ajouter un flux WinRM (5986) d'ADMIN01 vers les postes, ou configurer CLIENT01 autrement.
- **BACKUP01 n'est pas joignable** : X7 refuse toute connexion vers la zone SAUVEGARDE. Deux options :
  - une exception ADMIN01 → BACKUP01 en SSH (22), qui affaiblit un peu X7 : **retenue** (F22, règle temporaire), pour garder la même méthode partout ;
  - ou BACKUP01 clone le dépôt et se configure lui-même (`ansible-pull`), ce qui garde X7 intact : écartée.
- **Protocole Windows** : WinRM sur HTTPS colle à F11 tel qu'il est. Passer à SSH partout (« pareil partout ») demanderait de remplacer 5986 par 22 dans F11.
- **F18** : ajouter GitHub dans la justification du flux.

## Points encore ouverts

- **SIEM01** : absent des playbooks pour l'instant. Wazuh publie des rôles Ansible (`wazuh-ansible`), mais il faudrait les télécharger depuis GitHub, et ils sont lourds. L'autre option est le script d'installation officiel de Wazuh, lancé à la main. À décider en mission 7.
- **Certificat WinRM** : sur HTTPS avec un certificat auto-signé, ne pas mettre `ansible_winrm_server_cert_validation: ignore` sans le dire dans le rapport. Mieux : copier le certificat de chaque serveur sur ADMIN01 et l'indiquer avec `ansible_winrm_ca_trust_path`.
- **SSH d'OVS « écoute sur `mgmt` uniquement »** (mission 3, section 5) : forcer `ListenAddress 10.50.10.2` peut empêcher SSH de démarrer si `mgmt` n'a pas encore son adresse à ce moment-là. En pratique, une fois la carte NAT retirée, `mgmt` est la seule interface d'OVS qui a une adresse IP : SSH n'est joignable que par là. Reformuler la mission 3 dans ce sens ?
- **Fichiers `.link` déjà créés à la main** sur la VM OVS : `ovs.yml` écrit `/etc/systemd/network/10-<nom>.link`. Si les fichiers existants portent un autre nom, il y aura deux fichiers par carte (même effet, mais à nettoyer).
