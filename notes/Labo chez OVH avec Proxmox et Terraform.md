# Labo chez OVH : Proxmox piloté par Terraform

> **Obsolète (1er novembre 2026).** Proxmox a été abandonné : le serveur tourne sous Debian 13 avec KVM/libvirt, piloté par OpenTofu. Ce qui suit décrit l'ancien plan et n'est gardé que pour l'historique. Voir [[infra/README]], `NETWORK.md` et `NOTES.md` dans `~/Code/vinoveritas-lab`.

Note de travail. Prix, codes OVH et noms des ressources vérifiés le 1er novembre 2026 (catalogue OVH, documentation des providers `ovh/ovh` 2.24 et `bpg/proxmox` 0.119, plugin Packer `proxmox` 1.2).

## Décisions prises

- **Serveur : KS-5 de la gamme Eco d'OVH**, à Francfort (`fra`). Xeon E3-1270 v6 (4 cœurs / 8 threads), **64 Go** de RAM, **2 × 450 Go NVMe** en RAID 1 logiciel, 500 Mbit/s. Environ **31 € TTC par mois** sans engagement (25,99 € HT), plus environ 22 € TTC de mise en service, une seule fois.
- **Hyperviseur : Proxmox VE 9**, installé par OVH (modèle `proxmox9_64`).
- **Trois outils, chacun à sa place** :
  - **Terraform** commande le serveur (provider `ovh/ovh`), puis crée les réseaux et les VM dans Proxmox (provider `bpg/proxmox`) ;
  - **Packer** fabrique les modèles Windows : Terraform ne sait pas répondre aux écrans de l'installeur Windows ;
  - **Ansible** (dépôt `vinoveritas-infra`) configure l'intérieur des machines, comme prévu dans la note *Automatisation Ansible*.
- **Dépôt séparé `vinoveritas-lab`**, hors iCloud (mêmes raisons que pour le dépôt Ansible). Il n'est pas mélangé à `vinoveritas-infra` : ADMIN01 clone ce dernier et n'a pas à contenir la commande du serveur ni l'état Terraform.
- **Accès par WireGuard, installé sur l'hôte Proxmox.** Seul le port UDP de WireGuard reste ouvert sur Internet ; l'interface web et SSH ne sont joignables que par le tunnel. Le même tunnel sert de VPN personnel. C'est plus simple qu'une VM dédiée au VPN : pas de redirection de port à gérer, et il sert à fermer l'accès public à Proxmox.
- **Le réseau reproduit la maquette actuelle** : un pont isolé par segment (`SEG-TRUNK`, `SEG-ADMIN`…), et un réseau NAT en `192.168.206.0/24`, comme VMnet8. Les playbooks et le lien temporaire vers ADMIN01 restent valables.

## Qui fait quoi

| Étape | Outil | Automatique ? |
|---|---|---|
| Commande du serveur, installation de Proxmox, WireGuard sur l'hôte | Terraform (`1-serveur/`) | Oui. **La commande est réellement payée.** |
| Mot de passe de l'interface web, jeton API, clé WireGuard du serveur | SSH | À la main, une fois (3 commandes) |
| Ponts des segments, réseau NAT avec DHCP | Terraform (`2-proxmox/`) | Oui |
| Image Debian 13, pilotes VirtIO, ISO Windows | Terraform | Oui |
| ISO pfSense | À la main | Elle se télécharge sur le site de Netgate, pas par un lien direct |
| ADMIN01, OVS, SIEM01, BACKUP01 | Terraform + cloud-init | Oui : système, nom, IP fixe, compte, clé SSH |
| Modèles Windows Server 2022 et Windows 11 | Packer | Oui |
| DC01, FS01, CLIENT01 | Terraform (clones des modèles) | Oui ; nom et IP à la première ouverture (voir plus bas) |
| pfSense | Terraform crée la VM | Installation à la console, puis restauration de `config.xml` |
| Intérieur des machines | Ansible, depuis ADMIN01 | Inchangé |

## Ordre de lancement

