# Mission 1 — Analyse des besoins et des risques

**Livrable attendu :** matrice de risques et plan de traitement priorisé.

> Report dans `latex/sections/mission1.tex`.

---

## Rappel du contexte (voir [[Contexte - Brouillon]])

Vino Veritas, négociant en vins à Bordeaux, 30 collaborateurs, site unique (bureaux + chai). Les éléments du contexte qui orientent l'analyse :
- **Période critique** : novembre-décembre (fêtes). Une indisponibilité à ce moment a l'impact maximal.
- **Données stratégiques** : tarifs négociés, marges, fichier clients (concurrence) ; dossiers RH (RGPD).
- **Fraude au RIB** : nombreux virements fournisseurs, donc l'intégrité des coordonnées bancaires est critique.
- **Audit défavorable** : comptes partagés, utilisateurs administrateurs de leur poste, NAS lisible par tous, sauvegarde USB jamais testée.
- **Hors périmètre** : accès à distance des commerciaux itinérants (VPN, phase 2).

Les notes de vraisemblance et d'impact décrivent la **situation actuelle constatée par l'audit**, avant traitement.

---

## 0. Besoins de sécurité par service

| Service             | Effectif | Données manipulées                              | Besoin principal                 | Remarque                                                                                                                              |
| ------------------- | -------- | ----------------------------------------------- | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| Direction           | 3        | Stratégie, contrats, marges                     | Confidentialité                  | Cible privilégiée (fraude au président, phishing ciblé)                                                                               |
| Ressources humaines | 3        | Dossiers du personnel, salaires, arrêts maladie | Confidentialité (RGPD)           | Données personnelles et parfois de santé                                                                                              |
| Comptabilité        | 4        | Factures, paie, RIB fournisseurs                | Intégrité et confidentialité     | Fraude au RIB ; compte partagé relevé par l'audit                                                                                     |
| Informatique        | 2        | Comptes admin, configurations, sauvegardes      | Intégrité et disponibilité       | Détient tous les accès d'administration                                                                                                       |
| Commercial          | 10       | Fichier clients, tarifs négociés, commandes     | Confidentialité et disponibilité | Échangent beaucoup avec l'extérieur, donc très exposés au phishing ; données convoitées par les concurrents ; bloqués en cas de panne |
| Logistique (chai)   | 8        | Commandes, stocks, planning des livraisons      | Disponibilité                    | Bloqués en cas de panne, surtout en novembre-décembre                                                                                 |

Exigences générales retenues :
- **Cloisonnement** : chaque service n'accède qu'à ses propres données (moindre privilège). Corrige le NAS ouvert à tous.
- **Comptes nominatifs** : un compte par personne, fin des comptes partagés. Condition de la traçabilité.
- **Disponibilité renforcée en novembre-décembre** : l'AD et le serveur de fichiers sont indispensables aux commandes et aux livraisons.
- **Traçabilité** : savoir qui a accédé à quoi ou l'a modifié (RH, Comptabilité, actions d'administration).
- **Conformité RGPD** pour les données RH.

---

## 1. Inventaire des actifs

C : confidentialité, I : intégrité, D : disponibilité (échelle 1 à 4).

| ID  | Actif                                                   | Type                  | Service      | C   | I   | D   |
| --- | ------------------------------------------------------- | --------------------- | ------------ | --- | --- | --- |
| A1  | Contrôleur de domaine (AD DS + DNS)                     | Serveur Windows       | Informatique | 4   | 4   | 4   |
| A2  | Serveur de fichiers (remplace le NAS)                   | Serveur Windows       | Tous         | 4   | 4   | 4   |
| A3  | Postes de travail Windows 11                            | Poste de travail      | Tous         | 2   | 3   | 2   |
| A4  | pfSense                                                 | Pare-feu / routeur    | Informatique | 3   | 4   | 4   |
| A5  | Open vSwitch (VM Debian 13)                             | Commutateur réseau    | Informatique | 2   | 4   | 4   |
| A6  | Comptes à privilèges (admins du domaine, admins locaux) | Identité              | Informatique | 4   | 4   | 3   |
| A7  | Comptes utilisateurs                                    | Identité              | Tous         | 3   | 3   | 2   |
| A8  | Sauvegardes                                             | Données / stockage    | Informatique | 4   | 4   | 4   |
| A9  | Journaux de sécurité                                    | Données               | Informatique | 3   | 4   | 2   |

