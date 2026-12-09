# Contexte (brouillon)

> Source de vérité du contexte : les missions s'appuient sur ce fichier. Report dans `latex/sections/contexte.tex`.
> Vino Veritas est une entreprise fictive, imaginée pour le TP.

---

## 1. L'entreprise : Vino Veritas

**Vino Veritas** est une maison de négoce en vins installée à Bordeaux, sur un **site unique** qui réunit les bureaux et le chai de stockage. Elle achète des vins auprès de châteaux et de viticulteurs de la région, puis les revend à deux types de clients professionnels :
- des **restaurants et cavistes**, en France, avec des tarifs négociés client par client ;
- la **grande distribution**, en gros volumes, via les centrales d'achat.

L'entreprise compte 30 collaborateurs. Autour des quatre services supports (Direction, Ressources humaines, Comptabilité, Informatique) travaillent les équipes **commerciales** et **logistiques** (préparation des commandes et expéditions au chai). Quelques commerciaux sont **itinérants** et passent une partie de leur temps en tournée chez les clients.

En novembre-décembre, la Logistique accueille quelques intérimaires au chai pour absorber le pic de commandes. Les commerciaux participent aussi à des salons professionnels, où ils échangent des fichiers avec les clients. Le serveur est installé dans une pièce fermée des bureaux, sur le même site que le chai.

| Service | Effectif (hyp.) |
|---|---|
| Direction | 3 |
| Ressources humaines | 3 |
| Comptabilité | 4 |
| Informatique | 2 |
| Commercial (dont itinérants) | 10 |
| Logistique (chai) | 8 |
| **Total** | **30** |

Ce métier donne à l'informatique trois enjeux forts :
- **Disponibilité** : les mois de novembre et décembre représentent une part importante du chiffre d'affaires (fêtes de fin d'année). Une indisponibilité du serveur de fichiers durant cette période bloquerait les commandes et les livraisons au pire moment.
- **Confidentialité** : les tarifs négociés, les marges et le fichier clients sont des informations stratégiques face aux concurrents. Les dossiers du personnel ne doivent pouvoir être accédés que par les membres du service Ressources humaines car ils contiennent des données personnelles soumises au RGPD.
- **Intégrité** : la Comptabilité règle de nombreux fournisseurs par virement. Une coordonnée bancaire modifiée frauduleusement (fraude au RIB) a un impact financier direct.

---

## 2. Situation actuelle et audit

L'informatique s'est construite au fil de la croissance, sans plan d'ensemble :
- pas de domaine, chaque poste est géré séparément avec des comptes locaux ;
- les documents sont stockés sur un NAS.

Un audit de sécurité récent a rendu des conclusions défavorables :

| Constat de l'audit                                                                               | Conséquence                                                                                 |
| ------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------- |
| Un compte et un mot de passe partagés par toute la Comptabilité, notés sous les écrans           | Impossible de savoir qui a fait quoi ; un mot de passe volé ouvre l'accès à tout le service |
| Tous les utilisateurs sont administrateurs de leur poste                                         | Un logiciel malveillant ouvert par un utilisateur obtient tous les droits sur la machine    |
| Tous les dossiers du NAS, y compris ceux des RH et les salaires, sont lisibles par tout le monde | Fuite de données personnelles et de données stratégiques                                    |
| Une seule sauvegarde, sur un disque USB branché en permanence et jamais testée               | Un ransomware chiffrerait aussi la sauvegarde ; aucune garantie qu'elle fonctionne          |

