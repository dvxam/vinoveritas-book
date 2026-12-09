# Mission 2 — Conception de l'architecture (brouillon)

> **Livrable attendu :** schéma détaillé, plan IP, matrice de flux, justification de segmentation.

> Report dans `latex/sections/mission2.tex`. Les adresses et numéros de VLAN sont des choix proposés, à adapter si besoin.
> S'appuie sur [[Contexte - Brouillon]] (Vino Veritas, site unique, commerciaux itinérants hors périmètre) et sur les risques de [[Mission 1 - Brouillon]].

---

## 0. Hypothèses de départ



TODO:

- Architecture 2 couches
	- 

- **Adressage et nom de domaine** : `10.50.0.0/16` et `vinoveritas.local`
- **Machines** :
  - imposées par le sujet :
    - pfSense : pare-feu et routeur
    - Open vSwitch (VM Debian 13) : commutateur virtuel
    - DC01 : contrôleur de domaine
    - FS01 : serveur de fichiers
    - CLIENT01 : poste client Windows
  - ajoutées pour traiter les risques de la Mission 1 :
    - ADMIN01 : poste d'administration
    - BACKUP01 : serveur de sauvegarde
    - SIEM01 : collecte et analyse des journaux
- **Hors périmètre** : l'accès à distance des commerciaux itinérants (VPN). Aucune entrée depuis l'extérieur n'est donc ouverte (voir section 7 pour l'évolution prévue).

---

## 1. Zones de confiance et segmentation

| Zone       | VLAN | Réseau          | Contenu                                                 | Confiance       | Pourquoi une zone à part                                                                             |
| ---------- | ---- | --------------- | ------------------------------------------------------- | --------------- | ---------------------------------------------------------------------------------------------------- |
| WAN        | —    | DHCP école      | Réseau scolaire, Internet                               | **Nulle**       | Réseau externe imposé, non maîtrisé                                                                  |
| POSTES     | 30   | `10.50.30.0/24` | CLIENT01 (représente les postes des bureaux et du chai) | **Faible**      | Point d'entrée le plus probable (phishing, R1, R3) : on le considère comme potentiellement compromis |
| SERVEURS   | 20   | `10.50.20.0/24` | DC01, FS01, SIEM01 (Debian)                             | **Élevée**      | Contient l'annuaire et les données sensibles ; accès strictement limités aux flux nécessaires        |
| ADMIN      | 10   | `10.50.10.0/24` | ADMIN01 (Debian), interfaces de gestion (OVS)           | **Très élevée** | Seule zone autorisée à administrer (RDP, WinRM, interface pfSense), ce qui protège contre R2 et R5   |
| SAUVEGARDE | 40   | `10.50.40.0/24` | BACKUP01 (Debian)                                       | **Isolée**      | Les sauvegardes ne doivent pas être joignables depuis la production (R6, ransomware)                 |

Principe : **par défaut tout est interdit** entre zones. Seuls les flux de la matrice (section 5) sont ouverts.

> J'ai placé DC01 et FS01 dans la même zone :
> - ils ont besoin de nombreux flux entre eux (authentification, GPO, réplication des droits) ;
> - deux zones séparées demanderaient d'ouvrir presque tout le trafic AD entre elles, sans gain réel.
> - **Limite** : le trafic interne au VLAN 20 ne passe pas par pfSense. Compensation : pare-feu Windows sur chaque serveur (Mission 6 / GPO).

---

## 2. Schéma logique

```mermaid
flowchart TB
    NET["Réseau scolaire / Internet<br/>(non fiable)"]

    subgraph PF["pfSense — pare-feu / routeur"]
        WAN["WAN<br/>DHCP école"]
        TRUNK["LAN<br/>trunk 802.1Q<br/>VLAN 10, 20, 30, 40<br/>(passerelle .1 dans chaque VLAN)"]
    end

    OVS["Open vSwitch<br/>(VM Debian 13)"]

    subgraph Z10["VLAN 10 — ADMIN<br/>10.50.10.0/24"]
        ADM["ADMIN01 (Debian)<br/>.10"]
    end
    subgraph Z20["VLAN 20 — SERVEURS<br/>10.50.20.0/24"]
        DC["DC01 (AD DS + DNS)<br/>.10"]
        FS["FS01 (fichiers)<br/>.20"]
        SIEM["SIEM01 (Wazuh, Debian)<br/>.30"]
    end
    subgraph Z30["VLAN 30 — POSTES<br/>10.50.30.0/24"]
        CLI["CLIENT01<br/>DHCP .100–.199"]
    end
    subgraph Z40["VLAN 40 — SAUVEGARDE<br/>10.50.40.0/24"]
        BKP["BACKUP01 (Debian)<br/>.10"]
    end

    NET --- WAN
    TRUNK --- OVS
    OVS --- ADM
    OVS --- DC
    OVS --- FS
    OVS --- SIEM
    OVS --- CLI
    OVS --- BKP
```

