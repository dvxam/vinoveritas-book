# Cartographie des flux

Vue d'ensemble des flux de la mission 2. La source reste la matrice de [[Mission 2 - Brouillon]] (section 6) : en cas de changement, mettre à jour les deux.

SIEM01 est dans la zone SERVEURS : les journaux de DC01 et FS01 lui arrivent dans le même VLAN, sans passer par pfSense.

Légende : ✅ ouvert en permanence · ⏱️ temporaire (règle désactivée par défaut, activée le temps d'une intervention) · ❌ fermé.

## Flux ouverts

```mermaid
flowchart LR
    NET(["Internet / réseau école"])
    PF{{"pfSense"}}
    subgraph ADMIN["VLAN 10 · ADMIN"]
        ADM01["ADMIN01"]
        OVS["OVS"]
    end
    subgraph SERVEURS["VLAN 20 · SERVEURS"]
        DC01["DC01"]
        FS01["FS01"]
        SIEM01["SIEM01"]
    end
    subgraph POSTES["VLAN 30 · POSTES"]
        CLI01["CLIENT01"]
    end
    subgraph SAUVEGARDE["VLAN 40 · SAUVEGARDE"]
        BKP01["BACKUP01"]
    end

    CLI01 -->|"F1–F6 AD, DNS, NTP"| DC01
    CLI01 -->|"F7 SMB"| FS01
    CLI01 -->|"F8 web"| NET
    CLI01 -->|"F16 DHCP"| PF
    DC01 -->|"F9 DNS, NTP"| PF
    SERVEURS -->|"F10 443, mises à jour"| NET
    ADM01 -->|"F11–F12 RDP, WinRM, DNS"| SERVEURS
    ADM01 -->|"F13 HTTPS, SSH"| PF
    ADM01 -->|"F14 SSH"| OVS
    ADMIN -->|"F18 443, mises à jour"| NET
    BKP01 -->|"F15 SMB, pull"| SERVEURS
    BKP01 -->|"F17 443, miroirs Debian"| NET
    BKP01 -->|"F19 DNS"| PF
    OVS -->|"F19 DNS"| PF
    PF -->|"F20 443, DNS, NTP"| NET
    CLI01 -->|"F23 agent"| SIEM01
    BKP01 -->|"F24 agent"| SIEM01
    ADMIN -->|"F25 console, SSH, agent"| SIEM01
    PF -->|"F26 syslog"| SIEM01
    ADM01 -.->|"F21 WinRM ⏱️"| CLI01
    ADM01 -.->|"F22 SSH ⏱️"| BKP01

    linkStyle 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18 stroke:#2e7d32,stroke-width:2px
    linkStyle 19,20 stroke:#ef6c00,stroke-width:2px
```

## Flux fermés

```mermaid
flowchart LR
    NET(["Internet / réseau école"])
    PF{{"pfSense"}}
    subgraph ADMIN["VLAN 10 · ADMIN"]
        ADM01["ADMIN01"]
    end
    subgraph SERVEURS["VLAN 20 · SERVEURS"]
        DC01["DC01"]
        FS01["FS01"]
        SIEM01["SIEM01"]
    end
    subgraph POSTES["VLAN 30 · POSTES"]
        CLI01["CLIENT01"]
    end
    subgraph SAUVEGARDE["VLAN 40 · SAUVEGARDE"]
        BKP01["BACKUP01"]
    end

    NET --x|"X1–X2 aucune entrée, pas d'admin du pare-feu"| PF
    CLI01 --x|"X3 RDP, WinRM"| SERVEURS
    POSTES --x|"X4 tout"| ADMIN
    CLI01 --x|"X5 DNS externe"| NET
    SERVEURS --x|"X6 tout sauf 443"| NET
    SERVEURS --x|"X8 tout"| POSTES
    POSTES --x|"X7 tout"| SAUVEGARDE
    SERVEURS --x|"X7 tout"| SAUVEGARDE

    linkStyle default stroke:#c62828,stroke-width:2px
```

## Zone par zone

Ligne = source, colonne = destination.

| Source \ Destination | Internet | POSTES | SERVEURS | ADMIN | SAUVEGARDE |
|---|---|---|---|---|---|
| **Internet** | — | ❌ X1 | ❌ X1 | ❌ X1 | ❌ X1 |
| **POSTES** | ✅ web (F8), ❌ DNS (X5) | — | ✅ AD, SMB (F1–F7), agent SIEM (F23), ❌ RDP, WinRM (X3) | ❌ X4 | ❌ X7 |
| **SERVEURS** | ✅ 443 (F10), ❌ le reste (X6) | ❌ X8 | — | ❌ | ❌ X7 |
| **ADMIN** | ✅ 443 (F18), ⏱️ GitHub | ⏱️ WinRM (F21) | ✅ RDP, WinRM, DNS (F11–F12), SIEM01 (F25) | — | ⏱️ SSH (F22) |
| **SAUVEGARDE** | ✅ 443 (F17) | ❌ | ✅ SMB, pull (F15), agent SIEM (F24) | ❌ | — |

## En résumé

- **Ouverts en permanence** : F1 à F20, F23 à F26 (SIEM01).
- **Temporaires** : F21 (ADMIN → POSTES), F22 (ADMIN01 → BACKUP01) et la récupération des scripts sur GitHub (dans F18).
- **Fermés explicitement** : X1 à X8, à tester en mission 3.
- **Tout le reste** est refusé par défaut et journalisé par pfSense.
