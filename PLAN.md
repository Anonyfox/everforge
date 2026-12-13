# everforge: plan, ladder and status

This file is the single source of truth for what comes next. Work on the lowest unticked rung.
Tick a box only when the rung's exam passes in `npm test`, and land each rung as one commit
with its numbers.

## 1. Goal

A standalone, drop-in library for any World of Warcraft: Forever tooling, on a server or in a
browser. Four properties:

1. **Complete data under Blizzard's IDs.** Classes, races, factions, specs and roles; every
   player spell with all its ranks and every effect, cost, cooldown, range and duration;
   talents as the client's trait graph; the curated items, sets and enchants that matter, with
   derived stats; pets and demons; icons with links to Blizzard's originals and optional local
   copies. English only.
2. **The game's rules as pure functions.** Attributes, armor, attack tables, resistances,
   threat, regeneration, spell and attack power scaling, downranking, item scaling, movement,
   and the generic spell-modifier mechanism behind most talents.
3. **Computation fast enough to drive UIs on every keystroke.**
   - An analytic evaluator: microseconds per cast.
   - A deterministic event-driven engine: under 1 ms per three-minute fight natively, under 5 ms in Node.
   - Same results natively and in JS.
4. **A perfect developer experience.** One import. Flat, discoverable names. Typed IDs.
   Results that explain themselves (provenance, formulas, missing inputs named). Stubs and
   errors that say where to look.

**Definition of done for the library:** every tool, calculator and sim on anonyfox.com's WoW
Forever pages can be rebuilt on everforge with the same numbers, in OCaml or JS. The
inventory is in §8, rung 10. After that the Rust core is deleted, and the WoW content moves
to its own site built on everforge (decision O5).

## 2. Status

| Rung | Area | State |
| --- | --- | --- |
| 0 | Skeleton, build chains, interfaces | **done** (this commit) |
| 1 | Gates and tooling | Performance gate done (`npm run budgets`: bundle, cold import, every benchmark; run on a quiet machine, timings follow load). The large tables are deferred (`lazy` in Data, unparenthesized in the bundle so V8 only pre-parses them): cold import about 0.4 of before, under budget; the first spell lookup builds only its chunk (about 5 ms). |
| 2 | Catalog data | Done except the corrections port (moved after 4.4): 4,657 spells with client hotfixes (D15), 1,333 families (547 of Rust's 577 identical, the rest explained), 467 talents, 67 curated items with exact weapon damage, 3 sets, 315 enchants, 26 creature families, 7 demons, 21 Legacy perks. Owner questions: `needs-owner` rows in `curation/review/*.tsv`. |
| 3 | Rules | Done, refined 2026-12-13 with Forever measurements (wowsims/forever evidence; Blizzard hotfixes): 15 health per Stamina since 2026-12-01; Spirit mana Spirit/4 a second to 50, 6.25 + Spirit/8 above; level 60 health regen 1.517 × class rates on a 2.02 s tick; Rage from white hits by swing time (3.46, two-hand 4.5, crit ×2) and from damage taken with the assumed-armor curve; resistance constant 8L + 19, 75% partial cap, binary spells; downranking only for heals (clamp((32 + MaxLevel − level)/20, 0.1, 1)); heal threat 0.25 for Holy Light, Flash of Light, Holy Shock. Base attributes measured 2026-12-13 from Blizzard's Profile API (11,009 characters; `scripts/base-attributes`): class row plus race offset for all 56 pairs at levels 10 to 60, Hunter and Shaman with new class rows, values before percentage racials; levels 1 to 9 use Classic's class rows. Before: attributes, base stats (client pools, mangoszero attributes), armor, attack tables, spell hit, resistance, threat, regeneration and rage, spell scaling and downranking, item stats, ratings, armor and weapon damage (exam: 458 Forever tooltip values, 0 mismatches), movement and mounts. 1,039 formula values bit-identical native/JS. |
| 4 | Mechanics | Done. 4.1–4.4: every effect, aura and modifier op of the shipped data named against the modern client numbering (audit test: no unexplained `Other`); effect values (variance on base points, growth and combo points on top); procs (41 of 45 Rust records identical, 4 client changes); talent ranks from `TraitDefinitionEffectPoints` curves (exam: 467 talents, 1,760 per-rank values against Forever tooltips); the indexed modifier table with the server's special cases. 4.5 and the 2026-12-13 closing pass: 244 corrections in `curation/corrections.tsv` (143 measured in Forever logs or sheets, 44 from Blizzard's notes, 10 client rows, 9 historical and 38 rank expansions still to read in a log), each with its origin. The closing pass researched every open estimate and owner question and audited everforge against wowsims/forever's 498 server-side overrides (62 measured values added, 3 contradicted values replaced). What still needs data is in `curation/review/corrections/MEASURE.md`. |
| 5 | Tooltips | Done. `Template.parse` reads all 5,870 templates and variable sets of the build, with no token left as text; `Render.formula`, `values` and `segments` render them (talent ranks, talent and aura modifiers, official coefficients from `Correction`). Exams: Forever's own tooltips on 60.tools (1,314 spells and 1,210 talent ranks equal; 60 and 65 differences, each with a named cause); the Rust renderer (3,351 of its formula and values renders equal, 587 differences categorised); native and JS identical on 2,227 renders. |
| 6 | Player | Done 2026-12-13, examined against Blizzard's Profile API (real Forever characters): talent builds (2,000 real builds legal at their level, codes read back), loadouts (slots, two-hand, unique, class, race, armor and weapon skills by level from SkillRaceClassInfo, Dual Wield), known spells, the character sheet (2,513 real sheets, 21 fields from Defense to resistances, 84 to 100% exact, the rest logout state; trained Defense and weapon skill; per-level crit, dodge and spell-crit rates measured into curation/sheet-curves.tsv), 101 reference presets of typical real characters. |
| 7 | Simulation | 7.1 RNG done (native/JS parity tested); the rest are interfaces |
| 8 | Assets | package entry points, CLI and self-hosted links done; no icons yet |
| 9 | JS API | classes, races, icons, RNG |
| 10 | Parity exam against anonyfox.com | open |
| 11 | Release | open |

`npm run plan:stubs` counts the stubs left: 43 at rung 0.

## 3. Sources of truth

Listed in order of precedence. Every value in the library is traceable to one of them.

1. **The pinned client build plus its hotfixes** (D15).
   - Product `wowf`, version `1.60.1.71346`, enUS. The library is English only (O4). This is exactly the installed client (`/Applications/World of Warcraft/_forever_/.build.info`).
   - Tables come from wago.tools' DB2 CSV exports for that build. The response's attachment filename proves the build. They are snapshotted in `inputs/` with SHA-256 hashes.
   - 81 tables, about 4.5 MB gzipped.
   - Four tables in the list do not exist in this build and are documented in `ingest/tables.txt`.
