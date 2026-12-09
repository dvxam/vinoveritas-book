# Instructions pour Claude — TP « Sécurisation d'une infrastructure Windows »

Rapport de TP (IRIS, module Administration serveur Windows), rédigé **seul**, **en français**. L'énoncé est `TP_Administration_Serveur_Windows.pdf` (même contenu en `.docx`, lisible avec `textutil -convert txt -stdout`).

## Organisation

| Emplacement | Contenu | Règle |
|---|---|---|
| `TP_Administration_Serveur_Windows.*` | Énoncé | Ne jamais modifier |
| `drafts/` | Brouillons Markdown (Obsidian) : `Contexte - Brouillon.md`, `Mission N - Brouillon.md` | **Source de vérité du contenu** |
| `latex/rapport_tp_windows.tex` | Préambule, macros, page de titre, `\input` des sections | Nouvelles macros ici, commentées |
| `latex/sections/*.tex` | Une section par fichier (`contexte`, `mission1` à `mission8`, `annexes`) | Générées depuis les brouillons |
| `typst/` | Version Typst du rapport : `rapport_tp_windows.typ` (mise en page), `macros.typ` (fonctions commentées), `sections/*.typ`, `captures/` | Générée depuis les brouillons, comme le LaTeX ; compiler avec `cd typst && typst compile rapport_tp_windows.typ` |
| `versions/` | Anciennes versions des brouillons (`version 0` : avant l'envoi au prof) | Archive, ne pas modifier |
| `notes/` | Notes de travail (décisions, pistes), pas du contenu de rapport | Jamais reportées dans le LaTeX |
| `.claude/skills/drafts-to-latex/` | Skill de report brouillon → LaTeX | Contient les conventions LaTeX détaillées |
| `~/Code/vinoveritas-lab` | Dépôt du labo (hors iCloud) : OpenTofu (`1-server/`, `2-lab/`), Ansible (`ansible/`), journal `NOTES.md`, adresses `NETWORK.md` | Décisions dans `notes/Automatisation Ansible.md` ; Ansible lancé depuis ADMIN01 (Windows), le Mac ou le serveur |

Seuls l'énoncé, `README.md` et ce fichier restent à la racine.

## Façon de travailler

1. **Le fond se travaille d'abord dans les brouillons.** Toute correction de contenu (risque, note, flux, mesure) se fait dans `drafts/`, puis est reportée dans le LaTeX.
2. **Report vers le LaTeX : utiliser le skill `drafts-to-latex`.** Ne pas modifier une section `.tex` à la main sans mettre le brouillon à jour.
   - **Les citations des brouillons (lignes qui commencent par `> `) ne vont jamais dans le LaTeX** : ce sont des notes de travail. Seul le texte normal est reporté.
3. **Cohérence entre missions** : les identifiants sont partagés et stables. Quand un élément change dans une mission, vérifier les autres brouillons et la section Contexte, et signaler les incohérences.
4. **Le LaTeX n'est modifié et compilé que lorsque l'utilisateur lance le skill `drafts-to-latex`.** En dehors de ce moment, ne pas toucher aux `.tex` ni lancer `tectonic` : modifier les brouillons, et signaler ce qui sera à reporter au prochain lancement du skill. Pendant le skill, compiler avec `cd latex && tectonic rapport_tp_windows.tex` et viser zéro erreur et zéro avertissement `Overfull` / `Underfull`.
5. **Ne rien inventer** de factuel sur l'environnement réel de l'utilisateur (plage IP de l'école, réglages du serveur OVH…) : poser la question, ou laisser un `\todo{}` / une case « À vérifier ».

## Identifiants (ne pas renuméroter sans tout mettre à jour)

| Préfixe | Signification | Défini dans |
|---|---|---|
| `A1`… | Actifs | Mission 1 |
| `D1`… | Données | Mission 1 |
| `M1`… | Menaces (M1–M6 imposées par le sujet, M7 à M10 ajoutées) | Mission 1 |
| `R1`… | Risques (matrice V × I) | Mission 1 |
| `F1`… / `X1`… | Flux autorisés / refusés | Mission 2 |

## Contexte fictif retenu (résumé)

- **Vino Veritas**, négociant en vins à Bordeaux, 30 collaborateurs, site unique (bureaux + chai). Services : Direction, RH, Comptabilité, Informatique, Commercial, Logistique.
- Enjeux : disponibilité en **novembre-décembre**, confidentialité du **fichier clients / tarifs** et des **données RH**, intégrité face à la **fraude au RIB**.
- Point de départ : un **audit défavorable** (comptes partagés, utilisateurs admins, NAS ouvert à tous, sauvegarde USB jamais testée).
- Hors périmètre : VPN des commerciaux itinérants (phase 2).
- Domaine AD `vinoveritas.local` ; adressage `10.50.0.0/16` ; VLAN 10 ADMIN, 20 SERVEURS, 30 POSTES, 40 SAUVEGARDE.
- Machines : pfSense ; DC01, FS01 (Windows Server 2022) et CLIENT01 (Windows 11), imposés par le sujet ; ADMIN01, BACKUP01, SIEM01 (Wazuh) et la VM Open vSwitch sous **Debian 13**, hors domaine.

## Points de vigilance

- **Debian partout où le sujet n'impose pas Windows** (le sujet impose Windows seulement pour l'AD, le serveur de fichiers et le poste client). Les consoles AD et GPO s'utilisent en RDP sur DC01 depuis ADMIN01.
- **Noms de machines explicites** (ADMIN01, BACKUP01, pas d'abréviations comme ADM ou BKP).
- **La maquette tourne sur un serveur KVM/libvirt chez OVH, pas sous VMware** : les brouillons décrivent ce labo réel (dépôt `~/Code/vinoveritas-lab`, réseaux libvirt isolés à la place des LAN Segments). Le sujet parle de VMware : la mission 2 (section 3) explique l'équivalence.
- **L'hyperviseur (le serveur KVM) est la maquette du TP, pas un actif** de l'entreprise : ne pas l'inventorier ni raisonner sur des risques propres à la VM (copie d'un disque `.qcow2`…). Open vSwitch, lui, représente un vrai commutateur et reste un actif.
- Les notes de risque décrivent la **situation constatée par l'audit**, avant traitement.
- Consigne du sujet : chaque mesure est justifiée par un risque et **doit être testée** ; une mesure non réalisable est expliquée avec une compensation.
- Le dossier est dans iCloud et ouvert dans Obsidian : l'utilisateur modifie souvent les fichiers en parallèle. Relire un fichier avant de le réécrire.
