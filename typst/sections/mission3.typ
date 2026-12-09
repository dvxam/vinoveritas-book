// ==================================================================
// Mission 3 -- Sécurisation réseau
// Source : drafts/Mission 3 - Brouillon.md
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - tests SIEM01 (F23 à F26) reportés en mission 7
// Tranché : les réseaux libvirt laissent passer les trames 802.1Q ;
// DHCP des postes sur pfSense, sans bail réservé ; fichiers .link nommés
// 10-<segment>.link ; SSH de pfSense pas encore en « Public Key Only »
// (écarts, fin de section).
//
// Captures : fonction #capture(fichier, légende) (macros.typ). Tant que le
// fichier n'est pas déclaré dans captures-presentes, un cadre « à
// compléter » s'affiche.
// ==================================================================
#import "../macros.typ": *

= Mission 3 -- Sécurisation réseau


// ------------------------------------------------------------------
== Démarche
// ------------------------------------------------------------------
Cette mission met en place le réseau conçu en mission~2 :
+ créer les réseaux virtuels, avant toute VM ;
+ déployer Open vSwitch et pfSense ;
+ appliquer la matrice des flux sous forme de règles pfSense commentées ;
+ limiter les accès d'administration à la zone ADMIN ;
+ tester chaque flux autorisé et chaque flux refusé ;
+ évaluer ce qui reste ouvert : les communications latérales et les
  sorties Internet.

Tout est décrit sous forme de code, puis appliqué par des outils :
- *OpenTofu* crée les réseaux et les VM (dossier `2-lab/`, un fichier par
  machine) ;
- *Ansible* configure l'intérieur des machines : OVS (`ovs.yml`), pfSense
  (`pfsense.yml`).

Chaque rôle Ansible a un fichier `verify.yml` qui contrôle le résultat sans
rien modifier. Relancer un playbook sans qu'il change rien (`changed=0`)
montre aussi que la configuration en place est bien celle décrite.


// ------------------------------------------------------------------
== Création des réseaux virtuels <m3-reseaux>
// ------------------------------------------------------------------
La maquette tourne sur un serveur dédié loué chez OVH : Debian~13 avec
KVM/libvirt, administré par un tunnel WireGuard. Comme l'hyperviseur
VMware du sujet, ce serveur ne fait que porter la maquette : ce n'est pas
un actif de Vino Veritas.

Avant d'installer les machines, je crée tous les réseaux virtuels. Chaque
machine a son propre réseau libvirt isolé qui la relie à OVS, comme un
câble vers un port du commutateur. Ces segments n'ont ni adresse sur le
serveur, ni DHCP, ni sortie : seules les VM qui y sont branchées se
voient.

#tableau(
  (auto, auto, 1fr, auto),
  ([Réseau libvirt], [Type], [Relie], [VLAN côté OVS]),
  taille: petit,

  [`nat` (`192.168.206.0/24`)], [NAT vers Internet],
  [pfSense (em0, WAN) : joue le réseau de l'école],         [—],
  [`seg-trunk`],  [Isolé], [pfSense (em1) ↔ OVS (`seg-trunk`)], [Trunk 10, 20, 30, 40],
  [`seg-admin`],  [Isolé], [ADMIN01 ↔ OVS (`seg-admin`)],       [10],
  [`seg-dc`],     [Isolé], [DC01 ↔ OVS (`seg-dc`)],             [20],
  [`seg-fs`],     [Isolé], [FS01 ↔ OVS (`seg-fs`)],             [20],
  [`seg-cli`],    [Isolé], [CLIENT01 ↔ OVS (`seg-cli`)],        [30],
  [`seg-backup`], [Isolé], [BACKUP01 ↔ OVS (`seg-backup`)],     [40],
  [`seg-siem`],   [Isolé], [SIEM01 ↔ OVS (`seg-siem`)],         [20],
)

Les segments sont déclarés en une seule ressource OpenTofu
(`2-lab/network.tf`) :

```hcl
resource "libvirt_network" "segment" {
  for_each  = toset(["seg-trunk", "seg-admin", "seg-dc", "seg-fs", "seg-cli",
                     "seg-backup", "seg-siem"])
  name      = each.key
  autostart = true
  bridge    = { name = each.key }   # pas d'adresse, pas de DHCP : un simple câble
}
```

Chaque carte réseau a une *adresse MAC fixe* (`02:50:00:00:<VLAN>:<machine>`,
par exemple `02:50:00:00:20:10` pour DC01). Elle ne change pas quand une VM
est reconstruite : les fichiers `.link` d'OVS, qui nomment ses cartes
d'après leur MAC, restent valables.

