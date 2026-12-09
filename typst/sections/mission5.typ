// ==================================================================
// Mission 5 -- Serveur de fichiers
// Source : drafts/Mission 5 - Brouillon.md
//
// Questions encore ouvertes (à trancher avant le rendu) :
//   - valider la matrice des droits
//   - sous-dossier Comptabilite\Fournisseurs (R12)
//   - BitLocker sur FS01 : TPM virtuelle (à ajouter au module windows_vm)
//     ou protecteur par mot de passe ?
//
// Captures à faire (pas encore d'emplacement dans le brouillon) :
//   - partages dans la console « Gestion de l'ordinateur » de FS01
//   - onglet Sécurité d'un partage (NTFS) et permissions de partage
//   - appartenances d'un groupe DL_ dans « Utilisateurs et ordinateurs AD »
//   - exécution de file_shares.yml (ok / changed) et de sa vérification
// ==================================================================
#import "../macros.typ": *

= Mission 5 -- Serveur de fichiers


// ------------------------------------------------------------------
== Démarche
// ------------------------------------------------------------------
L'audit a trouvé un NAS lisible par tous (R4). Cette mission le remplace
par FS01 :
+ un partage par service, dans un dossier racine réservé aux
  administrateurs ;
+ des groupes d'accès selon la méthode AGDLP ;
+ une matrice des droits appliquée deux fois : sur le partage et en NTFS ;
+ le chiffrement des échanges (SMB~3) et des données au repos
  (BitLocker) ;
+ l'audit des accès aux fichiers sensibles ;
+ les clichés instantanés, la sauvegarde et un test de restauration.


// ------------------------------------------------------------------
== Arborescence
// ------------------------------------------------------------------
Tous les partages sont dans `C:\Partages` sur FS01. Pour qu'un partage
plein ne sature pas le disque système, chaque partage a un quota
(#section(<m5-dispo>)).

#tableau(
  (auto, auto, 1fr, auto),
  ([Partage], [Dossier], [Données (mission~1)], [Service propriétaire]),
  taille: petit,

  partage("Direction"),    [`C:\Partages\Direction`],
  [D3 — stratégie, contrats, marges],      [Direction],
  partage("RH"),           [`C:\Partages\RH`],
  [D1 — dossiers du personnel, salaires],  [RH],
  partage("Comptabilite"), [`C:\Partages\Comptabilite`],
  [D2 — factures, paie, RIB fournisseurs], [Comptabilité],
  partage("Informatique"), [`C:\Partages\Informatique`],
  [Documentation technique],               [Informatique],
  partage("Commercial"),   [`C:\Partages\Commercial`],
  [D4 — fichier clients, tarifs],          [Commercial],
  partage("Logistique"),   [`C:\Partages\Logistique`],
  [D5 — commandes, stocks, livraisons],    [Logistique],
  partage("Commun"),       [`C:\Partages\Commun`],
  [D7 — documents communs],                [Tous],
)

`C:\Partages` n'est pas partagé : seuls les administrateurs et le système
y ont accès. L'héritage depuis la racine de `C:` est coupé, pour que les
droits par défaut de Windows (« Utilisateurs » en lecture) ne descendent
pas dans les partages.


// ------------------------------------------------------------------
== Groupes d'accès (AGDLP)
// ------------------------------------------------------------------
Les droits ne sont jamais donnés à un compte, mais à des groupes, en deux
étages :
- *groupe global par service* (`GG_`) : il regroupe les comptes du
  service. Il dit _qui est qui_ ;
- *groupe local de domaine par partage et par niveau* (`DL_`) : il reçoit
  les droits sur un partage, en lecture-écriture (`_RW`) ou en lecture
  seule (`_RO`). Il dit _qui a droit à quoi_.

Les groupes globaux sont membres des groupes locaux de domaine, qui
reçoivent les droits (Accounts → Global → Domain Local → Permissions).

#tableau(
  (1fr, 1fr),
  ([Groupes globaux], [Groupes locaux de domaine]),
  taille: petit,

  [`GG_Direction`, `GG_RH`, `GG_Comptabilite`, `GG_Informatique`,
   `GG_Commercial`, `GG_Logistique`],
  [`DL_<Partage>_RW` pour chaque partage ; `DL_<Partage>_RO` quand un autre
   service a besoin de lire],
)

Intérêt : un nouvel arrivant est ajouté à un seul groupe (celui de son
service) et reçoit tous ses droits. Donner à la Direction la lecture de la
Comptabilité se fait en ajoutant `GG_Direction` à `DL_Comptabilite_RO`,
sans toucher aux droits NTFS. La matrice se lit directement dans les
appartenances des groupes `DL_`.

Les groupes sont rangés dans l'unité d'organisation `Groupes` du domaine.
Les comptes, eux, sont dans une sous-OU par service
(`Utilisateurs > Comptabilite`…) et chacun est membre du `GG_` de son
service : voir la mission~4. Les OU ne donnent aucun droit sur les
fichiers ; seuls les groupes en donnent.

Les appartenances sont posées en remplaçant la liste entière
(`members.set`) : la matrice est la seule source. Un service retiré de la
matrice perd son accès au prochain passage, et un ajout à la main est
défait.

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