1. Préparer le Mac (outils, clés).
2. `1-serveur/` : `terraform apply` commande et installe le serveur.
3. Premier accès en SSH, puis tunnel WireGuard depuis le Mac.
4. `2-proxmox/` : `terraform apply` crée les réseaux, télécharge les images et crée les VM Debian et pfSense.
5. pfSense : installation à la console, restauration de `config.xml`.
6. `packer build` des deux modèles Windows.
7. `2-proxmox/` : `terraform apply -var creer_windows=true` crée DC01, FS01 et CLIENT01.
8. Ansible, depuis ADMIN01, dans l'ordre de la note *Automatisation Ansible*.

## Organisation du dépôt

```
vinoveritas-lab/
├── README.md
├── .gitignore                 .terraform/, *.tfstate*, terraform.tfvars
├── 1-serveur/                 commande OVH et installation de Proxmox
│   ├── main.tf
│   ├── post-install.sh.tftpl
│   └── terraform.tfvars       clé publique WireGuard du Mac
├── 2-proxmox/                 réseaux, images et VM
│   ├── providers.tf
│   ├── variables.tf
│   ├── reseau.tf
│   ├── images.tf
│   ├── machines.tf
│   └── pare-feu.tf
└── packer/
    ├── ws2022.pkr.hcl
    ├── win11.pkr.hcl
    └── fichiers/
        ├── ws2022/autounattend.xml
        ├── win11/autounattend.xml
        └── activer-winrm.ps1  repris de bootstrap/windows.ps1 (dépôt Ansible)
```

**Pourquoi deux dossiers Terraform** : le provider Proxmox a besoin de l'adresse du serveur et d'un jeton API, qui n'existent qu'une fois le serveur livré et installé. Un seul dossier obligerait à configurer un provider avec le résultat d'une ressource du même `apply`, ce que Terraform gère mal.

**L'état Terraform (`terraform.tfstate`) contient des secrets** (jeton, mots de passe) : il reste sur le Mac et n'est jamais versionné. Le fichier `.terraform.lock.hcl`, lui, est versionné.

## Préparer le Mac

- **Terraform** : déjà installé (v1.9.8). **Packer** : `brew install hashicorp/tap/packer`.
- **WireGuard** : application du Mac App Store. Créer un tunnel vide : l'application génère la paire de clés et affiche la clé publique, à mettre dans `1-serveur/terraform.tfvars` **avant** la commande.
- **Clé SSH** : `~/.ssh/id_ed25519.pub`.
- **Clés API OVH** : page `https://eu.api.ovh.com/createToken/`, droits `GET`, `POST`, `PUT`, `DELETE` sur `/me*`, `/order/*` et `/dedicated/server/*`.
- **Secrets** dans un fichier hors du dépôt, lu avant chaque séance de travail :

  ```bash
  # ~/.config/vinoveritas-lab/secrets.env (chmod 600), chargé avec : source ~/.config/vinoveritas-lab/secrets.env
  export OVH_ENDPOINT=ovh-eu
  export OVH_APPLICATION_KEY=...
  export OVH_APPLICATION_SECRET=...
  export OVH_CONSUMER_KEY=...
  export PROXMOX_VE_API_TOKEN='root@pam!terraform=...'   # rempli après l'étape 2
  export PKR_VAR_jeton_proxmox='...'                      # la partie après « = » du jeton, pour Packer
  export PKR_VAR_mdp_admin='...'                          # administrateur des modèles Windows
  ```

## Étape 1 : commander le serveur (`1-serveur/`)

```hcl
# main.tf
terraform {
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = "~> 2.24"
    }
  }
}

# Clés lues dans OVH_ENDPOINT, OVH_APPLICATION_KEY, OVH_APPLICATION_SECRET, OVH_CONSUMER_KEY
provider "ovh" {}

variable "wg_cle_publique_mac" {
  description = "Clé publique WireGuard du Mac"
  type        = string
}

data "ovh_me" "moi" {}

resource "ovh_dedicated_server" "labo" {
  ovh_subsidiary = data.ovh_me.moi.ovh_subsidiary
  range          = "eco"
  display_name   = "labo-vinoveritas"
  os             = "proxmox9_64"

  customizations = {
    hostname = "pve"
    ssh_key  = trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))
    post_installation_script = templatefile("${path.module}/post-install.sh.tftpl", {
      wg_cle_publique_mac = var.wg_cle_publique_mac
    })
  }

  plan = [{
    plan_code    = "24sk50-v1" # KS-5
    duration     = "P1M"
    pricing_mode = "default"
    configuration = [
      { label = "dedicated_datacenter", value = "fra" }, # Francfort
      { label = "dedicated_os", value = "none_64.en" },
      { label = "region", value = "europe" },
    ]
  }]

  plan_option = [
    for code in [
      "ram-64g-ecc-2400-24sk50-v1",   # 64 Go au lieu des 32 Go par défaut
      "softraid-2x450nvme-24sk50-v1", # NVMe au lieu des disques durs par défaut
      "bandwidth-500-25sk",
    ] : { plan_code = code, duration = "P1M", pricing_mode = "default", quantity = 1 }
  ]

  # destroy ne résilie pas le serveur : la résiliation se fait dans l'espace client OVH
  keep_service_after_destroy = true
  lifecycle {
    prevent_destroy = true
  }
}

output "ip" {
  value = ovh_dedicated_server.labo.ip
}
```

