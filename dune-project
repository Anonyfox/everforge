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
 (synopsis "World of Warcraft: Forever as a library: game data, rules, tooltips and character sheets")
 (description
  "everforge is World of Warcraft: Forever as a pure library, the shared foundation for sims, talent calculators, character planners, guide sites and bots. Classes, races, every rank of every player spell, talents and curated items, sets and enchants under Blizzard's own IDs; the game's formulas; tooltips rendered as the client prints them; talent build checks and the character sheet. Read from the official client and checked against thousands of real Forever characters. No I/O, no global state. Native OCaml first; Melange compiles the same code to one typed JavaScript bundle for Node and browsers (npm: everforge). The game's icons and art ship with it (library everforge.assets). Unofficial fan project; game data and art are Blizzard Entertainment's.")
 (tags (wow world-of-warcraft warcraft wow-forever theorycraft simulation talents tooltips game-data melange))
 (depends
  (ocaml (>= 5.3))
  (dune (>= 3.23))
  (melange (>= 6.0.0))
  dune-site)
 (sites (share assets)))