Les comptes (A6, A7) sont inventoriés comme actifs à part entière, et non comme une partie du contrôleur de domaine : ils sont la cible directe du vol d'identifiants (M2), qui peut réussir sans toucher au DC (un phishing suffit), et ils portent leurs propres mesures (comptes nominatifs, politique de mots de passe, MFA). Deux des quatre constats de l'audit les concernent.

Justification des notes :
- **A1 au maximum partout** : sa compromission donne le contrôle de tout le domaine, et sa panne empêche toute authentification.
- **A2 avec D = 4** : commandes, plannings de livraison et fichier clients y sont stockés ; une panne en novembre-décembre bloque l'activité.
- **A3 plus bas** : un poste contient peu de données (tout est sur le serveur), mais c'est le **point d'entrée** le plus probable.
- **A8 avec D = 4** : les sauvegardes sont le dernier recours face à un ransomware.
- **A9 avec I = 4** : un journal modifié n'a plus de valeur de preuve.

---

## 2. Inventaire des données

| ID | Donnée | Localisation | Sensibilité | Service |
|---|---|---|---|---|
| D1 | Dossiers du personnel, salaires, arrêts maladie | Serveur de fichiers `\\FS\RH` | Très haute (RGPD, santé) | RH |
| D2 | Factures, paie, RIB fournisseurs | Serveur de fichiers `\\FS\Compta` | Haute (intégrité critique) | Comptabilité |
| D3 | Stratégie, contrats, marges | Serveur de fichiers `\\FS\Direction` | Haute | Direction |
| D4 | Fichier clients, tarifs négociés | Serveur de fichiers `\\FS\Commercial` | Haute (stratégique) | Commercial |
| D5 | Commandes, stocks, planning des livraisons | Serveur de fichiers `\\FS\Logistique` | Moyenne (disponibilité critique) | Logistique |
| D6 | Base AD (`NTDS.dit`, empreintes de mots de passe) | Contrôleur de domaine | Critique | Informatique |
| D7 | Documents communs | Serveur de fichiers `\\FS\Commun` | Moyenne | Tous |
| D8 | Configurations (pfSense, GPO, scripts) | pfSense, SYSVOL | Moyenne | Informatique |
| D9 | Journaux d'événements | DC, serveur de fichiers, postes, pfSense | Moyenne (intégrité critique) | Informatique |
| D10 | Sauvegardes (copie de D1 à D8) | Serveur de sauvegarde | Critique (agrège tout) | Informatique |

> D10 hérite de la sensibilité la plus haute de ce qu'elle contient : voler la sauvegarde revient à voler les données RH et le fichier clients.

---

## 3. Échelles d'évaluation

**Vraisemblance (V)**

| Niv. | Libellé | Définition |
|---|---|---|
| 1 | Rare | Nécessite un attaquant très compétent ou un concours de circonstances ; non observé dans des PME comparables |
| 2 | Possible | Scénario connu, mais qui demande un accès ou une compétence particulière |
| 3 | Probable | Scénario courant dans les PME, outils disponibles publiquement |
| 4 | Quasi certain | Se produira à court terme si rien n'est fait, ou faiblesse déjà constatée par l'audit |

**Impact (I)**

| Niv. | Libellé | Définition |
|---|---|---|
| 1 | Mineur | Gêne ponctuelle, sans perte de données, résolue en moins d'une heure |
| 2 | Modéré | Un service gêné pendant moins d'une journée ; perte de données limitée et récupérable |
| 3 | Grave | Plusieurs services arrêtés pendant plus d'une journée, ou fuite de données internes |
| 4 | Critique | Arrêt de toute l'entreprise (en particulier en novembre-décembre), perte définitive de données, fuite de données personnelles (notification CNIL) ou de données commerciales, perte financière directe |