```bash
#!/bin/bash
# post-install.sh.tftpl : lancé une seule fois par OVH, en root, à la fin de l'installation
set -euo pipefail

apt-get update
apt-get install -y wireguard dnsmasq
systemctl disable --now dnsmasq   # le SDN de Proxmox lance son propre dnsmasq par réseau

# Stockage "local" : disques de VM, ISO, images à importer
pvesm set local --content images,rootdir,iso,vztmpl,backup,snippets,import

# SSH par clé uniquement
sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
systemctl reload ssh

# Routage entre le tunnel, le réseau NAT du labo et Internet
echo 'net.ipv4.ip_forward = 1' > /etc/sysctl.d/90-routage.conf
sysctl --system

# WireGuard : accès d'administration et VPN personnel
umask 077
wg genkey > /etc/wireguard/serveur.key
wg pubkey < /etc/wireguard/serveur.key > /etc/wireguard/serveur.pub
cat > /etc/wireguard/wg0.conf <<'EOF'
[Interface]
Address = 10.99.0.1/24
ListenPort = 51820
PostUp = wg set %i private-key /etc/wireguard/serveur.key
PostUp = iptables -t nat -A POSTROUTING -s 10.99.0.0/24 -o vmbr0 -j MASQUERADE
PostDown = iptables -t nat -D POSTROUTING -s 10.99.0.0/24 -o vmbr0 -j MASQUERADE

[Peer]
# Mac
PublicKey = ${wg_cle_publique_mac}
AllowedIPs = 10.99.0.2/32
EOF
systemctl enable --now wg-quick@wg0
```

- `${wg_cle_publique_mac}` est remplacé par Terraform avant l'envoi du script : le `EOF` entre guillemets empêche seulement bash d'interpréter le reste.
- `vmbr0` est le pont qui porte l'adresse publique, créé par l'installation d'OVH. Terraform n'y touche pas : une erreur dessus coupe l'accès au serveur.
- **Livraison** : le provider attend jusqu'à 2 heures. Au-delà, l'`apply` échoue mais la livraison continue chez OVH ; relancer avec `terraform untaint ovh_dedicated_server.labo && terraform apply`. Les stocks Kimsufi varient selon les jours.

## Étape 2 : premier accès (à la main, une fois)

```bash
ssh root@<IP du serveur>
passwd                                              # mot de passe de l'interface web
pveum user token add root@pam terraform --privsep 0 # affiche le jeton : le copier dans secrets.env
cat /etc/wireguard/serveur.pub                      # pour le tunnel du Mac
```

Deux tunnels dans l'application WireGuard du Mac, avec la même clé (un seul actif à la fois) :

```ini
# Tunnel « labo » : seulement le serveur et le réseau NAT du labo
[Interface]
PrivateKey = (générée par l'application)
Address = 10.99.0.2/32

[Peer]
PublicKey = (contenu de /etc/wireguard/serveur.pub)
Endpoint = <IP du serveur>:51820
AllowedIPs = 10.99.0.0/24, 192.168.206.0/24
PersistentKeepalive = 25
```

```ini
# Tunnel « vpn-perso » : tout le trafic du Mac sort par le serveur
[Interface]
PrivateKey = (la même)
Address = 10.99.0.2/32
DNS = 9.9.9.9

[Peer]
PublicKey = (contenu de /etc/wireguard/serveur.pub)
Endpoint = <IP du serveur>:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
```