> Pour le rapport LaTeX, ce schéma sera redessiné (TikZ ou capture d'un outil comme draw.io).

---

## 3. Interconnexion hyperviseur ↔ OVS ↔ pfSense

### 3.1 Choix du serveur

Le sujet prévoit VMware Workstation. Mon ordinateur est un Mac à processeur ARM, et ni pfSense ni Windows Server n'existent en version ARM officielle : j'ai donc loué un serveur dédié chez OVH pour faire tourner la maquette.

| Élément    | Valeur                                     |
| ---------- | ------------------------------------------ |
| Offre      | KS-3 (gamme Kimsufi d'OVH)                 |
| Processeur | Intel Xeon E3-1245 v5, 4 cœurs / 8 threads |
| Mémoire    | 64 Go ECC                                  |
| Disques    | 2 × 2 To (HDD SATA), en RAID logiciel      |
| Système    | Debian 13, avec QEMU/KVM et libvirt        |

Tout est la configuration est décrite en langage Terraform et déployé avec OpenTofu :
- le serveur dédié lui-même, par l'API d'OVH ;
- puis les réseaux et les VM, par libvirt sur le serveur.

**Pourquoi il convient au TP** :
- **64 Go de RAM** : les huit VM tournent en même temps, ce qu'exigent les tests de flux entre zones (mission 3). Les trois Windows et Wazuh (SIEM01) sont les plus gourmands.
- **Virtualisation matérielle directe** : KVM tourne sur la machine physique, pas dans une autre VM.
- **2 × 2 To** : assez de place pour les disques des VM, les ISO et les snapshots.
- **Allumé en permanence** : SIEM01 peut collecter les journaux sans interruption, et la maquette ne dépend pas de mon ordinateur.
- **Reconstructible** : tout étant décrit dans OpenTofu, une VM ou la maquette entière se recrée à l'identique.

**Défauts** :
- **Il est en Australie (Sydney)** : c'est ce qui le rendait moins cher que les offres équivalentes en Europe, et c'est pour cela que je l'ai choisi. En contrepartie, la latence depuis la France est d'environ 300 ms : les consoles et le RDP réagissent avec un temps de retard. Les tests n'en souffrent pas, car les flux testés circulent entre les VM, à l'intérieur du serveur.
- **Disques durs, sans SSD** : les installations et les mises à jour de Windows sont lentes, surtout quand plusieurs VM écrivent en même temps.
- **Processeur ancien (2015)** : 4 cœurs suffisent pour une maquette, mais pas pour faire travailler les huit VM à plein en même temps.
- **Joignable depuis Internet** : contrairement à VMware sur un PC, l'accès doit être protégé. Je n'administre le serveur que par un tunnel WireGuard.
- **Hors de l'Union européenne** : sans conséquence ici, la maquette ne contenant que des données fictives. Une vraie infrastructure de Vino Veritas, avec des données RH soumises au RGPD, resterait sur site ou dans l'UE.

> Latence « environ 300 ms » : ordre de grandeur France ↔ Sydney, à remplacer par la valeur mesurée (`ping` depuis le Mac).

Comme l'hyperviseur VMware du sujet, ce serveur ne fait que porter la maquette : ce n'est pas un actif de Vino Veritas.

### 3.2 Équivalence avec VMware

Le sujet demande de valider comment OVS s'intègre à VMware. Sur le serveur, le principe est le même, seuls les noms changent : un réseau libvirt isolé (un pont sans adresse, sans DHCP ni sortie) joue le rôle d'un « LAN Segment » de VMware, et le réseau `nat` du serveur celui du réseau de l'école.

- OVS tourne dans une **VM Debian 13 dédiée** (`openvswitch-switch`).
- **Un réseau isolé par machine** : chaque VM est reliée à OVS par son propre segment, comme un câble branché sur un port du commutateur. OVS place ce port dans le bon VLAN, donc les VM n'ont rien à configurer.
- **Dans la VM OVS, chaque carte porte le nom de son segment** (`seg-dc` pour le réseau `seg-dc`) : on lit directement dans la configuration d'OVS à quelle machine mène chaque port.
- **pfSense est relié à OVS par un seul lien en trunk**, qui porte les quatre VLAN. pfSense crée une interface par VLAN et sert de passerelle à chacun.

| VM       | Carte                    | Réseau libvirt          | Port OVS     | Mode  | VLAN           |
| -------- | ------------------------ | ----------------------- | ------------ | ----- | -------------- |
| pfSense  | em0 (WAN, e1000)         | `nat` (réseau école)    | —            | —     | —              |
| pfSense  | em1 (LAN, e1000)         | Segment `seg-trunk`     | `seg-trunk`  | Trunk | 10, 20, 30, 40 |
| ADMIN01  | virtio                   | Segment `seg-admin`     | `seg-admin`  | Accès | 10             |
| DC01     | e1000e                   | Segment `seg-dc`        | `seg-dc`     | Accès | 20             |
| FS01     | e1000e                   | Segment `seg-fs`        | `seg-fs`     | Accès | 20             |
| CLIENT01 | e1000e                   | Segment `seg-cli`       | `seg-cli`    | Accès | 30             |
| BACKUP01 | virtio (prévu)           | Segment `seg-backup`    | `seg-backup` | Accès | 40             |
| SIEM01   | virtio                   | Segment `seg-siem`      | `seg-siem`   | Accès | 20             |
| OVS      | interface interne `mgmt` | —                       | interne      | Accès | 10             |

> Modèles de cartes : e1000 pour pfSense (FreeBSD les nomme `em0`, `em1`), e1000e pour les Windows (pilote fourni par Windows, pas d'ISO VirtIO à ajouter), virtio pour les Debian.

---

## 4. Plan d'adressage IP

| Machine           | Rôle                                          | VLAN | Adresse IP                 | Masque | Passerelle   | DNS                    |
| ----------------- | --------------------------------------------- | ---- | -------------------------- | ------ | ------------ | ---------------------- |
| pfSense (WAN)     | Sortie vers l'école                           | —    | DHCP école                 | —      | DHCP école   | DHCP école             |
| pfSense (VLAN 10) | Passerelle ADMIN                              | 10   | `10.50.10.1`               | /24    | —            | —                      |
| pfSense (VLAN 20) | Passerelle SERVEURS                           | 20   | `10.50.20.1`               | /24    | —            | —                      |
| pfSense (VLAN 30) | Passerelle POSTES + DHCP                      | 30   | `10.50.30.1`               | /24    | —            | —                      |
| pfSense (VLAN 40) | Passerelle SAUVEGARDE                         | 40   | `10.50.40.1`               | /24    | —            | —                      |
| OVS (gestion)     | Commutateur virtuel                           | 10   | `10.50.10.2`               | /24    | `10.50.10.1` | `10.50.10.1` (pfSense) |
| ADMIN01           | Poste d'administration (Debian, hors domaine) | 10   | `10.50.10.10`              | /24    | `10.50.10.1` | `10.50.20.10`          |
| DC01              | AD DS + DNS                                   | 20   | `10.50.20.10`              | /24    | `10.50.20.1` | `127.0.0.1`            |
| FS01              | Serveur de fichiers                           | 20   | `10.50.20.20`              | /24    | `10.50.20.1` | `10.50.20.10`          |
| SIEM01            | SIEM Wazuh (Debian, hors domaine)             | 20   | `10.50.20.30`              | /24    | `10.50.20.1` | `10.50.20.10`          |
| CLIENT01          | Poste utilisateur                             | 30   | DHCP, plage `.100`–`.199` | /24    | `10.50.30.1` | `10.50.20.10`          |
| BACKUP01          | Serveur de sauvegarde (Debian, hors domaine)  | 40   | `10.50.40.10`              | /24    | `10.50.40.1` | `10.50.40.1` (pfSense) |

Les machines d'infrastructure (pfSense, OVS, ADMIN01 et les serveurs) ont une adresse fixe : les règles de pfSense et les journaux les désignent par leur adresse, qui ne doit pas changer. ADMIN01 en fait partie, bien que ce soit un poste : la règle F22 (SSH vers BACKUP01) ne s'applique qu'à lui, le SIEM vérifie que les comptes à privilèges ne se connectent que depuis son adresse (mission 7), et c'est le poste de secours, qui doit fonctionner même si le DHCP tombe. Les postes des utilisateurs, eux, reçoivent une adresse quelconque de la plage DHCP : aucune règle ne vise un poste en particulier, toutes visent la zone POSTES.

> 	Choix :
> 	- **Adresses fixes pour les serveurs**, DHCP dynamique uniquement pour les postes (servi par pfSense, avec DC01 comme DNS).
> 	- **Convention lisible** : le 3ᵉ octet = numéro de VLAN, et `.1` = toujours la passerelle pfSense.
> 	- **/24 par zone** : largement suffisant pour 30 collaborateurs, et extensible.
> 	- **BACKUP01 hors domaine** : si le domaine est compromis, les identifiants volés ne donnent pas accès aux sauvegardes (R6).
> 	- **BACKUP01 et OVS indépendants de DC01** : ils utilisent le résolveur DNS de pfSense pour fonctionner même si DC01 est en panne (BACKUP01 doit pouvoir le restaurer, et OVS transporte son trafic). BACKUP01 joint FS01 et DC01 par leur adresse IP : un DC01 compromis ne peut pas le rediriger vers une fausse machine par une réponse DNS falsifiée.
> 	- **ADMIN01 hors domaine** : un compte du domaine volé ne permet pas d'ouvrir une session sur le poste d'administration, et une GPO piégée ne l'atteint pas.

> **Pourquoi `10.50.0.0/16` et pas `192.168.x.x` ?** (argument pour l'oral)
> Les trois plages privées de la RFC 1918 sont aussi valables les unes que les autres ; `10.50` est choisi pour éviter les collisions :
> - `192.168.x.x` est la plage la plus répandue : box domestiques, réseaux par défaut des hyperviseurs (VMware : NAT `vmnet8`, host-only `vmnet1` ; le réseau `nat` du labo est lui aussi en `192.168.206.0/24`), et souvent le réseau de l'école. Une collision empêche pfSense ou le PC hôte de router correctement.
> - **VPN de la phase 2** : un commercial qui se connecte depuis chez lui ou un hôtel est presque toujours en `192.168.1.x`. Si le réseau de l'entreprise utilisait la même plage, le VPN ne fonctionnerait pas. Un plan en `10.x` anticipe ce problème.
> - `10.50.0.0/16` laisse 256 réseaux /24 pour la convention « 3ᵉ octet = VLAN ».

---

> ## Routage, DNS et heure
> 
> - **Routage** : pfSense est la passerelle par défaut de chaque VLAN. Tout trafic entre zones passe donc par lui et est filtré. Pas de routage direct entre VLAN dans OVS.
> - **Sortie Internet** : NAT sortant sur l'interface WAN de pfSense.
> - **DNS** :
>   - postes et serveurs → DC01
>   - BACKUP01 et OVS → résolveur de pfSense (voir section 4) ;
>   - DC01 → résolveur de pfSense (redirecteur) → Internet ;
>   - les postes n'ont pas le droit d'interroger un DNS externe directement, pour éviter le contournement et l'exfiltration par DNS (R7).
> - **Heure (NTP)** :
>   - DC01 se synchronise sur pfSense, qui se synchronise sur Internet ;
>   - les membres du domaine se synchronisent sur DC01 ;
>   - c'est indispensable pour Kerberos (5 minutes d'écart max).

---

## 5. Matrice des flux minimaux

Seuls ces flux sont autorisés ; **tout le reste est refusé et journalisé**.

**Règles temporaires** : certains flux ne servent qu'à installer ou modifier la configuration (F21, F22, et la récupération des scripts sur GitHub dans F18). Leur règle pfSense est **désactivée par défaut**. L'administrateur l'active le temps de l'intervention, puis la désactive. Hors intervention, ces flux sont donc refusés comme les autres.

### 5.1 Flux autorisés

| # | Source | Destination | Service (port) | Justification | Risque lié |
|---|---|---|---|---|---|
| F1 | POSTES | DC01 | DNS (53 TCP/UDP) | Résolution de noms, localisation du DC | — |
| F2 | POSTES | DC01 | Kerberos (88 TCP/UDP), kpasswd (464 TCP/UDP) | Authentification, changement de mot de passe | R3 |
| F3 | POSTES | DC01 | LDAP (389 TCP/UDP), catalogue global (3268 TCP) | Lecture de l'annuaire | — |
| F4 | POSTES | DC01 | SMB (445 TCP) | Téléchargement des GPO et scripts (SYSVOL, NETLOGON) | — |
| F5 | POSTES | DC01 | RPC (135 TCP + plage dynamique 49152–65535 TCP) | Jonction au domaine, certaines opérations AD | R2 (plage large, à restreindre) |
| F6 | POSTES | DC01 | NTP (123 UDP) | Heure, nécessaire à Kerberos | — |
| F7 | POSTES | FS01 | SMB (445 TCP) | Accès aux partages | R1, R4 |
| F8 | POSTES | Internet | HTTP/HTTPS (80, 443 TCP) | Navigation, mises à jour Windows | R7 |
| F9 | DC01 | pfSense | DNS (53), NTP (123) | Redirection DNS et heure vers l'extérieur | — |
| F10 | SERVEURS | Internet | HTTPS (443 TCP) | Mises à jour Windows et Debian (SIEM01) uniquement, y compris la base de vulnérabilités de Wazuh | R7, R15 |
| F11 | ADMIN | SERVEURS | RDP (3389 TCP), WinRM sur HTTPS (5986 TCP) | Administration à distance depuis Debian : RDP (Remmina) pour les consoles graphiques, PowerShell à distance (pwsh) pour les scripts | R5 |
| F12 | ADMIN | DC01 | DNS (53 TCP/UDP) | Résolution des noms internes ; ADMIN01 étant hors domaine, aucun autre flux AD n'est nécessaire | — |
| F13 | ADMIN | pfSense | HTTPS (443), SSH (22) | Administration du pare-feu | — |
| F14 | ADMIN | OVS | SSH (22) | Administration du commutateur | — |
| F15 | BACKUP01 | FS01, DC01 | SMB (445 TCP) | Sauvegarde en mode « pull » : BACKUP01 vient chercher les données. DC01 produit chaque nuit une sauvegarde de son état système dans un dossier local, que BACKUP01 récupère | R6 |
| F16 | POSTES | pfSense | DHCP (67/68 UDP) | Attribution d'adresse aux postes | — |
| F17 | BACKUP01 | Internet | HTTPS (443 TCP) | Mises à jour Debian uniquement (miroirs officiels) | — |
| F18 | ADMIN | Internet | HTTPS (443 TCP) | Mises à jour Debian d'ADMIN01 et de la VM OVS, et de leur agent Wazuh (`packages.wazuh.com`) ; récupération des scripts de configuration sur GitHub | — |
| F19 | BACKUP01, OVS | pfSense | DNS (53 TCP/UDP) | Résolution des noms (miroirs Debian) sans dépendre du domaine | R6 |
| F20 | pfSense | Internet | HTTPS (443), DNS (53), NTP (123) | Mises à jour de pfSense ; résolution DNS et heure pour le réseau interne (suite de F9 et F19) | R15 |
| F21 | ADMIN | POSTES | WinRM sur HTTPS (5986 TCP) | **Règle temporaire** : configuration des postes par scripts depuis ADMIN01 (jonction au domaine, retrait des droits admin) ; le sens inverse reste refusé (X4) | R2, R5 |
| F22 | ADMIN01 | BACKUP01 | SSH (22 TCP) | **Règle temporaire** : configuration de BACKUP01 par scripts depuis ADMIN01. Seule exception à X7, limitée à ADMIN01 et à la durée de l'intervention | R6 |
| F23 | POSTES | SIEM01 | Agent Wazuh (1514 TCP, 1515 TCP) | Envoi des journaux des postes (connexions, accès aux fichiers) ; 1515 sert seulement à l'enregistrement de l'agent. DC01 et FS01 sont dans le même VLAN que SIEM01 : leurs journaux ne passent pas par pfSense | R7, R12 |
| F24 | BACKUP01 | SIEM01 | Agent Wazuh (1514 TCP, 1515 TCP) | Envoi des journaux de BACKUP01 ; c'est BACKUP01 qui initie la connexion, X7 reste respecté | R6 |
| F25 | ADMIN | SIEM01 | HTTPS (443 TCP), SSH (22 TCP), agent Wazuh (1514, 1515 TCP) | Console Wazuh et administration de SIEM01 depuis ADMIN01 ; envoi des journaux d'ADMIN01 et de la VM OVS | R5, R7, R12 |
| F26 | pfSense | SIEM01 | Syslog (514 UDP) | Envoi des journaux du pare-feu (flux refusés, changements de configuration) | R7 |

> À trancher (F25) : garder l'agent Wazuh sur la VM OVS ? Un vrai commutateur n'accepte pas d'agent : il enverrait ses journaux en syslog, comme pfSense (F26). Si on retire l'agent : F25 ne parle plus que d'ADMIN01, et on note la limite « commutateur non surveillé en continu », compensée par l'accès réservé à ADMIN01 (SSH par clé, sur `mgmt`) et par le contrôle `verify.yml` d'`ovs.yml`, qui signale tout écart de configuration. Le syslog du commutateur est à citer en perspective en mission 7.


### 5.2 Flux explicitement refusés

| # | Source | Destination | Service | Pourquoi c'est interdit |
|---|---|---|---|---|
| X1 | WAN | Toute zone interne | Tout | Aucune machine interne exposée (contrainte du sujet) |
| X2 | WAN | pfSense | HTTPS, SSH | Administration du pare-feu uniquement depuis ADMIN |
| X3 | POSTES | SERVEURS | RDP, WinRM | Empêche l'administration et le rebond depuis un poste (R2) |
| X4 | POSTES | ADMIN | Tout | La zone de faible confiance ne joint pas la zone d'administration |
| X5 | POSTES | Internet | DNS (53) | DNS uniquement via DC01 (anti-contournement, anti-exfiltration) |
| X6 | SERVEURS | Internet | Tout sauf 443 | Un serveur ne navigue pas (R7) |
| X7 | Toute zone | SAUVEGARDE | Tout | Seul BACKUP01 initie les connexions ; un ransomware ne peut pas l'atteindre (R6). Exception : F22, règle temporaire depuis ADMIN01 |
| X8 | SERVEURS | POSTES | Tout | Un serveur n'a pas à initier de connexion vers un poste |

### 5.3 Vue d'ensemble zone par zone

Lecture : ligne = source, colonne = destination.

| Source \ Destination | WAN / Internet | POSTES | SERVEURS | ADMIN | SAUVEGARDE |
|---|---|---|---|---|---|
| **WAN** | — | ❌ | ❌ | ❌ | ❌ |
| **POSTES** | ✅ web (80/443) | (même VLAN) | ✅ AD + SMB, agent SIEM | ❌ | ❌ |
| **SERVEURS** | ✅ 443 (mises à jour) | ❌ | (même VLAN) | ❌ | ❌ |
| **ADMIN** | ⚠️ 443 (mises à jour, GitHub temporaire) | ⚠️ WinRM HTTPS (temporaire) | ✅ DNS, RDP, WinRM HTTPS ; SSH, HTTPS, agent (SIEM01) | (même VLAN) | ⚠️ SSH (temporaire) |
| **SAUVEGARDE** | ⚠️ 443 (miroirs Debian) | ❌ | ✅ SMB (pull), agent SIEM | ❌ | — |

### 5.4 Cartographie des flux

Les mêmes flux sous forme de schéma. En vert : flux ouverts en permanence ; en orange pointillé : règles temporaires (F21, F22) ; en rouge : flux refusés.

**Flux ouverts**

```mermaid
flowchart LR
    NET(["Internet / réseau école"])
    PF{{"pfSense"}}
    subgraph ADMIN["VLAN 10 · ADMIN"]
        ADM01["ADMIN01"]
        OVS["OVS"]
    end
    subgraph SERVEURS["VLAN 20 · SERVEURS"]
        DC01["DC01"]
        FS01["FS01"]
        SIEM01["SIEM01"]
    end
    subgraph POSTES["VLAN 30 · POSTES"]
        CLI01["CLIENT01"]
    end
    subgraph SAUVEGARDE["VLAN 40 · SAUVEGARDE"]
        BKP01["BACKUP01"]
    end

    CLI01 -->|"F1–F6 AD, DNS, NTP"| DC01
    CLI01 -->|"F7 SMB"| FS01
    CLI01 -->|"F8 web"| NET
    CLI01 -->|"F16 DHCP"| PF
    DC01 -->|"F9 DNS, NTP"| PF
    SERVEURS -->|"F10 443, mises à jour"| NET
    ADM01 -->|"F11–F12 RDP, WinRM, DNS"| SERVEURS
    ADM01 -->|"F13 HTTPS, SSH"| PF
    ADM01 -->|"F14 SSH"| OVS
    ADMIN -->|"F18 443, mises à jour"| NET
    BKP01 -->|"F15 SMB, pull"| SERVEURS
    BKP01 -->|"F17 443, miroirs Debian"| NET
    BKP01 -->|"F19 DNS"| PF
    OVS -->|"F19 DNS"| PF
    PF -->|"F20 443, DNS, NTP"| NET
    CLI01 -->|"F23 agent"| SIEM01
    BKP01 -->|"F24 agent"| SIEM01
    ADMIN -->|"F25 console, SSH, agent"| SIEM01
    PF -->|"F26 syslog"| SIEM01
    ADM01 -.->|"F21 WinRM ⏱️"| CLI01
    ADM01 -.->|"F22 SSH ⏱️"| BKP01

    linkStyle 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18 stroke:#2e7d32,stroke-width:2px
    linkStyle 19,20 stroke:#ef6c00,stroke-width:2px
```

**Flux refusés**

```mermaid
flowchart LR
    NET(["Internet / réseau école"])
    PF{{"pfSense"}}
    subgraph ADMIN["VLAN 10 · ADMIN"]
        ADM01["ADMIN01"]
    end
    subgraph SERVEURS["VLAN 20 · SERVEURS"]
        DC01["DC01"]
        FS01["FS01"]
        SIEM01["SIEM01"]
    end
    subgraph POSTES["VLAN 30 · POSTES"]
        CLI01["CLIENT01"]
    end
    subgraph SAUVEGARDE["VLAN 40 · SAUVEGARDE"]
        BKP01["BACKUP01"]
    end

    NET --x|"X1–X2 aucune entrée, pas d'admin du pare-feu"| PF
    CLI01 --x|"X3 RDP, WinRM"| SERVEURS
    POSTES --x|"X4 tout"| ADMIN
    CLI01 --x|"X5 DNS externe"| NET
    SERVEURS --x|"X6 tout sauf 443"| NET
    SERVEURS --x|"X8 tout"| POSTES
    POSTES --x|"X7 tout"| SAUVEGARDE
    SERVEURS --x|"X7 tout"| SAUVEGARDE

    linkStyle default stroke:#c62828,stroke-width:2px
```

> Pour le rapport LaTeX, ces deux schémas seront redessinés en TikZ.

---

## 6. Justification de la segmentation (lien avec la Mission 1)

| Choix                                                  | Risques traités              | Explication                                                                                                                                                                                                                                                                                                    |
| ------------------------------------------------------ | ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Postes séparés des serveurs                            | R1, R2                       | Un poste compromis ne voit des serveurs que les ports AD et SMB                                                                                                                                                                                                                                                |
| Zone ADMIN dédiée                                      | R2, R5                       | Les outils d'administration ne sont accessibles que depuis une zone de confiance ; un vol d'identifiants sur un poste ne suffit pas à administrer ; ADMIN01 est un poste Debian hors domaine                                                                                                                   |
| Zone SAUVEGARDE isolée, en « pull »                    | R6                           | Remplace le disque USB branché en permanence. BACKUP01 est sous Debian et hors domaine : un ransomware Windows ne s'y exécute pas et les identifiants AD n'y donnent pas accès. Les sauvegardes sont invisibles depuis la production ; même avec des droits admin du domaine, un ransomware ne les atteint pas |
| DNS imposé via DC01                                    | R7                           | Empêche l'exfiltration par requêtes DNS vers l'extérieur et force la journalisation                                                                                                                                                                                                                            |
| Sorties Internet restreintes par zone                  | R7                           | Les serveurs sortent uniquement pour les mises à jour                                                                                                                                                                                                                                                          |
| Aucune redirection de port depuis le WAN               | Contrainte du sujet, R2, R15 | Rien n'est exposé au réseau externe                                                                                                                                                                                                                                                                            |
| Refus par défaut + journalisation                      | R7                           | Tout flux non prévu est bloqué et visible dans les journaux                                                                                                                                                                                                                                                    |
| SIEM01 dans la zone SERVEURS, console réservée à ADMIN | R7, R12                      | Toutes les zones peuvent lui envoyer leurs journaux, mais seulement sur les ports de l'agent ; seul ADMIN01 accède à la console. Les journaux sont copiés hors des machines surveillées, donc un attaquant qui efface les journaux d'un serveur ne touche pas à la copie                                       |

---

## 7. Limites, risques résiduels et évolutions

| Limite                                                                       | Conséquence                                                                           | Compensation ou piste                                                                                                                                           |
| ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Trafic interne à un VLAN non filtré par pfSense (DC01 ↔ FS01, poste ↔ poste) | Une machine compromise joint ses voisines sans passer par le pare-feu                 | Pare-feu Windows piloté par GPO ; flux nécessaires entre DC01 et FS01 listés en mission 6. Piste : filtrage dans OVS, ou postes d'un même VLAN isolés entre eux |
| SIEM01 dans le même VLAN que DC01 et FS01                                    | Leurs échanges ne passent pas par pfSense                                             | Pare-feu local de SIEM01 (nftables) : seulement les ports de l'agent, et la console et SSH depuis ADMIN01                                                       |
| SIEM01 unique et gourmand en mémoire (4 à 8 Go)                              | S'il tombe, les journaux restent sur chaque machine mais ne sont plus analysés        | Accepté dans le cadre du TP                                                                                                                                     |
| pfSense, point unique de défaillance (R10)                                   | Coupure du réseau interne en cas de panne                                             | Accepté dans le cadre du TP ; configuration exportée                                                                                                            |
| Consoles d'administration AD indisponibles sous Debian                       | Comptes et GPO ne se gèrent pas directement depuis ADMIN01                            | RDP sur DC01 depuis ADMIN01 : les outils s'exécutent sur le serveur administré lui-même                                                                         |
| Plage RPC dynamique large (F5)                                               | Ports 49152–65535 ouverts des postes vers DC01                                        | Limiter les ports RPC utilisés par AD, à étudier en mission 4                                                                                                   |
| Exfiltration via HTTPS autorisé (F8)                                         | Reste possible sans proxy filtrant, notamment pour le fichier clients (R7)            | Alertes sur les volumes sortants anormaux (SIEM01), voir mission 1                                                                                              |
| Postes des bureaux et du chai dans la même zone                              | Un poste compromis au chai voit les autres postes                                     | Piste : un VLAN distinct pour la logistique                                                                                                                     |
| Règles temporaires (F21, F22, GitHub)                                        | Elles reposent sur la rigueur de l'administrateur, qui peut oublier de les désactiver | Chaque activation et désactivation est enregistrée dans l'historique des configurations de pfSense ; règles actives vérifiées lors des contrôles réguliers      |
| Période critique (novembre-décembre)                                         | Un changement raté bloquerait l'activité au pire moment                               | Aucune modification majeure des règles pfSense ni de l'adressage pendant cette période                                                                          |

### Évolution prévue : accès des commerciaux itinérants (phase 2)

L'accès à distance des commerciaux itinérants est hors périmètre. L'architecture le prévoit déjà :

| Élément | Prévu |
|---|---|
| Zone | **NOMADES** (ex. `10.50.50.0/24`) |
| Accès | **VPN sur pfSense** (OpenVPN ou WireGuard) |
| Authentification | **MFA**, dans le périmètre MFA étudié en mission 4 |
| Droits | Partages Commercial et Commun, comme un poste de la zone POSTES |
| Statut | Non réalisé dans ce TP : aucune entrée n'est ouverte depuis le WAN |

---

## À vérifier / questions ouvertes
- [x] Wazuh pris en charge sur Debian 13 ? Pas dans la liste officielle, mais Wazuh 4.14 tourne sur SIEM01 (option `-i` de l'assistant, qui saute ce contrôle) : à signaler dans le rapport
- [ ] Plage IP du réseau de l'école (chevauchement avec `10.50.0.0/16` ?)
- [ ] Latence réelle entre la France et le serveur de Sydney (`ping`), pour la section 3.1
- [x] Hyperviseur : KVM/libvirt sur le serveur OVH, à la place de VMware Workstation Pro (segments = réseaux libvirt isolés)
- [x] ADMIN01, BACKUP01 et SIEM01 retenus
- [x] DHCP des postes sur pfSense (retenu, sans bail réservé : CLIENT01 prend une adresse de la plage), et non sur DC01