2. **The installed client itself.** It is the arbiter when an export is in doubt.
   - Numeric columns are locale-independent. Text is deDE locally, so English text always comes from the enUS export.
   - Icons can be read from its CASC.
   - The anonyfox.com work found some spell tables TACT-encrypted in beta builds. Re-check for this build in rung 8 before relying on CASC for anything but textures.
3. **In-game observation.** Tooltips, combat logs, character sheet numbers: `Provenance.Measured` with date and note.
4. **Official Blizzard notes:** `Provenance.Official_notes` with URL and date.
5. **The Rust core** (`anonyfox.com/data/forever`).
   - It is the port reference, and its tests and page models are the exam fixtures (rung 10).
   - Its evidence ledger (README, `ABILITY_AVAILABILITY.json`) is ported into `lib/curated`.
   - Where it disagrees with the client tables of this newer build, the client wins and the difference is recorded.
6. **Historical sources** (Classic 1.12, CMaNGOS, TrinityCore enums, WoWDBDefs): `Provenance.Historical_estimate`, never presented as verified.

The library never contacts any of these at runtime.

## 4. Architecture

### 4.1 Data flow

```
ingest/fetch.mjs ──(manual, network)──▶ inputs/wowf-<ver>/*.csv.gz + manifest.json
                                              │  (committed, hashed)
curation/scope/*.tsv   (what ships) ──────────┤
curation/patches/*.tsv (Blizzard's changes) ──┤
gen/everforge_gen.exe ──(dune rule, offline)──▶ lib/data/*_data.ml  (immutable literals,
                                              │   patches applied, Patches ledger)
lib/curated (hand-written, with provenance) ─┐
                                              ▼
           catalog → mechanics → rules → tooltip → player → sim
                                              │
                    lib/everforge.ml (facade) ├──▶ native OCaml users
                    js/src/everforge_js.ml ───┴──▶ Melange → esbuild → dist/everforge.{js,cjs,global.js}
```

### 4.2 Layers

| Layer | Responsibility | Key types |
| --- | --- | --- |
| `basics` | IDs (unboxed, one type per client table), enums (School, Power, Stat), `Provenance`, `Schema` (all record types), `Todo` | `Id.Spell.t`, `Schema.spell` |
| `data` | Generated tables. Data only. | — |
| `curated` | Availability ledger, corrections, base stats, Legacy perks, encounter names | `Availability.status`, `Correction.t` |
| `catalog` | Client records and lookups; abilities as rank families; talents as the trait graph | `Spell.t`, `Ability.t`, `Talent.node`, `Item.t` |
| `mechanics` | Opcode decoding (`Effect`, `Aura`), the `Spell_mod` table, `Proc` models, base values | `Effect.kind`, `Spell_mod.Table.t` |
| `rules` | Formulas: `Attributes`, `Armor`, `Combat_table`, `Resistance`, `Threat`, `Regen`, `Spell_scaling`, `Item_scaling`, `Movement` | numbers in, numbers out |
| `tooltip` | `Template.parse` (once per spell) and `Render.{formula, values, segments}` | `Template.t` |
| `player` | `Talents` (legal builds, codes), `Loadout`, `Character`, `Sheet` (all derived stats plus the modifier table), `Reference` presets | `Sheet.t` |
| `sim` | `Evaluate` (analytic), `Engine` (event-driven on `Heap`), `Policy`, `State`, `Scenario`, `Report`, `Monte_carlo`, `Pursuit`, `Rng` | `Outcome.t`, `Report.t` |

### 4.3 Decisions taken (rung 0)

- **D1: one bundle per format, no chunks, no subpaths.**
  - Outputs: ESM, CJS and an IIFE that exposes the global `Everforge`.
  - Data and code ship together: "a straight-up library which does it all".
  - Icons are the only separate import (`everforge-assets`).
- **D2: unboxed single-constructor IDs** (`type t = Spell of int [@@unboxed]`). They are type-safe, cost nothing natively, and are plain numbers in JS.
- **D3: raw truth and interpretation are separate.**
  - `Schema` records keep opcodes and masks exactly as the build stores them.
  - `mechanics` decodes them.
  - `curated` holds corrections with provenance. Nothing edits client values.
- **D4: data-driven spell modifiers instead of per-ability fact structs.**
  - The Rust core grew more than 300 hand-written `*Facts` / `*Talents` structs.
  - The client already encodes most talent effects as `ADD_FLAT_MODIFIER` / `ADD_PCT_MODIFIER` auras on a SpellClassMask family. One `Spell_mod.Table`, built once per `Sheet`, applies them all.
  - Spell-specific behaviour the tables cannot express (server scripts, dummy effects) is a curated `Correction.Rule` with provenance, implemented once in `mechanics` or `sim`.
- **D5: the analytic and simulated paths share one evaluation.** `Engine` calls the same per-cast evaluation as `Evaluate` and adds randomness and time. A calculator and a sim cannot disagree on a mean.
- **D6: determinism and parity.**
  - The RNG is xoshiro128** masked to 32 bits.
  - Every public numeric function gets a native/JS parity test.
  - The engine breaks ties by insertion order.
- **D7: a lean runtime.**
  - No `Printf`, `Format`, `Str` or polymorphic compare in `lib/` (warning 102 is an error).
  - The JS bindings convert to frozen camelCase objects with string enums, cached per ID.
- **D8: typed stubs.** Interfaces are final before implementations, and every stub names its rung.

### 4.4 Decisions taken with the owner (2026-12-12)

- **D9: data encoding (measured 2026-12-12).** Generated data is positional constructor calls
  (`Pack.spell`, `Pack.effect_row`) over a pool of shared values (ranges, durations, cooldowns,
  texts, masks are emitted once as `vN` and referenced). For the 4,336 player spells: 1.56 MB raw,
  318 kB gzipped in the bundle; warm cold import 33 to 36 ms in Node (29 ms of it V8 parsing,
  3 ms building records); `spell(id)` 39 ns cached in JS. Plain record literals were 14 MB of JS.
  Packed strings were not needed.
- **D9a: three libraries.** `basics/` (`everforge.basics`), `data/` (`everforge.data`, generated)
  and `lib/` (`everforge`). The data library compiles with `-linscan`: ocamlopt's default graph
  colouring took about 40 s per spell chunk, linear scan 0.7 s. Hot code in `lib/` keeps the
  default allocator. Spell data is split into 16 chunk modules plus `spells_pool`.
- **D10: curated scope.** Player spells are complete automatically: the generator closes over
  every class, race, pet, talent and profession root. Items, sets, enchants, recipes and
  extra spells ship only when listed in `curation/scope/*.tsv`, one line each, and each line
  pulls in everything it needs (spells, set, icons). Adding content is one line and a rebuild;
  nothing else changes. Formats: `curation/README.md`.