Ordre de création :
+ `tofu apply` dans `2-lab/` : réseaux, puis VM ;
+ *installation des systèmes* :
  - les VM Debian (ADMIN01, OVS, SIEM01) démarrent sur l'image cloud de
    Debian~13, configurée par cloud-init (nom, adresses, clé SSH) ;
  - les VM Windows (DC01, FS01, CLIENT01) s'installent sans intervention
    (fichier `autounattend.xml`) ;
  - pfSense est installé à la console, avec le minimum pour qu'Ansible
    prenne la suite (WAN, VLAN~10, SSH) ;
+ démarrer pfSense, puis OVS, puis les autres machines ;
+ *configuration par Ansible*, lancé depuis ADMIN01 vers les machines
  Windows (à travers pfSense, F11), et depuis le poste de l'administrateur
  vers OVS et pfSense.

*Liens temporaires.* Tant que pfSense ne route pas encore la zone ADMIN
vers Internet, trois VM Debian gardent une carte sur le réseau `nat` :
- *ADMIN01* (`192.168.206.10`) : installation des paquets, et accès depuis
  le poste de l'administrateur ;
- *OVS* (adresse DHCP) : premier passage d'`ovs.yml`, qui crée justement
  l'interface `mgmt` par laquelle OVS est administré ensuite ;
- *SIEM01* (`192.168.206.30`) : téléchargement de Wazuh.

Sur ces trois machines, une route vers `10.50.0.0/16` passe par pfSense :
le trafic vers les autres zones traverse bien le pare-feu, même pendant
cette phase. Les VM Windows n'ont aucune carte temporaire : elles ne sont
joignables que par leur segment, donc par pfSense. Les liens temporaires
sont retirés à la fin (test T22).

Seule la carte WAN de pfSense est sur le réseau `nat` de façon durable :
c'est l'équivalent du réseau de l'école.

#capture("m3-01-libvirt-reseaux.png", [Réseaux libvirt])
#capture("m3-02-libvirt-pfsense-cartes.png", [Cartes réseau de pfSense])


// ------------------------------------------------------------------
== Déploiement d'Open vSwitch
// ------------------------------------------------------------------
- VM Debian~13 avec une carte réseau par segment (voir la
  #section(<m3-reseaux>)), plus le paquet `openvswitch-switch`.
- *Chaque carte porte le nom de son segment* (`seg-trunk`, `seg-admin`,
  `seg-dc`…). Sans cela, Debian leur donne des noms qui dépendent de leur
  place sur le bus PCI (`enp2s0`, `enp3s0`…) et ne disent pas à quelle
  machine mène chaque port. Un fichier `.link` par carte, dans
  `/etc/systemd/network/`, associe son adresse MAC au nom voulu :

```ini
[Match]
MACAddress=02:50:00:00:01:10

[Link]
Name=seg-admin
```

- Un pont `br0` : le port vers pfSense en trunk, un port d'accès par
  machine, et une interface interne `mgmt` pour administrer OVS depuis le
  VLAN~10.
- La configuration est enregistrée dans la base d'OVS : elle survit au
  redémarrage de la VM.
- Les cartes `seg-*` sont activées sans adresse par systemd-networkd : OVS
  les ajoute au pont sans les activer, et une carte désactivée ne
  transporte rien.

Le tableau des cartes est dans `ansible/host_vars/ovs.yml` ; le rôle `ovs`
en déduit les fichiers `.link` et les ports :

```yaml
ovs_cards:
  - { link: seg-trunk,  mac: "02:50:00:00:01:01" }           # sans VLAN : trunk vers pfSense
  - { link: seg-admin,  mac: "02:50:00:00:01:10", vlan: 10 } # ADMIN01
  - { link: seg-dc,     mac: "02:50:00:00:01:20", vlan: 20 } # DC01
  - { link: seg-fs,     mac: "02:50:00:00:01:21", vlan: 20 } # FS01
  - { link: seg-siem,   mac: "02:50:00:00:01:22", vlan: 20 } # SIEM01
  - { link: seg-cli,    mac: "02:50:00:00:01:30", vlan: 30 } # CLIENT01
  - { link: seg-backup, mac: "02:50:00:00:01:40", vlan: 40 } # BACKUP01
```

```yaml
- name: Add one port per card, with its VLAN
  openvswitch.openvswitch.openvswitch_port:
    bridge: br0
    port: "{{ item.link }}"
    tag: "{{ item.vlan | default(omit) }}"
  loop: "{{ ovs_cards }}"
```

Ce qui équivaut à :

```bash
ovs-vsctl add-br br0
ovs-vsctl add-port br0 seg-trunk                       # vers pfSense, toutes les VLAN
ovs-vsctl add-port br0 seg-admin tag=10                # ADMIN01
ovs-vsctl add-port br0 seg-dc tag=20                   # DC01
ovs-vsctl add-port br0 seg-fs tag=20                   # FS01
ovs-vsctl add-port br0 seg-siem tag=20                 # SIEM01
ovs-vsctl add-port br0 seg-cli tag=30                  # CLIENT01
ovs-vsctl add-port br0 seg-backup tag=40               # BACKUP01
ovs-vsctl add-port br0 mgmt tag=10 -- set interface mgmt type=internal
```

L'interface `mgmt` reçoit l'adresse `10.50.10.2/24` (fichier
systemd-networkd), avec une route vers `10.50.0.0/16` par pfSense
(`10.50.10.1`).

Contrôle (`verify.yml` du rôle `ovs`) : chaque carte est un port de `br0`
avec son VLAN, le trunk n'en a pas, `mgmt` est dans le VLAN~10 avec son
adresse. Vérifié aussi après un redémarrage de la VM.

#capture("m3-03-libvirt-ovs-cartes.png", [Cartes réseau d'OVS])
#capture("m3-04-ovs-vsctl-show.png", [Configuration d'OVS])


// ------------------------------------------------------------------
== Déploiement de pfSense
// ------------------------------------------------------------------
pfSense CE 2.7.2 (dernière version CE publiée en ISO). La console n'a
servi qu'au minimum : WAN, VLAN~10 sur `em1`, adresse `10.50.10.1`, SSH.
Tout le reste est fait par le rôle Ansible `pfsense` (collection
`pfsensible.core`), à partir des données de `ansible/host_vars/pfsense.yml`,
reprises de la mission~2. Les adresses n'y sont pas écrites : elles
viennent de `ansible/group_vars/all/network.yml`, qui reprend le plan
d'adressage de la mission~2 et sert à toutes les machines (inventaire,
pfSense, OVS, DNS de DC01, agents Wazuh). Une adresse ne s'écrit donc
qu'à un seul endroit.

