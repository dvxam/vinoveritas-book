# Mission 1 — Analyse des besoins et des risques

---

## 0. Besoins de sécurité par service

| Service             | Données manipulées                              | Besoin principal                 | Remarque                                                                               |
| ------------------- | ----------------------------------------------- | -------------------------------- | -------------------------------------------------------------------------------------- |
| Direction           | Stratégie, contrats, marges                     | Confidentialité                  | Cible privilégiée (phishing ciblé)                                                     |
| Ressources humaines | Dossiers du personnel, salaires, arrêts maladie | Confidentialité (RGPD)           | Données personnelles et parfois de santé                                               |
| Comptabilité        | Factures, paie, RIB fournisseurs                | Intégrité et confidentialité     | Fraude au RIB ; compte partagé relevé par l'audit                                      |
| Informatique        | Comptes admin, configurations, sauvegardes      | Intégrité et authentification    | Détient tous les accès d'administration                                                |
| Commercial          | Fichier clients, tarifs négociés, commandes     | Confidentialité et disponibilité | Exposés au phishing ; données convoitées par les concurrents ; bloqués en cas de panne |
| Logistique          | Commandes, stocks, planning des livraisons      | Disponibilité                    | Bloqués en cas de panne, surtout en novembre-décembre                                  |

Exigences générales retenues :
- **Cloisonnement** : chaque service n'accède qu'à ses propres données (moindre privilège). Corrige le NAS ouvert à tous.
- **Comptes nominatifs** : un compte par personne, fin des comptes partagés. Condition de la traçabilité.
- **Disponibilité renforcée en novembre-décembre** : l'AD et le serveur de fichiers sont indispensables aux commandes et aux livraisons ; en cas de panne, ils doivent pouvoir être remis en service rapidement.
- **Traçabilité** : savoir qui a accédé à quoi ou l'a modifié (RH, Comptabilité, actions d'administration).
- **Conformité RGPD** pour les données RH.

---

## 1. Inventaire des actifs

C : confidentialité, I : intégrité, D : disponibilité (échelle 1 à 4).

| ID  | Actif                                                   | Type               | Service      | C   | I   | D   |
| --- | ------------------------------------------------------- | ------------------ | ------------ | --- | --- | --- |
| A1  | Contrôleur de domaine (AD + DNS)                        | Serveur Windows    | Informatique | 4   | 4   | 4   |
| A2  | Serveur de fichiers (remplace le NAS)                   | Serveur Windows    | Tous         | 4   | 4   | 4   |
| A3  | Postes de travail Windows 11                            | Poste de travail   | Tous         | 2   | 3   | 2   |
| A4  | pfSense                                                 | Pare-feu / routeur | Informatique | 3   | 4   | 4   |
| A5  | Open vSwitch (VM Debian 13)                             | Commutateur réseau | Informatique | 2   | 4   | 4   |
| A6  | Comptes à privilèges (admins du domaine, admins locaux) | Identité           | Informatique | 4   | 4   | 3   |
| A7  | Comptes utilisateurs                                    | Identité           | Tous         | 3   | 3   | 2   |
| A8  | Sauvegardes                                             | Données / stockage | Informatique | 4   | 4   | 4   |
| A9  | Journaux de sécurité                                    | Données            | Informatique | 3   | 4   | 2   |

---

## 2. Inventaire des données

