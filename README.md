# TP — Sécurisation d'une infrastructure Windows

Rapport du TP fil rouge du module **Administration serveur Windows** (IRIS, formateur : Cogoulane Bala).

L'objectif est de concevoir, déployer, sécuriser, tester et documenter une infrastructure Windows virtualisée (Active Directory, serveur de fichiers, poste client) derrière un pare-feu pfSense, pour une entreprise fictive : **Vino Veritas**, négociant en vins à Bordeaux.

## Contenu du dossier

```
SIWProject/
├── TP_Administration_Serveur_Windows.pdf   énoncé du TP (aussi en .docx)
├── README.md                               ce fichier
├── CLAUDE.md                               instructions pour l'assistant Claude
├── drafts/                                 brouillons (Markdown, à lire dans Obsidian)
│   ├── Contexte - Brouillon.md
│   ├── Mission 1 - Brouillon.md
│   └── Mission 2 - Brouillon.md
├── latex/                                  rapport final
│   ├── rapport_tp_windows.tex              document principal (préambule, page de titre)
│   ├── rapport_tp_windows.pdf              rapport compilé
│   └── sections/                           une section par fichier
│       ├── contexte.tex
│       ├── mission1.tex … mission8.tex
│       └── annexes.tex
└── .claude/skills/drafts-to-latex/         skill qui reporte les brouillons dans le LaTeX
```

## Comment on travaille

1. **On réfléchit dans les brouillons** (`drafts/`). C'est là qu'on écrit le fond : tableaux, justifications, questions ouvertes. Ils se lisent bien dans Obsidian (tableaux, cases à cocher, schémas Mermaid).
2. **On reporte dans le LaTeX** une fois le brouillon stable, en demandant à Claude de mettre à jour le rapport (skill `drafts-to-latex`, ou commande `/drafts-to-latex`). Le skill garde un code LaTeX lisible et signale les modifications faites directement dans le `.tex`.
3. **On compile** le rapport.

Les brouillons font foi : si le LaTeX et un brouillon ne disent pas la même chose, c'est le brouillon qu'il faut corriger en premier.

## Compiler le rapport

Avec [Tectonic](https://tectonic-typesetting.github.io/) (télécharge automatiquement les paquets manquants) :

```bash
cd latex && tectonic rapport_tp_windows.tex
```

Le PDF est produit dans `latex/rapport_tp_windows.pdf`. Le rapport utilise XeLaTeX (`fontspec`, `polyglossia`) : `pdflatex` ne fonctionnera pas.

## Écrire dans le LaTeX

Quelques macros, définies dans `latex/rapport_tp_windows.tex`, simplifient l'écriture :

| Macro | Effet |
|---|---|
| `\todo{texte}` | Affiche « [À compléter : texte] » en rouge |
| `\faible`, `\moyen`, `\eleve`, `\critique` | Case de tableau colorée avec le niveau de risque |
| `\partage{RH}` | Chemin réseau `\\FS\RH` |
| `\puce` | Puce dans une cellule de tableau |
| `\sep` | Trait fin gris entre deux lignes d'un tableau |
| Colonnes `L`, `C`, `P{3cm}` | Colonne flexible à gauche, flexible centrée, fixe à gauche |

Le détail des conventions (tableaux, commentaires, découpage des lignes) est dans [le skill](.claude/skills/drafts-to-latex/SKILL.md).

## Identifiants utilisés dans le rapport

Les éléments sont numérotés une fois et cités partout ailleurs avec le même numéro :

| Préfixe | Signification | Défini dans |
|---|---|---|
| A1, A2… | Actifs (serveurs, comptes, sauvegardes…) | Mission 1 |
| D1, D2… | Données (dossiers RH, fichier clients…) | Mission 1 |
| M1, M2… | Menaces (ransomware, vol d'identifiants…) | Mission 1 |
| R1, R2… | Risques, notés en vraisemblance × impact | Mission 1 |
| F1… / X1… | Flux réseau autorisés / refusés | Mission 2 |

## Avancement

| Partie | Brouillon | LaTeX |
|---|---|---|
| Contexte | Fait | Fait, synchronisé avec le brouillon |
| Mission 1 — Analyse des risques | Fait | Fait, synchronisé avec le brouillon |
| Mission 2 — Architecture | Fait | Fait, synchronisé avec le brouillon (schéma TikZ) |
| Missions 3 à 8 | À faire | Squelette vide |

## Questions encore ouvertes

- Plage IP du réseau de l'école (pour éviter un chevauchement avec `10.50.0.0/16`).
- Édition de VMware utilisée (Workstation, Fusion ou ESXi).
- Solution MFA envisageable dans le TP.
- Emplacement de la copie hors ligne des sauvegardes.
