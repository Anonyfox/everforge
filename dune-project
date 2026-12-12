(lang dune 3.23)
(using melange 1.0)

(name everforge)
(version 0.0.0)
(generate_opam_files true)
(authors "Anonyfox <max@anonyfox.com>")
(maintainers "Anonyfox <max@anonyfox.com>")
(source (github Anonyfox/everforge))
(license MIT)

(package
 (name everforge)
 (synopsis "World of Warcraft: Forever game data, rules and combat simulation")
 (description
  "Everforge is a pure computational library for World of Warcraft: Forever: classes, races, spells with all ranks, talents, items and their modifiers under Blizzard's own IDs, the game's formulas, tooltip rendering, an analytic evaluator and an event-driven combat simulator. Native OCaml first; Melange builds one self-contained JavaScript bundle for Node and browsers.")
 (tags (wow warcraft forever simulation theorycraft melange))
 (depends
  (ocaml (>= 5.3))
  (dune (>= 3.23))
  (melange (>= 6.0.0))))