#tableau(
  (auto, auto, auto, auto, 1fr),
  ([Interface pfSense], [Carte], [VLAN], [Adresse], [Rôle]),
  centre: (2,),
  taille: petit,

  [WAN],        [em0],    [—],  [DHCP (réseau `nat`, l'« école »)],
  [Sortie vers Internet],
  [ADMIN],      [em1.10], [10], [`10.50.10.1/24`],
  [Passerelle de la zone ADMIN],
  [SERVEURS],   [em1.20], [20], [`10.50.20.1/24`],
  [Passerelle de la zone SERVEURS],
  [POSTES],     [em1.30], [30], [`10.50.30.1/24`],
  [Passerelle de la zone POSTES, serveur DHCP],
  [SAUVEGARDE], [em1.40], [40], [`10.50.40.1/24`],
  [Passerelle de la zone SAUVEGARDE],
)

```yaml
# group_vars/all/network.yml
zones:
  admin: { vlan: 10, network: 10.50.10.0/24, gateway: 10.50.10.1 }
  serveurs: { vlan: 20, network: 10.50.20.0/24, gateway: 10.50.20.1 }
  ...

# host_vars/pfsense.yml
pfsense_zones:
  - { name: ADMIN, vlan: "{{ zones.admin.vlan }}",
      address: "{{ zones.admin.gateway }}" }
  - { name: SERVEURS, vlan: "{{ zones.serveurs.vlan }}",
      address: "{{ zones.serveurs.gateway }}" }
  ...
```

Services activés sur pfSense :
- *DHCP* sur POSTES uniquement : plage `10.50.30.100`–`.199`, DNS
  distribué = DC01 (`10.50.20.10`), domaine `vinoveritas.local`. Pas de
  bail réservé : CLIENT01 prend une adresse de la plage comme n'importe
  quel poste, et Ansible le retrouve par son nom
  (`client01.vinoveritas.local`), que Windows enregistre dans le DNS de
  DC01 une fois membre du domaine.
- *Résolveur DNS* (Unbound) : actif sur ADMIN, SERVEURS et SAUVEGARDE, pas
  sur POSTES (X5). Les règles ne l'ouvrent qu'à DC01 (redirecteur, F9), à
  OVS et à BACKUP01 (F19).
- *NTP* : pfSense se synchronise sur Internet et sert l'heure à DC01 (F9),
  qui la redistribue au domaine.
- *NAT sortant* automatique sur le WAN (il couvre les quatre zones),
  *aucune redirection de port* (X1).
- *Journaux* (pare-feu, système, authentification) envoyés en syslog à
  SIEM01 (`10.50.20.30:514`, F26).

#capture("m3-05-pfsense-interfaces.png", [Affectation des interfaces])
#capture("m3-06-pfsense-dhcp.png", [Serveur DHCP des postes])
#capture("m3-07-pfsense-dashboard.png", [Tableau de bord pfSense])


// ------------------------------------------------------------------
== Politique de filtrage
// ------------------------------------------------------------------
Principes :
- *Refus par défaut* : sur chaque interface, ce qui n'est pas autorisé est
  bloqué par la règle de blocage par défaut de pfSense, qui est
  *journalisée*. Les tentatives apparaissent donc dans les journaux, puis
  dans SIEM01.
- *Une règle = un flux autorisé de la matrice* : chaque règle porte en
  description le numéro du flux (par exemple « F7 SMB FS01 »). Elle est
  posée sur l'interface par laquelle le trafic entre dans pfSense.
- *Les flux refusés (X1 à X8) n'ont pas de règle à eux* : aucune règle ne
  les autorise, donc ils tombent sur le blocage par défaut. Aucune règle
  large (« tout vers tout ») n'existe : les règles « allow all » créées par
  la console sont supprimées par le rôle.
- *Règles temporaires* (F21, F22) : créées désactivées ; un playbook les
  active le temps d'une intervention, puis les désactive
  (`pfsense_temporary.yml -e rule=F21 -e enabled=true|false`).
- *Alias* pour garder des règles lisibles :

#tableau(
  (4.2cm, 1fr, 2.4cm),
  ([Alias], [Contenu], [Utilisé par]),
  taille: petit,

  [`DC01`, `FS01`, `SIEM01`, `ADMIN01`, `OVS`, `BACKUP01`],
  [Adresse de chaque machine],                                   [Toutes les zones],
  [`BACKUP_SOURCES`], [DC01 et FS01],                            [F15],
  [`PRIVATE_NETS`],   [`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`],
  [Règles « Internet » (destination = tout sauf cet alias)],
  [`SORTIE_ADMIN`],
  [`deb.debian.org`, `security.debian.org`, `github.com`,
   `packages.wazuh.com`],                                        [F18],
  [`AD_TCP`],         [53, 88, 464, 389, 3268, 445, 135, 49152–65535], [F1–F5],
  [`AD_UDP`],         [53, 88, 464, 389, 123],                   [F1–F3, F6],
  [`WEB`],            [80, 443],                                 [F8],
  [`ADMIN_SERVERS`],  [3389, 5986],                              [F11],
  [`WAZUH_AGENT`],    [1514, 1515],                              [F23, F24],
  [`SIEM_ADMIN`],     [443, 22, 1514, 1515],                     [F25],
)