Test : tunnel « labo » actif, `https://10.99.0.1:8006` ouvre l'interface de Proxmox.

## Étape 3 : réseaux et machines (`2-proxmox/`)

### Provider

```hcl
# providers.tf
terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.119"
    }
  }
}

# Jeton lu dans PROXMOX_VE_API_TOKEN
provider "proxmox" {
  endpoint = "https://10.99.0.1:8006/" # par le tunnel WireGuard
  insecure = true                      # certificat auto-signé de Proxmox

  # Certaines opérations passent par SSH (le jeton API ne suffit pas pour tout)
  ssh {
    agent    = true
    username = "root"

    # Par le tunnel aussi : le pare-feu de l'hôte bloque SSH sur l'adresse publique
    node {
      name    = "pve"
      address = "10.99.0.1"
    }
  }
}

locals {
  noeud = "pve"
}
```

```hcl
# variables.tf
variable "compte_admin" {
  description = "Compte créé par cloud-init sur les VM Debian"
  type        = string
}

variable "iso_windows" {
  description = "Liens de l'Evaluation Center de Microsoft, version française"
  type        = map(string) # { ws2022 = "...", win11 = "..." }
}

variable "creer_windows" {
  description = "Passer à true une fois les modèles Packer construits"
  type        = bool
  default     = false
}
```

### Réseaux

```hcl
# reseau.tf

# Un pont isolé par segment, sans carte physique ni adresse : l'équivalent des LAN Segments.
# Un pont Linux non « VLAN aware » laisse passer les trames étiquetées : le trunk pfSense ↔ OVS fonctionne.
resource "proxmox_network_linux_bridge" "segment" {
  for_each = toset(["seg_trunk", "seg_admin", "seg_dc", "seg_fs", "seg_cli", "seg_backup", "seg_siem"])

  node_name = local.noeud
  name      = each.key
  comment   = upper(replace(each.key, "_", "-"))
}

# Réseau NAT du labo (WAN de pfSense, lien temporaire d'installation), comme VMnet8
resource "proxmox_sdn_zone_simple" "labo" {
  id    = "labo"
  nodes = [local.noeud]
  ipam  = "pve"
  dhcp  = "dnsmasq"

  depends_on = [proxmox_sdn_applier.fin]
}

resource "proxmox_sdn_vnet" "nat" {
  id   = "nat"
  zone = proxmox_sdn_zone_simple.labo.id

  depends_on = [proxmox_sdn_applier.fin]
}

resource "proxmox_sdn_subnet" "nat" {
  vnet    = proxmox_sdn_vnet.nat.id
  cidr    = "192.168.206.0/24"
  gateway = "192.168.206.1" # l'hôte Proxmox
  snat    = true            # sortie vers Internet par l'adresse publique

  dhcp_range = {
    start_address = "192.168.206.100"
    end_address   = "192.168.206.199"
  }

  depends_on = [proxmox_sdn_applier.fin]
}

# Applique la configuration SDN après chaque changement
resource "proxmox_sdn_applier" "applique" {
  lifecycle {
    replace_triggered_by = [
      proxmox_sdn_zone_simple.labo,
      proxmox_sdn_vnet.nat,
      proxmox_sdn_subnet.nat,
    ]
  }

  depends_on = [proxmox_sdn_subnet.nat]
}

# Détruit en dernier : applique aussi les suppressions
resource "proxmox_sdn_applier" "fin" {}
```

- Les noms des ponts sont limités à 10 caractères (lettres, chiffres, `_`) : d'où `seg_backup` côté Proxmox. Dans la VM OVS, les cartes gardent leurs noms `seg-backup`, `seg-dc`… donnés par les fichiers `.link`.
- Les noms des réseaux SDN sont limités à 8 caractères : `nat`.

### Images

```hcl
# images.tf
resource "proxmox_download_file" "debian13" {
  node_name    = local.noeud
  datastore_id = "local"
  content_type = "import"
  file_name    = "debian-13-genericcloud-amd64.qcow2"
  url          = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
}

resource "proxmox_download_file" "virtio" {
  node_name    = local.noeud
  datastore_id = "local"
  content_type = "iso"
  file_name    = "virtio-win.iso"
  url          = "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso"
}

resource "proxmox_download_file" "windows" {
  for_each = var.iso_windows

  node_name    = local.noeud
  datastore_id = "local"
  content_type = "iso"
  file_name    = "${each.key}.iso"
  url          = each.value
}
```

