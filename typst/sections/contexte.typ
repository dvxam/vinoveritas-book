// ==================================================================
// Contexte
// Source : drafts/Contexte - Brouillon.md
//
// Questions encore ouvertes : aucune.
// ==================================================================
#import "../macros.typ": *

= Contexte


// ------------------------------------------------------------------
== L'entreprise : Vino Veritas
// ------------------------------------------------------------------
*Vino Veritas* est une maison de négoce en vins installée à Bordeaux, sur
un *site unique* qui réunit les bureaux et le chai de stockage. Elle achète
des vins auprès de châteaux et de viticulteurs de la région, puis les
revend à deux types de clients professionnels :
- des *restaurants et cavistes* ;
- la *grande distribution*, en gros volumes.

L'entreprise compte 30 collaborateurs. Autour des quatre services supports
(Direction, Ressources humaines, Comptabilité, Informatique) travaillent
les équipes *commerciales* et *logistiques* (préparation des commandes).
Quelques commerciaux sont *itinérants* et passent une partie de leur temps
en tournée chez les clients.

*3 enjeux forts* :

- *Disponibilité* : les mois de novembre et décembre représentent une part
  importante du chiffre d'affaires (fêtes de fin d'année). Une
  indisponibilité du serveur de fichiers durant cette période bloquerait
  les commandes et les livraisons au pire moment. Il ne suffit donc pas
  d'éviter les pannes : il faut pouvoir remettre rapidement en service un
  serveur perdu.

- *Confidentialité* : les tarifs négociés, les marges et le fichier clients
  sont des informations stratégiques face aux concurrents. Les dossiers du
  personnel ne doivent pouvoir être accédés que par les membres du service
  Ressources humaines car ils contiennent des données personnelles soumises
  au RGPD.

- *Intégrité* : la Comptabilité règle de nombreux fournisseurs par
  virement. Une coordonnée bancaire modifiée frauduleusement (fraude au
  RIB) a un impact financier direct.


// ------------------------------------------------------------------
== Situation actuelle et audit
// ------------------------------------------------------------------
L'informatique s'est construite au fil de la croissance, sans plan
d'ensemble :
- pas de domaine, chaque poste est géré séparément avec des comptes
  locaux ;
- les documents sont stockés sur un NAS.

Un audit de sécurité récent a rendu des conclusions défavorables :

#tableau(
  (1fr, 1fr),
  ([Constat de l'audit], [Conséquence]),

  [Un compte et un mot de passe partagés par toute la Comptabilité, notés
   sous les écrans],
  [Impossible de savoir qui a fait quoi ; un mot de passe volé ouvre
   l'accès à tout le service],

  [Tous les utilisateurs sont administrateurs de leur poste],
  [Un logiciel malveillant ouvert par un utilisateur obtient tous les
   droits sur la machine],

  [Tous les dossiers du NAS, y compris ceux des RH et les salaires, sont
   lisibles par tout le monde],
  [Fuite de données personnelles et de données stratégiques],

  [Une seule sauvegarde, sur un disque USB branché en permanence et jamais
   testée],
  [Un ransomware chiffrerait aussi la sauvegarde ; aucune garantie
   qu'elle fonctionne],
)


// ------------------------------------------------------------------
== Périmètre technique
// ------------------------------------------------------------------
#tableau(
  (auto, auto, 1fr),
  ([Composant], [Logiciel], [Rôle]),

  [Hyperviseur],         [KVM/libvirt (serveur dédié \ Debian 13, OVH)],
                         [Hébergement des machines virtuelles (maquette uniquement)],
  [Pare-feu / routeur],  [pfSense],
                         [Filtrage entrant, sortant et entre zones ; routage ; NAT],
  [Commutateur virtuel], [Open vSwitch (VM Debian 13)],
                         [Commutation et segmentation en VLAN],
  [DC01],                [Windows Server 2022],  [Active Directory (AD DS) et DNS],
  [FS01],                [Windows Server 2022],  [Serveur de fichiers],
  [CLIENT01],            [Windows 11],           [Poste utilisateur joint au domaine],
  [ADMIN01],             [Debian 13],            [Poste d'administration dédié, hors domaine],
  [BACKUP01],            [Debian 13],            [Serveur de sauvegarde, hors domaine],
  [SIEM01],              [Debian 13 (Wazuh)],
                         [Collecte et analyse des journaux de sécurité, détection],
)

SIEM01 sert à vérifier que les RIB fournisseurs ne sont pas modifiés (R12)
et à repérer une exfiltration depuis l'intérieur (R7). Il garde aussi une
copie des journaux hors des machines surveillées.
