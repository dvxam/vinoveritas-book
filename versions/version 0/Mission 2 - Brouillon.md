	# Mission 2 — Conception de l'architecture (brouillon)

**Livrable attendu :** schéma détaillé, plan IP, matrice de flux, justification de segmentation.

> Report dans `latex/sections/mission2.tex`. Les adresses et numéros de VLAN sont des choix proposés, à adapter si besoin.
> S'appuie sur [[Contexte - Brouillon]] (Vino Veritas, site unique, commerciaux itinérants hors périmètre) et sur les risques de [[Mission 1 - Brouillon]].

---

## 0. Hypothèses de départ

- **Réseau scolaire** = WAN non fiable. pfSense y obtient une adresse en **DHCP** (plage de l'école inconnue).
- **Adressage et nom de domaine** : `10.50.0.0/16` et `vinoveritas.local`, choisis et justifiés dans les hypothèses du contexte. ⚠️ À vérifier : si l'école utilise déjà du `10.50.x.x`, le plan passe en `172.20.0.0/16`.
- **Machines** :
  - imposées par le sujet : pfSense, Open vSwitch (VM Debian 13), DC01, FS01, CLIENT01 ;
  - ajoutées pour traiter des risques de la Mission 1 : ADMIN01 (poste d'administration sous Debian, R2 et R5), BACKUP01 (serveur de sauvegarde sous Debian, hors domaine, qui remplace le disque USB relevé par l'audit, R6).
- **Debian là où le sujet le permet** : ADMIN01, BACKUP01 et la VM Open vSwitch (voir [[Contexte - Brouillon]]). Ces machines ne sont pas membres du domaine.
- **Site unique** : bureaux et chai sont sur le même réseau local. CLIENT01 représente tous les postes (bureaux, commerciaux sur site, logistique).
- **Hors périmètre** : l'accès à distance des commerciaux itinérants (VPN). Aucune entrée depuis l'extérieur n'est donc ouverte (voir section 8 pour l'évolution prévue).

---

## 1. Zones de confiance et segmentation

| Zone | VLAN | Réseau | Contenu | Confiance | Pourquoi une zone à part |
|---|---|---|---|---|---|
| WAN | — | DHCP école | Réseau scolaire, Internet | **Nulle** | Réseau externe imposé, non maîtrisé |
| POSTES | 30 | `10.50.30.0/24` | CLIENT01 (représente les postes des bureaux et du chai) | **Faible** | Point d'entrée le plus probable (phishing, R1, R3) : on le considère comme potentiellement compromis |
| SERVEURS | 20 | `10.50.20.0/24` | DC01, FS01 | **Élevée** | Contient l'annuaire et les données sensibles ; accès strictement limités aux flux nécessaires |
| ADMIN | 10 | `10.50.10.0/24` | ADMIN01 (Debian), interfaces de gestion (OVS) | **Très élevée** | Seule zone autorisée à administrer (RDP, WinRM, interface pfSense), ce qui protège contre R2 et R5 |
| SAUVEGARDE | 40 | `10.50.40.0/24` | BACKUP01 (Debian) | **Isolée** | Les sauvegardes ne doivent pas être joignables depuis la production (R6, ransomware) |

Principe : **par défaut tout est interdit** entre zones. Seuls les flux de la matrice (section 6) sont ouverts.

J'ai placé DC01 et FS01 dans la même zone :
- ils ont besoin de nombreux flux entre eux (authentification, GPO, réplication des droits) ;
- deux zones séparées demanderaient d'ouvrir presque tout le trafic AD entre elles, sans gain réel.
- **Limite** : le trafic interne au VLAN 20 ne passe pas par pfSense. Compensation : pare-feu Windows sur chaque serveur (Mission 6 / GPO).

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
    OVS --- CLI
    OVS --- BKP
