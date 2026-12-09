# Mission 5 — Serveur de fichiers (brouillon)

> **Livrable attendu :** matrice des droits, preuves de chiffrement, audit des accès, test de restauration.
> Report dans `latex/sections/mission5.tex`. S'appuie sur les données D1–D7 et les risques R1, R4, R6, R7, R12 de [[Mission 1 - Brouillon]], et sur le flux F7 (POSTES → FS01, SMB 445) de [[Mission 2 - Brouillon]].
> Configuration faite par Ansible (`file_shares.yml` : rôles `ad_groups` sur DC01 et `file_shares` sur FS01). Les données de la matrice sont dans `ansible/group_vars/windows/shares.yml` : le brouillon et ce fichier doivent rester identiques.
> État au 4 novembre 2026 : FS01 est membre du domaine, avec les rôles serveur de fichiers et FSRM ; les groupes `GG_` et `DL_` existent sur DC01 (créés avec les comptes, `ad_users.yml`). `file_shares.yml` a été lancé : les 7 partages existent, chiffrés, avec l'énumération basée sur l'accès, et FS01 refuse les accès non chiffrés (constaté sur FS01 le 4 novembre). BitLocker, audit, clichés instantanés et quotas restent à faire.
> Décision du 4 novembre : plus de disque de données `D:` (il fallait déplacer les lecteurs de CD de l'installation pour libérer la lettre). Les partages passent dans `C:\Partages` ; la saturation est couverte par les quotas FSRM (section 8). À relancer : `tofu apply` dans `2-lab/` (FS01 modifié sur place, disque supprimé), puis `file_shares.yml`.

---

## 0. Démarche

L'audit a trouvé un NAS lisible par tous (R4). Cette mission le remplace par FS01 :
1. un partage par service, dans un dossier racine réservé aux administrateurs ;
2. des groupes d'accès selon la méthode AGDLP ;
3. une matrice des droits appliquée deux fois : sur le partage et en NTFS ;
4. le chiffrement des échanges (SMB 3) et des données au repos (BitLocker) ;
5. l'audit des accès aux fichiers sensibles ;
6. les clichés instantanés, la sauvegarde et un test de restauration.

---

## 1. Arborescence

Tous les partages sont dans `C:\Partages` sur FS01. Pour qu'un partage plein ne sature pas le disque système, chaque partage a un quota (section 8).

| Partage | Dossier | Données (mission 1) | Service propriétaire |
|---|---|---|---|
| `\\FS01\Direction` | `C:\Partages\Direction` | D3 — stratégie, contrats, marges | Direction |
| `\\FS01\RH` | `C:\Partages\RH` | D1 — dossiers du personnel, salaires | RH |
| `\\FS01\Comptabilite` | `C:\Partages\Comptabilite` | D2 — factures, paie, RIB fournisseurs | Comptabilité |
| `\\FS01\Informatique` | `C:\Partages\Informatique` | Documentation technique | Informatique |
| `\\FS01\Commercial` | `C:\Partages\Commercial` | D4 — fichier clients, tarifs | Commercial |
| `\\FS01\Logistique` | `C:\Partages\Logistique` | D5 — commandes, stocks, livraisons | Logistique |
| `\\FS01\Commun` | `C:\Partages\Commun` | D7 — documents communs | Tous |

`C:\Partages` n'est pas partagé : seuls les administrateurs et le système y ont accès. L'héritage depuis la racine de `C:` est coupé, pour que les droits par défaut de Windows (« Utilisateurs » en lecture) ne descendent pas dans les partages.

> Noms sans accent (`Comptabilite`) : évite les problèmes d'encodage dans les chemins et les scripts.

---

## 2. Groupes d'accès (AGDLP)

Les droits ne sont jamais donnés à un compte, mais à des groupes, en deux étages :

- **groupe global par service** (`GG_`) : il regroupe les comptes du service. Il dit *qui est qui* ;
- **groupe local de domaine par partage et par niveau** (`DL_`) : il reçoit les droits sur un partage, en lecture-écriture (`_RW`) ou en lecture seule (`_RO`). Il dit *qui a droit à quoi*.

Les groupes globaux sont membres des groupes locaux de domaine, qui reçoivent les droits (Accounts → Global → Domain Local → Permissions).

| Groupes globaux | Groupes locaux de domaine |
|---|---|
| `GG_Direction`, `GG_RH`, `GG_Comptabilite`, `GG_Informatique`, `GG_Commercial`, `GG_Logistique` | `DL_<Partage>_RW` pour chaque partage ; `DL_<Partage>_RO` quand un autre service a besoin de lire |

Intérêt : un nouvel arrivant est ajouté à un seul groupe (celui de son service) et reçoit tous ses droits. Donner à la Direction la lecture de la Comptabilité se fait en ajoutant `GG_Direction` à `DL_Comptabilite_RO`, sans toucher aux droits NTFS. La matrice se lit directement dans les appartenances des groupes `DL_`.

Les groupes sont rangés dans l'unité d'organisation `Groupes` du domaine. Les comptes, eux, sont dans une sous-OU par service (`Utilisateurs > Comptabilite`…) et chacun est membre du `GG_` de son service : voir la mission 4. Les OU ne donnent aucun droit sur les fichiers ; seuls les groupes en donnent.

Les appartenances sont posées en remplaçant la liste entière (`members.set`) : la matrice est la seule source. Un service retiré de la matrice perd son accès au prochain passage, et un ajout à la main est défait.

```yaml
- name: One read-write group per share
  microsoft.ad.group:
    name: "DL_{{ item.name }}_RW"
    scope: domainlocal
    path: "OU=Groupes,DC=vinoveritas,DC=local"
    members:
      set: "{{ item.rw | map('regex_replace', '^', 'GG_') | list }}"
  loop: "{{ shares }}"
```

---

## 3. Matrice des droits

| Partage | Lecture-écriture (`DL_*_RW`) | Lecture seule (`DL_*_RO`) | Justification |
|---|---|---|---|
| Direction | Direction | — | D3 confidentiel (stratégie, marges) |
| RH | RH | — | D1 : données de santé (RGPD), personne d'autre, Direction comprise |
| Comptabilite | Comptabilité | Direction | La direction suit les comptes sans pouvoir modifier un RIB (R12) |
| Informatique | Informatique | — | Documentation interne du service |
| Commercial | Commercial | Direction | Fichier clients et tarifs (R7) : lecture seule pour la direction |
| Logistique | Logistique | Commercial, Direction | Les commerciaux consultent stocks et livraisons pour leurs clients |
| Commun | Tous les services | — | Documents partagés (D7) |

- Les administrateurs du domaine et le système (`SYSTEM`) ont le contrôle total partout, pour l'administration et la sauvegarde. Les membres du service Informatique n'ont **pas** accès aux autres partages avec leur compte de travail : l'administration se fait avec un compte admin dédié (mesure 7, R5).
- « Lecture-écriture » correspond au droit NTFS **Modifier** (pas Contrôle total : un utilisateur ne peut pas changer les droits ni prendre possession). « Lecture seule » correspond à **Lecture et exécution**.

La matrice est écrite une seule fois, sous forme de données, et lue par les deux rôles (groupes sur DC01, partages sur FS01) :

```yaml
shares:
  - { name: RH, data: "D1, dossiers du personnel, salaires", rw: [RH] }
  - { name: Comptabilite, data: "D2, factures, paie, RIB fournisseurs", rw: [Comptabilite], ro: [Direction] }
  - { name: Logistique, data: "D5, commandes, stocks, livraisons", rw: [Logistique], ro: [Commercial, Direction] }
```

> Propositions à valider : RO Direction sur Comptabilite et Commercial, RO Commercial sur Logistique. RH sans aucun accès pour la Direction.
> R12 (faux RIB) : un sous-dossier `Comptabilite\Fournisseurs` où seuls quelques comptes nommés peuvent écrire, et dont les modifications sont auditées (section 6). Pas encore fait.

---

## 4. Permissions de partage et NTFS

Les droits sont posés à deux niveaux, et Windows applique le plus restrictif des deux :

| Niveau | Contenu |
|---|---|
| Partage (SMB) | `DL_*_RW` : Modifier ; `DL_*_RO` : Lecture ; Administrateurs : Contrôle total. Ni « Tout le monde » ni « Utilisateurs authentifiés » (toute autre entrée est retirée) |
| NTFS | Mêmes groupes, héritage depuis `C:\Partages` (administrateurs et système seulement) |

Les droits de partage reprennent la matrice plutôt que de laisser « Tout le monde » en contrôle total : une erreur dans les droits NTFS d'un sous-dossier ne suffit pas à ouvrir le partage à un autre service.

**Énumération basée sur l'accès (ABE)** activée sur chaque partage : un utilisateur ne voit que les dossiers et fichiers qu'il peut ouvrir. Un commercial qui parcourt `\\FS01` ne voit même pas le partage RH.

---

## 5. Chiffrement en transit (SMB 3)

- **Chiffrement SMB activé sur chaque partage** (`EncryptData`) : les fichiers circulent chiffrés (AES) entre les postes et FS01, même si le flux F7 passe par pfSense et OVS. Un client qui ne sait pas chiffrer est refusé (`RejectUnencryptedAccess`).
- **SMB 1 désactivé** : vieux protocole sans chiffrement, exploité par WannaCry (R1). Il l'est déjà par défaut sur Windows Server 2022 (constaté sur FS01) ; le rôle le force quand même, au cas où il serait réactivé.

> Preuve à faire : capture Wireshark d'une copie de fichier (paquets « Encrypted SMB3 »), et `Get-SmbConnection` sur CLIENT01 (`Encrypted : True`).

---

## 6. Traçabilité

> À faire : stratégie d'audit « Accès aux fichiers » par GPO (mission 4), règles d'audit (SACL) sur RH, Comptabilite (dont Fournisseurs) et Commercial, collecte des événements 4663 / 4660 / 4670 par l'agent Wazuh de FS01 (mission 7).

---

## 7. Chiffrement au repos (BitLocker)

> À faire : BitLocker sur `C:`. Constaté sur FS01 : la fonctionnalité BitLocker est disponible mais pas installée, et la VM n'a **pas de puce TPM** (le module `windows_vm` n'en donne qu'au poste Windows 11, CLIENT01). Deux options :
> - ajouter une TPM virtuelle à FS01 (swtpm, comme CLIENT01) : BitLocker se déverrouille seul au démarrage ;
> - sans TPM : protecteur par mot de passe pour `C:`, à saisir à chaque démarrage (gênant pour un serveur).
> Dans les deux cas, clé de récupération sauvegardée dans l'AD.

---

## 8. Disponibilité et restauration

> À faire : clichés instantanés (VSS) sur `C:` pour les restaurations rapides par les utilisateurs ; quotas FSRM par partage ; filtrage de fichiers FSRM (extensions de ransomware, R1) ; sauvegarde par BACKUP01 et test de restauration (R6). Le rôle FSRM (`FS-Resource-Manager`) est déjà installé par le rôle `fs01`.

---

## 9. Tests

| # | Test | Résultat attendu | Résultat |
|---|---|---|---|
| T1 | `verify.yml` des rôles `ad_groups` et `file_shares` : membres de chaque `DL_`, partages, droits de partage exacts, NTFS sans Everyone / Users / Authenticated Users / Domain Users, chiffrement, ABE, SMB 1 | Tout en `ok` | Partages, chiffrement, ABE et droits constatés sur FS01 ; capture du contrôle à faire |
| T2 | Relance de `file_shares.yml` | Aucun changement (`changed=0`) | à faire |
| T3 | `camille.petit` (Commercial) : ouvrir `\\FS01\Commercial`, créer un fichier | Autorisé | à faire |
| T4 | Même compte : ouvrir `\\FS01\RH` | Refusé, et partage invisible (ABE) | à faire |
| T5 | `helene.garnier` (Direction) : modifier un fichier de `\\FS01\Comptabilite` | Refusé (lecture seule) | à faire |
| T6 | Copie de fichier capturée sur le réseau | Contenu chiffré (SMB 3) | à faire |

> T3 à T6 demandent CLIENT01 joint au domaine (mission 4). Les comptes de test existent déjà.

---

## À vérifier / questions ouvertes
- [ ] Valider la matrice (section 3)
- [x] Renommer « GRP_Compta » dans la mission 1
- [ ] Sous-dossier `Comptabilite\Fournisseurs` (R12)
- [ ] BitLocker sur FS01 : TPM virtuelle (à ajouter au module `windows_vm`) ou protecteur par mot de passe ?
- [x] Lancer `file_shares.yml` depuis ADMIN01

## Captures à faire
- [ ] Partages dans la console « Gestion de l'ordinateur » de FS01
- [ ] Onglet Sécurité d'un partage (NTFS) et permissions de partage
- [ ] Appartenances d'un groupe `DL_` dans « Utilisateurs et ordinateurs Active Directory »
- [ ] Exécution de `file_shares.yml` (`ok` / `changed`) et de sa vérification
