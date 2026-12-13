# everforge: status and plan

Where the library stands and what comes next. The step-by-step record of how it was built
(rungs 0 to 6, the parity review against the Rust core, every exam as it landed) is in the git
history up to commit `68b9997` and in [CHANGELOG.md](CHANGELOG.md).

## Goal

A standalone, drop-in library for any World of Warcraft: Forever tooling, on a server or in a
browser:

1. **Complete data under Blizzard's IDs.** Classes and races; every player spell with all its
   ranks, effects, costs, cooldowns, ranges and durations; talents as the client's trait graph;
   the curated items, sets and enchants that matter, with derived stats; pets and demons;
   icons with links to Blizzard's originals and optional local copies. English only.
2. **The game's rules as pure functions,** checked against the game: attributes, armor,
   attack tables, resistances, threat, regeneration, spell and attack power scaling,
   downranking, item scaling, movement, and the spell-modifier mechanism behind most talents.
3. **Players as data:** talent builds checked against the tree, loadouts checked against the
   class, and the character sheet as the game computes it; tooltips as the client prints them.
4. **A perfect developer experience in both languages.** One import, flat names, typed IDs,
   results that explain themselves (provenance, formulas, missing inputs named), equal results
   natively and in JavaScript, fast enough to recompute on every keystroke.

**Not in scope: simulation.** Fights, rotations, optimisers and Monte Carlo runs are built on
top of everforge, in examples and apps. The library gives them exact data and rules, and
`Rng`, a random stream identical in both languages.

## Status (0.1.0, unreleased)

