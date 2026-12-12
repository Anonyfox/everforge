# Working in everforge

Read [PLAN.md](PLAN.md) first: it is the single source of truth for what comes next. Work on
the lowest unfinished rung. A rung is done only when its exam passes.

## What this repository is

A pure computational library for World of Warcraft: Forever. It is OCaml first, and Melange
builds one JavaScript bundle per format. It is the successor, in spirit, to the Rust core
`forever` in `~/projects/QuantumPylonLabs/anonyfox.com/data/forever`, which remains the port
reference together with its evidence record (`data/forever/README.md`,
`ABILITY_AVAILABILITY.json`).

## Layout

| Path | What lives there |
| --- | --- |
| `ingest/` | Pins the client build (`build.json`), lists the tables (`tables.txt`) and fetches snapshots (`fetch.mjs`). Network only here, only when run by hand. |
| `inputs/<product>-<version>/` | Committed, gzipped DB2 CSV snapshot and `manifest.json` (rows, SHA-256). Never edit by hand. |
| `curation/` | Generator inputs kept by hand: `scope/` (which items, sets, enchants, recipes and extra spells ship) and `patches/` (Blizzard's changes, one file per source). Formats in `curation/README.md`. |
| `gen/` | Build-time generator: snapshot → `lib/data/*.ml`. Deterministic, offline. `gen/roots.ml` holds the curated roots the client cannot say, such as playable races. |
| `lib/basics` | IDs, enums, provenance, `Schema` record types. |
| `lib/data` | Generated. Never edit; change the generator. |
| `lib/curated` | Evidence the client lacks: availability, corrections, base stats, Legacy perks, encounters. Every value carries `Provenance.t`. |
| `lib/catalog` | Client records with lookups: Icon, Class, Race, Spell, Ability, Talent, Item, … |
| `lib/mechanics` | Decoded opcodes: Effect, Aura, Spell_mod, Proc. |
| `lib/rules` | Game formulas: attributes, armor, combat table, resistance, threat, regen, scaling, items, movement. |
| `lib/tooltip` | Template parser and renderer. |
| `lib/player` | Talents, Loadout, Character, Sheet, Reference presets. |
| `lib/sim` | Rng, Target, Outcome, Evaluate, State, Policy, Scenario, Engine, Report, Monte_carlo, Pursuit. |
| `lib/everforge.ml` | The public facade. Users see flat names (`Everforge.Spell`). |
| `js/` | Melange bindings (`src/everforge_js.ml`), `entry.mjs`, `everforge.d.ts`, `build.mjs`, JS tests. |
| `assets/` | The `everforge-assets` package: icons as WebP, `iconFile`/`cdnBase`, `everforge-assets/node`, the `copy` CLI. |
| `test/`, `bench/` | Native tests and benchmarks. JS counterparts live in `js/test` and `bench/bench.mjs`. |

## Hard rules

- **Layering.** basics → data → curated → catalog → mechanics → rules → tooltip → player → sim. A module may only use layers below it. The facade is the only place that flattens names.
- **IDs are Blizzard's.** Use the unboxed `Id.*` types, never bare ints, in any public signature.
- **Client data is not edited by hand.** Not in the snapshot, the generator or the catalog. A changed or missing value goes in `curation/patches/` with its source; a mechanic that is code goes in `lib/curated` as a `Correction.Rule`. Both carry provenance.
- **Scope is curated.** Player spells come from the client automatically; items, sets, enchants, recipes and extra spells ship only when `curation/scope/` lists them. Never generate all 19k items.
- **English only.** No locale tables or locale parameters.
- **Fan project.** Credit Blizzard as `NOTICE.md` does; never present everforge as official.
- **Availability is evidence.** A spell row, tooltip or SkillLineAbility row (even with `AcquireMethod 0`) does not make an ability playable. Follow the policy in anonyfox.com `data/forever/ABILITY_COVERAGE.md`.
- **No I/O, no global mutable state and no lazy caches in the engine.**
  - The data modules are immutable literals.
  - Per-ID caches belong in the JS bindings only.
- **Same results natively and in JS.**
  - Melange `int` is 32-bit. Store client masks as signed 32-bit values; the generator does this.
  - Mask the RNG to 32 bits.
  - Never rely on 63-bit overflow.
  - Every numeric public function gets a native/JS parity check.
- **Keep the bundle lean.**
  - No `Printf`, `Format`, `Str` or `Hashtbl.hash` on polymorphic values in `lib/`. They pull large runtimes into the bundle; the generator may use them.
  - No polymorphic compare: warning 102 is on. Write `equal` functions.
- **Unknown opcodes are preserved, not dropped.** Use `Other n`, and give each a named constructor once a player spell uses it.
- **Stubs raise `Basics.Todo.todo "Module.fn (rung X.Y)"`**, so `npm run plan:stubs` can count them. Never leave a silent default.

## OCaml gotchas found so far

- **`effect` is a keyword in OCaml 5.3+.** Use `effect_row`, `effect_at` and the like.
- **A file named like its directory becomes that namespace's main module** under `(include_subdirs qualified)`. That is why the player layer lives in `lib/player`, not `lib/character`.
- **`*)` ends a comment**, even inside a doc comment such as `PROC_FLAG_*)`.
- **dune generates `everforge.opam` into `_build`.** Copy it to the root after changing `dune-project`.
- **`Js.Nullable.fromOption None` is `undefined`.** The public JS API promises `null`, so use `Js.Null.fromOption`.

## Ground truth and how to check it

1. **Pinned client tables.** `inputs/` holds the exact installed build, taken from wago.tools enUS exports. `npm run ingest:check` verifies the hashes.
2. **The installed client.** `/Applications/World of Warcraft/_forever_` is product `wowf`, `.build.info` version `1.60.1.71346`, text locale deDE.
   - Read numeric tables and icons from its CASC when an export is in doubt. Text is German locally, so English text comes from the enUS export.
   - Some payloads are TACT-encrypted (anonyfox.com README §"CASC").
3. **In-game observation, combat logs and official Blizzard notes.** Record each as `Provenance.Measured` or `Official_notes`.
4. **The Rust core's tests and evidence.** These are the port's exam fixtures (PLAN.md, rung 10).
5. **Historical sources** (CMaNGOS and others). These are `Historical_estimate` only.

## Working on this Mac

- Run one `dune` or `cargo` build at a time. The machine has overheated before.
- Kill any server or browser you start.
- `npm run ingest` downloads about 4.5 MB. Run it only when changing the build or the table list.

## Delivery

Commit and push only when the owner asks. Each rung lands as one commit with its exam
numbers in the message.
