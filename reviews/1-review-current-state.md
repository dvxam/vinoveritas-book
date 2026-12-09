# Revue n° 1 — État actuel du rapport

> Revue du PDF `latex/rapport_tp_windows.pdf` (compilé le 28/10/2026 à 16:59, 21 pages), comparé à l'énoncé et à `drafts/Contexte - Brouillon.md`.
> Le texte du PDF a été extrait avec PDFKit (macOS) : tout le texte est lisible. La **mise en page n'a pas pu être contrôlée visuellement** : l'extraction mélange parfois l'ordre des tableaux (tableau des effectifs, bloc `ovs-vsctl`, schéma), et je ne juge donc pas de ces rendus.
> Les brouillons ont été corrigés depuis la dernière compilation (« novembre et décembre », « jamais testée ») : ces corrections ne sont pas encore dans le PDF.

---

## Synthèse

Les Missions 1 et 2 sont complètes et bien reliées au contexte de Vino Veritas : chaque mesure renvoie à un risque, et les constats de l'audit sont traités. Les Missions 3 à 8 sont encore vides, ce qui est attendu à ce stade. Les trois problèmes principaux :
1. **Contradictions visibles dans le PDF** : la période critique (« décembre » contre « novembre-décembre »), une phrase absurde dans l'audit (« jamais sauvegardé »), « VM Linux » contre « VM Debian 13 », et une note technique LaTeX imprimée dans le rapport.
2. **Matrice des flux incomplète, avec un conflit technique** : la sortie Internet d'ADMIN n'a pas de flux F, le DNS de BACKUP01 est incohérent avec F17, et *Protected Users* risque d'empêcher l'administration depuis ADMIN01 hors domaine.
3. **Justifications retirées et jargon non expliqué** : les notes C/I/D et l'ajout de M7 ne sont plus justifiés dans le PDF, et AGDLP, « modèle en tiers », *Protected Users* ou DLP ne sont pas expliqués. Ce sera difficile à défendre à l'oral.

---

## 1. Cohérence avec le contexte de l'entreprise

### 1.1 Contradictions entre sections

**C1 — Bloquant — Période critique : « décembre » ou « novembre-décembre »**
- **Où** : 1.1 (enjeu Disponibilité) contre 2 (introduction), 2.1 (Logistique), exigences générales, 2.4 (Impact 4), justification de R8, plan (R6, R10), 2.8, 3.9.
- **Constat** : le contexte dit « le mois de décembre représente une part importante du chiffre d'affaires ». Tout le reste du rapport dit « novembre-décembre », par exemple « Test de restauration avant novembre » (R6). Un correcteur le verra tout de suite.
- **Correction** : déjà faite dans `drafts/Contexte - Brouillon.md` (« les mois de novembre et décembre »). Il reste à lancer le skill.

**C2 — Bloquant — « jamais sauvegardé » dans le tableau de l'audit**
- **Où** : 1.2, dernière ligne du tableau.
- **Constat** : « Une seule sauvegarde, sur un disque USB branché en permanence et jamais sauvegardé ». La phrase n'a pas de sens, et la Mission 1 dit « Sauvegarde USB jamais testée » (tableau de correspondance avec l'audit).
- **Correction** : déjà faite dans le brouillon du contexte (« jamais testée »). Il reste à lancer le skill.

**C3 — Important — Une note de mise en forme LaTeX est imprimée dans le rapport**
- **Où** : 3.7, paragraphe « Vue d'ensemble zone par zone ».
- **Constat** : le PDF affiche « Les cellules utilisent les macros \autorise, \limite et \refuse du préambule. » C'est une note pour l'auteur, pas pour le lecteur. Cette phrase n'est pas dans le brouillon de la Mission 2 : elle a été ajoutée dans le LaTeX seulement.
- **Correction** : la retirer de `latex/sections/mission2.tex` au prochain lancement du skill. Le brouillon fait foi, il n'y a rien à y changer.