« Internet » est donc écrit « destination : tout sauf `PRIVATE_NETS` ».
Cela bloque aussi l'accès au réseau de l'école, qui est en adresses
privées : les machines internes ne peuvent pas joindre les équipements de
l'établissement.

Les règles sont des données, une ligne par flux (`host_vars/pfsense.yml`) :

```yaml
pfsense_rules:
  - { name: F7 SMB FS01, interface: POSTES, protocol: tcp,
      source: NET:POSTES, destination: FS01, port: 445 }
  - { name: F21 WinRM POSTES (temporary), interface: ADMIN, protocol: tcp,
      source: NET:ADMIN, destination: NET:POSTES, port: 5986, disabled: true }
```

#capture("m3-08-pfsense-alias.png", [Alias])

=== Interface POSTES

// Colonnes : Ordre | Action | Source | Destination | Port | Description
#tableau(
  (auto, 2.2cm, auto, 2.6cm, 2.3cm, 1fr),
  ([Ordre], [Action], [Source], [Destination], [Port], [Description]),
  centre: (0,),
  taille: petit,
  marge: 4pt,

  [1], [Autoriser], [POSTES], [`DC01`], [`AD_TCP` (TCP)],
  [F1–F5 — AD, DNS, Kerberos, GPO, jonction au domaine],
  [2], [Autoriser], [POSTES], [`DC01`], [`AD_UDP` (UDP)],
  [F1–F3, F6 — AD, DNS et heure],
  [3], [Autoriser], [POSTES], [`FS01`], [445],
  [F7 — partages],
  [4], [Autoriser], [POSTES], [tout sauf `PRIVATE_NETS`], [`WEB`],
  [F8 — navigation],
  [5], [Autoriser], [POSTES], [`SIEM01`], [`WAZUH_AGENT`],
  [F23 — journaux des postes],
  [—], [Bloquer + journal], [tout], [tout], [tout],
  [Refus par défaut : X3, X4, X5, X7],
)

