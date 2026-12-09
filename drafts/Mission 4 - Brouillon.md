# Mission 4 — Active Directory et identités (brouillon)

> **Livrable attendu :** voir l'énoncé (domaine, DNS, OU, comptes, groupes, poste joint, GPO, étude MFA).
> Report dans `latex/sections/mission4.tex`. Mis à jour le 4 novembre 2026 d'après la réalisation (dépôt `vinoveritas-lab`) : domaine (`dc01.yml`), comptes (`ad_users.yml`, rôles `ad_groups` et `ad_users`), jonction de CLIENT01 (`client01.yml`). Les données des comptes sont dans `ansible/group_vars/windows/users.yml` : le brouillon et ce fichier doivent rester identiques.
> Fait et vérifié : domaine, DNS, OU, comptes, comptes `adm-`. Code prêt, pas encore lancé : jonction de CLIENT01 (son agent Wazuh n'est pas encore inscrit sur SIEM01). Reste à rédiger et à faire : GPO (durcissement, privilèges, audit, protection des postes), étude MFA.

---

## Installation du domaine

DC01 (Windows Server 2022) s'installe sans intervention : nom, adresse fixe `10.50.20.10/24`, mot de passe d'Administrator et WinRM en HTTPS sont posés par le fichier `autounattend.xml`. Le pare-feu Windows n'ouvre WinRM qu'au réseau ADMIN (`10.50.10.0/24`). Le reste est fait par Ansible depuis ADMIN01 (flux F11), rôle `dc01` :

| Élément | Valeur | Pourquoi |
|---|---|---|
| Forêt et domaine | `vinoveritas.local`, NetBIOS `VINOVERITAS` | Domaine du contexte |
| Contrôleur | DC01, seul contrôleur, maître des opérations | Maquette d'un seul site |
| DNS | Rôle DNS installé avec le domaine ; DC01 utilise son propre DNS (`127.0.0.1`) | Zone `vinoveritas.local` intégrée à l'AD |
| Redirecteur | pfSense (`10.50.20.1`) pour les noms hors du domaine | Les serveurs n'ont pas le droit d'interroger un DNS sur Internet (seul 443 sort, F10) ; F9 |
| Heure | DC01 (émulateur PDC) prend l'heure de pfSense, et la donne au domaine | Kerberos refuse un écart de plus de 5 minutes ; F9 |
| Enregistrements fixes | `pfsense` `10.50.10.1`, `ovs` `10.50.10.2`, `admin01` `10.50.10.10`, `siem01` `10.50.20.30` | Machines hors du domaine : elles ne s'inscrivent pas elles-mêmes dans le DNS |
| Bureau à distance | Activé, ouvert dans le pare-feu Windows au seul réseau ADMIN | Les consoles AD et GPO s'utilisent en RDP depuis ADMIN01 (F11) |

```yaml
- name: Create the forest and promote DC01
  microsoft.ad.domain:
    dns_domain_name: vinoveritas.local
    domain_netbios_name: VINOVERITAS
    safe_mode_password: "{{ windows_admin_password }}"
    install_dns: true
    reboot: true
```

Les enregistrements fixes portent l'adresse des machines dans leur zone, jamais celle de leur lien temporaire : `ssh ovs` depuis ADMIN01 mène à l'interface `mgmt` d'OVS (F14). ADMIN01 utilise DC01 comme DNS (F12), avec `vinoveritas.local` en suffixe de recherche.

Contrôle (`verify.yml` du rôle `dc01`) : DC01 est contrôleur du domaine ; il résout un nom du domaine et un nom Internet (par le redirecteur) ; chaque machine hors du domaine a son adresse dans les zones.

> Limite : le mot de passe du mode de restauration des services d'annuaire (DSRM) est celui d'Administrator. À séparer (un secret à part).

**📷 Capture 4.1 — Domaine et DNS** (`m4-01-dns.png`)
> À montrer : la console *DNS* de DC01 (en RDP depuis ADMIN01) : la zone `vinoveritas.local` avec les enregistrements de DC01, FS01, pfsense, ovs, admin01, siem01, et l'onglet *Redirecteurs* avec `10.50.20.1`.

---

## Unités d'organisation

| OU | Contenu | Créée par |
|---|---|---|
| `Utilisateurs` | Une sous-OU par service : Direction, RH, Comptabilite, Informatique, Commercial, Logistique | `ad_users` |
| `Administrateurs` | Comptes d'administration `adm-` | `ad_users` |
| `Groupes` | Groupes d'accès `GG_` et `DL_` (mission 5) | `ad_groups` |
| `Postes` | Postes de travail (CLIENT01) | `client01.yml` |

Les comptes d'administration sont dans une OU à part : une GPO pourra leur interdire l'ouverture de session sur les postes de travail sans toucher aux comptes de travail. Les postes sont aussi dans leur OU : les GPO de durcissement des postes la ciblent, sans toucher aux serveurs.

Une OU par service sert à appliquer des GPO propres à un service et à déléguer leur gestion, pas à donner des droits : les droits sur les fichiers passent par les groupes (mission 5).

DC01 reste dans `Domain Controllers`, l'OU par défaut des contrôleurs. FS01 est dans `Computers`, le conteneur par défaut, sur lequel on ne peut pas lier de GPO.

> À trancher : une OU `Serveurs` pour FS01 (et BACKUP01 s'il rejoint le domaine), pour lui appliquer ses propres GPO.

**📷 Capture 4.2 — Unités d'organisation** (`m4-02-ou.png`)
> À montrer : *Utilisateurs et ordinateurs Active Directory*, l'arborescence `Utilisateurs` (sous-OU par service), `Administrateurs`, `Groupes`, `Postes`.

---

## Comptes

Un compte nominatif par personne (R3 : fin du compte partagé). Identifiant `prenom.nom`, sans accent, 20 caractères au plus (limite de l'identifiant Windows, vérifiée par le playbook, `adm-` compris). Chaque compte est rangé dans l'OU de son service et membre du groupe global de son service (`GG_<service>`), qui lui donne ses droits sur les partages (mission 5).

| Identifiant | Nom | Service | Fonction |
|---|---|---|---|
| `helene.garnier` | Hélène Garnier | Direction | Directrice générale |
| `paul.lefevre` | Paul Lefèvre | Direction | Directeur administratif et financier |
| `sophie.morel` | Sophie Morel | RH | Responsable RH |
| `julien.fabre` | Julien Fabre | RH | Gestionnaire paie |
| `claire.martin` | Claire Martin | Comptabilité | Responsable comptable |
| `nicolas.roux` | Nicolas Roux | Comptabilité | Comptable fournisseurs |
| `emilie.faure` | Émilie Faure | Comptabilité | Comptable clients |
| `thomas.bernard` | Thomas Bernard | Informatique | Responsable informatique |
| `lea.girard` | Léa Girard | Informatique | Technicienne systèmes et réseaux |
| `antoine.durand` | Antoine Durand | Commercial | Directeur commercial |
| `camille.petit` | Camille Petit | Commercial | Commerciale grands comptes |
| `hugo.lambert` | Hugo Lambert | Commercial | Commercial export |
| `marc.blanc` | Marc Blanc | Logistique | Responsable logistique |
| `ines.robin` | Inès Robin | Logistique | Préparatrice de commandes |
| `lucas.chevalier` | Lucas Chevalier | Logistique | Chef de chai |

> 15 comptes sur les 30 collaborateurs du contexte : assez pour tester la matrice des droits (même service, autre service, lecture seule). Les autres seraient créés de la même façon (une ligne dans `users.yml`).

Chaque personne est une ligne de données ; le rôle `ad_users` en déduit le compte, son OU et son groupe :

```yaml
users:
  - { login: claire.martin, first: Claire, last: Martin, department: Comptabilite, title: Responsable comptable }
  - { login: thomas.bernard, first: Thomas, last: Bernard, department: Informatique, title: Responsable informatique, admin: true }
```

**Mot de passe initial** : aléatoire (24 caractères), différent pour chaque compte, à changer à la première connexion. Il est créé sur ADMIN01, dans un fichier par compte lisible par son seul propriétaire, et n'est jamais versionné. Seul un nouveau compte reçoit un mot de passe expiré : relancer le playbook ne touche pas au mot de passe qu'un utilisateur a déjà choisi.

**📷 Capture 4.3 — Comptes d'un service** (`m4-03-comptes.png`)
> À montrer : l'OU `Utilisateurs > Comptabilite` et l'onglet *Membre de* d'un compte (`GG_Comptabilite`).

---

## Comptes d'administration (mesure 7, R5)

Les membres du service Informatique ont deux comptes :
- un **compte de travail** (`thomas.bernard`), sans aucun droit d'administration, pour la messagerie et les fichiers ;
- un **compte d'administration** (`adm-thomas.bernard`), membre de `Domain Admins`, utilisé seulement depuis ADMIN01.

Un courriel piégé ouvert avec le compte de travail ne donne donc pas les droits d'administrateur du domaine. `Domain Admins` ne contient que `Administrator` (utilisé par Ansible) et les comptes `adm-` (`adm-thomas.bernard`, `adm-lea.girard`) : c'est vérifié par le playbook (constat de l'audit : utilisateurs administrateurs).

> À faire avec les GPO : interdire aux comptes `adm-` l'ouverture de session sur les postes (« Interdire l'ouverture de session locale / par les services Bureau à distance »).
> Groupe « Protected Users » pour les comptes `adm-` ? Il impose Kerberos : à tester avec le client RDP d'ADMIN01 avant de l'activer.

---

## Jonction de CLIENT01

CLIENT01 (Windows 11 Entreprise) s'installe sans intervention, comme les serveurs, mais reçoit son adresse du DHCP de pfSense (plage `10.50.30.100` à `.199`), avec DC01 comme DNS. Il trouve donc le domaine sans réglage sur le poste. WinRM n'est ouvert qu'au réseau ADMIN, et pfSense ne le laisse passer que pendant l'intervention (règle temporaire F21).

Rôle `client01`, depuis ADMIN01 :
1. création de l'OU `Postes` sur DC01 ;
2. jonction au domaine, directement dans l'OU `Postes` ;
3. groupe Administrateurs local réduit à `Administrator` et `VINOVERITAS\Domain Admins` : toute autre entrée est retirée, y compris un utilisateur ajouté à la main (constat de l'audit : utilisateurs administrateurs, mesures 1 et 2, R1, R2) ;
4. agent Wazuh (mission 7, F23).

```yaml
- name: Only Administrator and Domain Admins in the local Administrators group
  ansible.windows.win_group_membership:
    name: Administrators
    members: [Administrator, VINOVERITAS\Domain Admins]
    state: pure
```

Contrôle (`verify.yml` du rôle `client01`) : membre du domaine, dans l'OU `Postes` ; adresse et DNS reçus du DHCP, DNS = DC01 ; seuls les membres prévus dans les administrateurs locaux.

Déroulé : activer F21, lancer `client01.yml`, désactiver F21 (tests T15 et T16 de la mission 3).

**📷 Capture 4.4 — Poste joint au domaine** (`m4-04-client01-domaine.png`)
> À montrer : *Paramètres > Système > Informations système* de CLIENT01 avec le domaine `vinoveritas.local`, et CLIENT01 dans l'OU `Postes` côté DC01.

**📷 Capture 4.5 — Administrateurs locaux** (`m4-05-client01-admins.png`)
> À montrer : `Get-LocalGroupMember Administrators` sur CLIENT01 : `Administrator` et `VINOVERITAS\Domain Admins` seulement.

---

## GPO

> À rédiger et à faire : durcissement des postes (OU `Postes`), comptes `adm-` interdits sur les postes, stratégie de mots de passe et de verrouillage (aucune pour l'instant : le script de génération d'événements ne peut pas provoquer de verrouillage 4740), audit (dont « Accès aux fichiers » pour la mission 5), pare-feu Windows (mission 6).

---

## Étude MFA

> À rédiger.

---

## Tests

| # | Test | Résultat attendu | Résultat |
|---|---|---|---|
| T1 | `verify.yml` du rôle `dc01` : contrôleur du domaine, résolution interne et Internet, enregistrements fixes | Tout en `ok` | à capturer |
| T2 | `verify.yml` du rôle `ad_users` : chaque compte actif, dans son OU et son `GG_` ; `Domain Admins` limité à `Administrator` et aux `adm-` | Tout en `ok` | OK |
| T3 | Relance d'`ad_users.yml` | Aucun changement (`changed=0`) | OK |
| T4 | Première connexion d'un compte de travail sur CLIENT01 | Changement de mot de passe demandé | à faire |
| T5 | `verify.yml` du rôle `client01` | Tout en `ok` | à faire |
| T6 | Compte de travail du service Informatique : ouvrir la console *Utilisateurs et ordinateurs AD* et créer un compte | Refusé (pas de droit d'administration) | à faire |

---

## À vérifier / questions ouvertes
- [ ] Administrator : le renommer, ou le désactiver une fois Ansible passé sur un compte `adm-` dédié ?
- [ ] OU `Serveurs` pour FS01 ?
- [ ] Mot de passe DSRM distinct de celui d'Administrator

## Captures à faire
- [ ] 4.1 `m4-01-dns.png` — zone DNS et redirecteur
- [ ] 4.2 `m4-02-ou.png` — unités d'organisation
- [ ] 4.3 `m4-03-comptes.png` — comptes d'un service et leur groupe
- [ ] 4.4 `m4-04-client01-domaine.png` — CLIENT01 joint au domaine
- [ ] 4.5 `m4-05-client01-admins.png` — administrateurs locaux de CLIENT01