Ces constats sont traités en mission 1 (tableau « Correspondance avec l'audit » du plan de traitement).

---

## 3. Le projet

À la suite de cet audit, la direction a décidé de reconstruire une infrastructure Windows centralisée :
- un **domaine Active Directory** pour gérer les comptes, les groupes et les règles de sécurité en un seul endroit ;
- un **serveur de fichiers** pour stocker et partager les documents de chaque service, **en remplacement du NAS** ;
- des **postes utilisateurs** intégrés au domaine.

**Hors périmètre** : l'accès à distance des commerciaux itinérants (VPN) est prévu dans une seconde phase, une fois le socle sécurisé.

---

## 4. Attentes de la direction

Après cet audit, la direction n'attend pas seulement une infrastructure qui fonctionne, mais une infrastructure dont le **niveau de sécurité est démontré** :
- les accès sont maîtrisés : chaque service n'accède qu'à ses données ;
- les données sensibles sont protégées en confidentialité, en intégrité et en disponibilité ;
- chaque mesure est **justifiée par un risque** et **validée par un test** ;
- les limites et les risques résiduels sont documentés honnêtement.

Le rapport suit cette démarche : analyse des risques (mission 1), conception (mission 2), mise en œuvre et sécurisation (missions 3 à 7), puis audit de validation (mission 8).

---

## 5. Périmètre technique (maquette du TP)

L'infrastructure est entièrement virtualisée. Le réseau de l'établissement scolaire joue le rôle de réseau externe non fiable.

| Composant           | Logiciel                     | Rôle                                                      |
| ------------------- | ---------------------------- | --------------------------------------------------------- |
| Hyperviseur         | VMware (édition à confirmer) | Hébergement des machines virtuelles (maquette uniquement) |
| Pare-feu / routeur  | pfSense                      | Filtrage entrant, sortant et entre zones ; routage ; NAT  |
| Commutateur virtuel | Open vSwitch (VM Debian 13)  | Commutation et segmentation en VLAN                       |
| DC01                | Windows Server 2022          | Active Directory (AD DS) et DNS                           |
| FS01                | Windows Server 2022          | Serveur de fichiers                                       |
| CLIENT01            | Windows 11                   | Poste utilisateur joint au domaine                        |
| ADMIN01             | Debian 13                    | Poste d'administration dédié, hors domaine                |
| BACKUP01            | Debian 13                    | Serveur de sauvegarde, hors domaine                       |
|                     |                              |                                                           |

Les six premiers composants sont imposés par le sujet. ADMIN01 et BACKUP01 sont ajoutés pour répondre à des risques de la mission 1 : protection des comptes d'administration (R2, R5) et protection des sauvegardes contre un ransomware (R6).

**Debian partout où le sujet le permet.** Le sujet impose Windows pour l'Active Directory, le serveur de fichiers et le poste client. J'ai choisi Debian pour les autres machines (ADMIN01, BACKUP01 et la VM Open vSwitch). Ces machines ne font pas partie du domaine : des identifiants AD volés ne donnent donc aucun accès au poste d'administration ni aux sauvegardes. De plus, un ransomware Windows ne s'exécute pas sur Debian, si bien que les sauvegardes restent intactes même si toutes les machines Windows sont chiffrées. Enfin, une installation Debian minimale (sans interface graphique pour BACKUP01) offre peu de points d'attaque et ne demande pas de licence.

Limite : les consoles d'administration AD (utilisateurs et ordinateurs, gestion des GPO) n'existent que sous Windows. Depuis ADMIN01, on les utilise en bureau à distance (RDP) sur DC01.

---

## 6. Hypothèses de travail

- **Effectifs** : répartition du tableau de la section 1. Une seule machine, CLIENT01, représente l'ensemble des postes ; les autres seraient configurés de la même façon par GPO.
- **Nom de domaine** : `vinoveritas.local`. En production, un sous-domaine d'un nom de domaine possédé serait préférable (ex. `ad.vinoveritas.fr`), car `.local` peut entrer en conflit avec mDNS.
- **Adressage interne** : `10.50.0.0/16`, choisi pour ne pas chevaucher le réseau de l'établissement. **À vérifier** : plage IP du réseau de l'école.
- **Accès externe** : pfSense obtient son adresse WAN par DHCP sur le réseau de l'établissement. Aucune machine interne n'est directement exposée.
- **Hyperviseur** : l'interconnexion VMware ↔ Open vSwitch passe par une VM Debian 13 dédiée, ce qui fonctionne avec Workstation comme avec ESXi. **À vérifier** : édition de VMware utilisée.
- **Systèmes** : Windows Server 2022 et Windows 11 pour les machines imposées par le sujet, Debian 13 pour les autres.
- **Open vSwitch** : il représente dans la maquette le commutateur réseau réel de l'entreprise.
- **Réalisation** : travail individuel.

---

## 7. Contraintes

- Aucune modification du réseau de l'établissement, aucune perturbation de ses équipements ou utilisateurs.
- Accès depuis le réseau de l'établissement contrôlés exclusivement par pfSense.
- Tests d'audit limités à l'environnement du TP.
- Toute mesure non réalisable est expliquée, avec une solution compensatoire ou un plan d'amélioration.
- Ressources matérielles limitées : pas de redondance du contrôleur de domaine ni du pare-feu. Ce choix est traité comme un risque accepté (mission 1, R8 et R13).