Le DHCP des postes (F16) est autorisé automatiquement par pfSense quand le
serveur DHCP est actif sur l'interface. Le DNS externe (X5) est refusé deux
fois : aucune règle n'ouvre le port 53 ailleurs que vers DC01, et le
résolveur de pfSense n'écoute pas sur POSTES.

#capture("m3-09-regles-postes.png", [Règles de l'interface POSTES])

=== Interface SERVEURS

#tableau(
  (auto, 2.2cm, auto, 1fr, 2cm, 3cm),
  ([Ordre], [Action], [Source], [Destination], [Port], [Description]),
  centre: (0,),
  taille: petit,
  marge: 4pt,

  [1], [Autoriser], [`DC01`], [pfSense (SERVEURS address)], [53 (TCP/UDP)],
  [F9 — redirection DNS],
  [2], [Autoriser], [`DC01`], [pfSense (SERVEURS address)], [123 (UDP)],
  [F9 — heure],
  [3], [Autoriser], [SERVEURS], [tout sauf `PRIVATE_NETS`], [443],
  [F10 — mises à jour],
  [—], [Bloquer + journal], [tout], [tout], [tout],
  [Refus par défaut : X6, X7, X8],
)

#capture("m3-10-regles-serveurs.png", [Règles de l'interface SERVEURS])

=== Interface ADMIN

#tableau(
  (auto, 2cm, auto, 1fr, 2.6cm, 3.1cm),
  ([Ordre], [Action], [Source], [Destination], [Port], [Description]),
  centre: (0,),
  taille: petit,
  marge: 4pt,

  [1], [Autoriser], [ADMIN], [SERVEURS], [`ADMIN_SERVERS`],
  [F11 — RDP et WinRM vers les serveurs Windows],
  [2], [Autoriser], [ADMIN], [`DC01`], [53],
  [F12 — DNS interne],
  [3], [Autoriser], [ADMIN], [pfSense (ADMIN address)], [443],
  [F13 — interface web du pare-feu],
  [4], [Autoriser], [ADMIN], [pfSense (ADMIN address)], [22],
  [F13 — SSH du pare-feu],
  [5], [Autoriser], [ADMIN], [`SORTIE_ADMIN`], [443],
  [F18 — mises à jour, GitHub, agent Wazuh],
  [6], [Autoriser], [`OVS`], [pfSense (ADMIN address)], [53],
  [F19 — DNS de la VM OVS],
  [7], [Autoriser (désactivée)], [ADMIN], [POSTES], [5986],
  [F21 — règle temporaire],
  [8], [Autoriser (désactivée)], [`ADMIN01`], [`BACKUP01`], [22],
  [F22 — règle temporaire],
  [9], [Autoriser], [ADMIN], [`SIEM01`], [`SIEM_ADMIN`],
  [F25 — console, SSH et agent Wazuh],
  [—], [Bloquer + journal], [tout], [tout], [tout],
  [Refus par défaut],
)

F14 (ADMIN01 vers OVS en SSH) ne passe pas par pfSense : ADMIN01 et
l'interface `mgmt` d'OVS sont dans le même VLAN.

pfSense ajoute aussi sur ADMIN sa règle « anti-lockout » (SSH et HTTPS vers
`10.50.10.1`), qui fait doublon avec F13. Elle est gardée comme filet de
sécurité pendant la construction (#section(<m3-acces>)).

#capture("m3-11-regles-admin.png", [Règles de l'interface ADMIN])

=== Interface SAUVEGARDE

#tableau(
  (auto, 2.2cm, 1.7cm, 1fr, 2.4cm, 3.4cm),
  ([Ordre], [Action], [Source], [Destination], [Port], [Description]),
  centre: (0,),
  taille: petit,
  marge: 4pt,

  [1], [Autoriser], [`BACKUP01`], [`BACKUP_SOURCES` (FS01, DC01)], [445],
  [F15 — sauvegarde en « pull »],
  [2], [Autoriser], [`BACKUP01`], [tout sauf `PRIVATE_NETS`], [443],
  [F17 — mises à jour Debian],
  [3], [Autoriser], [`BACKUP01`], [pfSense (SAUVEGARDE address)], [53],
  [F19 — DNS],
  [4], [Autoriser], [`BACKUP01`], [`SIEM01`], [`WAZUH_AGENT`],
  [F24 — journaux de BACKUP01],
  [—], [Bloquer + journal], [tout], [tout], [tout],
  [Refus par défaut],
)