- **D11: Blizzard's changes as patch files.** A patch note becomes one file in
  `curation/patches/`, with its source in the header and one override per line. The generator
  applies the overrides to the generated records (no runtime cost) and writes a `Patches`
  ledger with the client's original value and the provenance of each override. So the client
  snapshot stays untouched, every consumer sees the live value, and `Spell.provenance`
  can say "patched by Blizzard's notes of 2026-09-24". When a client build carries a patched
  value itself, `npm run patches:check` says the line can go. Mechanics that are code, not a
  value, stay in `lib/curated` as `Correction.Rule`.
- **D12: icons as a separate, optional package, three ways to use it.**
  - `everforge` itself links to Blizzard's render service, or Wowhead's mirror.
  - `everforge-assets` (npm and opam) carries the WebP files of every referenced icon, and
    nothing else.
  - Apps choose: jsDelivr for the exact package version (`cdnBase`), bundler-emitted files
    (`iconFile`), or their own static folder (`iconsDir`, `npx everforge-assets copy`). In all
    three, `Icon.url ~cdn:(Self_hosted base)` / `iconUrl(icon, { base })` builds the link.
  - OCaml: dune's `share` install section, and `Everforge_assets.dir ()` via dune-site.
- **D13: published as a fan project.** `everforge` and `everforge-assets` go to npm and opam.
  `NOTICE.md` credits Blizzard, disclaims affiliation and links to the game; the code is MIT.
  Both npm names were free on 2026-12-12.
- **D14: English only.** No locale tables, no locale parameter.
- **D16: bit-identical floats (2026-12-12).** ocamlopt on arm64 fuses `a *. b +. c` into one
  `fmadd` (rounded once); JavaScript rounds twice, so the last bit differed in 10 of 1,039
  formula values. `basics/strict_float.ml` redefines `*.` with `Sys.opaque_identity` (inlined,
  no call) and `lib/dune` opens it in every module. The native/JS fixture now matches bit for bit.
- **D17: game tables from the client, validated (2026-12-12).** `ingest/casc.mjs` reads the
  installed client's CASC storage; `ingest/gametables.mjs` snapshots 43 game tables. Only tables
  checked against in-game readings are used: `basehp`, `basemp`, `hppersta`, `combatratings`,
  `xp`. `armormitigationbylvl` is a retail leftover (a fifth of the measured constant) and is not
  used.
- **D15: the installed client's hotfixes are data (2026-12-12).** Blizzard changes live values
  between client builds by pushing hotfix records; the client keeps them in
  `Cache/ADB/<locale>/DBCache.bin` (114,448 entries on 2026-12-12). `ingest/hotfixes.mjs` decodes
  it with WoWDBDefs layouts pinned in `ingest/layouts.json` into
  `inputs/<build>/hotfixes/<Table>.csv.gz` (committed, hashed). The generator overlays them:
  numeric and non-localized columns replace the base row, status 2 removes it, localized text
  stays English (the cache is deDE). Verified against Blizzard's 2026-12-08 and 2026-12-11 notes:
  Health Funnel, Healthstone and Drain Life values in the cache equal the announced changes
  exactly (Health Funnel rank 7 is 191.25, not a rounded guess). So D11 patch lines are only for
  what no client data carries (server-side mechanics, values never hotfixed); a patch line for a
  value the hotfix cache has is rejected. Note: wago.tools exports already contain the hotfixes
  published before their export (the 2026-12-04 Hunter changes are in the base CSVs and appear
  in the cache as identical rows); the cache adds everything since. The overlay is idempotent.

### 4.5 Measured facts

- **Snapshot.** 81 tables. The whole client has 32,545 spells. The player-reachable closure is 7,667 spells: SkillLineAbility roots in class, weapon, armor, racial, language and profession lines, plus trait definitions, plus their triggered spells. Including item and set spells it is 13,448.
- **Items.** 19,403 `ItemSparse` rows. This client stores **stat allocations, not stat values** (`StatPercentEditor_N` with `StatModifier_bonusStat_N`; for example Lionheart Helm 12640 has 4000/6222/4444 for codes 4/32/31). Armor and weapon damage are also derived. `Rules.Item_scaling` has to reproduce the in-game numbers from `RandPropPoints`, `ItemArmor*` and `ItemDamage*`.
- **Duplicate item rows.** Thunderfury exists twice: 19019 at item level 80 and 289294 at 45. `ItemSparse` carries re-scaled duplicates; the scope line names the live row (rung 2.7).
- **Combo points.** `ChrClassesXPowerTypes` gives Warriors combo points; the Rust core models Overpower spending 1 to 5. Mages and Druids also carry power 4 rows. The rows stay in the data; what each means is decided in rung 7.7.
- **Playable races.** `ChrRaces` has 58 rows. The playable ten (eight originals plus the Skyborne races 95 and 96) are a curated root in `gen/roots.ml`, because no client flag cleanly isolates them.
- **Icon names.** `ManifestInterfaceData` maps a FileDataID to a texture name. Blizzard's render service (`render.worldofwarcraft.com/classic-us/icons/{18,36,56}/<name>.jpg`) and Wowhead's mirror (`wow.zamimg.com/images/wow/icons/{small,medium,large}/<name>.jpg`) both serve them.
- **Bundle.** Rung 0: 11.5 kB raw, 3.9 kB gzipped. With spells (rung 2.3): 1.56 MB raw, 318 kB gzipped, cold import 33 to 36 ms.
- **Effect values.** `EffectBasePointsF` is the midpoint; `Variance` is the total spread (Lightning Bolt rank 1: 16 with 0.142857 shows 15 to 17). No player spell uses `ScalingClass`; the generator fails if one does.
- **SupercedesSpell is mostly 0** (even Healing Wave's ten ranks). Families are keyed by owner scope, resolved class, skill line and base name; ranks by "Rank N" or a Roman numeral (poisons). `AcquireMethod 3` rows are alternate versions (Cat Swipe, rune copies) and never ranks of a family that has trainer rows.
- **Learn level** is `SpellLevels.SpellLevel`; `BaseLevel` is 0 for most class spells.
- **Talents are trait trees in Forever.** Lava Burst is a `TraitDefinition` on node 104708 of tree 1081 and has no `Talent` or SkillLineAbility row in 71346. Talent-granted abilities therefore come from the trait graph (rung 2.5).
- **The Rust core spans five client builds** (70009, 70170, 70245, 70291, 70338), named in each ability file's header. Parity compares each ability against its own build (`node ingest/fetch.mjs --version ...` fetches reference builds into `.cache/reference/`).
- **Client changes between the Rust builds and 71346: 646 field changes**, confirmed mechanically (`scripts/triage-parity.mjs`): reworked Lightning Bolt and Chain Lightning ranks, Hunter costs moved to 11% of base mana, Water Shield's proc mask widened (156328 to 221864), Mana Tide Totem gained rank 4, Chain Lightning's cast time went from 2.0 s back to 2.5 s.

## 5. Owner decisions

All five open questions were answered on 2026-12-12; the designs are D10 to D14 in §4.4.

- **O1: publish.** Yes: npm and opam, data included. It is a fan project that credits Blizzard
  and links to Blizzard for the art; the formulas are maths, not secrets. (D13)
- **O2: icons.** Ship the files, but as their own package, independent of the main import,
  plugged in the way each platform expects. (D12)
- **O3: scope.** Items, recipes and the like ship in the core bundle, but only the curated ones,
  never all 19k rows. Adding content and applying Blizzard's patch notes must be quick. (D10,
  D11)