| Area | State and exam |
| --- | --- |
| Data pipeline | `inputs/` pins build `wowf 1.60.1.71346` (81 tables, hashed) plus the client's hotfixes; `gen/` generates the data offline and deterministically. |
| Catalog | 4,665 spells, 1,333 ability families (learn levels; availability evidence), 467 talent nodes, 69 curated items, 3 sets, 333 enchants, 26 creature families, 7 demons, 21 Legacy perks. |
| Mechanics | Every effect, aura and modifier op of the shipped data named; procs; talent ranks from the client's curves (1,760 per-rank values against Forever's tooltips); 245 server facts with their sources (`curation/corrections.tsv`). |
| Rules | Attributes and base stats measured from 11,009 real characters (Blizzard's Profile API), armor, attack tables, resistances (8L + 19), threat, regeneration and rage, spell scaling and downranking, item stats, armor and weapon damage (458 tooltip values, 0 mismatches), movement. |
| Tooltips | All 5,870 templates parse; 1,314 spell and 1,210 talent tooltips equal Forever's own, the rest with named causes. |
| Player | Talent builds (2,000 real builds), loadouts, known spells, trained skills, the sheet (2,513 real sheets, 21 fields, 84 to 100% exact, the rest logout state), 101 reference presets, tooltips per character. |
| JavaScript | The whole user-facing API (`js/everforge.d.ts`): classes, races, spells, abilities, talents, items, characters, sheets, tooltips, presets, icons, `rng`. Native and JS identical on 1,039 formula values, 2,227 tooltips and every preset's sheet. |
| Images | In the same package on npm and opam: 1,090 images extracted from the client as lossless WebP (icons, class and race portraits, faction emblems, talent backgrounds and tab icons, role, school and resistance icons), with a manifest; `assetUrl`, `everforge/assets/*`, `everforge/node`, `npx everforge copy-assets`, OCaml `everforge.assets`. Tests check every image the API returns has its file. |
| Performance | Bundle about 670 KB gzipped, cold import about 35 ms, `Spell.find` about 30 ns native and 50 ns in Node, a level 60 character sheet about 56 µs native and 230 µs in Node (`npm run budgets`). |

Still estimates, with what would settle each:
[curation/review/corrections/MEASURE.md](curation/review/corrections/MEASURE.md).

## Next

1. **Examples** (`examples/`, OCaml). A few programs that use everforge the way real tools
   would, to judge how good, fast and convenient it is, and to find what the API lacks:
   - healing per mana and rank choice for a healer preset, from tooltips and the sheet;
   - stat weights by `Sheet.with_extra`;
   - a talent planner: legal builds by level, codes in and out;
   - a small deterministic fight on `Rng` (casts, crits, mana), run twice with one seed;
   - timings of each against the budgets.
   What an example needs that the library should own (a formula, a lookup) goes into the
   library with its test; simulation code stays in the example.
2. **Release 0.1.0.** Versions `<semver>` with the build in the changelog; a release script that
   publishes `everforge` on npm and opam and tags git in lockstep, with a
   dry run; odoc API docs. Only when the owner says so.
3. **Hand-over and deletion (O5).** Check that every evidence file of anonyfox.com
   `data/forever` (README notes, `ABILITY_AVAILABILITY.json`, the coverage policy, test comments
   with sources) has its counterpart here (`curation/`, `test/fixtures/rust/`), then the Rust core
   and the WoW pages are deleted from anonyfox.com. The WoW content becomes its own site on
   everforge. Not ported yet: the enemy spells and debuffs the site uses as worked examples
   (`src/encounter_spells.rs`, `src/encounter_debuffs/`, about 3,000 lines: Toxic Volley,
   Arugal's Void Bolt, ...). They become lines in `curation/scope/spells.tsv` plus, where the
   client lacks it, where and by whom they are cast, with their sources.

## Owner decisions (2026-12-12)

- **O1: publish** on npm and opam, data included, as a fan project that credits Blizzard and
  links to Blizzard for the art.
- **O2: images** (2026-12-13, replacing "a separate icon package"): one package per ecosystem,
  the images included but optional to use: the bundle holds paths only, files load from
  jsDelivr, the user's own copy, a bundler import or disk. All of the game's art the data
  refers to ships, talent backgrounds and role icons included.
- **O3: scope.** Items, recipes and the like ship only when `curation/scope/` lists them, never
  all 19k rows. Adding one is a line and a rebuild.
- **O4: English only.**
- **O5: anonyfox.com.** When everforge is done, the Rust core and the WoW pages are deleted from
  anonyfox.com; all evidence must live here first.
- **2026-12-13: no simulation in the library.** Simulations are examples and apps on top.

## Sources of truth

In order of precedence; every value is traceable to one of them, and the library contacts
none at runtime.

1. **The pinned client build plus its hotfixes:** `inputs/` (wago.tools DB2 exports of the
   installed build, SHA-256 hashed; `npm run ingest:check`).
2. **The installed client itself,** the arbiter when an export is in doubt; icons come from its
   CASC (`ingest/casc.mjs`).
3. **Measurements in Forever:** combat logs (wowsims/forever's evidence), character sheets
   (Blizzard's Profile API), tooltips (60.tools renders the same client): `Provenance.Measured`.
4. **Blizzard's notes:** `Provenance.Official_notes` with URL and date. A note older than the
   build never overrides the client.
5. **The Rust core's records** (`test/fixtures/rust/`), where they agree with the client.
6. **Historical sources** (Classic 1.12, CMaNGOS, TrinityCore): `Provenance.Historical_estimate`,
   never presented as verified.

## Maintenance

**A new client build:**

1. Bump `ingest/build.json`; `npm run ingest` and `npm run ingest:hotfixes`.
2. `npm test`. Every exam names what moved; corrections the client now carries are retired,
   new availability questions go to `curation/availability.tsv`.
3. `npm run assets` (needs the installed client) for new icons.
4. One commit with the numbers; a minor version.

**New hotfixes for the same build:** `npm run ingest:hotfixes`, `npm test`, a patch version.

**A fact the client lacks** (a coefficient, a threat value, a server rule): a row in
`curation/review/corrections/<class>.tsv` with its evidence, `node scripts/port-corrections.mjs`,
then the test that checks it.

**More items, sets, enchants or recipes:** a line in `curation/scope/`, `npm test`,
`npm run assets`.

**A tool needs a formula the library lacks:** the formula goes into `lib/rules` with its test
first; the tool stays in its app.