L'ISO pfSense est envoyée à la main dans *local → ISO Images* (nom attendu : `pfsense.iso`).

### Machines

| VM | ID | vCPU | RAM | Disques | Réseaux | Création |
|---|---|---|---|---|---|---|
| pfSense | 100 | 2 | 2 Go | 16 Go | `nat` (em0, WAN), `seg_trunk` (em1) | Terraform, installation à la console |
| OVS | 101 | 1 | 1 Go | 8 Go | `nat` (temporaire) + les 7 segments | Terraform, image Debian |
| ADMIN01 | 110 | 2 | 2 Go | 16 Go | `seg_admin`, `nat` (temporaire) | Terraform, image Debian |
| DC01 | 120 | 2 | 4 Go | 40 Go | `seg_dc` | Clone du modèle WS2022 |
| FS01 | 121 | 2 | 4 Go | 40 Go + 40 Go (D:) | `seg_fs` | Clone du modèle WS2022 |
| SIEM01 | 122 | 2 | 8 Go | 40 Go | `seg_siem` | Terraform, image Debian |
| CLIENT01 | 130 | 2 | 6 Go | 64 Go | `seg_cli` | Clone du modèle Win11 |
| BACKUP01 | 140 | 2 | 2 Go | 16 Go + 80 Go | `seg_backup` | Terraform, image Debian |

- **29 Go de RAM au total sur 64** : il reste de la marge pour Proxmox et pour une VM de plus.
- **Disques en `qcow2`** : ils n'occupent que ce qui est écrit (bien moins que les 380 Go annoncés), et les snapshots sont gratuits.
- **Les ID suivent les VLAN** : 11x pour le VLAN 10, 12x pour le 20, 13x pour le 30, 14x pour le 40 ; 10x pour le réseau.
- **15 vCPU pour 8 threads** : sans problème pour un labo, tant que les trois Windows ne font pas leurs mises à jour en même temps.

