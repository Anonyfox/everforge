# Changelog

Versions follow semver. Each release names the client build its data comes from; a new build
is at least a minor version.

## Unreleased

- Cooldowns: `Spell.cooldown_ms` (new) and JavaScript's `cooldownMs` are the longer of a spell's own
  cooldown and its category's, so Vanish, the Shocks, the Hunter's traps and every other spell that
  keeps it on the category no longer show 0.
- Texts changed by hotfixes: the generator notices when a hotfix changes the values a tooltip reads and
  takes the English text from `curation/text.tsv`. Fixes Explosive Trap (its burn is a spell of its own
  now), Life Tap (Improved Life Tap raises only the Mana) and Touch of the Grave.
- Tooltips that failed or were wrong: description variables named `$1h` (Seal of Righteousness), `$apm`
  as attack power (Revenge, Victory Rush, Death Mark), effect numbers a spell no longer has (Piercing
  Howl, Contingency Plan, Shifting Power), "until canceled" (Find Treasure), talents not taken
  (Frost Ward, Ice Barrier, Life Tap), and Frost Warding's chance to negate, which was dropped.
  Exact halves now always round up.
- Tooltip inputs: `base_mana` and `home` in the context (`baseMana`, `home` in JavaScript), and
  JavaScript's `overrides`. A character's tooltip knows its stance, melee crit and weapon speed.
- Formulas print what a spell's own variables compute instead of their names ("APRatio").
- JavaScript: `corrections(spellId)`, the server facts the client lacks with source, date and note.
- JavaScript: `rules`, the combat formulas (armor, resistance, regeneration, rage, downranking, attack
  tables, attributes, threat) with their sources.
- Availability: an audit of every class, racial, pet and demon ability against the live build. 573
  abilities are verified now. Gone from the game: Berserk, Tiger's Fury, Voice of Truth, Improved Seal
  of Fury, Lava Burst, Lightwell, Research. Omen of Clarity, a trainer passive in Forever, is an ability
  again; the client's retired talent nodes had hidden it.
- Talents: Intimidation no longer requires Bestial Wrath, a talent two rows below it that requires
  Intimidation. Builds with Intimidation alone are legal again.

## 0.1.0 (2026-12-23): client build wowf 1.60.1.71346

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
