// ==================================================================
// Mission 2 -- Conception de l'architecture
// Source : drafts/Mission 2 - Brouillon.md
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - plage IP du réseau de l'école (chevauchement avec 10.50.0.0/16 ?)
//   - latence réelle entre la France et le serveur de Sydney (ping),
//     pour « Choix du serveur »
// Tranché : DHCP des postes sur pfSense, sans bail réservé ; Wazuh 4.14
// tourne sur Debian 13 (option -i de l'assistant).
//
// Les trois schémas (TikZ dans le LaTeX) sont dessinés avec CeTZ, avec
// les mêmes coordonnées en cm.
// ==================================================================
#import "../macros.typ": *
#import "@preview/cetz:0.5.3"


// ------------------------------------------------------------------
// Outils de dessin des schémas
// ------------------------------------------------------------------
// Teintes reprises des figures TikZ
#let gris15       = luma(236)            // gray!15
#let orange20     = rgb(255, 230, 204)   // orange!20
#let bleu10       = rgb(230, 230, 255)   // blue!10
#let fond-admin   = rgb(255, 240, 240)   // red!6
#let fond-serveur = rgb(240, 240, 255)   // blue!6
#let fond-poste   = rgb(235, 255, 235)   // green!8
#let fond-sauve   = rgb(247, 240, 247)   // violet!6
#let vert         = rgb(0, 128, 0)       // green!50!black
#let orange-fonce = rgb(230, 115, 0)     // orange!90!black
#let rouge        = rgb(191, 0, 0)       // red!75!black

// Boîte à coins arrondis centrée en (x, y), de largeur l et de hauteur h
#let boite(x, y, l, h, corps, fond: white) = {
  cetz.draw.rect((x - l / 2, y - h / 2), (x + l / 2, y + h / 2),
    radius: 0.07, fill: fond, stroke: 0.4pt)
  cetz.draw.content((x, y), align(center, corps))
}

// Cadre en pointillés d'une zone, de (x1, y1) à (x2, y2)
#let cadre-zone(x1, y1, x2, y2, fond) = cetz.draw.rect(
  (x1, y1), (x2, y2),
  radius: 0.14, fill: fond, stroke: (thickness: 0.4pt, dash: "dashed"),
)

// Étiquette d'un trait, sur fond blanc, accrochée par son ancre
// ("west" : à droite du point, "south" : au-dessus, "north" : en dessous)
#let etiquette(pos, corps, ancre: "west") = cetz.draw.content(
  pos, anchor: ancre,
  box(fill: white, inset: 1pt, text(size: minuscule, align(center, corps))),
)

// Styles des flux : ouvert (vert), temporaire (orange, pointillé),
// interdit (rouge)
#let ouvert     = (paint: vert, thickness: 0.8pt)
#let temporaire = (paint: orange-fonce, thickness: 0.8pt, dash: "dashed")
#let interdit   = (paint: rouge, thickness: 0.8pt)

// Flèche passant par les points donnés ; double : pointe aux deux bouts
#let fleche(..points, style: ouvert, double: false) = cetz.draw.line(
  ..points,
  stroke: style,
  mark: (
    end: ">",
    start: if double { ">" } else { none },
    fill: style.paint,
    stroke: (paint: style.paint, thickness: 0.6pt),
  ),
)

// Croix rouge sur un flux refusé
#let croix(x, y) = cetz.draw.content(
  (x, y), text(fill: rouge, size: 14.4pt, weight: "bold", sym.times),
)

// Disposition commune aux deux cartographies des flux (coordonnées en cm) :
//   - quatre zones en colonnes, centrées en x = -6.3, -2.1, 2.1, 6.3,
//     de 2,8 cm de large, entre y = 0 et y = -4.4 ;
//   - pfSense et Internet au-dessus, au centre ;
//   - flux entre zones voisines : flèches horizontales entre les cadres ;
//   - flux entre zones éloignées : chemins sous les cadres.
#let decor-flux(avec-ovs: true) = {
  boite(0, 4.6, 4.2, 0.8, fond: gris15)[Internet / réseau école]
  boite(0, 2.8, 4.2, 0.8, fond: orange20)[*pfSense*]

  for (x, fond, titre) in (
    (-6.3, fond-admin,   [VLAN 10 \ ADMIN]),
    (-2.1, fond-serveur, [VLAN 20 \ SERVEURS]),
    ( 2.1, fond-poste,   [VLAN 30 \ POSTES]),
    ( 6.3, fond-sauve,   [VLAN 40 \ SAUVEGARDE]),
  ) {
    cadre-zone(x - 1.4, 0, x + 1.4, -4.4, fond)
    cetz.draw.content((x, -0.1), anchor: "north",
      text(size: minuscule, weight: "bold", align(center, titre)))
  }

  boite(-6.3, -1.5, 2.25, 0.7)[ADMIN01]
  if avec-ovs { boite(-6.3, -3.6, 2.25, 0.7)[OVS] }
  boite(-2.1, -1.5, 2.25, 0.7)[DC01]
  boite(-2.1, -2.6, 2.25, 0.7)[FS01]
  boite(-2.1, -3.7, 2.25, 0.7)[SIEM01]
  boite( 2.1, -1.5, 2.25, 0.7)[CLIENT01]
  boite( 6.3, -1.5, 2.25, 0.7)[BACKUP01]
}