| ID  | Donnée                                          | Localisation                                                            | Sensibilité                                  | Service      |
| --- | ----------------------------------------------- | ----------------------------------------------------------------------- | -------------------------------------------- | ------------ |
| D1  | Dossiers du personnel, salaires, arrêts maladie | Serveur de fichiers                                                     | Très haute (RGPD, santé)                     | RH           |
| D2  | Factures, paie, RIB fournisseurs                | Serveur de fichiers                                                     | Haute (intégrité critique)                   | Comptabilité |
| D3  | Stratégie, contrats, marges                     | Serveur de fichiers                                                     | Haute                                        | Direction    |
| D4  | Fichier clients, tarifs négociés                | Serveur de fichiers                                                     | Haute (stratégique)                          | Commercial   |
| D5  | Commandes, stocks, planning des livraisons      | Serveur de fichiers                                                     | Moyenne (disponibilité critique)             | Logistique   |
| D6  | Base AD                                         | Contrôleur de domaine                                                   | Critique                                     | Informatique |
| D7  | Documents communs                               | Serveur de fichiers                                                     | Moyenne                                      | Tous         |
| D8  | Configurations (pfSense, GPO, scripts)          | pfSense, SYSVOL ; dépôt de scripts (GitHub, copie sur ADMIN01)          | Haute (sert à reconstruire l'infrastructure) | Informatique |
| D9  | Journaux d'événements                           | DC, serveur de fichiers, postes, pfSense ; copie centralisée sur SIEM01 | Moyenne (intégrité critique)                 | Informatique |
| D10 | Sauvegarde                                      | Serveur de sauvegarde                                                   | Critique (agrège tout)                       | Informatique |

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

---

## 4. Identification des menaces

| ID  | Menace                         | Actifs visés        | Scénario                                                                                                                            |
| --- | ------------------------------ | ------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| M1  | Ransomware                     | A1, A2, A8          | Pièce jointe piégée (fausse commande, fausse facture) ouverte sur un poste. L'utilisateur étant administrateur de son poste         |
| M2  | Vol d'identifiants             | A6, A7              | Phishing, mot de passe faible ou partagé (compte commun de la Comptabilité)                                                        |
| M3  | Mouvements latéraux            | A1, A2, A3          | Depuis un poste compromis : mêmes droits admin partout (tous les utilisateurs sont admins)                                          |
| M4  | Exfiltration                   | D1, D2, D3, D4, D10 | Copie du fichier clients et des tarifs par un attaquant ou un commercial sur le départ vers un concurrent ; fuite des dossiers RH   |
| M5  | Erreur humaine                 | A1, A2, A4          | Suppression ou écrasement de fichiers, droits trop larges, clic sur un lien de phishing                                             |
| M6  | Indisponibilité                | A1, A2, A4, A5      | Panne du DC, saturation disque, panne de pfSense ou d'OVS (plus de réseau)                                                          |
| M7  | Fraude par ingénierie sociale  | D2, A7              | Faux courriel d'un fournisseur annonçant un « changement de RIB », ou faux ordre de virement urgent de la direction                 |
| M8  | Clés USB et supports amovibles | A3, D4              | Clé USB infectée reçue d'un client                                                                                                  |
| M9  | Sinistre physique              | A1, A2, A8          | Dégât des eaux, coupure électrique qui met hors service la pièce des serveurs                                                       |
| M10 | Failles non corrigées          | A1, A2, A3, A4, A5  | Faille connue mais non corrigée sur Windows, Debian ou pfSense, exploitée par un logiciel malveillant                               |

---

## 5. Matrice de risques

| ID  | Menace | Actif      | Description du risque                                                          | V   | I   | V×I | Niveau       |
| --- | ------ | ---------- | ------------------------------------------------------------------------------ | --- | --- | --- | ------------ |
| R1  | M1     | A2         | Chiffrement des fichiers par un ransomware entré via un poste                  | 3   | 4   | 12  | **Critique** |
| R2  | M3     | A1, A2     | Rebond d'un poste compromis vers d'autres serveurs                             | 3   | 4   | 12  | **Critique** |
| R3  | M2     | A7         | Vol d'identifiants utilisateur (phishing, mot de passe partagé ou faible)      | 4   | 3   | 12  | **Critique** |
| R4  | M5     | D1–D5      | Accès d'un service aux données d'un autre (dossiers lisibles par tous)         | 4   | 3   | 12  | **Critique** |
| R5  | M2     | A6         | Vol d'un compte admin du domaine                                               | 2   | 4   | 8   | Élevé        |
| R6  | M1     | A8         | Destruction ou chiffrement des sauvegardes en même temps que la production     | 3   | 4   | 12  | **Critique** |
| R7  | M4     | D1, D4     | Exfiltration du fichier clients, des tarifs ou des données RH vers l'extérieur | 2   | 4   | 8   | Élevé        |
| R8  | M6     | A1         | Indisponibilité du DC : plus d'authentification ni de DNS                      | 2   | 4   | 8   | Élevé        |
| R9  | M5     | A2         | Suppression ou écrasement accidentel de fichiers                               | 3   | 2   | 6   | Élevé        |
| R10 | M6     | A4, A5     | Panne de pfSense ou d'OVS : coupure du réseau interne                          | 2   | 3   | 6   | Élevé        |
| R11 | M4     | A2, A8     | Vol d'un disque ou du serveur de fichiers (données au repos en clair)          | 1   | 4   | 4   | Moyen        |
| R12 | M7     | D2         | Virement vers un faux RIB fournisseur                                          | 2   | 4   | 8   | Élevé        |
| R13 | M8     | A3, D4     | Poste infecté par une clé USB                                                  | 2   | 2   | 4   | Moyen        |
| R14 | M9     | A1, A2, A8 | Destruction ou panne des serveurs et des sauvegardes sur site                  | 1   | 4   | 4   | Moyen        |
| R15 | M10    | A1–A5      | Exploitation d'une faille connue non corrigée (Windows, Debian, pfSense)       | 3   | 4   | 12  | **Critique** |

---

## 6. Plan de traitement priorisé

**Principe retenu pour la disponibilité : pouvoir reconstruire vite.**  Plutôt que de chercher à rendre chaque serveur indestructible, l'entreprise s'organise pour le remettre en service rapidement :
- la **configuration** des machines est décrite dans des scripts Ansible, rangés dans un dépôt et lancés depuis ADMIN01  : ils réinstallent un serveur neuf à l'identique;
- les **données** (fichiers, base AD) sont restaurées depuis BACKUP01.

| Prio. | Risque | Mesures                                                                                                                                                                                                                              | Risque résiduel                                                  |
| ----- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------- |
| 1     | R2     | Retrait des droits administrateur des utilisateurs ; segmentation en VLAN avec filtrage pfSense ; mot de passe différent sur chaque machine ; pare-feu Windows actif                                                                 | Faible                                                           |
| 2     | R1     | Utilisateurs non administrateurs et droits minimaux sur le serveur de fichiers ; antivirus et mises à jour ; sauvegardes hors ligne ; serveur touché réinstallé par scripts plutôt que nettoyé                                       | Moyen                                                            |
| 3     | R6     | Remplacement du disque USB par le serveur de sauvegarde BACKUP01 (Debian, hors domaine), qui vient chercher les données ; test de restauration avant novembre                                                                        | Faible                                                           |
| 4     | R3     | Comptes nominatifs pour chaque collaborateur, suppression du compte partagé ; politique de mots de passe robuste ; sensibilisation au phishing                                                                                       | Moyen : un mot de passe peut encore être volé par phishing       |
| 5     | R4     | Migration du NAS vers FS01 (un partage par service) ; un groupe AD par service (par exemple `GG_Comptabilite`, membre de `DL_Comptabilite_RW`), seul à recevoir les droits sur le partage de son service ; matrice des droits        | Faible                                                           |
| 6     | R15    | Mises à jour Windows planifiées ; suivi des versions de pfSense et interface d'administration fermée côté WAN                                                                                                                        | Moyen                                                            |
| 7     | R5     | Comptes admin dédiés, séparés des comptes de travail ; les comptes admin du domaine ne peuvent pas ouvrir de session sur les postes de travail ; administration uniquement depuis ADMIN01 ; MFA à l'ouverture de session sur ADMIN01 | Faible                                                           |
| 8     | R12    | Procédure pour tout changement de RIB (organisationnel) ; droits en écriture sur le fichier fournisseurs limités ; audit des modifications du fichier fournisseurs, avec alertes dans le SIEM (SIEM01) ; sensibilisation des équipes | Moyen : repose en partie sur le respect de la procédure          |
| 9     | R8     | Snapshot et sauvegarde de l'état système du DC ; reconstruction du serveur par scripts, puis restauration de l'état système ; procédure testée                                                                                       | Moyen                                                            |
| 10    | R7     | Cloisonnement des fichiers par service ; filtrage sortant pfSense ; audit des accès aux fichiers ; journalisation des flux sortants, centralisée et analysée dans le SIEM (SIEM01)                                                   | Moyen : exfiltration encore possible par un utilisateur légitime |
| 11    | R9     | Sauvegardes des fichiers                                                                                                                                                                                                             | Faible                                                           |
| 12    | R10    | Export de la configuration pfSense, rangé avec les scripts ; OVS reconfiguré par scripts ; snapshots des VM ; procédure de remise en service testée                                                                                  | Moyen : pas de redondance                                        |
| 13    | R11    | Chiffrement au repos sur le volume de données du serveur de fichiers ; chiffrement des sauvegardes                                                                                                                                   | Faible                                                           |
| 14    | R14    | Copie des sauvegardes et des scripts hors site : l'infrastructure peut être reconstruite sur du matériel neuf                                                                                                                        | Faible pour les données ; moyen pour la disponibilité            |
| 15    | R13    | Aucune : risque accepté                                                                                                                                                                                                              | Moyen                                                            |

**Correspondance avec l'audit :**

| Constat de l'audit                 | Risque  | Mesure principale                                            | Priorité |
| ---------------------------------- | ------- | ------------------------------------------------------------ | -------- |
| Compte et mot de passe partagés    | R3, R12 | Comptes nominatifs, politique de mots de passe               | 4, 8     |
| Tous administrateurs de leur poste | R1, R2  | Retrait des droits admin, LAPS                               | 1, 2     |
| NAS lisible par tous               | R4      | Migration vers FS01 avec un partage et un groupe par service | 5        |
| Sauvegarde USB jamais testée       | R6      | BACKUP01, copie hors site, test de restauration              | 3        |

---

## 7. Risques résiduels et justification

| Statut              | Risque                               | Pourquoi il reste                                                                                                                                                              | Compensation ou piste                                                                                                    |
| ------------------- | ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------ |
| Accepté             | DC unique (R8)                       | Un seul contrôleur de domaine faute de ressources                                                                                                                              | Reconstruction par scripts et restauration de l'état système, testées ; en production, un deuxième DC avant novembre-décembre |
| Accepté             | pfSense et OVS sans redondance (R10) | Point de défaillance unique                                                                                                                                                    | Configuration exportée (pfSense) ou décrite dans les scripts (OVS) : remise en service rapide sur une machine neuve |
| Accepté             | Clés USB (R13)                       | Usage ponctuel                                                                                                                                                                 | Impact limité par l'antivirus et par l'absence de droits admin sur les postes                                            |
| Accepté             | Sinistre physique (R14)              | Peu probable. La direction accepte une interruption, mais pas la perte des données                                                                                             | Copie des sauvegardes et des scripts hors site : l'infrastructure peut être reconstruite ailleurs |
| Réduit, non éliminé | Ransomware (R1) et phishing (R3)     | Aucune mesure technique n'empêche à 100 % un utilisateur de cliquer, surtout les commerciaux qui reçoivent beaucoup de courriels externes                                      | Défense en profondeur (droits limités, segmentation, sauvegardes) : elle limite l'impact plutôt que d'empêcher l'entrée ; serveurs touchés réinstallés par scripts |
| Réduit, non éliminé | Dépôt de scripts                     | La reconstruction rapide dépend du dépôt et du mot de passe du coffre qui protège les secrets des scripts (Ansible Vault). Perdus, tout est à refaire à la main ; modifiés par un attaquant, ils réinstalleraient sa porte dérobée sur chaque serveur reconstruit | Dépôt en plusieurs exemplaires (GitHub, ADMIN01) ; toute modification laisse une trace dans l'historique du dépôt. Piste : copie de secours du mot de passe du coffre hors d'ADMIN01 |
| Réduit, non éliminé | MFA                                  | Elle ne s'applique pas à la connexion Windows classique sur le réseau interne                                                                                                  | Limitée à l'administration ; pour les utilisateurs, politique de mots de passe et comptes nominatifs                     |
| Réduit, non éliminé | Exfiltration (R7)                    | Le trafic web est chiffré (HTTPS), donc pfSense ne voit pas ce qui est envoyé : un utilisateur qui a légitimement accès au fichier clients peut le copier vers un site externe | Pistes : alertes sur les volumes sortants anormaux (SIEM01), clause de confidentialité dans les contrats des commerciaux           |
| Réduit, non éliminé | Fraude au RIB (R12)                  | La protection repose en partie sur une procédure humaine                                                                                                                       | Droits limités sur le fichier fournisseurs et traçage de ses modifications                                               |
| Hors périmètre      | Commerciaux itinérants               | Accès à distance (VPN) et sécurité des ordinateurs portables hors des locaux                                                                                                   | Traités en phase 2 ; en attendant, aucun accès depuis l'extérieur n'est ouvert                                           |