**Criticité = V × I** : 1–2 faible · 3–4 moyen · 6–8 élevé · 9–16 critique.

---

## 4. Identification des menaces

| ID | Menace | Actifs visés | Scénario |
|---|---|---|---|
| M1 | Ransomware | A1, A2, A8 | Pièce jointe piégée (fausse commande, fausse facture) ouverte sur un poste. L'utilisateur étant administrateur de son poste (audit), le malware chiffre les partages accessibles, puis la sauvegarde USB branchée en permanence |
| M2 | Vol d'identifiants | A6, A7 | Phishing (fausse page de connexion), mot de passe faible ou partagé (compte commun de la Comptabilité), lecture des mots de passe restés en mémoire sur un poste où un admin s'est connecté (outil de type Mimikatz) |
| M3 | Mouvements latéraux | A1, A2, A3 | Depuis un poste compromis : mêmes droits admin partout (tous les utilisateurs sont admins), puis rebond par SMB, RDP ou WinRM vers les serveurs, en réutilisant l'empreinte d'un mot de passe sans le connaître (pass-the-hash) |
| M4 | Exfiltration | D1, D2, D3, D4, D10 | Copie du fichier clients et des tarifs par un attaquant ou un commercial sur le départ vers un concurrent ; fuite des dossiers RH ; vol d'un disque du serveur |
| M5 | Erreur humaine | A1, A2, A4 | Suppression ou écrasement de fichiers, droits trop larges, règle pfSense ou GPO mal configurée, clic sur un lien de phishing |
| M6 | Indisponibilité | A1, A2, A4, A5 | Panne ou mise à jour ratée du DC, saturation disque, panne de pfSense ou d'OVS (plus de réseau) |
| M7 | Fraude par ingénierie sociale | D2, A7 | Faux courriel d'un fournisseur annonçant un « changement de RIB », ou faux ordre de virement urgent de la direction (fraude au président) |
| M8 | Saisonniers et départs | A7, D4 | Comptes d'intérimaires créés dans l'urgence au chai en novembre-décembre, ou compte d'un salarié parti (par exemple un commercial chez un concurrent) qui n'a pas été désactivé |
| M9 | Clés USB et supports amovibles | A3, D4 | Clé USB infectée reçue d'un client ou sur un salon ; clé perdue contenant les tarifs |
| M10 | Sinistre physique | A1, A2, A8 | Dégât des eaux, humidité du chai ou coupure électrique qui met hors service la pièce des serveurs |
| M11 | Failles non corrigées | A1, A2, A3, A4, A5 | Faille connue mais non corrigée sur Windows, Debian ou pfSense, exploitée par un logiciel malveillant ou depuis le réseau de l'école (WAN) |

M1 à M6 sont imposées par le sujet. J'ai ajouté M7 à M11 à partir du contexte de Vino Veritas : nombreux virements fournisseurs (M7), intérimaires en fin d'année (M8), salons professionnels (M9), serveurs sur le même site que le chai (M10) et postes jamais gérés de façon centralisée (M11).

---

## 5. Matrice de risques

