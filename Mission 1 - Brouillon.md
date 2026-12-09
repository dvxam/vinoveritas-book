# Mission 1 — Analyse des besoins et des risques

---

-1. L'entreprise est une entreprise de vin 



---
## 0. Besoins de sécurité par service

| Service               | Effectif (hyp.) | Données manipulées                              | Besoin principal            | Remarque                                                           |
| --------------------- | --------------- | ----------------------------------------------- | --------------------------- | ------------------------------------------------------------------ |
| Direction             | ~3              | Stratégie, contrats, PV                         | Confidentialité             | Cible privilégiée (fraude au président, phishing ciblé)            |
| Ressources humaines   | ~3              | Dossiers du personnel, salaires, arrêts maladie | Confidentialité (RGPD)      | Données personnelles et parfois de santé, donc sensibles           |
| Comptabilité          | ~4              | Factures, bilans, RIB, paie                     | Intégrité + confidentialité | Une modification frauduleuse d'un RIB a un impact financier direct |
| Informatique          | ~2              | Comptes admin, configurations, sauvegardes      | Intégrité + disponibilité   | Détient les « clés du royaume »                                    |
| Autres collaborateurs | ~18             | Documents communs                               | Disponibilité               | Principale surface d'exposition (phishing, erreurs)                |

> Effectifs = hypothèse pour arriver à 30, à adapter.

