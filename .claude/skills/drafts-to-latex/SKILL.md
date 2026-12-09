---
name: drafts-to-latex
description: Met à jour le rapport LaTeX du TP (latex/sections/*.tex) à partir des brouillons Markdown (drafts/*.md), en gardant un code LaTeX lisible. À utiliser quand l'utilisateur demande de reporter, synchroniser ou mettre à jour le LaTeX depuis un ou plusieurs brouillons (« mets le brouillon dans le LaTeX », « mets à jour la mission 2 », « synchronise le rapport »). Argument optionnel : le nom d'un brouillon ou d'une mission ; sans argument, traiter tous les brouillons.
---

# Brouillons → LaTeX

Les **brouillons Markdown sont la source de vérité du contenu**. Le LaTeX en est la mise en forme pour le rendu. Ce skill reporte le contenu d'un brouillon dans la section LaTeX correspondante, sans rien inventer.

Ce skill est le **seul moment** où le LaTeX est modifié et compilé. Hors de son lancement par l'utilisateur, on ne touche pas aux `.tex` et on ne lance pas `tectonic`.

## Organisation du projet

```
SIWProject/
├── TP_Administration_Serveur_Windows.pdf   énoncé (ne pas toucher)
├── drafts/
│   ├── Contexte - Brouillon.md
│   ├── Mission N - Brouillon.md
│   └── ...
└── latex/
    ├── rapport_tp_windows.tex   préambule, page de titre, \input des sections
    └── sections/
        ├── contexte.tex
        ├── missionN.tex
        └── annexes.tex
```

Correspondance : `drafts/Contexte - Brouillon.md` → `latex/sections/contexte.tex`, `drafts/Mission N - Brouillon.md` → `latex/sections/missionN.tex`. Un brouillon sans section correspondante : demander où le mettre.

## Procédure

1. **Renuméroter les brouillons concernés, avant toute conversion.** L'utilisateur supprime souvent des parties de ses brouillons, ce qui laisse des trous ou des doublons dans la numérotation. Relire chaque brouillon à convertir, puis remettre en ordre continu, dans le brouillon lui-même :
   - les titres de sections (`## 0.`, `## 1.`…) et de sous-sections (`### 4.1`, `### 4.2`…), en suivant le numéro de leur section ;
   - les listes numérotées (`1.`, `2.`…) ;
   - les emplacements de capture (`📷 Capture N.M`), avec le nom de fichier associé (`mN-MM-…png`), la liste « Captures à faire » en fin de brouillon et les fichiers déjà présents dans `latex/captures/` (les renommer de la même façon) ;
   - les renvois internes au brouillon (« voir section 4 », « tests T5 à T12 »…), mis à jour avec les nouveaux numéros.

   Les **identifiants partagés** (A*, D*, M*, R*, F*, X*, T*) ne se renumérotent pas à ce moment-là : un trou (par exemple R9 puis R11) est signalé à l'utilisateur, avec la liste des autres brouillons qui citent ces numéros, et renuméroté seulement s'il le demande, dans tous les brouillons à la fois (voir `CLAUDE.md`).

   Dire à l'utilisateur ce qui a été renuméroté avant de passer à la suite.
2. **Lire** le brouillon, la section `.tex` cible et le préambule de `latex/rapport_tp_windows.tex` (pour connaître les macros disponibles).
3. **Repérer les modifications faites à la main dans le `.tex`** qui ne sont pas dans le brouillon (texte reformulé, phrase supprimée, coquille corrigée). Ne pas les écraser en silence : les reporter aussi dans le brouillon si elles sont claires, sinon demander à l'utilisateur laquelle des deux versions garder.
4. **Réécrire la section** en suivant les conventions ci-dessous.
5. **Vérifier la cohérence** des identifiants (A*, D*, M*, R*, F*, X*) avec les autres brouillons : un risque cité en mission 2 doit exister en mission 1 avec le même numéro. Signaler toute incohérence plutôt que de la corriger sans le dire.
6. **Compiler** depuis `latex/` : `tectonic rapport_tp_windows.tex`. Corriger toute erreur et tout avertissement `Overfull` / `Underfull` (élargir ou rétrécir une colonne, passer une colonne en `P{}`, mettre le tableau en `\small`). Recompiler jusqu'à zéro avertissement.
7. **Résumer** à l'utilisateur ce qui a changé dans le rendu, les `\todo` restants et les points non vérifiés (le rendu visuel du PDF n'est pas contrôlé automatiquement).

## Ce qui ne passe pas dans le LaTeX

- **Toute citation, c'est-à-dire toute ligne qui commence par `> `, n'est jamais reportée dans le LaTeX**, quel que soit son contenu (note pour l'auteur, rappel, remarque, précision). Les citations sont réservées aux notes de travail. Pour qu'une phrase apparaisse dans le rapport, elle doit être écrite en texte normal dans le brouillon.
- Les liens Obsidian `[[...]]`.
- La liste « À vérifier / questions ouvertes » : la mettre en **commentaire LaTeX** en tête du fichier. Une question qui bloque un fait affiché dans le rapport devient un `\todo{...}` à l'endroit concerné.
- Un rappel du contexte en début de mission : le remplacer par une phrase de renvoi à la section Contexte si nécessaire, sans le recopier.

## Conventions LaTeX (lisibilité du source)

**Structure du fichier**
- En tête, un bloc de commentaire : titre de la section, source (`drafts/Mission N - Brouillon.md`), questions ouvertes.
- Chaque `\subsection` est précédée et suivie d'une ligne de tirets en commentaire :
  ```latex
  % ------------------------------------------------------------------
  \subsection{Inventaire des actifs}
  % ------------------------------------------------------------------
  ```
- Deux lignes vides entre les sous-sections, une ligne vide entre les paragraphes.
- Lignes de texte coupées vers 75 caractères ; les `\item` longs sont indentés sous leur premier mot.

**Correspondances Markdown → LaTeX**

| Markdown | LaTeX |
|---|---|
| `## Titre` / `### Titre` | `\subsection{}` / `\paragraph{}` |
| `**gras**`, `*italique*` | `\textbf{}`, `\emph{}` |
| `` `code` `` | `\texttt{}` |
| `\\FS\RH` | `\partage{RH}` |
| liste `-` / `1.` | `itemize` / `enumerate` avec `[nosep]` |
| `→` | `$\rightarrow$` |
| `×` dans une formule | `$\times$` |
| `≥`, `≤` | `$\geq$`, `$\leq$` ou en toutes lettres |
| `%` | `\%` (avec `100\,\%`) |
| `2ᵉ`, `3ᵉ` | `2\textsuperscript{e}` |
| guillemets « » | conservés tels quels |
| bloc ```` ```bash ```` | environnement `verbatim` (ou `\texttt` pour une ligne) |
| schéma ```` ```mermaid ```` | figure TikZ (`\usepackage{tikz}` à ajouter au préambule si absent) ; à défaut, `\todo{schéma}` |
| emojis 🟥🟧🟨🟩 (cartographie) | `\cellcolor{risqueCritique}` / `risqueEleve` / `risqueMoyen` / `risqueFaible` |
| ✅ / ❌ / ⚠️ dans une matrice | « Autorisé » / « Refusé » / « Limité », ou cellules colorées |
| `**📷 Capture N.M — Titre** (\`fichier.png\`)` | `\capture{fichier.png}{Titre}` (macro du préambule, non flottante : l'image `latex/captures/fichier.png` si elle existe, sinon un cadre « à compléter »). La citation « À montrer » qui suit n'est pas reportée |

**Tableaux**
- Toujours `booktabs` : `\toprule`, `\midrule`, `\bottomrule`, ligne d'en-tête en `\rowcolor{entete}` avec des `\textbf{}`.
- Entre deux lignes du corps : `\sep` (trait fin gris), sur sa propre ligne après le `\\`. Pas de `\sep` après la dernière ligne (avant `\bottomrule`). Exception : la grille de cartographie, qui garde ses `\cline`.
- Placer `\renewcommand{\arraystretch}{1.3}` dans le groupe du tableau.
- **Tous les tableaux peuvent être coupés entre deux pages** (pas de `tabularx` ni d'environnement `center`, qui laissent des trous en bas de page) :
  - colonnes flexibles `L` (gauche) ou `C` (centrée) : `xltabular` de largeur `\textwidth` ;
  - colonnes de largeur fixe uniquement : `longtable` ;
  - dans les deux cas : tableau entouré d'accolades `{ ... }` pour limiter la portée de `\small`, `\tabcolsep` et `\arraystretch`, en-tête suivi de `\endhead`, puis `\bottomrule` et `\endfoot` (pas de `\bottomrule` en fin de corps).
- Colonne de largeur fixe : `P{3cm}` (alignée à gauche), jamais `p{}` seul.
- Tableau dense : `\small` et `\setlength{\tabcolsep}{4pt}`.
- Un commentaire au-dessus du tableau liste ses colonnes quand il en a plus de cinq.
- Tableau court : aligner les `&` en colonnes dans le source.
- Ligne longue : une cellule par ligne de source, les suites indentées :
  ```latex
  R2  & M3    & A1, A2 & Rebond d'un poste compromis vers les serveurs
                         (utilisateurs admins, SMB/RDP ouverts)
      & 3 & 4 & 12 & \critique \\
  ```
- Liste dans une cellule : une mesure par ligne de source, `\puce ... \newline`, et un `\sep` entre deux blocs d'une `longtable`.
- Niveau de risque : macros `\faible`, `\moyen`, `\eleve`, `\critique` (couleur + libellé), jamais `\cellcolor` à la main dans la matrice de risques.

**Macros du préambule** (`latex/rapport_tp_windows.tex`)
- `\todo{...}` : contenu à compléter, affiché en rouge.
- `\capture{fichier.png}{Légende}` : capture d'écran rangée dans `latex/captures/`, ou cadre « à compléter » tant qu'elle manque.
- `\partage{Nom}` : chemin `\\FS\Nom`.
- `\puce` : puce dans une cellule.
- `\sep` : trait fin gris entre deux lignes d'un tableau.
- `\faible`, `\moyen`, `\eleve`, `\critique` : niveaux de risque.
- Types de colonnes `L`, `C`, `P{}`.
- Toute nouvelle macro ou tout nouveau paquet va dans le préambule, dans la rubrique adaptée, avec un commentaire d'une ligne qui dit à quoi elle sert.

## Règles de fond

- Ne rien inventer : si le brouillon a un trou, mettre un `\todo{}`, pas un contenu imaginé.
- Garder les identifiants (A1, R3, F7…) et les valeurs exactement comme dans le brouillon.
- Rédaction en français, avec des phrases complètes dans le texte courant.
- Ne pas modifier l'énoncé ni les autres sections que celle demandée, sauf le préambule si une macro manque.