= Mission 2 -- Conception de l'architecture


// ------------------------------------------------------------------
== Hypothèses de départ
// ------------------------------------------------------------------
#todo[architecture 2 couches]

- *Adressage et nom de domaine* : `10.50.0.0/16` et `vinoveritas.local` ;
- *Machines* :
  - imposées par le sujet :
    - pfSense : pare-feu et routeur ;
    - Open vSwitch (VM Debian 13) : commutateur virtuel ;
    - DC01 : contrôleur de domaine ;
    - FS01 : serveur de fichiers ;
    - CLIENT01 : poste client Windows ;
  - ajoutées pour traiter les risques de la mission~1 :
    - ADMIN01 : poste d'administration ;
    - BACKUP01 : serveur de sauvegarde ;
    - SIEM01 : collecte et analyse des journaux.
- *Hors périmètre* : l'accès à distance des commerciaux itinérants (VPN).
  Aucune entrée depuis l'extérieur n'est donc ouverte (évolution prévue en
  #section(<m2-limites>)).


// ------------------------------------------------------------------
== Zones de confiance et segmentation
// ------------------------------------------------------------------
// Colonnes : Zone | VLAN | Réseau | Contenu | Confiance | Justification
#tableau(
  (auto, auto, auto, 2.6cm, auto, 1fr),
  ([Zone], [VLAN], [Réseau], [Contenu], [Confiance],
   [Pourquoi une zone à part]),
  centre: (1,),
  taille: petit,
  marge: 4pt,

  [WAN],        [—],  [DHCP école],
  [Réseau scolaire, Internet],
  [*Nulle*],
  [Réseau externe imposé, non maîtrisé],

  [POSTES],     [30], [`10.50.30.0/24`],
  [CLIENT01 (représente les postes des bureaux et du chai)],
  [*Faible*],
  [Point d'entrée le plus probable (phishing, R1, R3) : on le considère
   comme potentiellement compromis],

  [SERVEURS],   [20], [`10.50.20.0/24`],
  [DC01, FS01, SIEM01 (Debian)],
  [*Élevée*],
  [Contient l'annuaire et les données sensibles ; accès strictement
   limités aux flux nécessaires],

  [ADMIN],      [10], [`10.50.10.0/24`],
  [ADMIN01 (Debian), interfaces de gestion (OVS)],
  [*Très élevée*],
  [Seule zone autorisée à administrer (RDP, WinRM, interface pfSense), ce
   qui protège contre R2 et R5],

  [SAUVEGARDE], [40], [`10.50.40.0/24`],
  [BACKUP01 (Debian)],
  [*Isolée*],
  [Les sauvegardes ne doivent pas être joignables depuis la production
   (R6, ransomware)],
)