**C4 — Important — Open vSwitch : « VM Linux » ou « VM Debian 13 »**
- **Où** : 1.5 (« Open vSwitch (VM Debian 13) »), 1.6 (« passe par une VM Linux dédiée »), 2.2 (A5 « Open vSwitch (VM Linux) »), 3.1 (« VM Linux OVS »), 3.4 (« VM Linux dédiée (Debian 13… ») ».
- **Constat** : trois formulations pour la même machine. Le type d'A5, « Commutation virtuelle », contredit aussi l'hypothèse 1.6 : « il représente […] le commutateur réseau réel de l'entreprise ».
- **Correction** : écrire « Open vSwitch (VM Debian 13) » partout, et passer le type d'A5 à « Commutateur réseau ».

**C5 — Important — *Protected Users* contre ADMIN01 hors domaine (conflit technique)**
- **Où** : 2.7, priorité 6 (R5 : « Groupe Protected Users », « Administration uniquement depuis ADMIN01 (Debian, hors domaine) ») ; 3.7, F11 (RDP, WinRM) et F12 (« ADMIN01 étant hors domaine, aucun autre flux AD n'est nécessaire »).
- **Constat** : les membres du groupe *Protected Users* ne peuvent pas s'authentifier en NTLM. Ils doivent utiliser Kerberos. Or :
  - un poste hors domaine qui se connecte en RDP ou en WinRM utilise en général NTLM ;
  - F12 n'ouvre que le DNS vers DC01, donc Kerberos (port 88) est bloqué.

  Tel que c'est écrit, un compte admin placé dans *Protected Users* risque de ne pas pouvoir administrer depuis ADMIN01. C'est à vérifier en pratique en Mission 4, mais c'est une question probable à l'oral.
- **Correction** (au choix) :
  - retirer *Protected Users* des mesures de R5 et garder les autres ;
  - ou ajouter à F12 Kerberos (88 TCP/UDP) d'ADMIN vers DC01, et préciser que l'administrateur obtient un ticket Kerberos depuis Debian.

  La première option est la plus simple à défendre.

**C6 — Important — Sortie Internet d'ADMIN sans flux F**
- **Où** : 3.7, vue d'ensemble (ligne ADMIN, colonne WAN : « 443 (mises à jour) ») contre la liste F1 à F17.
- **Constat** : la vue d'ensemble autorise ADMIN vers Internet, mais aucun flux F ne le décrit. F8 concerne POSTES, F10 SERVEURS et F17 BACKUP01. La règle annoncée en 3.7 (« Seuls les flux ci-dessous sont autorisés ») n'est donc pas respectée. Le même manque touche la VM Open vSwitch, qui est dans la zone ADMIN et doit aussi recevoir ses mises à jour.
- **Correction** : ajouter « F18 | ADMIN | Internet | HTTPS (443) | Mises à jour Debian d'ADMIN01 et de la VM OVS | — ».

**C7 — Important — DNS de BACKUP01 incohérent avec F17**
- **Où** : 3.5 (BACKUP01, DNS « 10.50.20.10 ou aucun ») ; 3.7 (F17 « Mises à jour Debian uniquement (miroirs officiels) ») ; vue d'ensemble (SAUVEGARDE vers SERVEURS : « SMB (pull) » seulement).
- **Constat** : pour joindre les miroirs Debian (F17), BACKUP01 doit résoudre des noms, donc « aucun » DNS ne marche pas. Et si son DNS est DC01, il faut un flux SAUVEGARDE vers DC01 en DNS, qui n'existe pas. De même, OVS (gestion) n'a pas de DNS (« — »).
- **Correction** : donner à BACKUP01 et à OVS le résolveur de pfSense de leur VLAN comme DNS (`10.50.40.1`, `10.50.10.1`), et ajouter un flux « BACKUP01 vers pfSense, DNS (53) ». Ainsi BACKUP01 ne dépend pas du domaine, ce qui renforce le choix « hors domaine ».

**C8 — Important — Périmètre de la MFA contradictoire**
- **Où** : 2.7, priorité 4 (R3 : « MFA sur les accès compatibles ») contre 2.8 (« Le périmètre retenu est l'accès d'administration »).
- **Constat** : R3 laisse entendre une MFA pour les utilisateurs, alors que la section 2.8 la limite aux administrateurs.
- **Correction** : dans R3, remplacer par « MFA pour les accès d'administration uniquement (voir R5 et 2.8) », ou retirer la ligne de R3.

**C9 — Mineur — BACKUP01 qui « tire » les données du DC par SMB**
- **Où** : 3.7, F15 (« BACKUP01 | FS01, DC01 | SMB (445 TCP) ») ; 2.7, R8 (« sauvegarde de l'état système du DC »).
- **Constat** : la sauvegarde de l'état système d'un DC ne se récupère pas directement par SMB. Il faut d'abord la produire sur le DC, avec la Sauvegarde Windows Server, dans un dossier local, puis BACKUP01 la récupère. Ce n'est pas faux, mais c'est incomplet.
- **Correction** : ajouter une phrase en 3.7 ou en Mission 5 : « DC01 produit chaque nuit une sauvegarde de son état système dans un dossier local, que BACKUP01 récupère par SMB. »

**C10 — Mineur — « Livrable attendu » absent des Missions 1 et 2 seulement**
- **Où** : début des sections 2 et 3, contre les sections 4 à 9.
- **Constat** : les Missions 3 à 8 commencent par « Livrable attendu : … », mais plus les Missions 1 et 2 (lignes passées en citation dans les brouillons). La structure n'est plus homogène.
- **Correction** : remettre la ligne « Livrable attendu » en texte normal dans les deux brouillons, ou la retirer des squelettes 3 à 8.

### 1.2 Justifications qui ne figurent plus dans le rapport

**C11 — Important — Les notes C/I/D des actifs ne sont plus justifiées**
- **Où** : 2.2, tableau des actifs.
- **Constat** : le PDF donne neuf triplets de notes (A1 « 4 4 4 », A2 « 4 4 4 », A3 « 2 3 2 »…) sans aucune explication, sauf le paragraphe sur les comptes. Les justifications ont été passées en citation dans le brouillon, donc elles ne sont plus reportées. Pourtant, ce sont elles qui relient les notes au contexte : « A2 avec D = 4 : […] une panne en novembre-décembre bloque l'activité ».
- **Correction** : remettre en texte normal au moins les justifications d'A1, A2 et A3, les plus liées au contexte.

**C12 — Mineur — L'ajout de M7 n'est plus expliqué**
- **Où** : 2.5.
- **Constat** : le tableau liste sept menaces, sans dire que le sujet en impose six et que M7 (fraude au RIB) est un ajout. Le lecteur ne voit pas que c'est un choix lié au contexte, alors que c'est un bon point.
- **Correction** : remettre la phrase « M1 à M6 sont imposées par le sujet. M7 est ajoutée car le contexte (nombreux virements fournisseurs) la rend très probable. » en texte normal.

### 1.3 Contenus génériques (peu reliés à Vino Veritas)

**C13 — Mineur — Risques et mesures qui conviendraient à n'importe quelle PME**
- **Où** : 2.6, R9 (« Suppression ou écrasement accidentel de fichiers »), R11 (« Interception du trafic SMB »), R12 (« Effacement des journaux ») ; 2.7, plans de R9, R11 et R12 ; 2.4, échelle V (« non observé dans des PME comparables »).
- **Constat** : ces lignes ne citent ni un service, ni une donnée, ni la période critique de Vino Veritas.
- **Correction** : ancrer chaque ligne dans le contexte avec quelques mots. Exemples :
  - R9 : « écrasement du planning des livraisons (D5) par la Logistique » ;
  - R11 : « interception des fichiers de paie (D2) sur le réseau » ;
  - R12 : « effacement des traces d'une modification du fichier fournisseurs (R15) ».

**C14 — Mineur — Lien entre l'audit et les risques retiré du contexte**
- **Où** : 1.2, tableau de l'audit (colonne « Risque » supprimée).
- **Constat** : le lien n'existe plus qu'à la fin de la Mission 1 (tableau « Correspondance avec l'audit »). Ce n'est pas une erreur, mais le lecteur ne voit le lien qu'à la page 12.
- **Correction** : facultative. Ajouter sous le tableau de 1.2 une phrase de renvoi : « Ces constats sont traités en mission 1 (tableau de correspondance, section 2.7) ».

### 1.4 Ce qui est cohérent

Ces points ont été vérifiés et sont cohérents :
- 30 collaborateurs et six services (1.1 et 2.1) ;
- noms des machines (ADMIN01, BACKUP01, DC01, FS01, CLIENT01) dans les tableaux, le schéma et les flux ;
- Debian pour ADMIN01 et BACKUP01, Windows pour les machines imposées ;
- identifiants A1–A9, D1–D10, M1–M7, R1–R15, F1–F17, X1–X8 : tous ceux qui sont cités sont définis ;
- grille V × I conforme aux notes de la matrice ;
- commerciaux itinérants traités comme hors périmètre (1.3, 2.8, 3.9) ;
- fraude au RIB, de M7 à R15 puis à la mesure de contre-appel.

---

## 2. Respect des consignes du TP

### 2.1 Mission 1

| Exigence | Statut | Où dans le rapport | Remarque |
|---|---|---|---|
| Inventaire des actifs | Couvert | 2.2 (A1–A9) | Notes C/I/D sans justification (C11) |
| Inventaire des données | Couvert | 2.3 (D1–D10) | Bon lien avec les partages par service |
| Menace : ransomware | Couvert | 2.5 M1, R1, R6 | — |
| Menace : vol d'identifiants | Couvert | 2.5 M2, R3, R5 | — |
| Menace : mouvements latéraux | Couvert | 2.5 M3, R2 | — |
| Menace : exfiltration | Couvert | 2.5 M4, R7, R11, R14 | — |
| Menace : erreur humaine | Couvert | 2.5 M5, R4, R9, R10 | — |
| Menace : indisponibilité | Couvert | 2.5 M6, R8, R13 | — |
| Évaluation vraisemblance × impact | Couvert | 2.4 (échelles), 2.6 (matrice et grille) | Justification limitée aux « notes les plus discutables » |
| Traitements priorisés | Couvert | 2.7 (15 lignes), 2.8 (logique de priorisation) | — |
| Traitements justifiés | Couvert | 2.7 (chaque ligne renvoie à un risque), tableau de correspondance avec l'audit | — |
| Risques résiduels | Couvert | Colonne « Risque résiduel » de 2.7, section 2.8 | — |
| Livrable : matrice de risques et plan de traitement priorisé | Couvert | 2.6 et 2.7 | Ligne « Livrable attendu » absente (C10) |

### 2.2 Mission 2

| Exigence | Statut | Où dans le rapport | Remarque |
|---|---|---|---|
| Adressage | Couvert | 3.5 | DNS de BACKUP01 et d'OVS à corriger (C7) |
| Segmentation | Couvert | 3.2, 3.4 | — |
| Zones de confiance | Couvert | 3.2 (niveau de confiance par zone) | — |
| Routage | Couvert | 3.6 | Court, mais suffisant |
| Matrice des flux minimaux | Partiel | 3.7 (F1–F17, X1–X8, vue d'ensemble) | Flux ADMIN vers Internet manquant (C6) ; DNS de BACKUP01 (C7) ; flux internes au VLAN 20 (DC01 vers FS01) non listés, alors qu'ils passent par le pare-feu Windows |
| Justification des communications internes et vers Internet | Couvert | Colonne « Justification » de 3.7, section 3.8 | — |
| Interconnexion OVS–VMware validée | Partiel | 3.4 | Solution proposée, « à tester en mission 3 » ; édition de VMware encore inconnue (`\todo`) |
| Livrable : schéma détaillé | Partiel | 3.3 (figure 1) | Schéma logique clair, mais sans interfaces pfSense ni vue VMware : celles-ci sont seulement dans le tableau 3.4 |
| Livrable : plan IP | Couvert | 3.5 | — |
| Livrable : matrice de flux | Partiel | 3.7 | Voir C6 et C7 |
| Livrable : justification de segmentation | Couvert | 3.8 | — |

### 2.3 Consignes générales

| Exigence | Statut | Où dans le rapport | Remarque |
|---|---|---|---|
| Infrastructure imposée (VMware, pfSense, OVS, AD, fichiers, poste client) | Couvert | 1.5 | — |
| Aucune exposition des machines internes au réseau de l'école | Couvert | 3.4 (« Seule la carte WAN de pfSense est en mode Bridged »), 3.6, X1, X2 | — |
| Ne pas perturber le réseau de l'école | Couvert | 1.7 | — |
| Accès contrôlés via pfSense | Couvert | 1.7, 3.6 | — |
| Chaque mesure justifiée par un risque | Couvert | 2.7, 3.8 | — |
| Chaque mesure testée | Partiel | 2.7 (« Tests autorisé/refusé » pour R10), titre « à tester en mission 3 » en 3.7 | La phrase qui annonçait le cahier de recette a été retirée ; aucun test pour l'instant (Mission 8 vide) |
| Mesures non réalisables expliquées avec compensation | Couvert | 2.8 (R8, R13), 3.9 | — |
| Livrable final : dossier d'architecture | Partiel | 1.5, 3.2 à 3.5 | Inventaire, schéma, plan IP et segmentation présents ; schéma à compléter |
| Livrable final : analyse de risques et plan de traitement | Couvert | Mission 1 | — |
| Livrable final : dossier de sécurisation | Manquant | Missions 3 à 7 | Squelettes `[À compléter]` |
| Livrable final : matrice des flux | Partiel | 3.7 | Voir C6 et C7 |
| Livrable final : matrice des droits sur les fichiers | Manquant | Mission 5 | Squelette |
| Livrable final : cahier de recette | Manquant | Mission 8 | Squelette |
| Livrable final : rapport d'audit final | Manquant | Mission 8 | Squelette |
| Consigne de clôture : démontrer et justifier le niveau de sécurité, documenter les limites | Partiel | 2.8, 3.9 | Les limites sont bien documentées ; les démonstrations viendront avec les missions 3 à 8 |

---

## 3. Crédibilité pour un étudiant de bachelor

### 3.1 Jargon ou notions avancées non expliquées

**N1 — Important — « Groupes AD par service (AGDLP) »**
- **Où** : 2.7, priorité 5 (R4).
- **Constat** : le sigle n'est pas expliqué. À l'oral, il faudra le détailler (comptes, groupes globaux, groupes de domaine local, permissions).
- **Proposition** : « Un groupe AD par service (par exemple GRP_Compta), qui reçoit seul les droits sur le partage de son service. »

**N2 — Important — « Interdiction de connexion des admins du domaine sur les postes (GPO, modèle en tiers) »**
- **Où** : 2.7, priorité 6 (R5).
- **Constat** : « modèle en tiers » est une notion d'architecture Microsoft avancée, et elle n'est pas expliquée.
- **Proposition** : « Les comptes admin du domaine ne peuvent pas ouvrir de session sur les postes de travail (GPO), pour que leur mot de passe ne reste jamais en mémoire sur un poste exposé. »

**N3 — Important — « Groupe Protected Users »**
- **Où** : 2.7, priorité 6.
- **Constat** : notion avancée, non expliquée, et en conflit avec ADMIN01 hors domaine (C5).
- **Proposition** : la retirer (voir C5). Si elle est gardée, ajouter « (groupe Windows qui empêche que le mot de passe de ses membres reste en mémoire sur les machines) ».

**N4 — Important — « sans proxy avec inspection TLS ni DLP »**
- **Où** : 2.8, puce sur l'exfiltration (R7).
- **Constat** : deux notions de niveau entreprise (inspection du trafic chiffré, prévention des fuites de données), citées sans explication.
- **Proposition** : « Le trafic web étant chiffré (HTTPS), pfSense ne peut pas voir ce qui est envoyé : un utilisateur peut donc toujours copier un fichier vers un site externe. Amélioration possible : un proxy web qui limite les sites autorisés. »

**N5 — Mineur — « Règle 3-2-1 »**
- **Où** : 2.7, priorité 3 (R6).
- **Proposition** : « Règle 3-2-1 : trois copies des données, sur deux supports différents, dont une hors ligne. »

**N6 — Mineur — « Corbeille AD », « zero-day », « pass-the-hash », « Mimikatz »**
- **Où** : 2.7 (R9 : « Corbeille AD » ; R1 : « un zero-day reste possible ») ; 2.5 (M2 : « type Mimikatz » ; M3 : « pass-the-hash »).
- **Constat** : ces termes sont connus en cours de sécurité, mais chacun mérite trois mots d'explication pour être défendu à l'oral.
- **Proposition** :
  - « Corbeille AD (restauration d'un compte supprimé par erreur) » ;
  - « une faille encore inconnue (zero-day) » ;
  - « réutilisation de l'empreinte du mot de passe sans le connaître (pass-the-hash) ».

**N7 — Mineur — Phrases techniques difficiles à défendre**
- **Où** :
  - 3.9 : « fixant les ports RPC d'AD par le registre » ;
  - 2.8 : « (Kerberos/NTLM sur le réseau interne) » ;
  - 3.9 : « isolation des ports des postes (private VLAN) ».
- **Constat** : ce sont des pistes avancées, citées sans détail.
- **Proposition** :
  - garder la piste RPC sous la forme « à étudier en mission 4 », sans le détail du registre ;
  - pour la MFA : « La MFA ne s'applique pas à la connexion Windows classique sur le réseau interne ; je la limite donc à l'administration » ;
  - retirer *private VLAN* ou l'expliquer : « empêcher les postes d'un même VLAN de communiquer entre eux ».

### 3.2 Formulations trop « corporate » ou trop travaillées

**N8 — Mineur — Expressions imagées**
- **Où** : 2.1, Informatique (« Détient les « clés du royaume » ») ; 1.4 (« Échaudée par l'audit, la direction… »).
- **Proposition** : « Détient tous les accès d'administration » ; « Après cet audit, la direction… ».

**N9 — Important — Style trop uniforme, qui peut sembler généré**
- **Où** : tout le rapport, en particulier 1.5, 2.8, 3.1 et 3.9.
- **Constat** : presque chaque puce suit le même modèle « **Mot en gras** : explication ». La logique de priorisation (2.8) enchaîne « D'abord… Ensuite… Puis… Enfin… », et le texte n'utilise jamais la première personne alors que le travail est individuel. L'ensemble paraît très « lissé ».
- **Proposition** :
  - écrire les choix à la première personne : « J'ai placé DC01 et FS01 dans la même zone parce que… » ;
  - remplacer certaines listes par deux ou trois phrases de prose, notamment en 1.5 (Debian) et en 2.8.

**N10 — Mineur — Doublons entre le contexte et la Mission 2**
- **Où** : 1.6 et 3.1 (nom de domaine, adressage, remarque Microsoft sur `.local`, répétée presque mot pour mot).
- **Proposition** : garder ces explications dans le contexte, et écrire seulement en 3.1 « voir hypothèses de travail (1.6) ».

### 3.3 Longueur

**N11 — Mineur — Volume des tableaux**
- **Où** : 2.7 (15 lignes, jusqu'à 6 mesures chacune, sur trois pages) et 3.7 (17 flux).
- **Constat** : le contenu est juste, mais très dense pour un rapport d'étudiant. Il sera difficile de connaître chaque mesure par cœur.
- **Proposition** : garder les tableaux, mais limiter à 3 ou 4 mesures par risque dans 2.7, en gardant les plus concrètes et en renvoyant le détail aux missions 3 à 7. Pour l'oral, préparer surtout les cinq risques critiques (R1, R2, R3, R4, R6).

---

## 4. Actions priorisées

| # | Gravité | Action | Fichier à modifier |
|---|---|---|---|
| 1 | Bloquant | Lancer `/drafts-to-latex` pour reporter les corrections déjà faites (« novembre et décembre », « jamais testée ») et retirer la phrase sur les macros `\autorise`… (C1, C2, C3) | Aucun brouillon (déjà corrigé) ; `latex/` via le skill |
| 2 | Important | Résoudre le conflit *Protected Users* / ADMIN01 hors domaine : retirer *Protected Users* de R5, ou ouvrir Kerberos (88) d'ADMIN vers DC01 dans F12 (C5, N3) | `drafts/Mission 1 - Brouillon.md` (R5) et, si Kerberos, `drafts/Mission 2 - Brouillon.md` (F12) |
| 3 | Important | Ajouter le flux F18 ADMIN vers Internet 443 (mises à jour d'ADMIN01 et d'OVS) (C6) | `drafts/Mission 2 - Brouillon.md` (6.1) |
| 4 | Important | Donner à BACKUP01 et à OVS le DNS de pfSense, et ajouter le flux BACKUP01 vers pfSense DNS (C7) | `drafts/Mission 2 - Brouillon.md` (4, 6.1, 6.3) |
| 5 | Important | Aligner le périmètre de la MFA : corriger « MFA sur les accès compatibles » dans R3 (C8) | `drafts/Mission 1 - Brouillon.md` (6, R3) |
| 6 | Important | Remettre en texte normal les justifications C/I/D (au moins A1, A2, A3) et la phrase sur M7 (C11, C12) | `drafts/Mission 1 - Brouillon.md` (1 et 4) |
| 7 | Important | Harmoniser « Open vSwitch (VM Debian 13) » et passer le type d'A5 à « Commutateur réseau » (C4) | `drafts/Mission 1 - Brouillon.md` (A5), `drafts/Contexte - Brouillon.md` (hypothèse Hyperviseur), `drafts/Mission 2 - Brouillon.md` (0, Machines) |
| 8 | Important | Expliquer ou simplifier AGDLP, « modèle en tiers », DLP et inspection TLS (N1, N2, N4) | `drafts/Mission 1 - Brouillon.md` (6 et 7) |
| 9 | Important | Passer les choix à la première personne et varier le style des listes (N9) | Les trois brouillons |
| 10 | Mineur | Remettre « Livrable attendu » en texte normal dans les Missions 1 et 2 (C10) | `drafts/Mission 1 - Brouillon.md`, `drafts/Mission 2 - Brouillon.md` |
| 11 | Mineur | Préciser la sauvegarde de l'état système du DC (C9) | `drafts/Mission 2 - Brouillon.md` (F15) ou futur brouillon de la Mission 5 |
| 12 | Mineur | Ancrer R9, R11 et R12 dans le contexte (C13) | `drafts/Mission 1 - Brouillon.md` (5 et 6) |
| 13 | Mineur | Expliquer 3-2-1, corbeille AD, zero-day et pass-the-hash ; simplifier « clés du royaume » et « Échaudée » (N5, N6, N8) | `drafts/Mission 1 - Brouillon.md`, `drafts/Contexte - Brouillon.md` |
| 14 | Mineur | Supprimer les doublons entre 1.6 et 3.1 (N10) | `drafts/Mission 2 - Brouillon.md` (0) |
| 15 | Mineur | Alléger le plan de traitement à 3 ou 4 mesures par risque (N11) | `drafts/Mission 1 - Brouillon.md` (6) |
| 16 | Mineur | Facultatif : renvoyer depuis le tableau de l'audit vers la Mission 1 (C14) | `drafts/Contexte - Brouillon.md` (2) |

---

## 5. Suivi des actions (28/10/2026)

Corrections faites dans les brouillons, puis reportées dans le LaTeX avec `/drafts-to-latex`. Le PDF compile sans avertissement.

| # | Statut | Ce qui a été fait |
|---|---|---|
| 1 | Fait | « novembre et décembre », « jamais testée » ; phrase sur les macros retirée du PDF |
| 2 | Fait | *Protected Users* retiré de R5 ; F12 inchangé (DNS seul) |
| 3 | Fait | F18 : ADMIN vers Internet 443 (mises à jour d'ADMIN01 et d'OVS) |
| 4 | Fait | DNS de BACKUP01 et d'OVS : pfSense ; F19 : BACKUP01 et OVS vers pfSense en DNS |
| 5 | Fait | MFA retirée de R3, réservée à l'administration (R5 : « MFA à l'ouverture de session sur ADMIN01 ») |
| 6 | Fait | Justifications C/I/D et phrase sur M7 remises en texte normal |
| 7 | Fait | « Open vSwitch (VM Debian 13) » partout ; A5 de type « Commutateur réseau » |
| 8 | Fait | AGDLP, « modèle en tiers », DLP et inspection TLS remplacés par des explications simples |
| 9 | Partiel | Première personne pour les choix principaux (Debian, zone serveurs, OVS, plan, M7, MFA, priorisation) ; la plupart des listes à puces restent |
| 10 | Fait | « Livrable attendu » remis dans les Missions 1 et 2 |
| 11 | Fait | Phrase sur l'état système du DC ajoutée à F15 |
| 12 | Fait | R9, R11 et R12 reliés à D5, D2/D1 et R15 |
| 13 | Fait | 3-2-1, corbeille AD, zero-day, pass-the-hash et Mimikatz expliqués ; « clés du royaume » et « Échaudée » remplacés |
| 14 | Fait | Doublons de 3.1 remplacés par un renvoi au contexte |
| 15 | Fait | Plan de traitement limité à 3 ou 4 mesures par risque |
| 16 | Fait | Renvoi vers la Mission 1 ajouté sous le tableau de l'audit |

Ajout hors liste : le schéma indique maintenant « passerelle .1 dans chaque VLAN » sur le lien entre pfSense et OVS, pour le rendre plus détaillé.