| ID | Menace | Actif | Description du risque | V | I | V×I | Niveau |
|---|---|---|---|---|---|---|---|
| R1 | M1 | A2 | Chiffrement des partages par un ransomware entré via un poste | 3 | 4 | 12 | **Critique** |
| R2 | M3 | A1, A2 | Rebond d'un poste compromis vers les serveurs (utilisateurs admins, SMB/RDP ouverts) | 3 | 4 | 12 | **Critique** |
| R3 | M2 | A7 | Vol d'identifiants utilisateur (phishing, mot de passe partagé ou faible) | 4 | 3 | 12 | **Critique** |
| R4 | M5 | D1–D5 | Accès d'un service aux données d'un autre (dossiers lisibles par tous) | 4 | 3 | 12 | **Critique** |
| R5 | M2 | A6 | Vol d'un compte admin du domaine (identifiants laissés en mémoire sur un poste) | 2 | 4 | 8 | Élevé |
| R6 | M1 | A8 | Destruction ou chiffrement des sauvegardes en même temps que la production | 3 | 4 | 12 | **Critique** |
| R7 | M4 | D1, D4 | Exfiltration du fichier clients, des tarifs ou des données RH vers l'extérieur | 2 | 4 | 8 | Élevé |
| R8 | M6 | A1 | Indisponibilité du DC : plus d'authentification ni de DNS | 2 | 4 | 8 | Élevé |
| R9 | M5 | A2 | Suppression ou écrasement accidentel de fichiers (par exemple le planning des livraisons, D5) | 3 | 2 | 6 | Élevé |
| R10 | M5 | A1, A4 | Erreur de configuration (règle pfSense trop permissive, GPO cassée) | 2 | 3 | 6 | Élevé |
| R11 | M4 | A2 | Interception du trafic SMB sur le réseau interne (fichiers de paie D2, dossiers RH D1) | 2 | 3 | 6 | Élevé |
| R12 | M1/M2 | A9 | Effacement des journaux par l'attaquant pour masquer ses traces (par exemple après une modification du fichier fournisseurs, R15) | 2 | 3 | 6 | Élevé |
| R13 | M6 | A4, A5 | Panne de pfSense ou d'OVS : coupure du réseau interne | 2 | 3 | 6 | Élevé |
| R14 | M4 | A2, A8 | Vol d'un disque ou du serveur de fichiers (données au repos en clair) | 1 | 4 | 4 | Moyen |
| R15 | M7 | D2 | Virement vers un faux RIB fournisseur (courriel usurpé ou fichier fournisseurs modifié) | 2 | 4 | 8 | Élevé |
| R16 | M8 | A7, D4 | Accès aux données par un compte d'intérimaire ou d'ancien salarié resté actif | 2 | 2 | 4 | Moyen |
| R17 | M9 | A3, D4 | Poste infecté par une clé USB, ou perte d'une clé contenant les tarifs | 2 | 2 | 4 | Moyen |
| R18 | M10 | A1, A2, A8 | Destruction ou panne des serveurs et des sauvegardes sur site (eau, humidité, coupure électrique) | 1 | 4 | 4 | Moyen |
| R19 | M11 | A1–A5 | Exploitation d'une faille connue non corrigée (Windows, Debian, pfSense) | 3 | 4 | 12 | **Critique** |

Justification des notes les plus discutables :
- **R3, V = 4** : le compte partagé de la Comptabilité et les mots de passe notés sous les écrans sont des faits constatés par l'audit. L'impact reste à 3 tant que le compte n'est pas privilégié.
- **R4, V = 4** : ce n'est pas une hypothèse, l'audit a constaté que les dossiers RH sont lisibles par tous.
- **R6, V = 3** : la sauvegarde actuelle est un disque USB branché en permanence ; un ransomware l'atteindrait à coup sûr. V n'est pas à 4 car il faut d'abord qu'un ransomware entre (R1).
- **R5, V = 2** : il faut d'abord compromettre un poste, puis qu'un admin s'y connecte. L'impact est de 4 car tout le domaine tombe.
- **R8, I = 4** : en novembre-décembre, une journée sans authentification bloque commandes et livraisons.
- **R14, V = 1** : le serveur est installé dans une pièce fermée des locaux ; un vol est peu probable, mais reste possible (cambriolage, disque usagé jeté sans avoir été effacé).
- **R15, V = 2** : la fraude au RIB est fréquente dans les PME, mais elle suppose que personne ne vérifie le changement de coordonnées. L'impact est de 4 car un virement frauduleux est rarement récupéré.
- **R16 et R17, I = 2** : les intérimaires n'ont accès qu'au partage Logistique, les départs sont rares, et l'usage des clés USB reste ponctuel.
- **R18, V = 1** : la pièce des serveurs est fermée et séparée du chai ; un sinistre reste peu probable, mais il détruirait aussi les sauvegardes s'il n'en existe aucune copie ailleurs.
- **R19, V = 3** : les postes n'ont jamais été gérés de façon centralisée, et pfSense est exposé au réseau de l'école. L'impact est de 4 car une faille sur le DC ou sur pfSense ouvre l'accès à tout le réseau.