// ------------------------------------------------------------------
== Matrice des droits
// ------------------------------------------------------------------
#tableau(
  (auto, 2.6cm, 2.6cm, 1fr),
  ([Partage], [Lecture-écriture (`DL_*_RW`)], [Lecture seule (`DL_*_RO`)],
   [Justification]),
  taille: petit,

  [Direction],    [Direction],         [—],
  [D3 confidentiel (stratégie, marges)],
  [RH],           [RH],                [—],
  [D1 : données de santé (RGPD), personne d'autre, Direction comprise],
  [Comptabilite], [Comptabilité],      [Direction],
  [La direction suit les comptes sans pouvoir modifier un RIB (R12)],
  [Informatique], [Informatique],      [—],
  [Documentation interne du service],
  [Commercial],   [Commercial],        [Direction],
  [Fichier clients et tarifs (R7) : lecture seule pour la direction],
  [Logistique],   [Logistique],        [Commercial, Direction],
  [Les commerciaux consultent stocks et livraisons pour leurs clients],
  [Commun],       [Tous les services], [—],
  [Documents partagés (D7)],
)

- Les administrateurs du domaine et le système (`SYSTEM`) ont le contrôle
  total partout, pour l'administration et la sauvegarde. Les membres du
  service Informatique n'ont *pas* accès aux autres partages avec leur
  compte de travail : l'administration se fait avec un compte admin dédié
  (mesure 7, R5).
- « Lecture-écriture » correspond au droit NTFS *Modifier* (pas Contrôle
  total : un utilisateur ne peut pas changer les droits ni prendre
  possession). « Lecture seule » correspond à *Lecture et exécution*.

La matrice est écrite une seule fois, sous forme de données, et lue par les
deux rôles (groupes sur DC01, partages sur FS01) :

```yaml
shares:
  - { name: RH, data: "D1, dossiers du personnel, salaires", rw: [RH] }
  - { name: Comptabilite, data: "D2, factures, paie, RIB fournisseurs",
      rw: [Comptabilite], ro: [Direction] }
  - { name: Logistique, data: "D5, commandes, stocks, livraisons",
      rw: [Logistique], ro: [Commercial, Direction] }
```


// ------------------------------------------------------------------
== Permissions de partage et NTFS
// ------------------------------------------------------------------
Les droits sont posés à deux niveaux, et Windows applique le plus
restrictif des deux :

#tableau(
  (auto, 1fr),
  ([Niveau], [Contenu]),
  taille: petit,

  [Partage (SMB)],
  [`DL_*_RW` : Modifier ; `DL_*_RO` : Lecture ; Administrateurs : Contrôle
   total. Ni « Tout le monde » ni « Utilisateurs authentifiés » (toute
   autre entrée est retirée)],
  [NTFS],
  [Mêmes groupes, héritage depuis `C:\Partages` (administrateurs et système
   seulement)],
)

Les droits de partage reprennent la matrice plutôt que de laisser « Tout le
monde » en contrôle total : une erreur dans les droits NTFS d'un
sous-dossier ne suffit pas à ouvrir le partage à un autre service.

*Énumération basée sur l'accès (ABE)* activée sur chaque partage : un
utilisateur ne voit que les dossiers et fichiers qu'il peut ouvrir. Un
commercial qui parcourt `\\FS01` ne voit même pas le partage RH.


// ------------------------------------------------------------------
== Chiffrement en transit (SMB 3)
// ------------------------------------------------------------------
- *Chiffrement SMB activé sur chaque partage* (`EncryptData`) : les
  fichiers circulent chiffrés (AES) entre les postes et FS01, même si le
  flux F7 passe par pfSense et OVS. Un client qui ne sait pas chiffrer est
  refusé (`RejectUnencryptedAccess`).
- *SMB~1 désactivé* : vieux protocole sans chiffrement, exploité par
  WannaCry (R1). Il l'est déjà par défaut sur Windows Server 2022
  (constaté sur FS01) ; le rôle le force quand même, au cas où il serait
  réactivé.


// ------------------------------------------------------------------
== Traçabilité
// ------------------------------------------------------------------
#todo[audit des accès aux fichiers : stratégie d'audit par GPO, SACL sur
RH, Comptabilite (dont Fournisseurs) et Commercial, collecte par l'agent
Wazuh de FS01]


// ------------------------------------------------------------------
== Chiffrement au repos (BitLocker)
// ------------------------------------------------------------------
#todo[BitLocker sur C:, avec ou sans TPM virtuelle ; clé de récupération
dans l'AD]


// ------------------------------------------------------------------
== Disponibilité et restauration <m5-dispo>
// ------------------------------------------------------------------
#todo[clichés instantanés, quotas et filtrage FSRM, sauvegarde par
BACKUP01 et test de restauration]


// ------------------------------------------------------------------
== Tests
// ------------------------------------------------------------------
#tableau(
  (auto, 1fr, 2.8cm, 3.4cm),
  ([\#], [Test], [Résultat attendu], [Résultat]),
  centre: (0,),
  taille: petit,

  [T1], [`verify.yml` des rôles `ad_groups` et `file_shares` : membres de
         chaque `DL_`, partages, droits de partage exacts, NTFS sans
         Everyone / Users / Authenticated Users / Domain Users,
         chiffrement, ABE, SMB~1],
        [Tout en `ok`],
        [Partages, chiffrement, ABE et droits constatés sur FS01 ; capture
         du contrôle à faire],
  [T2], [Relance de `file_shares.yml`],
        [Aucun changement (`changed=0`)],      [à faire],
  [T3], [`camille.petit` (Commercial) : ouvrir #partage("Commercial"),
         créer un fichier],
        [Autorisé],                            [à faire],
  [T4], [Même compte : ouvrir #partage("RH")],
        [Refusé, et partage invisible (ABE)],  [à faire],
  [T5], [`helene.garnier` (Direction) : modifier un fichier de
         #partage("Comptabilite")],
        [Refusé (lecture seule)],              [à faire],
  [T6], [Copie de fichier capturée sur le réseau],
        [Contenu chiffré (SMB~3)],             [à faire],
)