```

> Pour le rapport LaTeX, ce schéma sera redessiné (TikZ ou capture d'un outil comme draw.io).

---

## 3. Interconnexion VMware ↔ OVS ↔ pfSense

Le sujet demande de valider comment OVS s'intègre à VMware. Je propose la solution suivante, qui fonctionne avec VMware Workstation comme avec ESXi :

- OVS tourne dans une **VM Debian 13 dédiée** (paquet `openvswitch-switch`).
- Chaque VM Windows est branchée sur **son propre segment réseau VMware** (« LAN Segment » dans Workstation, « port group » dans ESXi), relié à une carte réseau de la VM OVS.
- Dans OVS, chaque carte est un **port d'accès** avec le bon VLAN. Les VM Windows n'ont donc rien à configurer côté VLAN.
- Une carte de la VM OVS est un **port trunk** vers la carte LAN de pfSense. pfSense crée une interface par VLAN.

| VM       | Carte                    | Réseau VMware          | Port OVS | Mode  | VLAN           |
| -------- | ------------------------ | ---------------------- | -------- | ----- | -------------- |
| pfSense  | em0 (WAN)                | Bridged (réseau école) | —        | —     | —              |
| pfSense  | em1 (LAN)                | Segment `SEG-TRUNK`    | `eth1`   | Trunk | 10, 20, 30, 40 |
| ADMIN01  | Ethernet0                | Segment `SEG-ADMIN`    | `eth2`   | Accès | 10             |
| DC01     | Ethernet0                | Segment `SEG-DC`       | `eth3`   | Accès | 20             |
| FS01     | Ethernet0                | Segment `SEG-FS`       | `eth4`   | Accès | 20             |
| CLIENT01 | Ethernet0                | Segment `SEG-CLI`      | `eth5`   | Accès | 30             |
| BACKUP01 | Ethernet0                | Segment `SEG-BACKUP`   | `eth6`   | Accès | 40             |
| OVS      | interface interne `mgmt` | —                      | interne  | Accès | 10             |

Exemple de configuration OVS (à tester en Mission 3) :
```bash
ovs-vsctl add-br br0
ovs-vsctl add-port br0 eth1 trunks=10,20,30,40   # vers pfSense
ovs-vsctl add-port br0 eth2 tag=10                # ADMIN01
ovs-vsctl add-port br0 eth3 tag=20                # DC01
ovs-vsctl add-port br0 eth4 tag=20                # FS01
ovs-vsctl add-port br0 eth5 tag=30                # CLIENT01
ovs-vsctl add-port br0 eth6 tag=40                # BACKUP01
```

⚠️ Seule la carte **WAN** de pfSense est en mode « Bridged » vers l'école. **Aucune autre VM** n'a de carte sur le réseau de l'école : c'est la contrainte « machines internes non exposées ».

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
| CLIENT01          | Poste utilisateur                             | 30   | DHCP `10.50.30.100`–`.199` | /24    | `10.50.30.1` | `10.50.20.10`          |
| BACKUP01          | Serveur de sauvegarde (Debian, hors domaine)  | 40   | `10.50.40.10`              | /24    | `10.50.40.1` | `10.50.40.1` (pfSense) |
|                   |                                               |      |                            |        |              |                        |

Choix :
- **Adresses fixes pour les serveurs**, DHCP uniquement pour les postes (servi par pfSense, avec DC01 comme DNS).
- **Convention lisible** : le 3ᵉ octet = numéro de VLAN, et `.1` = toujours la passerelle pfSense.
- **Un /24 par zone** : largement suffisant pour 30 collaborateurs, et extensible.
- **BACKUP01 hors domaine** : si le domaine est compromis, les identifiants volés ne donnent pas accès aux sauvegardes (R6). Pour la même raison, BACKUP01 et OVS utilisent le résolveur DNS de pfSense et ne dépendent pas de DC01.
- **ADMIN01 hors domaine** : un compte du domaine volé ne permet pas d'ouvrir une session sur le poste d'administration, et une GPO piégée ne l'atteint pas.

> **Pourquoi `10.50.0.0/16` et pas `192.168.x.x` ?** (argument pour l'oral)
> Les trois plages privées de la RFC 1918 sont aussi valables les unes que les autres ; `10.50` est choisi pour éviter les collisions :
> - `192.168.x.x` est la plage la plus répandue : box domestiques, réseaux VMware par défaut de la machine hôte (NAT `vmnet8`, host-only `vmnet1`), et souvent le réseau de l'école. Une collision empêche pfSense ou le PC hôte de router correctement.
> - **VPN de la phase 2** : un commercial qui se connecte depuis chez lui ou un hôtel est presque toujours en `192.168.1.x`. Si le réseau de l'entreprise utilisait la même plage, le VPN ne fonctionnerait pas. Un plan en `10.x` anticipe ce problème.
> - `10.50.0.0/16` laisse 256 réseaux /24 pour la convention « 3ᵉ octet = VLAN ».

---

## 5. Routage, DNS et heure

- **Routage** : pfSense est la passerelle par défaut de chaque VLAN. Tout trafic entre zones passe donc par lui et est filtré. Pas de routage direct entre VLAN dans OVS.
- **Sortie Internet** : NAT sortant sur l'interface WAN de pfSense.
- **Entrées depuis le WAN** : **aucune redirection de port**. L'interface d'administration de pfSense n'est pas joignable depuis le WAN.
- **DNS** :
  - postes et serveurs → DC01 ;
  - DC01 → résolveur de pfSense (redirecteur) → Internet ;
  - les postes n'ont pas le droit d'interroger un DNS externe directement, pour éviter le contournement et l'exfiltration par DNS (R7).
- **Heure (NTP)** :
  - DC01 se synchronise sur pfSense, qui se synchronise sur Internet ;
  - les membres du domaine se synchronisent sur DC01 ;
  - c'est indispensable pour Kerberos (5 minutes d'écart maximum).

---

## 6. Matrice des flux minimaux

Seuls ces flux sont autorisés ; **tout le reste est refusé et journalisé**.

**Règles temporaires** : certains flux ne servent qu'à installer ou modifier la configuration (F21, F22, et la récupération des scripts sur GitHub dans F18). Leur règle pfSense est **désactivée par défaut**. L'administrateur l'active le temps de l'intervention, puis la désactive. Hors intervention, ces flux sont donc refusés comme les autres.

### 6.1 Flux autorisés

| # | Source | Destination | Service (port) | Justification | Risque lié |
|---|---|---|---|---|---|
| F1 | POSTES | DC01 | DNS (53 TCP/UDP) | Résolution de noms, localisation du DC | — |
| F2 | POSTES | DC01 | Kerberos (88 TCP/UDP), kpasswd (464 TCP/UDP) | Authentification, changement de mot de passe | R3 |
| F3 | POSTES | DC01 | LDAP (389 TCP/UDP), catalogue global (3268 TCP) | Lecture de l'annuaire | — |
| F4 | POSTES | DC01 | SMB (445 TCP) | Téléchargement des GPO et scripts (SYSVOL, NETLOGON) | R10 |
| F5 | POSTES | DC01 | RPC (135 TCP + plage dynamique 49152–65535 TCP) | Jonction au domaine, certaines opérations AD | R2 (plage large, à restreindre) |
| F6 | POSTES | DC01 | NTP (123 UDP) | Heure, nécessaire à Kerberos | — |
| F7 | POSTES | FS01 | SMB (445 TCP) | Accès aux partages | R1, R4 |
| F8 | POSTES | Internet | HTTP/HTTPS (80, 443 TCP) | Navigation, mises à jour Windows | R7 |
| F9 | DC01 | pfSense | DNS (53), NTP (123) | Redirection DNS et heure vers l'extérieur | — |
| F10 | SERVEURS | Internet | HTTPS (443 TCP) | Mises à jour Windows uniquement | R7 |
| F11 | ADMIN | SERVEURS | RDP (3389 TCP), WinRM sur HTTPS (5986 TCP) | Administration à distance depuis Debian : RDP (Remmina) pour les consoles graphiques, PowerShell à distance (pwsh) pour les scripts | R5 |
| F12 | ADMIN | DC01 | DNS (53 TCP/UDP) | Résolution des noms internes ; ADMIN01 étant hors domaine, aucun autre flux AD n'est nécessaire | — |
| F13 | ADMIN | pfSense | HTTPS (443), SSH (22) | Administration du pare-feu | R10 |
| F14 | ADMIN | OVS | SSH (22) | Administration du commutateur | R10 |
| F15 | BACKUP01 | FS01, DC01 | SMB (445 TCP) | Sauvegarde en mode « pull » : BACKUP01 vient chercher les données. DC01 produit chaque nuit une sauvegarde de son état système dans un dossier local, que BACKUP01 récupère | R6 |
| F16 | POSTES | pfSense | DHCP (67/68 UDP) | Attribution d'adresse aux postes | — |
| F17 | BACKUP01 | Internet | HTTPS (443 TCP) | Mises à jour Debian uniquement (miroirs officiels) | — |
| F18 | ADMIN | Internet | HTTPS (443 TCP) | Mises à jour Debian d'ADMIN01 et de la VM OVS ; récupération des scripts de configuration sur GitHub | — |
| F19 | BACKUP01, OVS | pfSense | DNS (53 TCP/UDP) | Résolution des noms (miroirs Debian) sans dépendre du domaine | R6 |
| F20 | pfSense | Internet | HTTPS (443), DNS (53), NTP (123) | Mises à jour de pfSense ; résolution DNS et heure pour le réseau interne (suite de F9 et F19) | R19 |
| F21 | ADMIN | POSTES | WinRM sur HTTPS (5986 TCP) | **Règle temporaire** : configuration des postes par scripts depuis ADMIN01 (jonction au domaine, retrait des droits admin) ; le sens inverse reste refusé (X4) | R2, R5 |
| F22 | ADMIN01 | BACKUP01 | SSH (22 TCP) | **Règle temporaire** : configuration de BACKUP01 par scripts depuis ADMIN01. Seule exception à X7, limitée à ADMIN01 et à la durée de l'intervention | R6 |


### 6.2 Flux explicitement refusés (à tester en Mission 3)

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

### 6.3 Vue d'ensemble zone par zone

Lecture : ligne = source, colonne = destination.

| Source \ Destination | WAN / Internet | POSTES | SERVEURS | ADMIN | SAUVEGARDE |
|---|---|---|---|---|---|
| **WAN** | — | ❌ | ❌ | ❌ | ❌ |
| **POSTES** | ✅ web (80/443) | (même VLAN) | ✅ AD + SMB | ❌ | ❌ |
| **SERVEURS** | ✅ 443 (mises à jour) | ❌ | (même VLAN) | ❌ | ❌ |
| **ADMIN** | ⚠️ 443 (mises à jour, GitHub temporaire) | ⚠️ WinRM HTTPS (temporaire) | ✅ DNS, RDP, WinRM HTTPS | (même VLAN) | ⚠️ SSH (temporaire) |
| **SAUVEGARDE** | ⚠️ 443 (miroirs Debian) | ❌ | ✅ SMB (pull) | ❌ | — |

---

## 7. Justification de la segmentation (lien avec la Mission 1)

| Choix | Risques traités | Explication |
|---|---|---|
| Postes séparés des serveurs | R1, R2 | Un poste compromis ne voit des serveurs que les ports AD et SMB, pas RDP/WinRM |
| Zone ADMIN dédiée | R2, R5 | Les outils d'administration ne sont accessibles que depuis une zone de confiance ; un vol d'identifiants sur un poste ne suffit pas à administrer ; ADMIN01 est un poste Debian hors domaine |
| Zone SAUVEGARDE isolée, en « pull » | R6 | Remplace le disque USB branché en permanence (audit). BACKUP01 est sous Debian et hors domaine : un ransomware Windows ne s'y exécute pas et les identifiants AD n'y donnent pas accès. Les sauvegardes sont invisibles depuis la production ; même avec des droits admin du domaine, un ransomware ne les atteint pas |
| DNS imposé via DC01 | R7 | Empêche l'exfiltration par requêtes DNS vers l'extérieur et force la journalisation |
| Sorties Internet restreintes par zone | R7 | Les serveurs sortent uniquement pour les mises à jour |
| Aucune redirection de port depuis le WAN | Contrainte du sujet, R2, R19 | Rien n'est exposé au réseau de l'école |
| Refus par défaut + journalisation | R10, R12 | Tout flux non prévu est bloqué et visible dans les journaux (Mission 7) |

---

## 8. Limites et risques résiduels

- **Trafic interne à un VLAN non filtré par pfSense** (DC01 ↔ FS01, poste ↔ poste) : compensé par le pare-feu Windows piloté par GPO. Les flux nécessaires entre DC01 et FS01 (AD, SMB) seront listés en mission 6.
  - Amélioration possible : règles de filtrage directement dans OVS, ou empêcher les postes d'un même VLAN de communiquer entre eux.
- **Consoles d'administration AD indisponibles sous Debian** : la gestion des comptes et des GPO se fait en RDP sur DC01 depuis ADMIN01. Les outils s'exécutent sur le serveur administré lui-même.
- **Plage RPC dynamique large (F5)** : elle peut être réduite en limitant les ports RPC utilisés par AD. À étudier en Mission 4.
- **pfSense = point unique de défaillance** (R13) : accepté dans le cadre du TP, configuration exportée.
- **Exfiltration via HTTPS autorisé (F8)** : reste possible sans proxy filtrant (voir Mission 1, R7), notamment pour le fichier clients.
- **Postes des bureaux et du chai dans la même zone** : un poste compromis au chai voit les autres postes. Amélioration possible : un VLAN distinct pour la logistique.
- **Règles temporaires (F21, F22, GitHub)** : elles reposent sur la rigueur de l'administrateur, qui peut oublier de les désactiver. Compensation : chaque activation et désactivation est enregistrée dans l'historique des configurations de pfSense, et les règles actives sont vérifiées lors des contrôles réguliers.
- **Période critique** : aucune modification majeure des règles pfSense ni de l'adressage en novembre-décembre (R10).

### Évolution prévue : accès des commerciaux itinérants (phase 2)

- Une zone **NOMADES** (ex. `10.50.50.0/24`) derrière un **VPN sur pfSense** (OpenVPN ou WireGuard).
- Authentification VPN avec **MFA**, dans le périmètre MFA étudié en Mission 4.
- Droits limités aux partages Commercial et Commun, comme un poste de la zone POSTES.
- Non réalisé dans ce TP : aucune entrée n'est ouverte depuis le WAN.

---

## À vérifier / questions ouvertes
- [ ] Plage IP du réseau de l'école (chevauchement avec `10.50.0.0/16` ?)
- [ ] Version de VMware utilisée (Workstation ou ESXi) : nom des segments et des port groups
- [x] ADMIN01 et BACKUP01 retenus
- [ ] DHCP des postes sur pfSense, ou sur DC01 (rôle DHCP Windows) ?