```hcl
# machines.tf

locals {
  # VM Debian créées depuis l'image cloud : cloud-init pose le nom, l'IP, le compte et la clé SSH
  debian = {
    admin01 = {
      id      = 110
      ram     = 2048
      disque  = 16
      donnees = 0
      reseau = [
        { pont = "seg_admin", ip = "10.50.10.10/24", passerelle = "10.50.10.1" },
        { pont = "nat", ip = "192.168.206.10/24", passerelle = null }, # lien temporaire, sans passerelle
      ]
    }
    siem01 = {
      id      = 122
      ram     = 8192
      disque  = 40
      donnees = 0
      reseau  = [{ pont = "seg_siem", ip = "10.50.20.30/24", passerelle = "10.50.20.1" }]
    }
    backup01 = {
      id      = 140
      ram     = 2048
      disque  = 16
      donnees = 80 # dépôt des sauvegardes
      reseau  = [{ pont = "seg_backup", ip = "10.50.40.10/24", passerelle = "10.50.40.1" }]
    }
  }

  # Cartes de la VM OVS, avec des adresses MAC fixes : elles ne changent plus à la reconstruction
  ovs_cartes = [
    { pont = "nat", mac = "02:50:00:00:01:00" }, # temporaire, pour le premier passage d'ovs.yml
    { pont = "seg_trunk", mac = "02:50:00:00:01:01" },
    { pont = "seg_admin", mac = "02:50:00:00:01:10" },
    { pont = "seg_dc", mac = "02:50:00:00:01:20" },
    { pont = "seg_fs", mac = "02:50:00:00:01:21" },
    { pont = "seg_siem", mac = "02:50:00:00:01:22" },
    { pont = "seg_cli", mac = "02:50:00:00:01:30" },
    { pont = "seg_backup", mac = "02:50:00:00:01:40" },
  ]

  windows = {
    dc01     = { id = 120, modele = 9001, ram = 4096, pont = "seg_dc", donnees = 0 }
    fs01     = { id = 121, modele = 9001, ram = 4096, pont = "seg_fs", donnees = 40 } # D:\Partages
    client01 = { id = 130, modele = 9002, ram = 6144, pont = "seg_cli", donnees = 0 }
  }
}

resource "proxmox_virtual_environment_vm" "debian" {
  for_each = local.debian

  name      = each.key
  vm_id     = each.value.id
  node_name = local.noeud

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = each.value.ram
  }

  disk {
    datastore_id = "local"
    import_from  = proxmox_download_file.debian13.id
    interface    = "scsi0"
    size         = each.value.disque
    file_format  = "qcow2"
  }

  dynamic "disk" {
    for_each = each.value.donnees > 0 ? [each.value.donnees] : []
    content {
      datastore_id = "local"
      interface    = "scsi1"
      size         = disk.value
      file_format  = "qcow2"
    }
  }

  dynamic "network_device" {
    for_each = each.value.reseau
    content {
      bridge = network_device.value.pont
    }
  }

  initialization {
    datastore_id = "local"

    dynamic "ip_config" {
      for_each = each.value.reseau
      content {
        ipv4 {
          address = ip_config.value.ip
          gateway = ip_config.value.passerelle
        }
      }
    }

    dns {
      servers = [each.value.reseau[0].passerelle] # pfSense, dans le VLAN de la machine
    }

    user_account {
      username = var.compte_admin
      keys     = [trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))]
    }
  }

  operating_system {
    type = "l26"
  }

  depends_on = [proxmox_network_linux_bridge.segment, proxmox_sdn_applier.applique]
}

resource "proxmox_virtual_environment_vm" "ovs" {
  name      = "ovs"
  vm_id     = 101
  node_name = local.noeud

  memory {
    dedicated = 1024
  }

  disk {
    datastore_id = "local"
    import_from  = proxmox_download_file.debian13.id
    interface    = "scsi0"
    size         = 8
    file_format  = "qcow2"
  }

  dynamic "network_device" {
    for_each = local.ovs_cartes
    content {
      bridge      = network_device.value.pont
      mac_address = network_device.value.mac
    }
  }

  initialization {
    datastore_id = "local"

    # Seule la carte nat (la première) reçoit une adresse ; ovs.yml crée mgmt
    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      username = var.compte_admin
      keys     = [trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))]
    }
  }

  operating_system {
    type = "l26"
  }

  depends_on = [proxmox_network_linux_bridge.segment, proxmox_sdn_applier.applique]
}

resource "proxmox_virtual_environment_vm" "pfsense" {
  name      = "pfsense"
  vm_id     = 100
  node_name = local.noeud

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
  }

  disk {
    datastore_id = "local"
    interface    = "scsi0"
    size         = 16
    file_format  = "qcow2"
  }

  cdrom {
    file_id = "local:iso/pfsense.iso"
  }

  # Cartes e1000 : pfSense les nomme em0 et em1, comme sur VMware, donc config.xml se restaure tel quel
  network_device {
    bridge = "nat"
    model  = "e1000"
  }

  network_device {
    bridge = "seg_trunk"
    model  = "e1000"
  }

  operating_system {
    type = "other"
  }

  depends_on = [proxmox_network_linux_bridge.segment, proxmox_sdn_applier.applique]
}

resource "proxmox_virtual_environment_vm" "windows" {
  for_each = var.creer_windows ? local.windows : {}

  name      = each.key
  vm_id     = each.value.id
  node_name = local.noeud

  # UEFI, TPM et pilotes viennent du modèle
  clone {
    vm_id = each.value.modele
    full  = true
  }

  memory {
    dedicated = each.value.ram
  }

  dynamic "disk" {
    for_each = each.value.donnees > 0 ? [each.value.donnees] : []
    content {
      datastore_id = "local"
      interface    = "scsi1"
      size         = disk.value
      file_format  = "qcow2"
    }
  }

  network_device {
    bridge = each.value.pont
  }

  depends_on = [proxmox_network_linux_bridge.segment, proxmox_sdn_applier.applique]
}
```

- **Nom et IP des Windows** : le plus simple est de les poser à la première ouverture, depuis la console de Proxmox (trois machines). Pour que Terraform les pose aussi, il faut installer cloudbase-init dans les modèles Packer : le bloc `initialization` fonctionne alors comme pour les VM Debian.
- **pfSense** : le WAN (`em0`) prend une adresse fixe, `192.168.206.2/24`, passerelle `192.168.206.1`. Le DHCP du réseau NAT distribue de `.100` à `.199` : pas de conflit avec ADMIN01 (`.10`) ni pfSense (`.2`).