Principe : *par défaut tout est interdit* entre zones. Seuls les flux de la
matrice (#section(<m2-flux>)) sont ouverts.


// ------------------------------------------------------------------
== Schéma logique
// ------------------------------------------------------------------
// Placement en coordonnées fixes (en cm) :
//   - colonne centrale x = 0 : réseau externe, pfSense, Open vSwitch ;
//   - une zone par colonne, centrée en x = -6, -2, 2, 6, de 3,7 cm de large ;
//   - le bus d'OVS (y = -5.3) passe au-dessus des cadres des zones (y = -6).
#figure(
  {
    set text(size: petit)
    cetz.canvas({
      import cetz.draw: *

      // --- Réseau externe, pare-feu et commutateur ----------------
      boite(0,  0, 5, 1, fond: gris15)[
        Réseau scolaire / Internet \ #text(size: tres-petit)[(non fiable)]]
      boite(0, -2, 5, 1, fond: orange20)[
        *pfSense* \ #text(size: tres-petit)[pare-feu / routeur]]
      boite(0, -4, 5, 1, fond: bleu10)[
        *Open vSwitch* \ #text(size: tres-petit)[(VM Debian 13)]]

      line((0, -0.5), (0, -1.5), stroke: 0.8pt)
      content((0.1, -1), anchor: "west",
        text(size: tres-petit)[WAN (DHCP école)])

      // Trunk : trait double entre pfSense et OVS
      line((-0.035, -2.5), (-0.035, -3.5), stroke: 0.6pt)
      line(( 0.035, -2.5), ( 0.035, -3.5), stroke: 0.6pt)
      content((0.15, -3), anchor: "west", text(size: tres-petit)[
        trunk 802.1Q : VLAN 10, 20, 30, 40 \
        passerelle .1 dans chaque VLAN])

      // --- Cadres et titres des zones -----------------------------
      for (x, fond, titre) in (
        (-6, fond-admin,   [*VLAN 10* \ *ADMIN* \ `10.50.10.0/24`]),
        (-2, fond-serveur, [*VLAN 20* \ *SERVEURS* \ `10.50.20.0/24`]),
        ( 2, fond-poste,   [*VLAN 30* \ *POSTES* \ `10.50.30.0/24`]),
        ( 6, fond-sauve,   [*VLAN 40* \ *SAUVEGARDE* \ `10.50.40.0/24`]),
      ) {
        cadre-zone(x - 1.85, -6, x + 1.85, -11.8, fond)
        content((x, -6.1), anchor: "north",
          text(size: tres-petit, align(center, titre)))
      }

      // --- Machines -----------------------------------------------
      let detail(corps) = text(size: tres-petit, corps)
      boite(-6,  -8.1, 3.2, 1)[ADMIN01 \ #detail[Debian, .10]]
      boite(-2,  -8.1, 3.2, 1)[DC01 \ #detail[AD DS + DNS, .10]]
      boite(-2,  -9.5, 3.2, 1)[FS01 \ #detail[fichiers, .20]]
      boite(-2, -10.9, 3.2, 1)[SIEM01 \ #detail[Wazuh, Debian, .30]]
      boite( 2,  -8.1, 3.2, 1)[CLIENT01 \ #detail[DHCP .100–.199]]
      boite( 6,  -8.1, 3.2, 1)[BACKUP01 \ #detail[Debian, .10]]

      // --- Bus OVS vers le haut de chaque zone --------------------
      line((0, -4.5), (0, -5.3), stroke: 0.8pt)
      line((-6, -5.3), (6, -5.3), stroke: 0.8pt)
      for x in (-6, -2, 2, 6) {
        line((x, -5.3), (x, -6), stroke: 0.8pt)
      }
    })
  },
  caption: [Schéma logique de l'infrastructure de Vino Veritas],
) <m2-schema>


// ------------------------------------------------------------------
== Interconnexion hyperviseur, Open vSwitch et pfSense
// ------------------------------------------------------------------
=== Choix du serveur

Le sujet prévoit VMware Workstation. Mon ordinateur est un Mac à
processeur ARM, et ni pfSense ni Windows Server n'existent en version ARM
officielle : j'ai donc loué un serveur dédié chez OVH pour faire tourner la
maquette.

#tableau(
  (auto, 1fr),
  ([Élément], [Valeur]),

  [Offre],      [KS-3 (gamme Kimsufi d'OVH)],
  [Processeur], [Intel Xeon E3-1245 v5, 4 cœurs / 8 threads],
  [Mémoire],    [64 Go ECC],
  [Disques],    [2 × 2 To (HDD SATA), en RAID logiciel],
  [Système],    [Debian 13, avec QEMU/KVM et libvirt],
)

Toute la configuration est décrite en langage Terraform et déployée avec
OpenTofu :
- le serveur dédié lui-même, par l'API d'OVH ;
- puis les réseaux et les VM, par libvirt sur le serveur.

*Pourquoi il convient au TP* :
- *64 Go de RAM* : les huit VM tournent en même temps, ce qu'exigent les
  tests de flux entre zones (mission~3). Les trois Windows et Wazuh
  (SIEM01) sont les plus gourmands.
- *Virtualisation matérielle directe* : KVM tourne sur la machine
  physique, pas dans une autre VM.
- *2 × 2 To* : assez de place pour les disques des VM, les ISO et les
  snapshots.
- *Allumé en permanence* : SIEM01 peut collecter les journaux sans
  interruption, et la maquette ne dépend pas de mon ordinateur.
- *Reconstructible* : tout étant décrit dans OpenTofu, une VM ou la
  maquette entière se recrée à l'identique.

*Défauts* :
- *Il est en Australie (Sydney)* : c'est ce qui le rendait moins cher que
  les offres équivalentes en Europe, et c'est pour cela que je l'ai
  choisi. En contrepartie, la latence depuis la France est d'environ
  300~ms #todo[latence mesurée avec `ping`] : les consoles et le RDP
  réagissent avec un temps de retard. Les tests n'en souffrent pas, car
  les flux testés circulent entre les VM, à l'intérieur du serveur.
- *Disques durs, sans SSD* : les installations et les mises à jour de
  Windows sont lentes, surtout quand plusieurs VM écrivent en même temps.
- *Processeur ancien (2015)* : 4 cœurs suffisent pour une maquette, mais
  pas pour faire travailler les huit VM à plein en même temps.
- *Joignable depuis Internet* : contrairement à VMware sur un PC, l'accès
  doit être protégé. Je n'administre le serveur que par un tunnel
  WireGuard.
- *Hors de l'Union européenne* : sans conséquence ici, la maquette ne
  contenant que des données fictives. Une vraie infrastructure de Vino
  Veritas, avec des données RH soumises au RGPD, resterait sur site ou
  dans l'UE.

Comme l'hyperviseur VMware du sujet, ce serveur ne fait que porter la
maquette : ce n'est pas un actif de Vino Veritas.

=== Équivalence avec VMware

Le sujet demande de valider comment OVS s'intègre à VMware. Sur le
serveur, le principe est le même, seuls les noms changent : un réseau
libvirt isolé (un pont sans adresse, sans DHCP ni sortie) joue le rôle
d'un « LAN Segment » de VMware, et le réseau `nat` du serveur celui du
réseau de l'école.

- OVS tourne dans une *VM Debian 13 dédiée* (`openvswitch-switch`) ;
- *un réseau isolé par machine* : chaque VM est reliée à OVS par son
  propre segment, comme un câble branché sur un port du commutateur. OVS
  place ce port dans le bon VLAN, donc les VM n'ont rien à configurer ;
- *dans la VM OVS, chaque carte porte le nom de son segment* (`seg-dc`
  pour le réseau `seg-dc`) : on lit directement dans la configuration
  d'OVS à quelle machine mène chaque port ;
- *pfSense est relié à OVS par un seul lien en trunk*, qui porte les
  quatre VLAN. pfSense crée une interface par VLAN et sert de passerelle à
  chacun.

#tableau(
  (auto, auto, 1fr, auto, auto, auto),
  ([VM], [Carte], [Réseau libvirt], [Port OVS], [Mode], [VLAN]),
  taille: petit,

  [pfSense],  [em0 (WAN, e1000)],     [`nat` (réseau école)],   [—],            [—],     [—],
  [pfSense],  [em1 (LAN, e1000)],     [Segment `seg-trunk`],    [`seg-trunk`],  [Trunk], [10, 20, 30, 40],
  [ADMIN01],  [virtio],               [Segment `seg-admin`],    [`seg-admin`],  [Accès], [10],
  [DC01],     [e1000e],               [Segment `seg-dc`],       [`seg-dc`],     [Accès], [20],
  [FS01],     [e1000e],               [Segment `seg-fs`],       [`seg-fs`],     [Accès], [20],
  [CLIENT01], [e1000e],               [Segment `seg-cli`],      [`seg-cli`],    [Accès], [30],
  [BACKUP01], [virtio (prévu)],       [Segment `seg-backup`],   [`seg-backup`], [Accès], [40],
  [SIEM01],   [virtio],               [Segment `seg-siem`],     [`seg-siem`],   [Accès], [20],
  [OVS],      [interface interne `mgmt`], [—],                  [interne],      [Accès], [10],
)


// ------------------------------------------------------------------
== Plan d'adressage IP
// ------------------------------------------------------------------
// Colonnes : Machine | Rôle | VLAN | Adresse IP | Masque | Passerelle | DNS
#tableau(
  (auto, 1fr, auto, 2.4cm, auto, auto, 2.1cm),
  ([Machine], [Rôle], [VLAN], [Adresse IP], [Masque], [Passerelle], [DNS]),
  centre: (2, 4),
  taille: petit,
  marge: 4pt,

  [pfSense (WAN)],     [Sortie vers l'école],      [—],
  [DHCP école],        [—],   [DHCP école],      [DHCP école],

  [pfSense (VLAN 10)], [Passerelle ADMIN],         [10],
  [`10.50.10.1`],      [/24], [—],               [—],

  [pfSense (VLAN 20)], [Passerelle SERVEURS],      [20],
  [`10.50.20.1`],      [/24], [—],               [—],

  [pfSense (VLAN 30)], [Passerelle POSTES + DHCP], [30],
  [`10.50.30.1`],      [/24], [—],               [—],

  [pfSense (VLAN 40)], [Passerelle SAUVEGARDE],    [40],
  [`10.50.40.1`],      [/24], [—],               [—],

  [OVS (gestion)],     [Commutateur virtuel],      [10],
  [`10.50.10.2`],      [/24], [`10.50.10.1`],    [`10.50.10.1` (pfSense)],

  [ADMIN01],           [Poste d'administration (Debian, hors domaine)], [10],
  [`10.50.10.10`],     [/24], [`10.50.10.1`],    [`10.50.20.10`],

  [DC01],              [AD DS + DNS],              [20],
  [`10.50.20.10`],     [/24], [`10.50.20.1`],    [`127.0.0.1`],

  [FS01],              [Serveur de fichiers],      [20],
  [`10.50.20.20`],     [/24], [`10.50.20.1`],    [`10.50.20.10`],

  [SIEM01],            [SIEM Wazuh (Debian, hors domaine)], [20],
  [`10.50.20.30`],     [/24], [`10.50.20.1`],    [`10.50.20.10`],

  [CLIENT01],          [Poste utilisateur],        [30],
  [DHCP, plage `.100`–`.199`],
                       [/24], [`10.50.30.1`],    [`10.50.20.10`],

  [BACKUP01],          [Serveur de sauvegarde (Debian, hors domaine)], [40],
  [`10.50.40.10`],     [/24], [`10.50.40.1`],    [`10.50.40.1` (pfSense)],
)

Les machines d'infrastructure (pfSense, OVS, ADMIN01 et les serveurs) ont
une adresse fixe : les règles de pfSense et les journaux les désignent par
leur adresse, qui ne doit pas changer. ADMIN01 en fait partie, bien que ce
soit un poste : la règle F22 (SSH vers BACKUP01) ne s'applique qu'à lui, le
SIEM vérifie que les comptes à privilèges ne se connectent que depuis son
adresse (mission~7), et c'est le poste de secours, qui doit fonctionner
même si le DHCP tombe. Les postes des utilisateurs, eux, reçoivent une
adresse quelconque de la plage DHCP : aucune règle ne vise un poste en
particulier, toutes visent la zone POSTES.


// ------------------------------------------------------------------
== Matrice des flux minimaux <m2-flux>
// ------------------------------------------------------------------
Seuls ces flux sont autorisés ; *tout le reste est refusé et journalisé*.

*Règles temporaires* : certains flux ne servent qu'à installer ou modifier
la configuration (F21, F22, et la récupération des scripts sur GitHub dans
F18). Leur règle pfSense est *désactivée par défaut*. L'administrateur
l'active le temps de l'intervention, puis la désactive. Hors intervention,
ces flux sont donc refusés comme les autres.

=== Flux autorisés

// Colonnes : # | Source | Destination | Service (port) | Justification | Risque
#tableau(
  (auto, 2cm, 2.3cm, 3.6cm, 1fr, 1.6cm),
  ([\#], [Source], [Destination], [Service (port)], [Justification],
   [Risque lié]),
  taille: petit,
  marge: 4pt,

  [F1],  [POSTES],   [DC01],     [DNS (53 TCP/UDP)],
  [Résolution de noms, localisation du DC],                    [—],
  [F2],  [POSTES],   [DC01],     [Kerberos (88 TCP/UDP), kpasswd (464 TCP/UDP)],
  [Authentification, changement de mot de passe],              [R3],
  [F3],  [POSTES],   [DC01],     [LDAP (389 TCP/UDP), catalogue global (3268 TCP)],
  [Lecture de l'annuaire],                                     [—],
  [F4],  [POSTES],   [DC01],     [SMB (445 TCP)],
  [Téléchargement des GPO et scripts (SYSVOL, NETLOGON)],      [—],
  [F5],  [POSTES],   [DC01],     [RPC (135 TCP + plage dynamique 49152–65535 TCP)],
  [Jonction au domaine, certaines opérations AD],
  [R2 (plage large, à restreindre)],
  [F6],  [POSTES],   [DC01],     [NTP (123 UDP)],
  [Heure, nécessaire à Kerberos],                              [—],
  [F7],  [POSTES],   [FS01],     [SMB (445 TCP)],
  [Accès aux partages],                                        [R1, R4],
  [F8],  [POSTES],   [Internet], [HTTP/HTTPS (80, 443 TCP)],
  [Navigation, mises à jour Windows],                          [R7],
  [F9],  [DC01],     [pfSense],  [DNS (53), NTP (123)],
  [Redirection DNS et heure vers l'extérieur],                 [—],
  [F10], [SERVEURS], [Internet], [HTTPS (443 TCP)],
  [Mises à jour Windows et Debian (SIEM01) uniquement, y compris la base
   de vulnérabilités de Wazuh],                                [R7, R15],
  [F11], [ADMIN],    [SERVEURS], [RDP (3389 TCP), WinRM sur HTTPS (5986 TCP)],
  [Administration à distance depuis Debian : RDP (Remmina) pour les
   consoles graphiques, PowerShell à distance (pwsh) pour les scripts],
                                                               [R5],
  [F12], [ADMIN],    [DC01],     [DNS (53 TCP/UDP)],
  [Résolution des noms internes ; ADMIN01 étant hors domaine, aucun autre
   flux AD n'est nécessaire],                                  [—],
  [F13], [ADMIN],    [pfSense],  [HTTPS (443), SSH (22)],
  [Administration du pare-feu],                                [—],
  [F14], [ADMIN],    [OVS],      [SSH (22)],
  [Administration du commutateur],                             [—],
  [F15], [BACKUP01], [FS01, DC01], [SMB (445 TCP)],
  [Sauvegarde en mode « pull » : BACKUP01 vient chercher les données. DC01
   produit chaque nuit une sauvegarde de son état système dans un dossier
   local, que BACKUP01 récupère],                              [R6],
  [F16], [POSTES],   [pfSense],  [DHCP (67/68 UDP)],
  [Attribution d'adresse aux postes],                          [—],
  [F17], [BACKUP01], [Internet], [HTTPS (443 TCP)],
  [Mises à jour Debian uniquement (miroirs officiels)],        [—],
  [F18], [ADMIN],    [Internet], [HTTPS (443 TCP)],
  [Mises à jour Debian d'ADMIN01 et de la VM OVS, et de leur agent Wazuh
   (`packages.wazuh.com`) ; récupération des scripts de configuration sur
   GitHub],                                                    [—],
  [F19], [BACKUP01, OVS], [pfSense], [DNS (53 TCP/UDP)],
  [Résolution des noms (miroirs Debian) sans dépendre du domaine], [R6],
  [F20], [pfSense],  [Internet], [HTTPS (443), DNS (53), NTP (123)],
  [Mises à jour de pfSense ; résolution DNS et heure pour le réseau
   interne (suite de F9 et F19)],                              [R15],
  [F21], [ADMIN],    [POSTES],   [WinRM sur HTTPS (5986 TCP)],
  [*Règle temporaire* : configuration des postes par scripts depuis
   ADMIN01 (jonction au domaine, retrait des droits admin) ; le sens
   inverse reste refusé (X4)],                                 [R2, R5],
  [F22], [ADMIN01],  [BACKUP01], [SSH (22 TCP)],
  [*Règle temporaire* : configuration de BACKUP01 par scripts depuis
   ADMIN01. Seule exception à X7, limitée à ADMIN01 et à la durée de
   l'intervention],                                            [R6],
  [F23], [POSTES],   [SIEM01],   [Agent Wazuh (1514 TCP, 1515 TCP)],
  [Envoi des journaux des postes (connexions, accès aux fichiers) ; 1515
   sert seulement à l'enregistrement de l'agent. DC01 et FS01 sont dans le
   même VLAN que SIEM01 : leurs journaux ne passent pas par pfSense],
                                                               [R7, R12],
  [F24], [BACKUP01], [SIEM01],   [Agent Wazuh (1514 TCP, 1515 TCP)],
  [Envoi des journaux de BACKUP01 ; c'est BACKUP01 qui initie la
   connexion, X7 reste respecté],                              [R6],
  [F25], [ADMIN],    [SIEM01],
  [HTTPS (443 TCP), SSH (22 TCP), agent Wazuh (1514, 1515 TCP)],
  [Console Wazuh et administration de SIEM01 depuis ADMIN01 ; envoi des
   journaux d'ADMIN01 et de la VM OVS],                        [R5, R7, R12],
  [F26], [pfSense],  [SIEM01],   [Syslog (514 UDP)],
  [Envoi des journaux du pare-feu (flux refusés, changements de
   configuration)],                                            [R7],
)

=== Flux explicitement refusés

#tableau(
  (auto, auto, auto, auto, 1fr),
  ([\#], [Source], [Destination], [Service], [Pourquoi c'est interdit]),
  taille: petit,

  [X1], [WAN],        [Toute zone interne], [Tout],
  [Aucune machine interne exposée (contrainte du sujet)],
  [X2], [WAN],        [pfSense],            [HTTPS, SSH],
  [Administration du pare-feu uniquement depuis ADMIN],
  [X3], [POSTES],     [SERVEURS],           [RDP, WinRM],
  [Empêche l'administration et le rebond depuis un poste (R2)],
  [X4], [POSTES],     [ADMIN],              [Tout],
  [La zone de faible confiance ne joint pas la zone d'administration],
  [X5], [POSTES],     [Internet],           [DNS (53)],
  [DNS uniquement via DC01 (anti-contournement, anti-exfiltration)],
  [X6], [SERVEURS],   [Internet],           [Tout sauf 443],
  [Un serveur ne navigue pas (R7)],
  [X7], [Toute zone], [SAUVEGARDE],         [Tout],
  [Seul BACKUP01 initie les connexions ; un ransomware ne peut pas
   l'atteindre (R6). Exception : F22, règle temporaire depuis ADMIN01],
  [X8], [SERVEURS],   [POSTES],             [Tout],
  [Un serveur n'a pas à initier de connexion vers un poste],
)

=== Vue d'ensemble zone par zone

Lecture : ligne = source, colonne = destination.

// Matrice source (lignes) × destination (colonnes)
#tableau(
  (auto, 1fr, 1fr, 1fr, 1fr, 1fr),
  ([Source \\ Destination], [WAN / Internet], [POSTES], [SERVEURS],
   [ADMIN], [SAUVEGARDE]),
  centre: (1, 2, 3, 4, 5),
  taille: tres-petit,
  marge: 4pt,

  [*WAN*],        [—],
  refuse, refuse, refuse, refuse,

  [*POSTES*],     autorise[web (80/443)],
  [(même VLAN)],
  autorise[AD + SMB, agent SIEM],
  refuse, refuse,

  [*SERVEURS*],   autorise[443 (mises à jour)],
  refuse,
  [(même VLAN)],
  refuse, refuse,

  [*ADMIN*],      limite[443 (mises à jour, GitHub temporaire)],
  limite[WinRM HTTPS (temporaire)],
  autorise[DNS, RDP, WinRM HTTPS ; SSH, HTTPS, agent (SIEM01)],
  [(même VLAN)],
  limite[SSH (temporaire)],

  [*SAUVEGARDE*], limite[443 (miroirs Debian)],
  refuse,
  autorise[SMB (pull), agent SIEM],
  refuse,
  [—],
)

=== Cartographie des flux

Les mêmes flux sous forme de schéma. En vert : flux ouverts en
permanence ; en orange pointillé : règles temporaires (F21, F22) ; en
rouge : flux refusés.

#figure(
  {
    set text(size: petit)
    cetz.canvas({
      decor-flux()

      // --- Vers pfSense et Internet --------------------------------
      fleche((0, 3.2), (0, 4.2))
      etiquette((0.1, 3.7))[F20 (443, DNS, NTP)]

      // Bus au-dessus des zones ; F9, F10 et F26 partagent la ligne
      // des SERVEURS (double flèche)
      cetz.draw.line((-7.2, 1.5), (5.4, 1.5), stroke: ouvert)
      fleche((0, 1.5), (0, 2.4))
      fleche((-7.2, 0), (-7.2, 1.5))
      etiquette((-7.1, 0.75))[F13, F19 : pfSense \ F18 : Internet]
      fleche((-3.0, 0), (-3.0, 1.5), double: true)
      etiquette((-2.9, 0.75))[
        F9 : pfSense \ F10 : Internet \ F26 : syslog vers SIEM01]
      fleche((1.2, 0), (1.2, 1.5))
      etiquette((1.3, 0.75))[F16 : pfSense \ F8 : Internet]
      fleche((5.4, 0), (5.4, 1.5))
      etiquette((5.5, 0.75))[F19 : pfSense \ F17 : Internet]

      // --- Entre zones voisines et dans une zone -------------------
      fleche((-6.3, -1.85), (-6.3, -3.25))
      etiquette((-6.2, -2.55))[F14]
      fleche((-4.9, -2.2), (-3.5, -2.2))
      etiquette((-4.2, -2.15), ancre: "south")[F11, F12 \ F25]
      fleche((0.7, -2.2), (-0.7, -2.2))
      etiquette((0, -2.15), ancre: "south")[F1–F7 \ F23]

      // --- Entre zones éloignées (sous les cadres) -----------------
      fleche((6.0, -4.4), (6.0, -5.0), (-1.6, -5.0), (-1.6, -4.4))
      etiquette((4.1, -4.95), ancre: "south")[F15, F24]
      fleche((-6.0, -4.4), (-6.0, -5.6), (1.6, -5.6), (1.6, -4.4),
        style: temporaire)
      etiquette((-2.2, -5.65), ancre: "north")[F21 (temporaire)]
      fleche((-6.9, -4.4), (-6.9, -6.3), (6.9, -6.3), (6.9, -4.4),
        style: temporaire)
      etiquette((0, -6.35), ancre: "north")[F22 (temporaire)]
    })
  },
  caption: [Flux ouverts entre les zones (vert : permanents ; orange :
    temporaires)],
) <m2-flux-ouverts>

#figure(
  {
    set text(size: petit)
    cetz.canvas({
      decor-flux(avec-ovs: false)

      // --- Aucune entrée depuis Internet ---------------------------
      fleche((0, 4.2), (0, 3.2), style: interdit)
      croix(0, 3.55)
      etiquette((0.38, 3.7))[
        X1, X2 : aucune entrée, \ pas d'administration du pare-feu]

      // --- Sorties vers Internet bloquées par pfSense --------------
      fleche((-3.0, 0), (-3.0, 1.5), style: interdit)
      croix(-3.0, 1.7)
      etiquette((-2.9, 0.75))[X6 : tout sauf 443]
      fleche((1.2, 0), (1.2, 1.5), style: interdit)
      croix(1.2, 1.7)
      etiquette((1.3, 0.75))[X5 : DNS externe]

      // --- Entre zones voisines ------------------------------------
      fleche((0.7, -1.9), (-0.7, -1.9), style: interdit)
      croix(-0.7, -1.9)
      etiquette((0, -1.85), ancre: "south")[X3 : RDP, \ WinRM]
      fleche((-0.7, -3.1), (0.7, -3.1), style: interdit)
      croix(0.7, -3.1)
      etiquette((0, -3.15), ancre: "north")[X8 : tout]
      fleche((3.5, -2.2), (4.9, -2.2), style: interdit)
      croix(4.9, -2.2)
      etiquette((4.2, -2.15), ancre: "south")[X7 : tout]

      // --- Entre zones éloignées (sous les cadres) -----------------
      fleche((1.6, -4.4), (1.6, -5.0), (-6.0, -5.0), (-6.0, -4.4),
        style: interdit)
      croix(-6.0, -4.4)
      etiquette((-3.72, -4.95), ancre: "south")[X4 : tout]
      fleche((-1.6, -4.4), (-1.6, -5.8), (6.0, -5.8), (6.0, -4.4),
        style: interdit)
      croix(6.0, -4.4)
      etiquette((2.2, -5.85), ancre: "north")[X7 : tout]
    })
  },
  caption: [Flux explicitement refusés (X1 à X8)],
) <m2-flux-refuses>


// ------------------------------------------------------------------
== Justification de la segmentation (lien avec la mission~1)
// ------------------------------------------------------------------
#tableau(
  (3.8cm, 2.2cm, 1fr),
  ([Choix], [Risques traités], [Explication]),
  taille: petit,

  [Postes séparés des serveurs], [R1, R2],
  [Un poste compromis ne voit des serveurs que les ports AD et SMB],

  [Zone ADMIN dédiée], [R2, R5],
  [Les outils d'administration ne sont accessibles que depuis une zone de
   confiance ; un vol d'identifiants sur un poste ne suffit pas à
   administrer ; ADMIN01 est un poste Debian hors domaine],

  [Zone SAUVEGARDE isolée, en « pull »], [R6],
  [Remplace le disque USB branché en permanence. BACKUP01 est sous Debian
   et hors domaine : un ransomware Windows ne s'y exécute pas et les
   identifiants AD n'y donnent pas accès. Les sauvegardes sont invisibles
   depuis la production ; même avec des droits admin du domaine, un
   ransomware ne les atteint pas],

  [DNS imposé via DC01], [R7],
  [Empêche l'exfiltration par requêtes DNS vers l'extérieur et force la
   journalisation],

  [Sorties Internet restreintes par zone], [R7],
  [Les serveurs sortent uniquement pour les mises à jour],

  [Aucune redirection de port depuis le WAN], [Contrainte du sujet, R2,
   R15],
  [Rien n'est exposé au réseau externe],

  [Refus par défaut + journalisation], [R7],
  [Tout flux non prévu est bloqué et visible dans les journaux],

  [SIEM01 dans la zone SERVEURS, console réservée à ADMIN], [R7, R12],
  [Toutes les zones peuvent lui envoyer leurs journaux, mais seulement sur
   les ports de l'agent ; seul ADMIN01 accède à la console. Les journaux
   sont copiés hors des machines surveillées, donc un attaquant qui efface
   les journaux d'un serveur ne touche pas à la copie],
)


// ------------------------------------------------------------------
== Limites, risques résiduels et évolutions <m2-limites>
// ------------------------------------------------------------------
#tableau(
  (4.2cm, 4.8cm, 1fr),
  ([Limite], [Conséquence], [Compensation ou piste]),
  taille: petit,
  marge: 4pt,

  [Trafic interne à un VLAN non filtré par pfSense (DC01 ↔ FS01, poste ↔
   poste)],
  [Une machine compromise joint ses voisines sans passer par le pare-feu],
  [Pare-feu Windows piloté par GPO ; flux nécessaires entre DC01 et FS01
   listés en mission~6. Piste : filtrage dans OVS, ou postes d'un même
   VLAN isolés entre eux],

  [SIEM01 dans le même VLAN que DC01 et FS01],
  [Leurs échanges ne passent pas par pfSense],
  [Pare-feu local de SIEM01 (nftables) : seulement les ports de l'agent, et
   la console et SSH depuis ADMIN01],

  [SIEM01 unique et gourmand en mémoire (4 à 8~Go)],
  [S'il tombe, les journaux restent sur chaque machine mais ne sont plus
   analysés],
  [Accepté dans le cadre du TP],

  [pfSense, point unique de défaillance (R10)],
  [Coupure du réseau interne en cas de panne],
  [Accepté dans le cadre du TP ; configuration exportée],

  [Consoles d'administration AD indisponibles sous Debian],
  [Comptes et GPO ne se gèrent pas directement depuis ADMIN01],
  [RDP sur DC01 depuis ADMIN01 : les outils s'exécutent sur le serveur
   administré lui-même],

  [Plage RPC dynamique large (F5)],
  [Ports 49152–65535 ouverts des postes vers DC01],
  [Limiter les ports RPC utilisés par AD, à étudier en mission~4],

  [Exfiltration via HTTPS autorisé (F8)],
  [Reste possible sans proxy filtrant, notamment pour le fichier clients
   (R7)],
  [Alertes sur les volumes sortants anormaux (SIEM01), voir mission~1],

  [Postes des bureaux et du chai dans la même zone],
  [Un poste compromis au chai voit les autres postes],
  [Piste : un VLAN distinct pour la logistique],

  [Règles temporaires (F21, F22, GitHub)],
  [Elles reposent sur la rigueur de l'administrateur, qui peut oublier de
   les désactiver],
  [Chaque activation et désactivation est enregistrée dans l'historique des
   configurations de pfSense ; règles actives vérifiées lors des contrôles
   réguliers],

  [Période critique (novembre-décembre)],
  [Un changement raté bloquerait l'activité au pire moment],
  [Aucune modification majeure des règles pfSense ni de l'adressage pendant
   cette période],
)

=== Évolution prévue : accès des commerciaux itinérants (phase~2)

L'accès à distance des commerciaux itinérants est hors périmètre.
L'architecture le prévoit déjà :

#tableau(
  (auto, 1fr),
  ([Élément], [Prévu]),

  [Zone],             [*NOMADES* (ex. `10.50.50.0/24`)],
  [Accès],            [*VPN sur pfSense* (OpenVPN ou WireGuard)],
  [Authentification], [*MFA*, dans le périmètre MFA étudié en mission~4],
  [Droits],           [Partages Commercial et Commun, comme un poste de la
                       zone POSTES],
  [Statut],           [Non réalisé dans ce TP : aucune entrée n'est ouverte
                       depuis le WAN],
)
