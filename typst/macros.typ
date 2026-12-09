// ==================================================================
// Fonctions partagées par toutes les sections du rapport
//
// Équivalent des macros du préambule LaTeX (latex/rapport_tp_windows.tex).
// Ce fichier est importé par le fichier principal et par chaque section
// (#import "../macros.typ": *) : une section incluse par #include ne voit
// pas les définitions du fichier principal, d'où ce fichier à part.
// ==================================================================


// ------------------------------------------------------------------
// Couleurs
// ------------------------------------------------------------------
// Niveaux de risque (matrice de risques)
#let risque-faible   = rgb("#8BC34A")
#let risque-moyen    = rgb("#FFEB3B")
#let risque-eleve    = rgb("#FF9800")
#let risque-critique = rgb("#F44336")

// Matrice des flux (vue d'ensemble zone par zone)
#let flux-autorise = rgb("#C8E6C9")
#let flux-limite   = rgb("#FFF59D")
#let flux-refuse   = rgb("#FFCDD2")

// Ligne d'en-tête des tableaux, et trait fin entre deux lignes du corps
// (gray!45 en LaTeX)
#let gris-entete = rgb("#E0E0E0")
#let gris-trait  = luma(198)


// ------------------------------------------------------------------
// Tailles de texte (équivalents LaTeX pour un document en 11 pt)
// ------------------------------------------------------------------
#let petit      = 10pt  // \small
#let tres-petit = 9pt   // \footnotesize
#let minuscule  = 8pt   // \scriptsize


// ------------------------------------------------------------------
// Marqueur de contenu à rédiger : #todo[...]
// ------------------------------------------------------------------
#let todo(corps) = text(fill: red, emph[[À compléter : #corps]])


// ------------------------------------------------------------------
// Chemin de partage réseau : #partage("RH") donne \\FS01\RH
// ------------------------------------------------------------------
#let partage(nom) = raw("\\\\FS01\\" + nom)


// ------------------------------------------------------------------
// Renvoi vers une section : #section(<m2-flux>) donne « section 3.6 »
// (\ref en LaTeX ; l'étiquette est posée après le titre : == Titre <m2-flux>)
// ------------------------------------------------------------------
#let section(etiquette) = [section~#ref(etiquette, supplement: none)]


// ------------------------------------------------------------------
// Tableaux (équivalent de xltabular / longtable avec booktabs)
//
// #tableau(
//   (auto, 1fr, 2.8cm),        largeur de chaque colonne :
//                                auto = l ou c, 1fr = L ou C, 2.8cm = P{2.8cm}
//   ([Titre 1], [Titre 2], …),  ligne d'en-tête, mise en gras et sur fond gris
//   centre: (0, 4),            numéros des colonnes centrées (0 = la première)
//   taille: petit,             taille du texte (par défaut : celle du texte courant)
//   marge: 4pt,                espace à gauche et à droite des cellules (\tabcolsep)
//   [a], [b], [c],             puis les cellules, ligne par ligne
// )
//
// Le tableau peut être coupé entre deux pages : l'en-tête est répété en
// haut de chaque page, le trait du bas en bas de chaque page. Un trait fin
// gris sépare les lignes du corps (\sep en LaTeX), sans rien à écrire.
// Dans une cellule, une liste Typst ordinaire (« - … ») remplace
// \puce … \newline.
// ------------------------------------------------------------------
#let tableau(
  colonnes,
  entete,
  centre: (),
  taille: auto,
  marge: 6pt,
  ..cellules,
) = {
  // Texte des cellules aligné à gauche, sans justification
  set par(justify: false)
  set text(size: taille) if taille != auto
  // En-tête en gras (fonctionne aussi pour une cellule fusionnée)
  show table.cell.where(y: 0): set text(weight: "bold")
  table(
    columns: colonnes,
    align: (x, y) => (if x in centre { center } else { left }) + top,
    inset: (x: marge, y: 0.42em),
    fill: (x, y) => if y == 0 { gris-entete },
    // Trait fin gris au-dessus de chaque ligne du corps, sauf la première
    stroke: (x, y) => if y >= 2 { (top: 0.3pt + gris-trait) },
    // Traits noirs du haut, sous l'en-tête et du bas (« + black » est
    // nécessaire : sinon le trait du bas prend le gris des séparateurs)
    table.header(
      table.hline(stroke: 0.08em + black),  // \toprule
      ..entete,
      table.hline(stroke: 0.05em + black),  // \midrule
    ),
    ..cellules,
    table.footer(table.hline(stroke: 0.08em + black)),  // \bottomrule
  )
}


// ------------------------------------------------------------------
// Cellules colorées
// À placer directement parmi les cellules d'un #tableau.
// ------------------------------------------------------------------
// Niveaux de risque : couleur et libellé
#let faible   = table.cell(fill: risque-faible)[Faible]
#let moyen    = table.cell(fill: risque-moyen)[Moyen]
#let eleve    = table.cell(fill: risque-eleve)[Élevé]
#let critique = table.cell(fill: risque-critique)[*Critique*]

// Matrice des flux : #autorise[AD et SMB], #limite[SSH (temporaire)], #refuse
#let autorise(corps) = table.cell(fill: flux-autorise, corps)
#let limite(corps)   = table.cell(fill: flux-limite, corps)
#let refuse          = table.cell(fill: flux-refuse)[Refusé]


// ------------------------------------------------------------------
// Captures d'écran : #capture("m3-01-libvirt-reseaux.png", [Réseaux libvirt])
//
// Affiche typst/captures/<fichier> si son nom figure dans la liste
// ci-dessous, sinon un cadre « à compléter ». Typst ne sait pas tester
// l'existence d'un fichier : ajouter le nom à la liste quand l'image est
// rangée dans typst/captures/. Non flottante : la capture reste à
// l'endroit où elle est citée.
// ------------------------------------------------------------------
#let captures-presentes = (
  // "m3-01-libvirt-reseaux.png",
)

#let capture(fichier, legende) = figure(
  if fichier in captures-presentes {
    image("captures/" + fichier, width: 100%)
  } else {
    rect(width: 90%, height: 2cm, stroke: 0.4pt, align(center + horizon)[
      #todo[capture : #legende] \
      #text(size: tres-petit, raw("captures/" + fichier))
    ])
  },
  caption: legende,
)


// ------------------------------------------------------------------
// Date du jour en français (\today) : « 25 novembre 2026 »
// ------------------------------------------------------------------
#let date-fr(d) = {
  let mois = (
    "janvier", "février", "mars", "avril", "mai", "juin", "juillet",
    "août", "septembre", "octobre", "novembre", "décembre",
  )
  let jour = if d.day() == 1 { [1#super[er]] } else { str(d.day()) }
  [#jour #mois.at(d.month() - 1) #d.year()]
}
