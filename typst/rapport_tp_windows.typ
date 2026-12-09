// ==================================================================
// Rapport de TP : Sécurisation d'une infrastructure Windows
//
// Version Typst du rapport LaTeX (latex/rapport_tp_windows.tex).
// Contenu repris des brouillons (drafts/*.md), qui restent la source de
// vérité ; sections sans brouillon reprises de latex/sections/.
//
// Compilation : cd typst && typst compile rapport_tp_windows.typ
// Fonctions partagées (tableaux, niveaux de risque, captures…) : macros.typ
// ==================================================================
#import "macros.typ": *


// ------------------------------------------------------------------
// Mise en page générale
// ------------------------------------------------------------------
#set document(
  title: "Sécurisation d'une infrastructure Windows",
  author: "Maxime Deveaux",
)

// A4, marges de 2,5 cm ; en-tête et pied de page comme fancyhdr
#set page(
  paper: "a4",
  margin: 2.5cm,
  header: {
    set text(size: tres-petit)
    [IRIS -- Administration serveur Windows #h(1fr)
     Sécurisation d'une infrastructure Windows]
    v(-0.6em)
    line(length: 100%, stroke: 0.4pt)
  },
  footer: context align(center, counter(page).display()),
)

// Police : New Computer Modern, très proche de Latin Modern (LaTeX)
#set text(lang: "fr", region: "FR", font: "New Computer Modern", size: 11pt)

// Paragraphes justifiés, sans alinéa, séparés par un blanc (parskip)
#set par(justify: true, leading: 0.55em, spacing: 1.1em, first-line-indent: 0pt)

// Listes : puces •, – puis ∗, comme itemize
#set list(marker: ([•], [–], [∗]), indent: 0.8em)
#set enum(indent: 0.8em)

// Ponctuation française : rien à régler. Les règles Unicode de coupure de
// ligne, que Typst applique, interdisent déjà de couper avant « : ; ! ? »
// et à l'intérieur des guillemets.

// Code : en noir, sans coloration ni fond, comme verbatim. Blocs en 8 pt :
// DejaVu Sans Mono y a la largeur de Latin Modern Mono en \footnotesize
// (93 caractères par ligne au plus).
#set raw(theme: none)
#show raw.where(block: true): set text(size: minuscule)
#show raw.where(block: true): set par(justify: false)

// Figures et captures : « Fig. 1 – Légende », comme en LaTeX
#set figure(supplement: [Fig.])
#set figure.caption(separator: [ -- ])


// ------------------------------------------------------------------
// Titres
// ------------------------------------------------------------------
// Niveau 1 = \section, niveau 2 = \subsection (numérotés) ;
// niveau 3 = \paragraph (en gras, sans numéro, absent du sommaire).
#set heading(numbering: (..n) => if n.pos().len() <= 2 {
  numbering("1.1", ..n)
})

#show heading: it => {
  let taille = (14.4pt, 12pt, 11pt).at(calc.min(it.level, 3) - 1)
  let avant  = (1.8em, 1.5em, 1.1em).at(calc.min(it.level, 3) - 1)
  set text(size: taille, weight: "bold")
  set par(justify: false)
  block(above: avant, below: 0.9em, sticky: true, {
    if it.level <= 2 and it.numbering != none {
      context counter(heading).display(it.numbering)
      h(0.9em)
    }
    it.body
  })
}

// Sommaire : les sections en gras, sans points de conduite
#show outline.entry.where(level: 1): it => block(above: 1.1em, strong(
  link(it.element.location(), it.indented(it.prefix(), {
    it.body()
    h(1fr)
    it.page()
  })),
))


// ------------------------------------------------------------------
// Page de titre
// ------------------------------------------------------------------
#page(header: none, footer: none, align(center)[
  #set par(justify: false)
  #text(size: 14.4pt, weight: "bold")[IRIS -- École supérieure d'informatique]
  #v(1cm)
  #text(size: 12pt)[Module : Administration serveur Windows]
  #v(3cm)
  #text(size: 24.88pt, weight: "bold")[Sécurisation d'une infrastructure Windows]
  #v(0.5cm)
  #text(size: 14.4pt)[TP fil rouge -- Mise en situation professionnelle]
  #v(1fr)
  #grid(
    columns: 2,
    column-gutter: 0.6em,
    row-gutter: 0.6em,
    align: (right, left),
    [*Étudiant :*], [Maxime Deveaux],
    [*Formateur :*], [Cogoulane Bala],
    [*Date :*], date-fr(datetime.today()),
  )
])
#counter(page).update(1)


// ------------------------------------------------------------------
// Sommaire, puis sections
// ------------------------------------------------------------------
#outline(depth: 2)
#pagebreak()

#include "sections/contexte.typ"
#include "sections/mission1.typ"
#include "sections/mission2.typ"
#include "sections/mission3.typ"
#include "sections/mission4.typ"
#include "sections/mission5.typ"
#include "sections/mission6.typ"
#include "sections/mission7.typ"
#include "sections/mission8.typ"

// Annexes : numérotées A, B… (\appendix)
#counter(heading).update(0)
#set heading(numbering: (..n) => if n.pos().len() <= 2 {
  numbering("A.1", ..n)
})
#include "sections/annexes.typ"