Les règles sont en place, mais BACKUP01 n'existe pas encore : elles ne sont
pas testées.

#capture("m3-12-regles-sauvegarde.png", [Règles de l'interface SAUVEGARDE])

=== Interface WAN et flux de pfSense

- *Aucune règle d'autorisation sur le WAN* : tout ce qui arrive de
  l'« école » est bloqué (X1, X2). Les options « Block private networks »
  et « Block bogon networks » restent cochées.
- Les flux émis par pfSense lui-même (F20 vers Internet, F26 vers SIEM01)
  sont autorisés par défaut : ils ne passent pas par les règles des
  interfaces.

#capture("m3-13-regles-wan.png", [Règles de l'interface WAN])

=== Contrôle de la configuration

Le rôle `pfsense` vérifie lui-même ce qu'il a posé (`verify.yml`, en
lecture seule) :
- chaque zone a son adresse de passerelle ;
- le serveur DHCP et le résolveur DNS tournent ;
- chaque règle active de la matrice est chargée, et ni F21, ni F22, ni les
  règles « allow all » de la console ne le sont ;
- les quatre zones sortent par le NAT du WAN ;
- les journaux partent vers SIEM01.

Un second contrôle (`verify_from_admin.yml`) se fait depuis ADMIN01, donc
à travers les règles : l'administration de pfSense (22, 443) est ouverte,
son DNS est fermé à ADMIN01 (seul OVS y a droit). Second lancement du
playbook : aucun changement.