Exigences générales retenues :
- **Cloisonnement** : chaque service n'accède qu'à ses propres données (moindre privilège).
- **Disponibilité** : l'AD et le serveur de fichiers sont indispensables au travail quotidien.
- **Traçabilité** : savoir qui a accédé ou modifié quoi (RH, Comptabilité, actions d'administration).
- **Conformité RGPD** pour les données RH.

---

## 1. Inventaire des actifs

C : confidentialité, I : intégrité, D : disponibilité (échelle 1 à 4).

| ID  | Actif                                                   | Type                  | Service      | C   | I   | D   |
| --- | ------------------------------------------------------- | --------------------- | ------------ | --- | --- | --- |
| A1  | Contrôleur de domaine (AD DS + DNS)                     | Serveur Windows       | Informatique | 4   | 4   | 4   |
| A2  | Serveur de fichiers                                     | Serveur Windows       | Tous         | 4   | 4   | 3   |
| A3  | Poste client Windows 10/11                              | Poste de travail      | Utilisateurs | 2   | 3   | 2   |
| A4  | pfSense                                                 | Pare-feu / routeur    | Informatique | 3   | 4   | 4   |
| A5  | Open vSwitch (VM Linux)                                 | Commutation virtuelle | Informatique | 2   | 4   | 4   |
| A6  | Comptes à privilèges (admins du domaine, admins locaux) | Identité              | Informatique | 4   | 4   | 3   |
| A7  | Comptes utilisateurs                                    | Identité              | Tous         | 3   | 3   | 2   |
| A8  | Sauvegardes                                             | Données / stockage    | Informatique | 4   | 4   | 4   |
| A9  | Journaux de sécurité                                    | Données               | Informatique | 3   | 4   | 2   |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |
|     |                                                         |                       |              |     |     |     |



Justifications rapides :
- **A1 au maximum partout** : sa compromission donne le contrôle de tout le domaine, et sa panne empêche toute authentification.
- **A3 plus bas** : un poste isolé contient peu de données (tout est sur le serveur), mais c'est le **point d'entrée** le plus probable.
- **A8 à D = 4** : les sauvegardes sont le dernier recours face à un ransomware.
- **A9 à I = 4** : un journal modifié n'a plus de valeur de preuve.

---

## 2. Inventaire des données

| ID  | Donnée                                            | Localisation                            | Sensibilité                  | Service      |
| --- | ------------------------------------------------- | --------------------------------------- | ---------------------------- | ------------ |
| D1  | Dossiers du personnel, salaires, arrêts maladie   | Serveur de fichiers `\\FS\RH`           | Très haute (RGPD, santé)     | RH           |
| D2  | Factures, bilans, RIB, paie                       | Serveur de fichiers `\\FS\Compta`       | Haute                        | Comptabilité |
| D3  | Stratégie, contrats, comptes rendus de direction  | Serveur de fichiers `\\FS\Direction`    | Haute                        | Direction    |
| D4  | Base AD (`NTDS.dit`, empreintes de mots de passe) | Contrôleur de domaine                   | Critique                     | Informatique |
| D5  | Documents communs                                 | Serveur de fichiers `\\FS\Commun`       | Moyenne                      | Tous         |
| D6  | Configurations (pfSense, GPO, scripts)            | pfSense, SYSVOL                         | Moyenne                      | Informatique |
| D7  | Journaux d'événements                             | DC, serveur de fichiers, poste, pfSense | Moyenne (intégrité critique) | Informatique |
| D8  | Sauvegardes (copie de D1 à D6)                    | Stockage de sauvegarde                  | Critique (agrège tout)       | Informatique |

---

## 3. Échelles d'évaluation

**Vraisemblance (V)**

| Niv. | Libellé | Définition |
|---|---|---|
| 1 | Rare | Nécessite un attaquant très compétent ou un concours de circonstances ; non observé dans des PME comparables |
| 2 | Possible | Scénario connu, mais qui demande un accès ou une compétence particulière |
| 3 | Probable | Scénario courant dans les PME, outils disponibles publiquement |
| 4 | Quasi certain | Se produira à court terme si rien n'est fait (ex. phishing reçu chaque semaine) |

**Impact (I)**

| Niv. | Libellé | Définition |
|---|---|---|
| 1 | Mineur | Gêne ponctuelle, sans perte de données, résolue en moins d'une heure |
| 2 | Modéré | Un service gêné pendant moins d'une journée ; perte de données limitée et récupérable |
| 3 | Grave | Plusieurs services arrêtés pendant plus d'une journée, ou fuite de données internes |
| 4 | Critique | Arrêt de toute l'entreprise, perte définitive de données, fuite de données personnelles (notification CNIL), impact financier ou juridique |

**Criticité = V × I** : 1–2 faible · 3–4 moyen · 6–8 élevé · 9–16 critique.

---

## 4. Identification des menaces

| ID  | Menace              | Actifs visés       | Scénario                                                                                                                                                                    |
| --- | ------------------- | ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| M1  | Ransomware          | A2, A1, A8         | Pièce jointe piégée ouverte sur A3, puis le malware chiffre les partages accessibles en écriture ; s'il obtient des droits admin, il chiffre aussi le DC et les sauvegardes |
| M2  | Vol d'identifiants  | A6, A7             | Phishing (fausse page de connexion), mot de passe faible ou réutilisé, extraction des identifiants en mémoire (type Mimikatz) sur un poste où un admin s'est connecté       |
| M3  | Mouvements latéraux | A1, A2, A3         | Depuis un poste compromis : même mot de passe admin local sur toutes les machines, puis rebond par SMB, RDP ou WinRM vers les serveurs (pass-the-hash)                      |
| M4  | Exfiltration        | D1, D2, D3, D8     | Copie des données sensibles vers Internet (HTTPS, cloud, DNS) par un attaquant ou un employé malveillant ; vol de la VM ou du disque du serveur                             |
| M5  | Erreur humaine      | A2, A1, A4         | Suppression ou écrasement de fichiers, droits NTFS trop larges, règle pfSense ou GPO mal configurée, clic sur un lien de phishing                                           |
| M6  | Indisponibilité     | A1, A2, A4, A5     | Panne ou mise à jour ratée du DC, saturation disque, panne de pfSense ou d'OVS (plus de réseau)                                                 |

---

## 5. Matrice de risques

| ID | Menace | Actif | Description du risque | V | I | V×I | Niveau |
|---|---|---|---|---|---|---|---|
| R1 | M1 | A2 | Chiffrement des partages par un ransomware entré via le poste | 3 | 4 | 12 | **Critique** |
| R2 | M3 | A1, A2 | Rebond d'un poste compromis vers les serveurs (admin local partagé, SMB/RDP ouverts) | 3 | 4 | 12 | **Critique** |
| R3 | M2 | A7 | Vol d'identifiants utilisateur (phishing, mot de passe faible) | 4 | 3 | 12 | **Critique** |
| R4 | M5 | D1–D3 | Accès d'un service aux données d'un autre (droits NTFS trop larges, « Tout le monde ») | 3 | 3 | 9 | **Critique** |
| R5 | M2 | A6 | Vol d'un compte admin du domaine (identifiants laissés en mémoire sur un poste) | 2 | 4 | 8 | Élevé |
| R6 | M1 | A8 | Destruction ou chiffrement des sauvegardes en même temps que la production | 2 | 4 | 8 | Élevé |
| R7 | M4 | D1, D2 | Exfiltration de données RH ou comptables vers Internet (sorties non filtrées) | 2 | 4 | 8 | Élevé |
| R8 | M6 | A1 | Indisponibilité du DC : plus d'authentification ni de DNS | 2 | 4 | 8 | Élevé |
| R9 | M5 | A2 | Suppression ou écrasement accidentel de fichiers | 3 | 2 | 6 | Élevé |
| R10 | M5 | A4, A1 | Erreur de configuration (règle pfSense trop permissive, GPO cassée) | 2 | 3 | 6 | Élevé |
| R11 | M4 | A2 | Interception du trafic SMB sur le réseau interne | 2 | 3 | 6 | Élevé |
| R12 | M1/M2 | A9 | Effacement des journaux par l'attaquant pour masquer ses traces | 2 | 3 | 6 | Élevé |
| R13 | M6 | A4, A5 | Panne de pfSense ou d'OVS : coupure du réseau interne | 2 | 3 | 6 | Élevé |
| R14 | M4 | A2, A8 | Vol d'un disque ou du serveur de fichiers (données au repos en clair) | 1 | 4 | 4 | Moyen |

Justification des notes les plus discutables :
- **R3, V = 4** : le phishing est la menace la plus fréquente ; l'impact reste à 3 tant que le compte n'est pas privilégié.
- **R5, V = 2** : demande d'abord de compromettre un poste, puis qu'un admin s'y connecte. Si l'impact est de 4, c'est que tout le domaine tombe.
- **R14, V = 1** : le serveur est installé dans une pièce fermée des locaux ; un vol est peu probable, mais reste possible (cambriolage, disque usagé jeté sans avoir été effacé).

### Cartographie V × I

| V \ I | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| **4** | 🟨 | 🟧 | 🟥 R3 | 🟥 |
| **3** | 🟨 | 🟧 R9 | 🟥 R4 | 🟥 R1, R2 |
| **2** | 🟩 | 🟨 | 🟧 R10, R11, R12, R13 | 🟧 R5, R6, R7, R8 |
| **1** | 🟩 | 🟩 | 🟨 | 🟨 R14 |

---

## 6. Plan de traitement priorisé

Priorité : criticité d'abord, puis, à criticité égale, rapport efficacité / effort de la mesure.

| Prio. | Risque | Mesures | Traitement | Mission | Risque résiduel |
|---|---|---|---|---|---|
| 1 | R2 | Segmentation en VLAN (postes / serveurs / administration) ; filtrage pfSense interzones : poste vers serveurs limité aux flux AD/DNS/SMB nécessaires ; RDP/WinRM réservés au VLAN d'administration ; LAPS (mot de passe admin local unique) ; pare-feu Windows actif | Réduire | 2, 3, 6 | Faible : rebond encore possible par les flux légitimes (SMB) |
| 2 | R1 | Moindre privilège sur les partages (lecture seule quand c'est possible) ; antivirus/Defender + mises à jour ; blocage des macros par GPO ; sauvegardes hors ligne (voir R6) ; clichés instantanés (VSS) | Réduire | 4, 5, 6 | Moyen : un zero-day reste possible, la restauration limite l'impact |
| 3 | R3 | Politique de mots de passe robuste (longueur ≥ 12, verrouillage) ; MFA sur les accès compatibles ; sensibilisation au phishing ; filtrage des sorties web | Réduire | 4, 3 | Moyen : la MFA ne couvre pas toute l'authentification AD locale (limite à documenter) |
| 4 | R4 | Groupes AD par service (AGDLP) ; suppression de « Tout le monde » ; droits NTFS par service ; matrice des droits validée par chaque responsable | Réduire | 4, 5 | Faible |
| 5 | R5 | Comptes admin dédiés et séparés des comptes de travail ; groupe *Protected Users* ; interdiction de connexion des admins du domaine sur les postes (GPO, modèle en tiers) ; MFA sur l'accès d'administration | Réduire | 4 | Faible à moyen |
| 6 | R6 | Règle 3-2-1 ; une copie hors domaine ou immuable ; compte de sauvegarde dédié ; **test de restauration** | Réduire | 5 | Faible si la restauration est testée |
| 7 | R8 | Snapshot et sauvegarde de l'état système du DC ; procédure de restauration ; *(2e DC si les ressources le permettent)* | Réduire / accepter | 4, 5 | Moyen : un seul DC dans le TP (risque accepté, documenté) |
| 8 | R7 | Filtrage sortant pfSense en liste blanche (serveurs : mises à jour uniquement) ; DNS forcé via le DC ; journalisation des flux sortants | Réduire | 3, 7 | Moyen : exfiltration encore possible via HTTPS autorisé |
| 9 | R12 | Audit avancé par GPO ; taille et rétention des journaux ; restriction des droits de lecture/effacement ; alerte sur l'événement 1102 (journal effacé) ; *(centralisation si possible)* | Réduire | 7 | Moyen |
| 10 | R11 | Chiffrement SMB 3 sur les partages sensibles ; désactivation de SMBv1 ; signature SMB | Réduire | 5 | Faible |
| 11 | R9 | Clichés instantanés (versions précédentes) ; sauvegardes ; corbeille AD | Réduire | 5 | Faible |
| 12 | R10 | Règles pfSense commentées ; tests autorisé/refusé ; GPO testées sur une OU de test ; export des configurations | Réduire | 3, 4, 8 | Faible |
| 13 | R13 | Export et sauvegarde de la configuration pfSense ; snapshots des VM ; procédure de remise en service | Réduire / accepter | 3 | Moyen : pas de redondance (contrainte du TP) |
| 14 | R14 | BitLocker sur le volume de données du serveur de fichiers ; chiffrement des sauvegardes | Réduire | 5 | Faible |

> Chaque mesure devra être **testée** (consigne : une mesure non testée n'est pas validée) : garder ce tableau comme base du cahier de recette (Mission 8).

---

## 7. Risques résiduels et justification

**Risques acceptés (contraintes du TP) :**
- **DC unique (R8)** : un seul contrôleur de domaine faute de ressources. Compensation : sauvegarde de l'état système, snapshots et procédure de restauration testée. En production, on ajouterait un deuxième DC.
- **pfSense et OVS sans redondance (R13)** : point de défaillance unique accepté. Compensation : configuration exportée et procédure de remise en service.

**Risques réduits mais non éliminés :**
- **Ransomware (R1)** et **phishing (R3)** : aucune mesure technique n'empêche à 100 % un utilisateur de cliquer. On compte sur la défense en profondeur (droits limités, segmentation, sauvegardes) pour limiter l'impact plutôt que d'empêcher l'entrée.
- **MFA** : elle ne s'applique pas nativement à tous les scénarios d'un AD local (Kerberos/NTLM sur le LAN). Le périmètre retenu est l'accès d'administration ; le reste est couvert par la politique de mots de passe et la protection des comptes privilégiés.
- **Exfiltration via HTTPS autorisé (R7)** : sans proxy avec inspection TLS ni DLP, elle reste possible. Piste d'amélioration : proxy filtrant (Squid sur pfSense) et alertes sur volumes sortants anormaux.

**Logique de priorisation :**
1. D'abord ce qui **empêche la propagation** (segmentation, LAPS) : une fois un poste compromis, cela empêche qu'un incident sur un poste devienne un incident sur toute l'entreprise.
2. Ensuite ce qui **protège les identités** : le vol de comptes est le moteur de la plupart des attaques.
3. Puis ce qui **permet de se relever** (sauvegardes testées) et de **comprendre** (journaux).

---

## À vérifier / questions ouvertes
- [x] Effectifs par service (hypothèses en section 0)
- [ ] Ressources disponibles : possible d'avoir un 2e DC ? un serveur de journaux ?
- [ ] Solution MFA envisageable dans le TP (passerelle RD, autre ?)
- [ ] Où stocker les sauvegardes hors domaine dans l'environnement virtualisé ?