### Pare-feu de l'hôte

```hcl
# pare-feu.tf
# À appliquer seulement une fois le tunnel testé : une erreur ferme l'accès (secours : mode rescue d'OVH).

resource "proxmox_virtual_environment_cluster_firewall" "hote" {
  enabled      = true
  input_policy = "DROP"
}

# Proxmox ouvre l'interface web et SSH à son « réseau local » (alias local_network), détecté
# automatiquement : chez OVH, c'est le /24 public, partagé avec d'autres clients.
# Redéfinir l'alias le limite au tunnel.
resource "proxmox_virtual_environment_firewall_alias" "local_network" {
  name    = "local_network"
  cidr    = "10.99.0.0/24"
  comment = "Administration par WireGuard uniquement"
}

resource "proxmox_virtual_environment_firewall_rules" "hote" {
  rule {
    type    = "in"
    action  = "ACCEPT"
    proto   = "udp"
    dport   = "51820"
    comment = "WireGuard"
  }

  rule {
    type    = "in"
    action  = "ACCEPT"
    source  = "10.99.0.0/24"
    comment = "Tout ce qui arrive par le tunnel"
  }

  depends_on = [proxmox_virtual_environment_cluster_firewall.hote]
}
```

Ce pare-feu ne protège que l'hôte : les VM n'ont pas le pare-feu de Proxmox activé sur leurs cartes, le filtrage du labo reste celui de pfSense.

## Étape 4 : modèles Windows (`packer/`)

```hcl
# ws2022.pkr.hcl
packer {
  required_plugins {
    proxmox = {
      source  = "github.com/hashicorp/proxmox"
      version = "~> 1.2"
    }
  }
}

variable "jeton_proxmox" {
  type      = string
  sensitive = true
}

variable "mdp_admin" {
  type      = string
  sensitive = true
}

source "proxmox-iso" "ws2022" {
  proxmox_url              = "https://10.99.0.1:8006/api2/json"
  username                 = "root@pam!terraform"
  token                    = var.jeton_proxmox
  insecure_skip_tls_verify = true
  node                     = "pve"

  vm_id         = 9001
  template_name = "modele-ws2022"
  os            = "win11" # type Proxmox « Windows 11/2022/2025 »
  bios          = "ovmf"
  machine       = "q35"
  cores         = 2
  memory        = 4096
  cpu_type      = "x86-64-v2-AES"

  efi_config {
    efi_storage_pool  = "local"
    efi_type          = "4m"
    pre_enrolled_keys = true
  }

  boot_iso {
    iso_file = "local:iso/ws2022.iso"
    unmount  = true
  }

  # Pilotes VirtIO : sans eux, l'installeur ne voit ni le disque ni la carte réseau
  additional_iso_files {
    iso_file = "local:iso/virtio-win.iso"
    unmount  = true
  }

  # Fichier de réponse et script WinRM, gravés sur un petit CD par Packer
  additional_iso_files {
    cd_files         = ["fichiers/ws2022/autounattend.xml", "fichiers/activer-winrm.ps1"]
    iso_storage_pool = "local"
    unmount          = true
  }

  scsi_controller = "virtio-scsi-single"

  disks {
    type         = "scsi"
    disk_size    = "40G"
    storage_pool = "local"
    format       = "qcow2"
  }

  network_adapters {
    bridge = "nat" # DHCP du réseau NAT, joignable depuis le Mac par le tunnel
    model  = "virtio"
  }

  communicator   = "winrm"
  winrm_username = "Administrateur"
  winrm_password = var.mdp_admin
  winrm_timeout  = "2h"
}

build {
  sources = ["source.proxmox-iso.ws2022"]

  # Généraliser : chaque clone aura son propre identifiant Windows
  provisioner "powershell" {
    inline = [
      "& $env:SystemRoot\\System32\\Sysprep\\sysprep.exe /generalize /oobe /quit /mode:vm /unattend:C:\\Windows\\Panther\\mise-en-service.xml",
    ]
  }
}
```