// ------------------------------------------------------------------
== Contrôle des accès d'administration <m3-acces>
// ------------------------------------------------------------------
#tableau(
  (3cm, 1fr, auto),
  ([Accès], [Mesure], [Flux]),
  taille: petit,

  [Interface web de pfSense],
  [HTTPS uniquement ; joignable seulement depuis ADMIN (F13)],
  [F13, X2],

  [SSH de pfSense],
  [Activé, depuis ADMIN uniquement ; clés SSH des seuls postes qui lancent
   Ansible. Le mot de passe est encore accepté (« Public Key Only » pas
   coché)],
  [F13],

  [Comptes pfSense],
  [Mot de passe par défaut remplacé par un mot de passe aléatoire, conservé
   hors du dépôt],
  [—],

  [SSH d'OVS],
  [Connexion par clé uniquement (`PasswordAuthentication no`, vérifié avec
   `sshd -T`) ; une fois le lien temporaire retiré, `mgmt` est sa seule
   adresse IP, donc SSH n'est joignable que par le VLAN~10],
  [F14],

  [RDP et WinRM des serveurs],
  [Joignables seulement depuis ADMIN (F11), refusés depuis les postes
   (X3) ; en plus, le pare-feu Windows de chaque serveur ne les ouvre qu'au
   réseau `10.50.10.0/24`],
  [F11, X3],
)

Deux barrières pour l'administration des serveurs Windows : pfSense entre
les zones, et le pare-feu Windows sur la machine. Une machine de la zone
SERVEURS compromise ne peut donc pas non plus ouvrir de session RDP sur ses
voisines (voir la #section(<m3-lateral>)).

#capture("m3-14-pfsense-admin-access.png", [Accès d'administration de pfSense])
#capture("m3-15-pfsense-users.png", [Comptes pfSense])


// ------------------------------------------------------------------
== Tests autorisé / refusé
// ------------------------------------------------------------------
Commandes utilisées : `Test-NetConnection <ip> -Port <port>` sous Windows,
`nc -zv <ip> <port>` sous Debian, `Resolve-DnsName` pour le DNS.

// Colonnes : Test | Depuis | Vers | Commande | Attendu | Résultat | Flux
#tableau(
  (auto, 1.9cm, 1.9cm, 1fr, 1.8cm, 2.4cm, auto),
  ([Test], [Depuis], [Vers], [Commande], [Attendu], [Résultat], [Flux]),
  taille: tres-petit,
  marge: 3pt,

  [T1],  [CLIENT01], [DC01],
  [`Resolve-DnsName dc01.vinoveritas.local`],
  [Réponse],    [à faire], [F1],
  [T2],  [CLIENT01], [DC01],
  [`Test-NetConnection 10.50.20.10 -Port 88`],
  [Ouvert],     [à faire], [F2],
  [T3],  [CLIENT01], [FS01],
  [`Test-NetConnection 10.50.20.20 -Port 445`],
  [Ouvert],     [à faire], [F7],
  [T4],  [CLIENT01], [Internet],
  [`Invoke-WebRequest https://www.debian.org`],
  [Page reçue], [à faire], [F8],
  [T5],  [CLIENT01], [DC01],
  [`Test-NetConnection 10.50.20.10 -Port 3389`],
  [Refusé],     [à faire], [X3],
  [T6],  [CLIENT01], [ADMIN01],
  [`Test-NetConnection 10.50.10.10 -Port 22`],
  [Refusé],     [à faire], [X4],
  [T7],  [CLIENT01], [DNS externe],
  [`Resolve-DnsName debian.org -Server 8.8.8.8`],
  [Échec],      [à faire], [X5],
  [T8],  [CLIENT01], [BACKUP01],
  [`Test-NetConnection 10.50.40.10 -Port 22`],
  [Refusé],     [à faire (BACKUP01 pas encore créé)], [X7],
  [T9],  [DC01],     [Internet],
  [Essais en HTTP (80) de Windows],
  [Refusé, journalisé],
  [OK : constaté dans les journaux de pfSense], [X6],
  [T10], [DC01],     [Internet],
  [Mises à jour en HTTPS (443)],
  [Ouvert],
  [OK : constaté dans les journaux de pfSense], [F10],
  [T11], [FS01],     [CLIENT01],
  [`Test-NetConnection client01 -Port 445`],
  [Refusé],     [à faire], [X8],
  [T12], [FS01],     [BACKUP01],
  [`Test-NetConnection 10.50.40.10 -Port 22`],
  [Refusé],     [à faire (BACKUP01 pas encore créé)], [X7],
  [T13], [ADMIN01],  [DC01, FS01],
  [`nc -zv 10.50.20.10 5986` ; les playbooks Windows passent par là],
  [Ouvert],
  [OK : `dc01.yml`, `fs01.yml`, `ad_users.yml` lancés depuis ADMIN01],
  [F11],
  [T14], [ADMIN01],  [pfSense],
  [`nc -zv 10.50.10.1 443` et `22`],
  [Ouvert],     [OK (`verify_from_admin.yml`)], [F13],
  [T15], [ADMIN01],  [CLIENT01],
  [`nc -zv client01.vinoveritas.local 5986`, règle F21 désactivée],
  [Refusé],     [à faire], [F21],
  [T16], [ADMIN01],  [CLIENT01],
  [même commande, règle F21 activée],
  [Ouvert],     [à faire], [F21],
  [T17], [BACKUP01], [FS01],
  [`nc -zv 10.50.20.20 445`],
  [Ouvert],     [à faire (BACKUP01 pas encore créé)], [F15],
  [T18], [BACKUP01], [Internet],
  [`apt update`],
  [Mise à jour OK], [à faire (BACKUP01 pas encore créé)], [F17],
  [T19], [Serveur (réseau `nat`, côté « école »)], [pfSense WAN],
  [`nmap <IP WAN de pfSense>`],
  [Aucun port ouvert], [à faire], [X1, X2],
  [T20], [—],        [journaux pfSense],
  [Consulter les journaux après T5 à T9],
  [Blocages visibles avec la règle en cause], [à faire], [—],
  [T22], [Poste de l'administrateur], [ADMIN01],
  [`nc -zv 192.168.206.10 22`, après retrait du lien temporaire],
  [Échec],      [à faire], [—],
  [T23], [ADMIN01],  [pfSense],
  [`dig @10.50.10.1 debian.org`],
  [Refusé (seul OVS a droit au DNS de pfSense)],
  [OK (`verify_from_admin.yml`)], [F19],
)

Les tests vers SIEM01 (F23 à F26) sont faits en mission~7. Le script
`ansible/scripts/trigger-events.sh` produit aussi des flux refusés (SMB,
LDAP et MS-SQL depuis ADMIN01 vers DC01 et FS01, balayage de ports) pour
les retrouver dans les journaux et dans le tableau de bord « Réseau » de
Wazuh.

#capture("m3-16-test-autorise.png", [Exemple de test autorisé])
#capture("m3-17-test-refuse.png", [Exemple de test refusé])
#capture("m3-18-pfsense-logs.png", [Blocage dans les journaux de pfSense])
#capture("m3-19-nmap-wan.png", [Scan depuis le réseau de l'« école »])
#capture("m3-20-pfsense-verify.png", [Contrôles automatiques])


// ------------------------------------------------------------------
== Communications latérales <m3-lateral>
// ------------------------------------------------------------------
- *Entre zones* : tout passe par pfSense et suit les règles ci-dessus. Les
  tests T5 à T12 montrent qu'un poste ne joint ni les ports
  d'administration des serveurs, ni la zone ADMIN, ni les sauvegardes.
- *À l'intérieur d'une zone*, pfSense ne voit pas le trafic :
  - DC01, FS01 et SIEM01 se joignent librement dans le VLAN~20 (les agents
    Wazuh de DC01 et FS01 joignent SIEM01 sans passer par pfSense) ;
  - les postes se joignent entre eux dans le VLAN~30 (un seul poste dans
    la maquette, donc non testé).
- *Compensation* déjà en place : le pare-feu Windows des serveurs n'ouvre
  RDP et WinRM qu'au réseau ADMIN. Le reste du pare-feu Windows piloté par
  GPO est traité en mission~6. *Piste* : filtrage directement dans OVS, ou
  isolation des postes entre eux.

#tableau(
  (auto, auto, auto, 4.2cm, 1fr, auto),
  ([Test], [Depuis], [Vers], [Commande], [Attendu], [Résultat]),
  taille: petit,

  [T21], [FS01], [DC01], [`Test-NetConnection 10.50.20.10 -Port 3389`],
  [Refusé par le pare-feu Windows de DC01 (même VLAN, pfSense ne voit
   rien)],
  [à faire],
  [T24], [FS01], [DC01], [`Test-NetConnection 10.50.20.10 -Port 445`],
  [Ouvert (même VLAN, avant la mission~6)],
  [à faire],
)


// ------------------------------------------------------------------
== Sorties Internet
// ------------------------------------------------------------------
#tableau(
  (auto, 1fr, 1fr),
  ([Zone], [Ce qui sort], [Ce qui est bloqué]),
  taille: petit,

  [POSTES],     [Web (80, 443)],
  [DNS externe (X5), tout autre port],
  [SERVEURS],   [HTTPS (443) pour les mises à jour],
  [Tout le reste (X6)],
  [ADMIN],      [HTTPS (443) vers les seuls noms de `SORTIE_ADMIN` : dépôts
                 Debian, GitHub, Wazuh],
  [Tout le reste, navigation comprise],
  [SAUVEGARDE], [HTTPS (443) vers les miroirs Debian],
  [Tout le reste],
  [pfSense],    [HTTPS, DNS, NTP (F20)],
  [—],
)