- **O4: English only.** (D14)
- **O5: anonyfox.com.** When everforge is done, the Rust core and the WoW pages are deleted from
  anonyfox.com. The WoW content becomes its own project on everforge, possibly a subdomain;
  decided later. Consequence: the rung 10 fixtures and all evidence must live in this
  repository before that deletion, since the Rust core will no longer exist to check against.

## 6. Performance budgets

`budgets.json` holds the limits; `npm run bench` prints native and JS numbers for the same
workloads.

| Workload | Native | Node |
| --- | --- | --- |
| Cold import of the bundle | — | ≤ 60 ms with full data |
| `Spell.find` | ≤ 200 ns | ≤ 1 µs |
| `Sheet.of_character` (full gear, talents, buffs) | ≤ 50 µs | ≤ 250 µs |
| `Evaluate.cast` | ≤ 5 µs | ≤ 25 µs |
| `Engine.run`, 180 s single-target fight | ≤ 1 ms | ≤ 5 ms |
| `Monte_carlo.run`, 1,000 fights | ≤ 1 s | ≤ 5 s |
| Bundle, gzipped | — | ≤ 1.5 MB, to be revised by rung 2.0 |

How the budgets are met:

- **Packed data** (rung 2.0).
- **Deferred data** (2026-12-13): the spell chunks, abilities, skill lines, talents and corrections are `lazy` in Data and built on first use; js/build.mjs drops the parentheses Melange puts around a lazy body, which V8 would otherwise compile at load. Spell lookups force only the chunk whose ID bounds hold the ID.
- **Spell modifiers indexed** by op and mask bit (rung 4.4).
- **Templates parsed once** per spell.
- **No allocation in the engine's hot loop.** The event heap is preallocated, auras sit in arrays per target, and the per-cast `Outcome` is computed once per sheet and spell, then reused.

## 7. Testing strategy

- **Unit tests** per module, natively (`test/`) and in JS (`js/test/`).
- **Parity.** Every numeric public function has a fixture generated natively and checked in Node. RNG parity is in place (`test/fixtures/rng.json`).
- **The exam** (rung 10). Fixtures exported from the Rust core:
  - rank tables;
  - the 1,795 rank descriptions and 947 aura descriptions as rendered tooltips;
  - every `_model.rs` output at its presets.
- **In-game samples.** Character-sheet numbers, tooltips at known stats, and combat-log captures, each recorded as `Measured`.
- **Snapshot integrity.** `npm run ingest:check`, plus a generator determinism check: build twice, compare bytes.
- **Opcode audit.** `npm run audit:opcodes` lists every effect or aura opcode used by the shipped closure that still decodes to `Other n` (rung 4.1).

## 8. The ladder

### Rung 0: skeleton (done)

- The repository follows chatoyant and the celestine rewrite: dune with Melange, esbuild, ocamlformat 0.29, and CI on OCaml 5.3/5.4 × Node 22/24.
- The snapshot pipeline is pinned and hashed. The generator turns real data into classes, races, factions, power types and skill lines.
- Every layer's interfaces are typed. Stubs name their rungs. The facade is in place.
- The single-bundle JS build is ESM, CJS and IIFE with `.d.ts`. JS tests cover the catalog, ESM/CJS equality and RNG parity. Native tests and benchmarks run on both sides.

### Parity review workflow (in use from rung 2)

1. `npm run parity:abilities` and `node scripts/parity-families.mjs` compare everforge with the Rust core.
2. `node scripts/triage-parity.mjs` labels each difference against the Rust file's own client build and writes `curation/review/<class>.diffs.json` and `.families.json`.
3. Review workers (codex-cli, `gpt-6-luna`, brief in `curation/review/README.md`) decide every non-mechanical entry with evidence and write `curation/review/<class>.tsv` plus proposed patch lines.
4. The orchestrator audits every patch line, generator finding and owner question before anything is applied. Patch lines from notes older than the client build are rejected (Chain Lightning 2.0 s).

### Rung 1: gates and tooling

1. Add `npm run size`, which fails when `dist` exceeds `budgets.json`.
2. Add `npm run test:api`: diff the `.d.ts` against an `api-surface.json` snapshot, as chatoyant does.
3. Add a generator determinism check: build twice and compare `lib/data` byte for byte.
4. Add `npm run audit:opcodes`. It stays empty until rung 2.3.
5. Add a stubs count to CI output, kept in step with the table in §2.
6. Add a lib lint: forbid `Printf`, `Format`, `Str`, `Obj.magic`, polymorphic compare and top-level `ref` in `lib/`, with a reason for any exception.
7. Add a `bench:check` gate against `budgets.json`, on the same machine class only.

**Exam:** all gates run in `npm test` and CI.

### Rung 2: catalog data

- **2.0 Data encoding.** Decide by measurement, comparing two encodings at full data:
  1. plain OCaml record literals, as now;
  2. packed column strings decoded on demand into records, with a per-ID cache in the JS bindings only.

  Measure the bundle size gzipped, the cold import in Node and a browser, `Spell.find` speed, and native compile time, at the spell closure plus the scope the Rust core has. Choose, and record the numbers in §4.4 as D9.
