# Infra : labo Vino Veritas sur un serveur OVH (Debian 13, KVM/libvirt)

Dossier de documentation de l'infrastructure du TP, hébergée sur un serveur dédié OVH. Les VM du TP tournent sur ce serveur, sous KVM/libvirt, au lieu de la maquette VMware du PC.

Le code n'est pas ici : il est dans le dépôt `~/Code/vinoveritas-lab` sur le Mac, hors iCloud, à cause des secrets de l'état OpenTofu et des conflits de synchronisation avec Git.

## Où lire quoi

- `~/Code/vinoveritas-lab/NETWORK.md` : **source de vérité** pour les adresses, le schéma réseau et les commandes de connexion ;
- `~/Code/vinoveritas-lab/NOTES.md` : journal des étapes, décisions et problèmes ;
- `~/Code/vinoveritas-lab/README.md` : ordre de lancement et secrets ;
- [[Automatisation Ansible]] : configuration interne des machines (les décisions y sont à jour, mais la section sur le dépôt et les lancements est dépassée, voir le bandeau de la note).

La note [[Labo chez OVH avec Proxmox et Terraform]] décrit une version abandonnée (Proxmox) : elle n'est gardée que pour l'historique.

## Outils

| Outil | Rôle | Où |
|---|---|---|
| OpenTofu (`ovh/ovh`) | Réinstalle le serveur en Debian 13, installe WireGuard, les paquets et libvirt | `1-server/` |
| OpenTofu (`dmacvicar/libvirt`) | Crée le réseau `nat` et les VM, par SSH sur le serveur | `2-lab/` |
| Ansible | Configure l'intérieur des machines | `ansible/` (dans le dépôt lab) |

Terraform est remplacé par OpenTofu. Proxmox et Packer ne sont plus utilisés pour l'instant (le code complet reste dans `later/full-lab/`).

## Serveur loué

| Élément | Valeur |
|---|---|
| Nom de service OVH | `ns5003226.ip-51-161-128.net` (ID serveur 371941) |
| IP publique | `51.161.128.8`, passerelle `51.161.128.254` |
| Système | **Debian 13**, installée par OpenTofu le 1er novembre 2026 (RAID 1 logiciel, hôte `pve`) |
| Gamme | KS-3 |
| Processeur | Intel Xeon E3-1245 v5 (4 cœurs / 8 threads) |
| RAM | 64 Go DDR4 ECC |
| Stockage | 2 × 2 To HDD, RAID 1 logiciel |
| Réseau | 300 Mbit/s, trafic limité à 5 To/mois |
| Datacenter | Sydney (`syd`) |
| Renouvellement | **Manuel**, échéance au 1er novembre 2026 à vérifier dans l'espace client OVH |

À confirmer : la latence réelle depuis Bordeaux (de l'ordre de 300 ms aller-retour selon les estimations) et le comportement du renouvellement.

## Points de vigilance

- **Latence élevée** : acceptable pour des VM d'administration, pénible pour les consoles distantes (VNC via tunnel SSH, RDP vers DC01 depuis ADMIN01).
- **Stockage HDD** : les installations Windows et les clones seront lents. Le RAID 1 protège contre la panne d'un disque, mais ce n'est pas une sauvegarde.
- **Bande passante** : surveiller les téléchargements d'ISO Windows et les mises à jour.
- **Windows 11 sur Skylake** : le processeur est sous le minimum officiel. Il faudra contourner la vérification dans le fichier de réponse (à prévoir dans les modèles Windows).
- **Accès** : SSH sur l'IP publique accepte seulement une clé ; le compte `debian` a `sudo` sans mot de passe ; `root` est refusé. Le pare-feu de l'hôte reste à durcir (SSH est encore ouvert sur l'IP publique).

## Ce qui reste à faire

1. Mesurer la latence et le débit depuis le Mac vers le serveur.
2. Remplacer le compte `root` des VM (`admin_user`) par un compte nommé, puis reconstruire ADMIN01 et OVS.
3. Brancher ADMIN01 sur le segment `seg-admin` pour que le port `mgmt` d'OVS réponde depuis ADMIN01.
4. Faire installer Ansible et cloner le dépôt sur ADMIN01 (cloud-init ou à la main), puis y lancer la configuration au lieu du Mac.
5. Créer les VM restantes (pfSense, DC01, FS01, CLIENT01, BACKUP01, SIEM01) et les segments qui vont avec.
6. Fermer l'accès public à SSH une fois le tunnel validé de bout en bout.