```bash
cd packer
packer init .
packer build ws2022.pkr.hcl   # variables lues dans PKR_VAR_jeton_proxmox et PKR_VAR_mdp_admin
```

- **Le fichier `autounattend.xml`** doit : charger les pilotes VirtIO depuis le CD (`vioscsi`, `NetKVM`), partitionner le disque en UEFI, poser le mot de passe de l'administrateur, installer l'agent invité QEMU (`guest-agent\qemu-ga-x86_64.msi` sur le CD VirtIO : Packer s'en sert pour trouver l'adresse IP de la VM), puis lancer `activer-winrm.ps1`. Le générateur en ligne de Christoph Schneegans (`schneegans.de/windows/unattend-generator`) évite de l'écrire à la main.
- **`mise-en-service.xml`** (copié par `autounattend.xml`) répond aux écrans d'accueil de Windows au premier démarrage de chaque clone : langue, clavier, mot de passe. Sans lui, chaque clone s'arrête sur ces écrans.
- **`win11.pkr.hcl`** est le même fichier avec `vm_id = 9002`, l'ISO `win11.iso`, un disque de 64 Go et une puce TPM :

  ```hcl
  tpm_config {
    tpm_storage_pool = "local"
    tpm_version      = "v2.0"
  }
  ```

  Le processeur du KS-5 est un Intel de 7e génération, plus ancien que ce que Windows 11 demande. Avec le type virtuel `x86-64-v2-AES`, l'installation passe en général ; si elle refuse, ajouter dans `autounattend.xml` les clés `LabConfig` qui sautent la vérification du processeur.
- **Versions d'évaluation** : 180 jours pour Windows Server 2022, 90 jours pour Windows 11 Entreprise. Recréer une VM depuis le modèle repart de zéro.

## Adaptations du dépôt Ansible

- **MAC fixes de la VM OVS** : reporter dans `host_vars/ovs.yml` les adresses de `ovs_cartes`. Elles ne changent plus quand la VM est recréée.
- **Lien temporaire** : même réseau (`192.168.206.0/24`), ADMIN01 toujours en `.10`. Depuis le Mac, il passe par le tunnel WireGuard au lieu de VMnet8 ; la partie WSL de la note (`networkingMode=mirrored`) ne s'applique plus. La boucle `rsync` + `ssh admin01` reste la même, avec `admin01` → `192.168.206.10` dans `~/.ssh/config`.
- **OVS depuis l'image cloud** : l'image Debian configure le réseau avec cloud-init, alors qu'`ovs.yml` écrit `/etc/network/interfaces.d/ovs`. `ovs.yml` doit donc installer `ifupdown` et désactiver la configuration réseau de cloud-init (`/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg` contenant `network: {config: disabled}`) avant d'écrire la sienne. Sinon, installer OVS à la main depuis l'ISO netinst, comme sur VMware.
- **Retrait des cartes temporaires** : supprimer la carte `nat` d'ADMIN01 et d'OVS dans `machines.tf`, puis `terraform apply`.
- **pfSense** : cartes en `e1000`, donc `em0` et `em1` comme avant ; `config.xml` se restaure sans réaffecter les interfaces.

## Limites

- **`terraform apply` dans `1-serveur/` passe une vraie commande**, payée avec le moyen de paiement enregistré chez OVH. `terraform destroy` y est bloqué (`prevent_destroy`) et ne résilierait pas le serveur de toute façon (`keep_service_after_destroy`).
- **Le script de post-installation ne tourne qu'une fois.** Le modifier n'a d'effet qu'en réinstallant le serveur. S'il grossit, le remplacer par un playbook Ansible pour l'hôte.
- **Les snapshots ne sont pas des sauvegardes** : ils sont sur le même disque que les VM. Une copie hors du serveur (Proxmox Backup Server, ou un export vers le Mac) est une autre affaire.
- **Le provider Proxmox renomme ses ressources** (`proxmox_virtual_environment_*` → `proxmox_*`). Les VM restent en `proxmox_virtual_environment_vm` : la nouvelle ressource `proxmox_vm` est marquée expérimentale, à ne pas utiliser.
- **Disque non chiffré** : l'installation d'OVH ne chiffre pas. Pour chiffrer les disques des VM, il faudrait un stockage chiffré à part, déverrouillé en SSH après chaque redémarrage.