- **2.1 Identity, complete.**
  - `Race.classes` from `CharBaseInfo`, or curated evidence if the table is absent.
  - Specs and roles: port `roles.rs` and `specs.rs` (Tank, Healer and Damage; damage style melee or ranged; Feral's secondary Tank role).
  - Role icons from `UI-LFG-ICON-ROLES` (FileDataID 337499) as atlas regions; that needs an `Icon` variant for regions.
  - Exam: the lists equal the Rust core's.
- **2.2 Skill lines and SkillLineAbility.**
  - Generate `Schema.skill_line_ability` rows, with acquire methods decoded and masks normalized.
  - `Skill_line.abilities`.
- **2.3 Spells.**
  - Generate `Schema.spell` for the closure: roots from 2.2, trait definitions, item and set spells, enchant spells, curated encounter spells, then the transitive closure over `EffectTriggerSpell`, `SpellLearnSpell` and description references (`$123d`).
  - Join `SpellName`, `Spell`, `SpellMisc`, `SpellEffect` (difficulty 0), `SpellLevels`, `SpellDuration`, `SpellRange`, `SpellCastTimes`, `SpellPower`, `SpellCooldowns`, `SpellCategories`, `SpellClassOptions`, `SpellAuraOptions` with `SpellProcsPerMinute`, `SpellShapeshift`, `SpellEquippedItems`, `SpellTargetRestrictions`, `SpellInterrupts`, `SpellRadius`, `SpellReagents`, `SpellDescriptionVariables`, `SpellLabel` and `SpellCastingRequirements`.
  - Implement `Spell.find`, `iter`, `count` and `search`.
  - Exam:
    - every spell the Rust core references exists with equal ranks, costs, cooldowns and effect base points; differences against this newer build are listed and explained;
    - the closure count is printed;
    - the generator is deterministic.
- **2.4 Abilities.**
  - Rank families from `SupercedesSpell` chains, grouped per owner: class tab, class utility, race, race-class, pet family, demon, talent grant, item.
  - Slugs equal to the Rust core's (an alias table where Forever renamed).
  - `learned_at` uses trainer levels from `SpellLevels.BaseLevel` plus talent gates, exactly like Rust's `Ability::rank_unlock_level`.
  - Exam: all 577 Rust entities map one to one: 461 class, 12 class utility, 12 race-class, 45 racial, 31 hunter pet, 16 pet. Their ranks and learn levels are equal; the two quarantined families and the removed Hammer of the Righteous are handled as tombstones.
- **2.5 Talents.**
  - Generate the trait graph: `TraitTree`, `TraitNode`, `TraitNodeEntry`, `TraitDefinition`, `TraitEdge`, `TraitCond`, `TraitNodeGroup*` and `SkillLineXTraitTree`, joined with the legacy `Talent` and `TalentTab` rows for tab, row and column.
  - Implement `Talent.*` and `points_at_level`, including the Legacy "Talented" perk and the class point cap (Rust `legacy.rs`: `class_talent_points`, `CLASS_TALENT_POINT_CAP`, `FIRST_CLASS_TALENT_LEVEL`).
  - Exam:
    - all 27 talent tabs and every node match Rust (IDs, positions, prerequisites such as Death Wish → Flurry and Improved Bloodrage rank 2 → Last Stand);
    - the three `TraitEdge.Type=2` thresholds are reproduced.
- **2.6 Curated port and patch files.**
  - Turn `ABILITY_AVAILABILITY.json` into `curation/availability.tsv`, generated into `Availability.ledger`: 134 verified, 2 quarantined, 1 removed.
  - Implement D11 in the generator: parse `curation/patches/*.tsv`, validate targets and fields, apply overrides, emit the `Patches` ledger, and add `npm run patches:check` (stale `was` values and overrides the client now carries).
  - **Moved after rung 4.4 (decided 2026-12-12).** The Rust core carries 488 values from outside the client (244 `HistoricalEstimate`, 204 `CommunityExtraction`, 40 `OfficialPatchNotes`, in 205 files). Most are talent modifiers that D4 reads from the client's own spell-modifier effects. Port order: decode modifiers (4.1 to 4.4), compare them with Rust's facts, then curate only what no client effect or hotfix expresses, as patch lines (values) or `Correction.Rule` (mechanics such as Sweeping Strikes). Worker fan-out per class, same review brief.
  - Legacy perks: done, generated from the Legacy trait trees (TraitSystem 45): 21 perks; `Curated.Legacy` keeps the semantics the client does not carry (Talented's first-level series).
  - Port the Legacy perks (`legacy.rs`), poisons (`poisons/`), encounter spells and debuffs (`encounter_spells.rs`, `encounter_debuffs/`), and the helper-spell roles (`ClientHelperRole`).
  - Exam: every Rust provenance tag has a counterpart, and `Provenance.is_verified` agrees with Rust's classification.
- **2.7 Items, sets and enchants, by scope (D10).**
  - Implement the scope reader: `curation/scope/*.tsv` → roots, validated with file and line in every error.
  - Seed the scope from Rust's `items/` (weapons, armor, relics, consumables, reagents, skill books, travel items, sets), poisons and encounter spells, with Rust's slugs.
  - Generate items with their effects (`ItemXItemEffect`), sets (`ItemSet`, `ItemSetSpell`), enchants (`SpellItemEnchantment`), and recipes for the professions marked in `professions.tsv`.
  - Resolve duplicate scaled rows (see §4.5) in the scope lines, with evidence.
  - Add `npm run scope -- add item <id> --group <g>`: looks the row up, proposes a slug, warns about duplicate rows, appends the line.
  - Exam: Rust's item catalog maps one to one, and nothing outside the scope is generated.
- **2.8 Pets and demons.**
  - `Creature_family` with skill lines, Hunter pet ability ranks and diets (Rust `HunterPetFamily`, `HUNTER_PET_SKILL_ROWS`, `PetFoodType`), and warlock demons (`WarlockPet`).
  - Exam: Rust's 31 pet abilities, `BAT_SONIC_BLAST` and the demons are equal.

### Rung 3: rules

Every rule is ported from the Rust core with its provenance, checked against the client where
a client value exists, and tested at the boundaries: level 1, 10, 59, 60, caps and zero.

1. **Base stats** (`curated/base_stats.ml`): base health, mana and the five attributes per class, race and level. Port `base_mana.rs` and `attributes.rs`, and check level-60 values against in-game character sheets.
2. **Attribute rates** (`Rules.Attributes`, `ClassStatRates`): health per Stamina, mana per Intellect, AP per Strength and Agility (the client's `ChrClasses` columns are already in the catalog), crit per Agility and Intellect by level, dodge, and armor per Agility.
3. **Armor** (`armor_constant`, `physical_damage_reduction_with_constant`, the 75% cap).
4. **Attack tables:**
   - melee and ranged, white and yellow, with dual-wield miss, glancing, parry from behind, and block;
   - weapon skill and defense;
   - spell hit by level difference.
5. **Resistance:** `MagicResistance`, the average and the partial bins.
6. **Threat:** `threat.rs`, `AggroRange`, stance and form multipliers, and healing and resource threat.
7. **Regeneration:** `SpiritRegen`, `ManaSpiritRule`, the five-second rule, MP5, Energy ticks and Rage decay.
8. **Spell scaling:** `spell_rank_scaling.rs` (`RankScaling`, the low-level penalty), and spell and attack power coefficients from `SpellEffect` with documented fallbacks.
9. **Item scaling:** stats from allocations, armor and weapon damage. Exam: 200 sampled items across slots and qualities match their in-game tooltips exactly, and every item the Rust core hand-entered matches.
10. **Movement and travel:** `movement.rs` and `travel.rs`, base speeds, mounts, and snare and speed stacking.

Also `combat_estimates.rs` (`reference_attributes`, `reference_attack_dps`, `physical_damage_gain`). These are assumptions and move to `Player.Reference` (6.5).

### Rung 4: mechanics

1. **Opcode audit.** Every effect and aura opcode used by the closure is named or explicitly justified as `Other`. Verify each enum value against a known spell of this build, because modern clients renumbered several auras. Confirm the `Spell_mod.op` enum the same way (Improved Healing Wave, Tidal Focus, Booming Voice).
2. **Effect values.** `base_amount`, with per-level growth, combo points, variance and rounding as the client shows. Exam: the rank tooltips of every class-spell rank show the same ranges.
3. **Procs.** `ProcTypeMask` decoding, PPM against flat chance, charges, internal cooldowns. Exam: Rust's `Proc` records (Windfury, Seal of Command, Omen of Clarity, Bloodthrill, Sweeping Strikes) are reproduced from data plus curated rules.
4. **The spell-mod index.** `Spell_mod.Table` indexed by op and mask bit, O(1) per (spell, op). Done; findings:
   - Talent ranks are not spells in this client: the node's one spell carries every rank, and `TraitDefinitionEffectPoints` sets each effect's value per rank from a curve (TrinityCore `SpellEffectInfo::CalcValue`). Without a curve the base points hold at every rank. The Rust core kept Classic values for many reworked talents (Rogue Deflection 1/2/3% where Forever has 2/4/6%); the exam uses Forever's own tooltips (60.tools, `test/fixtures/tooltips/talents.jsonl`).
   - Shaman imbues and Rogue poisons apply their enchantment with opcode 360; the closure now follows it (Windfury Weapon's proc spell was missing).
   - Armor buffs use aura 674, not the classic 22.

   Exam:
   - every Rust `TalentSpellLink` and `TalentModifierStat` effect is reproduced by data-driven modifiers;
   - the about 14 page-local "sum the talent modifiers" helpers have one replacement.
5. **Corrections port.** The Rust core's hand-sourced facts the client lacks (deferred from rung 2), as curated rules over this data. Census of the 488 (2026-12-12): 345 are talent rank values (`TalentModifierValue`), now read from the client's curves and checked against Forever's tooltips, so nothing to port beyond the 10 whose effects this build dropped; to curate: 62 `SupplementalMechanic`s, 42 per-rank proc chances (`ProcChance::ByTalentRank`), about 40 one-off rules (proc actions, damage models, class facts), plus Barrage's empty client mask. Worker fan-out per class with the review brief; each item becomes a patch line or a `Correction` with its provenance, or is dropped with the client row that supersedes it.

### Rung 5: tooltips (done)

1. **`Template.parse`.** Parses 100% of the closure's descriptions, aura descriptions and description variables without errors, never raises, and leaves no token as text (`test/tooltip_test.ml`). The one client typo, `$$444681s2`, reads as one `$`.
2. **`Render.formula`, `values` and `segments`.** What the renderer does, each rule with its evidence:
   - Rolls print as "lo to hi", each end rounded to the nearest with ties to even. Holy Strike's 10.5 to 13.5 reads 10 to 14 on 60.tools, and 2 to 4 in game at 25% weapon damage (wowsims/forever EV-0101).
   - A strike's flat weapon damage is scaled by its weapon percent, the scaled ends floored and ceiled (EV-0101; Ambush's template writes 28 at 250% as "70").
   - Bare tokens print their size; expressions keep the sign. Benediction's "by $m1%" holds −2, Improved Slam's `${$m1/-1000}` divides −250.
   - Values print at most two decimals; formulas keep six, like the Rust core.
   - A scaled token (`$/2;20467s1`) scales the roll's midpoint.
   - Growth per level counts from the higher of base and spell level and never goes negative.
   - Spell power and attack power count on damage, heal, leech, absorb and damage-shield effects only. Low heal ranks keep less of their spell power; damage ranks keep all of it (rung 3).
   - Official server coefficients the client lacks come from `Correction`: Swipe 3% of attack power, Thorns and Retribution Aura 6% of spell power.
   - A talent's spell carries every rank through its curves. Values read the rank from `context.talents`; formulas print every rank ("2/4/6/8/10%").
   - Taken talents and active auras modify the spells they name (`Spell_mod`), as the in-game tooltip shows them: Fire Ward reads 20% with Improved Fire Ward 2/2. A template that reads a talent's value itself (`${$s1*(1+$14748s1/100)}`) applies it once.
   - Server-side values (`$<frostdamage>`, `$apm`, `$z`) come from `overrides`, else values mode fails naming them.
   - Execute's extra Rage per point needed no rule: `$F1` is the client's chain amplitude.
3. **Exams.** `scripts/classify-tooltip-differences.mjs` names the reason for every difference; `test/tooltip_test.ml` checks every other row is equal and every listed row still differs.
   - Forever's spell tooltips on 60.tools (`test/fixtures/tooltips/spells.jsonl`): 1,314 equal. The 60 differences are hotfixes 60.tools lacks (26), the weapon-percent rule (27), helpers rendered at their own level (2), and 60.tools' own gaps (5: `$v` as 0, a dropped sign, `$z`).
   - Forever's talent tooltips: 1,210 ranks equal. The 65 differences: 60.tools signs negative values inside expressions (62), plus a template reading a removed effect, a value 60.tools prints as 0, and one with older data.
   - The Rust renderer (`test/fixtures/rust/tooltips.jsonl`, `export_everforge --tooltips`): 3,244 renders equal, 107 equal after conventions ("1 hour" for "60 min", float noise). 361 ranks changed their template since the Rust core's build and 22 spells are gone; these are counted. The 587 categorised differences:
     - 332 come from client data changed since builds 70009 and 70338;
     - 141 come from the Rust core's hand-written resolvers;
     - 34 come from the weapon-percent rule;
     - the rest are clearer output: client coefficients the Rust core left out (absorbs, damage shields), simplified expressions, decided conditions, and the Rust core's sign and unit slips.
   - Native and JS: `Selftest.tooltip_vector` (2,227 renders) is identical in both builds (`js/test/rules.test.mjs`).
4. **Settled after the rung (2026-12-13).** Per-level growth counts from a spell's base level, as Forever's logs show (wowsims/forever EV-0257: Frost Oil and Shadow Oil, 9,637 hits); `Effect.growth_levels` replaces the spell-level reading, which moved 48 spells (60.tools counts from the spell level: named differences `60tools-growth-from-spell-level`). Vindication's 68/136/204 at level 60 follows and stands. References to spells the client does not ship: Riposte, Berserking and Flamestrike's aura resolve through `Curated.Spell_alias`; the other 19 sit in text no Forever player reads and are pinned by reason in the exam.

### Rung 6: player (done)

Examined against Blizzard's Profile API (`profile-forever-eu`, read 2026-12-13): talent builds,
equipment and the game's own character sheets of real Forever characters
(`scripts/base-attributes`, fixtures in `test/fixtures/profiles/`, names never kept).

1. **Talents.** Builds checked as a whole (class, max rank, row gates of five points a row above,
   prerequisites, points by level with Legacy Talented). TraitEdge type 2 is "sufficient for
   availability": one parent with the ranks opens a node (Intimidation has two). Codes
   `<class>.<tab>.<tab>.<tab>`, one digit per node; errors say why. Exam: 2,000 real builds legal at
   their level (255 with Talented), tree totals equal the API's, every code reads back.
2. **Loadout.** Slots by InventoryType, two-hand against off-hand, unique-equipped, item class and
   race restrictions, required level, armor and weapon skills from SkillRaceClassInfo (Plate Mail
   and Mail at 40, Dual Wield at 10 for Rogues and 20 for Warriors and Hunters, from the start for
   Shamans), temporary enchants on weapons. Races map to mask bits by ChrRaces.PlayableRaceBit.
3. **Known spells.** Class, racial and equipment-skill families at the level; talent-granted
   ones with their talent (the first rank at the talent row's level); what taken talents teach.
4. **Sheet.** TrinityCore's fold: attributes ((base × base %) + flat) × total %, one floor; health
   and mana (round half to even); armor (item, enchant and bonus armor with their percents, rounded,
   then 2 × Agility; Paladins' Toughness raises bonus armor too, aura 466); attack power (3 or 2 ×
   level − 20, −10, −20 by class, plus Intellect for Mental Dexterity and Careful Aim, auras 598
   and 580); ranged attack power (2 × level − 20 Hunters, level − 20 Warriors and Rogues, else 0);
   crit, dodge and spell crit from the measured per-level rates; parry, block (shown for every
   shield class, as the game does); spell power and healing, with caster weapons' hidden spell
   power (ItemSparse Flags_4 0x200: 2 × the item's budget, 0x400: 1.25 and 3.75 ×); melee, off-hand,
   ranged (scopes' and bows' "hit with ranged weapons") and spell hit; resistances (a set spell
   two sets grant applies once); the modifier table. Trained skills on the Character
   (`Character.skills`, default the level's maximum): Defense moves dodge, parry and block by
   0.04% a point; the weapon's skill takes 0.04% melee or ranged crit a point below the maximum,
   never below 0%. Talents count when passive, in their form, and with their weapon type; stance
   passives only in their stance; granted passives scale with the talent's rank; a buff of the
   character's own class takes its talents' effect modifiers (Elemental Weapons on Rockbiter).
   Exam, 2,513 real sheets whose attributes match (out of 2,623 certain): Defense 2,507 of 2,507,
   ranged attack power 2,506 of 2,507, melee hit 2,506 of 2,507, block 2,511, resistances 2,505 to
   2,506, spell hit 2,501 of 2,507, healing 2,487 of 2,507, spell power 2,486, attack power 2,479,
   armor 2,466, parry 2,454, spell crit 2,447, melee crit 2,407 (whole weapon-skill points, which
   the profiles do not report), dodge 2,386, mana 1,976 of 1,977, health 2,104. The rest is logout
   state: health below maximum; Rockbiter Weapon and aspects (32 of 33 attack power misses match
   one rank through the Character buffs path); Paladin auras and +100 armor on 29 Warriors and
   Paladins from level 41; six Shamans whose Maelstrom Weapon spell hit was off at logout while
   96 show it. The level 60 rates equal wowsims/forever's published ones.
5. **Reference presets.** 101: per class, role and level band the most common build legal
   without Legacy perks and the median gear of real characters (`curation/presets.tsv`); each an
   `Assumption` that says so. Missing: a level 10 Restoration Shaman (one character listed).

Decided: below level 10, Hunter and Shaman base attributes and the per-level rates are Classic's,
interpolated to the first measured level, with historical provenance. The API lists no character
below 10 and no other public source has Forever sheets there; levels 1 to 9 last minutes of play.

### Rung 7: simulation

1. **Rng** (done).
2. **`Evaluate.cast`.** Base amount → coefficient → low-level penalty → modifiers → mitigation or resistance → hit and crit → periodic schedule. Also `best_rank`, `stat_weights` and `time_to_oom`.
3. **`State`,** the engine's view.
4. **`Policy`:** priorities and conditions; JS callbacks through the bindings.
5. **`Engine`:**
   - casts, global cooldowns, channels, swing timers (next-melee abilities, Heroic Strike/Maul queueing), auras and ticks, procs, resources and regeneration, cooldown categories;
   - incoming damage for healers and tanks, overhealing, threat;
   - logging behind the `log` option.
6. **`Pursuit`:** kiting and escape geometry (Earthbind kiting, Frost Shock escapes, travel routes).
7. **Class resource models.** These were `EnergyPoolRules`, `RagePoolRules`, `ComboPointPoolRules`, Furor, Omen, totems and the totem-slot planner (`optimize_resto_totems`), seals and judgements, forms and shapeshift costs, pets with their happiness and abilities, Warlock Life Tap and demons, Shaman imbues (`ImbueEstimate`). Each is implemented on top of the engine with data first and curated rules second.
8. **`Monte_carlo`** and stat weights by simulation.

Exam: every sim-like model of the site (kiting, proc odds, refill policies) gives equal results with fixed seeds, and the engine's means equal `Evaluate`'s over 10,000 runs within 0.5%.

### Rung 8: assets

Done already: the npm package's entry points (`iconFile`, `cdnBase`, `everforge-assets/node`
with `iconsDir`, `iconPath`, `copyIcons`), the `npx everforge-assets copy <dir>` CLI, and
`Icon.Self_hosted` / `iconUrl(icon, { base })` in the library (D12).

`npm run assets`:

1. Collect every icon in the shipped data: spells, items, classes, talents, skill lines and role atlases. Since scope decides the data (D10), the package grows only with it.
2. Reuse first: anonyfox.com already has 1,257 icons as 64 px WebP from the client (`web/assets/static/wow-forever/**`), and every Rust `Icon` record pairs its asset path with its FileDataID (`data/forever/src/icon.rs`). Map FileDataID → file and copy, renamed to texture names. For the rest, extract from the installed client's CASC (BLP → lossless WebP at the native 64 px), and fall back to Blizzard's render service at 56 px.
3. Write `assets/icons/<name>.webp` and `assets/manifest.json`, with FileDataID, name, size, SHA-256 and source.
4. Add the opam package `everforge-assets`: the same files in dune's `share` section and an `Everforge_assets.dir : unit -> string` built on dune-site.

Exam: every `Icon.asset_path` in the data resolves to a file and every file is referenced; the package works from Node, from a Vite build, from jsDelivr (checked after the first publish) and from OCaml.

### Rung 9: the JS API

- **Everything the OCaml facade offers,** as camelCase functions over frozen plain objects with string enums:
  - `spell(id)`, `ability(slug)`, `abilities({class, race})`;
  - `talents(class)`, `talentBuild(...)`, `item(id)`, `items({slot, quality})`;
  - `character({...})`, `sheet(character)`, `evaluate(sheet, spellId, target)`;
  - `simulate(scenario, policy, {seed})`, `tooltip(spellId, ctx)`.
- **Policy callbacks in JS** receive a read-only state object.
- **Errors** are typed classes: `NotImplementedError`, `InvalidBuildError` and others, each with the OCaml message.
- **Exam:** `.d.ts` coverage of 100% of `entry.mjs`; the api-surface snapshot; doc comments with an example for every export; a JAVASCRIPT.md and an OCAML.md guide, as chatoyant has.

### Rung 10: parity exam against anonyfox.com

Export fixtures from the Rust core with a small export binary added there. It does not touch
pages. The fixtures are committed here (`test/fixtures/rust/`), with the Rust commit they came
from, because the Rust core will be deleted afterwards (O5) and this exam must keep running
without it. Inputs are each model's presets; outputs are numbers and rendered tooltips. Then
rebuild each category of the site's tools as an everforge example (`examples/`, in OCaml and
JS), with equal numbers. These examples are the starting point for the dedicated WoW site.

| Category | What to rebuild | Site models |
| --- | --- | --- |
| A | Healing per mana, time to OOM, rank and downrank choice | healing_wave, lesser_healing_wave, chain_heal, riptide, healing_touch, regrowth, rejuvenation, wild_growth, tranquility, holy_light, flash_light, holy_shock, divine_favor, healing_stream, nature_swiftness, light, seal_light, hot_reference |
| B | Mana economy over a fight | mana_spring, mana_tide, water_shield, lightning_shield, wisdom, seal_wisdom, innervate, judgement, cleansing, fire_resistance_totem |
| C | Spell damage, DoTs, rank and shared-cooldown choice | lightning_bolt, chain_lightning, lava_burst, the shocks, wrath, starfire, moonfire, insect_swarm, hurricane, exorcism, holy_wrath, hammer_wrath, holy_shock, light_vigil, consecration, stormstrike, fire_nova, magma and searing totems |
| D | Melee and weapon damage, armor, imbues and procs | claw, shred, rake, rip, ferocious_bite, ravage, maul, swipe, lacerate, primal_bite, holy_strike, the seals, the imbues, windfury_totem, flametongue_totem, the aspects, faerie_fire, imbues |
| E | Energy, Rage and combo points | cat_form, bear_form, berserk, bash, pounce, shifting_power, cower, prowl |
| F | Threat | fury, salvation, cower, stoneclaw, holy_shield, rockbiter, swift_judgement |
| G | Mitigation, resistances, absorbs, reflected damage | the forms, auras, resistance totems, stoneskin, windwall, retribution_aura, thorns, bulwark, sacrifice, divine_protection, divine_shield, protection |
| H | Stat buffs | kings, might, mark, gift, strength, grace, wisdom |
| I | Movement, kiting, travel | aquatic_form, cheetah, pack, dash, travel_form, frost_shock, earthbind and earthbind_kiting, freedom |
| J | Cooldown and global-cooldown windows | divine_protection, divine_shield, hammer, repentance, the swiftness spells, swiftmend, hibernate, roots, soothe_animal, natures_grasp, the cure detours |
| K | Totem slot planning | call_elements, projection, totemic_recall, the totem pages, totems |
| L | Cures and dispels | abolish_poison, cleanse, purify, cure_poison, remove_curse, cleansing, cures |
| M | Resurrection budgets | ancestral_spirit, redemption, rebirth, revive, reincarnation |
| N | Talent-point legality | about 24 models |

Exam: every fixture is equal. A difference is resolved either by fixing everforge or by
documenting a client change since the Rust core's build (70291 → 71346), with evidence.

Hand-over check before the Rust core is deleted: every evidence file of `data/forever`
(README notes, `ABILITY_AVAILABILITY.json`, `ABILITY_COVERAGE.md` policy, test comments with
sources) has a counterpart in `curation/` or `lib/curated`, listed in `docs/handover.md`.

### Rung 11: release

1. Versioning: `<semver>+wowf.<build>`, for example `0.1.0+wowf.71346`. A new client build is at least a minor bump.
2. Port chatoyant's release Makefile: npm, opam and the git tag in lockstep, with a dry run.
3. Generated odoc API documentation.
4. Publish `everforge` and `everforge-assets` on npm and opam with `NOTICE.md` in both (D13). The assets package version follows the library's.

### Rung 12: maintenance

**When Blizzard ships a new client build:**

1. Bump `ingest/build.json` and run `npm run ingest`.
2. Generate `npm run diff-build`: added, removed and changed spells, effects, items and talents.
3. Review the diff against `curated/`. Corrections that the client now carries are retired; new availability questions go to the ledger.
4. Run `npm test` and the rung 10 exam.
5. Commit one build bump with the diff report.

**Applying a Blizzard patch note** (D11):

1. Add `curation/patches/<date>-<slug>.tsv` with the note's URL and one line per changed value.
2. `npm test`. The generator rejects unknown targets or fields; the ledger shows the change.
3. Commit with the note's link. Release as a patch version.

**Adding items, sets, recipes or extra spells** (D10): `npm run scope -- add item <id>`, or
one line in `curation/scope/`, then `npm test` and `npm run assets`.

**Adding an ability-specific rule:**

1. Check whether data already covers it (spell mods, procs).
2. If not, add a curated `Correction.Rule` with provenance and implement it once in `mechanics` or `sim`, never in an app.

**Adding a tool:** it lives in the app, not here. If it needed a formula the library did not
have, add that formula to `rules` with tests first.

## 9. Port map: Rust core → everforge

| Rust (`data/forever/src`) | everforge |
| --- | --- |
| `ids.rs` | `basics/id.ml` |
| `classes.rs`, `races.rs`, `factions.rs` | generated `data/*` plus `catalog/{class,race,faction}` |
| `specs.rs`, `roles.rs`, `background.rs` | rung 2.1 (`catalog/spec`, `catalog/role`); talent backgrounds as assets |
| `icon.rs` | `catalog/icon` (FileDataID plus name plus URLs). Atlas regions in 2.1. |
| `abilities/**` (more than 300 `*Facts` structs) | data (`Spell`, `Ability`), plus `Spell_mod` and `Proc`, plus curated rules (D4) |
| `abilities/effect.rs`, `proc.rs`, `resource.rs`, `damage.rs` | `mechanics/{effect,aura,proc}`, `Schema.cost` |
| `talents/**` | generated trait graph plus `catalog/talent`, `player/talents` |
| `tooltip_render*.rs` | `tooltip/{template,render}` |
| `attributes.rs`, `base_mana.rs`, `client_levels.rs` | `rules/attributes`, `curated/base_stats` |
| `magic_resistance.rs`, `threat.rs`, `movement.rs`, `travel.rs` | `rules/*` |
| `spell_rank_scaling.rs` | `rules/spell_scaling` |
| `combat_estimates.rs` | `player/reference` |
| `items/**` | generated items plus `catalog/item`, `rules/item_scaling` |
| `poisons/**` | data (spells and enchants) plus curated names |
| `encounter_spells.rs`, `encounter_debuffs/**` | `curated/encounters` |
| `legacy.rs` | `curated/legacy` |
| `shaman_*.rs`, `paladin_cleansing.rs`, `priest_shield.rs` | data plus rung 7.7 class models |
| `october_patch_tests.rs` | rung 2.6 corrections plus rung 10 fixtures |
