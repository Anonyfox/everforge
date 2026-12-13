(lang dune 3.23)
(using melange 1.0)
(using dune_site 0.1)

(name everforge)
(version 0.1.0)
(generate_opam_files true)
(authors "Anonyfox <max@anonyfox.com>")
(maintainers "Anonyfox <max@anonyfox.com>")
(source (github Anonyfox/everforge))
(license MIT)

(package
 (name everforge)
 (synopsis "World of Warcraft: Forever as a library: game data, formulas, tooltips, character sheets")
 (description
  "Everforge is World of Warcraft: Forever as a pure library: classes, races, every rank of every player spell, talents, the items, sets and enchants that matter, all under Blizzard's own IDs; the game's formulas; tooltip rendering as the client prints it; talent build checks and the character sheet, verified against thousands of real Forever characters. No I/O, no global state. Native OCaml first; Melange builds one self-contained JavaScript bundle for Node and browsers (npm: everforge). Unofficial fan project; game data is Blizzard Entertainment's.")
 (tags (wow warcraft forever theorycraft game-data melange))
 (depends
  (ocaml (>= 5.3))
  (dune (>= 3.23))
  (melange (>= 6.0.0))
  dune-site)
 (sites (share assets)))