Conséquence de « 443 seulement » : les sources APT des machines Debian
doivent être en `https://`.

Limites :
- le contenu HTTPS n'est pas inspecté. Un poste peut donc envoyer un
  fichier vers un site externe (R7). Pistes : proxy filtrant (Squid sur
  pfSense) et alertes sur les volumes sortants dans SIEM01 (mission~7) ;
- tant que les liens temporaires existent, ADMIN01, OVS et SIEM01 sortent
  sur Internet par le réseau `nat`, sans passer par pfSense
  (#section(<m3-reseaux>)).


// ------------------------------------------------------------------
== Écarts et risques résiduels
// ------------------------------------------------------------------
#tableau(
  (4.4cm, 5cm, 1fr),
  ([Écart], [Conséquence], [Correction ou compensation]),
  taille: petit,
  marge: 4pt,

  [Liens temporaires d'ADMIN01, OVS et SIEM01 encore en place, avec la
   route par défaut],
  [Leur sortie Internet contourne pfSense],
  [Faire sortir les zones par pfSense, retirer les liens, test T22],

  [Flux refusés sans règle explicite],
  [Rien de moins bloqué, mais les journaux citent la règle par défaut au
   lieu du numéro X],
  [Les tests et le tableau de bord « Réseau » de Wazuh montrent les
   refus],

  [Trunk OVS non limité aux VLAN 10 à 40],
  [Une VLAN inattendue venant de pfSense passerait],
  [Ajouter `trunks=10,20,30,40` au port `seg-trunk`],

  [Règle « anti-lockout » gardée],
  [Doublon de F13, sans ouverture supplémentaire (même source, mêmes
   ports)],
  [La désactiver une fois la construction terminée],

  [Compte `admin` sur pfSense, `root` sur OVS],
  [Pas de traçabilité par personne],
  [Comptes nominatifs, comme sur l'AD (R5)],

  [SSH de pfSense accepte le mot de passe],
  [Une attaque par mot de passe reste possible depuis la zone ADMIN],
  [Cocher « Public Key Only » (à ajouter au rôle `pfsense`) ; mot de passe
   aléatoire en attendant],

  [Certificat WinRM des serveurs non vérifié par Ansible],
  [Une machine qui usurperait DC01 dans la zone ADMIN ne serait pas
   détectée],
  [Copier les certificats sur ADMIN01 (`ansible_winrm_ca_trust_path`)],

  [Pas d'ICMP vers pfSense (absent de la matrice)],
  [`ping` de la passerelle échoue, diagnostic moins simple],
  [Accepté : `nc` sert aux tests],
)