### Cartographie V × I

| V \ I | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| **4** | 🟨 | 🟧 | 🟥 R3, R4 | 🟥 |
| **3** | 🟨 | 🟧 R9 | 🟥 | 🟥 R1, R2, R6, R19 |
| **2** | 🟩 | 🟨 R16, R17 | 🟧 R10, R11, R12, R13 | 🟧 R5, R7, R8, R15 |
| **1** | 🟩 | 🟩 | 🟨 | 🟨 R14, R18 |

---

## 6. Plan de traitement priorisé

J'ai classé les risques par criticité décroissante, puis, à criticité égale, selon le rapport entre l'efficacité et l'effort de la mesure. Chaque risque garde 3 ou 4 mesures, les plus concrètes ; le détail viendra dans les missions 3 à 7.

| Prio. | Risque | Mesures                                                                                                                                                                                                                                                                                                                         | Traitement        | Mission | Risque résiduel                                                                        |
| ----- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- | ------- | -------------------------------------------------------------------------------------- |
| 1     | R2     | Retrait des droits administrateur local des utilisateurs ; segmentation en VLAN avec filtrage pfSense (postes vers serveurs limités aux flux AD, DNS et SMB ; RDP et WinRM seulement depuis la zone ADMIN) ; LAPS (mot de passe admin local différent sur chaque machine) ; pare-feu Windows actif | Réduire           | 2, 3, 6 | Faible : rebond encore possible par les flux légitimes (SMB)                           |
| 2     | R1     | Utilisateurs non administrateurs (voir R2) et droits minimaux sur les partages ; antivirus (Defender) et mises à jour ; blocage des macros par GPO ; clichés instantanés (VSS) et sauvegardes hors ligne (voir R6)                                                                                  | Réduire           | 4, 5, 6 | Moyen : une faille encore inconnue (zero-day) reste possible, la restauration limite l'impact                    |
| 3     | R6     | Remplacement du disque USB par le serveur de sauvegarde BACKUP01 (Debian, hors domaine), qui vient chercher les données (mode « pull ») ; règle 3-2-1 : trois copies, sur deux supports différents, dont une hors ligne et hors site (voir R18) ; compte de sauvegarde dédié ; **test de restauration avant novembre**                                                                                         | Réduire           | 2, 5    | Faible si la restauration est testée                                                   |
| 4     | R3     | Comptes nominatifs pour chaque collaborateur, suppression du compte partagé de la Comptabilité ; politique de mots de passe robuste (12 caractères minimum, verrouillage) ; sensibilisation au phishing, d'abord pour les commerciaux et la Comptabilité ; filtrage des sorties web                                                              | Réduire           | 3, 4    | Moyen : un mot de passe peut encore être volé par phishing (la MFA est réservée à l'administration, voir R5)                        |
| 5     | R4     | Migration du NAS vers FS01 (un partage par service), puis retrait du NAS ; un groupe AD par service (par exemple GRP_Compta), seul à recevoir les droits sur le partage de son service ; suppression de « Tout le monde » ; matrice des droits validée par chaque responsable                                                                                                                                | Réduire           | 4, 5    | Faible                                                                                 |
| 6     | R19    | Mises à jour Windows planifiées par GPO ; mises à jour de sécurité automatiques sur Debian ; suivi des versions de pfSense et interface d'administration fermée côté WAN (X2) ; grosses mises à jour hors novembre-décembre (les correctifs de sécurité urgents restent appliqués) | Réduire | 3, 4, 6 | Moyen : faille encore inconnue, ou délai avant le correctif |
| 7     | R5     | Comptes admin dédiés, séparés des comptes de travail ; les comptes admin du domaine ne peuvent pas ouvrir de session sur les postes de travail (GPO), pour que leur mot de passe ne reste jamais en mémoire sur un poste exposé ; administration uniquement depuis ADMIN01 (Debian, hors domaine) ; MFA à l'ouverture de session sur ADMIN01                                                    | Réduire           | 2, 4    | Faible à moyen                                                                         |
| 8     | R15    | Procédure de contre-appel au numéro habituel pour tout changement de RIB (organisationnel) ; droits en écriture sur le fichier fournisseurs limités à deux comptables ; audit des modifications de ce fichier ; sensibilisation de la Comptabilité et de la Direction                                                           | Réduire           | 5, 7    | Moyen : repose en partie sur le respect de la procédure                                |
| 9     | R8     | Snapshot et sauvegarde de l'état système du DC ; procédure de restauration testée ; *(2ᵉ DC si les ressources le permettent)*                                                                                                                                                                                                   | Réduire, accepter | 4, 5    | Moyen : un seul DC dans le TP (risque accepté, documenté)                              |
| 10    | R7     | Cloisonnement des partages (voir R4) ; filtrage sortant pfSense (serveurs : mises à jour uniquement) et DNS forcé via le DC ; audit des accès au partage Commercial ; journalisation des flux sortants                                                                                                                           | Réduire           | 3, 5, 7 | Moyen : exfiltration encore possible via HTTPS autorisé ou par un utilisateur légitime |
| 11    | R12    | Audit avancé par GPO ; taille, rétention et droits d'effacement des journaux limités ; alerte sur l'événement 1102 (journal effacé) ; *(centralisation si possible)*                                                                                                                                          | Réduire           | 7       | Moyen                                                                                  |
| 12    | R11    | Chiffrement SMB 3 sur les partages sensibles ; désactivation de SMBv1 ; signature SMB                                                                                                                                                                                                                                           | Réduire           | 5       | Faible                                                                                 |
| 13    | R9     | Clichés instantanés (versions précédentes des fichiers) ; sauvegardes ; corbeille Active Directory (restauration d'un compte supprimé par erreur)                                                                                                                                                                                                                                                         | Réduire           | 5       | Faible                                                                                 |
| 14    | R10    | Règles pfSense commentées et testées (autorisé/refusé) ; GPO testées sur une OU de test ; export des configurations ; **pas de changement majeur en novembre-décembre**                                                                                                                                                              | Réduire           | 3, 4, 8 | Faible                                                                                 |
| 15    | R13    | Export et sauvegarde de la configuration pfSense ; snapshots des VM ; procédure de remise en service                                                                                                                                                                                                                            | Réduire, accepter | 3       | Moyen : pas de redondance (contrainte du TP)                                           |
| 16    | R14    | BitLocker sur le volume de données du serveur de fichiers ; chiffrement des sauvegardes ; effacement sécurisé des disques réformés                                                                                                                                                                                              | Réduire           | 5       | Faible                                                                                 |
| 17    | R18    | Copie des sauvegardes hors site : disque externe chiffré, déconnecté et emporté hors des locaux chaque semaine ; le reste du risque est accepté par la direction (voir section 7) | Accepter, réduire | 5 | Faible pour les données ; moyen pour la disponibilité (pas de serveur de secours) |
| 18    | R16    | Aucune : risque accepté par la direction (voir section 7) | Accepter | — | Moyen |
| 19    | R17    | Aucune : risque accepté par la direction (voir section 7) | Accepter | — | Moyen |

Chaque mesure devra être testée, car une mesure non testée n'est pas validée : ce tableau servira de base au cahier de recette de la mission 8.

Correspondance avec l'audit :

| Constat de l'audit | Risque | Mesure principale | Priorité |
|---|---|---|---|
| Compte et mot de passe partagés | R3, R15 | Comptes nominatifs, politique de mots de passe | 4, 8 |
| Tous administrateurs de leur poste | R1, R2 | Retrait des droits admin, LAPS | 1, 2 |
| NAS lisible par tous | R4 | Migration vers FS01 avec un partage et un groupe par service | 5 |
| Sauvegarde USB jamais testée | R6 | BACKUP01 (Debian, hors domaine), copie hors ligne, test de restauration | 3 |

---

## 7. Risques résiduels et justification

**Risques acceptés (contraintes du TP) :**
- **DC unique (R8)** : un seul contrôleur de domaine faute de ressources. Compensation : sauvegarde de l'état système, snapshots et procédure de restauration testée. En production, on ajouterait un deuxième DC **avant la période de novembre-décembre**.
- **pfSense et OVS sans redondance (R13)** : point de défaillance unique accepté. Compensation : configuration exportée et procédure de remise en service.

**Risques acceptés par la direction :**
- **Saisonniers et départs (R16)** : peu d'intérimaires, présents seulement au chai et limités au partage Logistique ; les départs sont rares. À revoir si l'effectif saisonnier augmente.
- **Clés USB (R17)** : usage ponctuel ; l'impact est limité par l'antivirus (R1) et par l'absence de droits admin sur les postes (R2).
- **Sinistre physique (R18)** : peu probable, car la pièce des serveurs est fermée et séparée du chai. La direction accepte une interruption en cas de sinistre, mais pas la perte des données : seule la copie des sauvegardes hors site est mise en place.

**Risques réduits mais non éliminés :**
- **Ransomware (R1) et phishing (R3)** : aucune mesure technique n'empêche à 100 % un utilisateur de cliquer, surtout les commerciaux qui reçoivent beaucoup de courriels externes. La défense en profondeur (droits limités, segmentation, sauvegardes) limite l'impact plutôt que d'empêcher l'entrée.
- **MFA** : elle ne s'applique pas à la connexion Windows classique sur le réseau interne. Je la limite donc à l'administration (piste : code à usage unique à l'ouverture de session sur ADMIN01) ; pour les utilisateurs, la protection repose sur la politique de mots de passe et les comptes nominatifs.
- **Exfiltration (R7)** : le trafic web étant chiffré (HTTPS), pfSense ne voit pas ce qui est envoyé. Un utilisateur qui a légitimement accès au fichier clients peut donc toujours le copier vers un site externe. Pistes d'amélioration : un proxy web qui limite les sites autorisés (Squid sur pfSense), des alertes sur les volumes sortants anormaux, une clause de confidentialité dans les contrats des commerciaux.
- **Fraude au RIB (R15)** : la protection repose en partie sur une procédure humaine (contre-appel). Les mesures techniques réduisent la possibilité de modifier le fichier fournisseurs et tracent les modifications, mais ne bloquent pas un courriel frauduleux.

**Hors périmètre :**
- **Commerciaux itinérants** : leurs accès à distance (VPN) et la sécurité de leurs ordinateurs portables hors des locaux seront traités en phase 2. En attendant, aucun accès depuis l'extérieur n'est ouvert.

**Logique de priorisation :** j'ai placé en premier ce qui empêche un incident sur un poste de s'étendre à toute l'entreprise (retrait des droits admin, segmentation, LAPS). Viennent ensuite les sauvegardes testées avant novembre, seul recours si tout le reste échoue, puis la protection des identités et des données (comptes nominatifs, cloisonnement), qui corrige directement les constats de l'audit. Les journaux et les risques moins critiques arrivent en dernier.

---

## À vérifier / questions ouvertes
- [x] Effectifs par service
- [ ] Ressources disponibles : possible d'avoir un 2ᵉ DC ? un serveur de journaux ?
- [ ] Solution MFA envisageable dans le TP (code à usage unique sur ADMIN01, passerelle RD, autre ?)
- [ ] Copie hors site : disque externe emporté chaque semaine, ou autre solution ? Comment la représenter dans la maquette ?
