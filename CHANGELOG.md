# Changelog

Versions follow semver. Each release names the client build its data comes from; a new build
is at least a minor version.

## 0.1.0 (unreleased): client build wowf 1.60.1.71346

The first release of everforge, World of Warcraft: Forever as a library, on npm and opam.

- **Data** under Blizzard's IDs, from the pinned client build and its hotfixes: 9 classes, 10
  races, 4,665 spells, 1,333 ability families with learn levels and availability evidence, 467
  talent nodes in 9 trees, 69 curated items, 3 sets, 333 enchants, 26 creature families,
  7 demons, 21 Legacy perks.
- **Rules:** attributes and base stats (measured from real Forever characters), armor, attack
  tables, resistances, threat, regeneration and rage, spell scaling and downranking, item stats,
  armor and weapon damage, movement; 245 server facts the client lacks, each with its source.
- **Tooltips** as the client prints them, with numbers for any inputs or as formulas.
- **Players:** talent builds with build codes, loadouts, the character sheet with trained
  skills, 101 reference presets of typical real characters, tooltips per character.
- **OCaml:** the opam package is native only and needs no Melange; it runs on every 64-bit
  platform OCaml does.
- **JavaScript:** one self-contained bundle per format (ESM, CommonJS, global) with
  hand-written types; results identical to native OCaml.
- **Images in the same package:** 1,090 images extracted from the client as lossless WebP:
  every icon the data references, class and race portraits, faction emblems, talent tab
  backgrounds and icons, role, school and resistance icons (`Art` in OCaml). JavaScript gets
  `assetUrl` (jsDelivr by default, or your own base), `everforge/assets/*` for bundlers,
  `everforge/node` and `npx everforge copy-assets`; OCaml gets the library `everforge.assets`.
