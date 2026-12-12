# Rung 4.5: porting the Rust core's facts from outside the client

The Rust core (anonyfox.com `data/forever`, `~/projects/QuantumPylonLabs/anonyfox.com/data/forever`)
marks 488 facts with a source outside the client: `MechanicSource::HistoricalEstimate`,
`CommunityExtraction` or `OfficialPatchNotes`. 341 of them are talent rank values, which
everforge now reads from the client (`TraitDefinitionEffectPoints` curves, checked against
Forever's own tooltips), so they are not reviewed. The other 133 are here, one JSON line each, in
`curation/review/corrections/<class>.input.jsonl`:

| Key | Meaning |
| --- | --- |
| `id` | `file:line` of the source marker in the Rust crate. Use it as the row key. |
| `source`, `citation` | Rust's source kind and, when given, its URL or note. |
| `record` | The Rust record holding the fact (`SupplementalMechanic`, `Proc`, ...). |
| `rust` | The record's source text. Open the file for context (comments, the ability's other data). |

## What everforge already knows

everforge is built from client build **1.60.1.71346** (WoW: Forever) with hotfixes applied. It
reads, per spell: every effect row (opcode, aura, base points, per-level growth, combo points,
variance, coefficients, trigger spell, family mask), aura options (proc chance, charges, proc
flags, internal cooldown, procs per minute), durations, cooldowns, costs, ranges; per talent: the
node's spell and each effect's value per rank. Where to look:

- `.cache/dump/spells.jsonl`: every shipped spell as JSON (effects with `opcode`, `aura`,
  `base_points`, `misc`, `trigger`, ...). `.cache/dump/talents.jsonl`: every talent node.
- Raw client tables: `inputs/wowf-1.60.1.71346/<Table>.csv.gz` (read with `gzip -dc`): `Spell`,
  `SpellName`, `SpellEffect`, `SpellAuraOptions`, `SpellProcsPerMinute`, `SpellCooldowns`,
  `TraitDefinition`, `TraitDefinitionEffectPoints`, `CurvePoint`, ... Hotfixed rows are in
  `inputs/wowf-1.60.1.71346/hotfixes/`. Older builds the Rust files came from:
  `.cache/reference/wowf-1.60.1.<build>/`.
- Forever's rendered talent tooltips: `test/fixtures/tooltips/talents.jsonl`.
- Opcode and aura names: `lib/mechanics/effect.ml`, `lib/mechanics/aura.ml`; proc flags:
  `lib/mechanics/proc.ml`.

A talent's rank value is the curve value of its effect at that rank, else the effect's base
points. A proc's chance is the aura options' `ProcChance` (or procs per minute). Aura 4 (dummy)
and effect 3 (dummy) carry numbers whose meaning lives in server scripts.

## Your job

Work only on the class you were given. **Do not build or run dune, npm or cargo; do not edit
anything outside your output file.** Other workers run at the same time.

For every input line, decide what the fact is in Forever today and write one row into
`curation/review/corrections/<class>.tsv` (tab-separated, header line first):

```
id	verdict	spell	field	values	provenance	evidence	action
```

- `id`: the input's `id`.
- `verdict`, one of:
  - `client-covers`: build 71346's own data states this fact (same value, or a newer value the
    client changed to). Cite the row (table, ID, column, value). Nothing is ported.
  - `port-value`: a number the client lacks or holds only in a dummy/script effect, that a
    calculator needs (a proc chance per rank, a threat bonus, a damage share). It becomes a
    correction.
  - `port-rule`: a mechanic that is not one number (Sweeping Strikes' extra-target damage,
    "refreshes Judgement", a threat formula). It becomes a named rule with parameters.
  - `drop`: obsolete or wrong: the spell or talent is gone or reworked in 71346, or newer,
    better evidence contradicts it. Say what supersedes it.
  - `needs-owner`: evidence cannot decide; only an in-game test can. Say exactly what to
    measure (spell, rank, setup, what to read off).
- `spell`: the client spell ID the fact belongs to (the talent node's spell, the aura, or the
  ability rank). For per-rank facts on separate rank spells, one row per spell is fine.
- `field` (for `port-value`): `proc_chance`, `effect_value:<index>`, `coefficient:<index>`,
  `cooldown_ms`; for `port-rule`: `rule:<snake_case_name>`. Empty otherwise. Use
  `effect_value:<i>` only when effect `<i>` of that spell is the slot that holds this number
  (check its opcode and aura); a number with no such slot (a multiplier, a threat bonus) is a
  `port-rule` with the number in its parameters.
- `values`: comma-separated, one per rank (talent ranks or ability ranks), in the client's units
  (percent, milliseconds, raw points). For a rule: its parameters as compact JSON.
- `provenance`, one of: `official:<url>|<yyyy-mm-dd>` (a Blizzard post that applies to build
  71346), `measured:<yyyy-mm-dd>|<note>` (only when Rust records an in-game measurement and says
  so), `historical:<source>` (CMaNGOS, vmangos, a classic database, wowhead classic: name it),
  `assumption:<what>`. Rust's own source kind is the starting point; check it.
- `evidence`: what you looked at, briefly (rows, Rust comment, URL, quote under 15 words).
- `action`: anything the porter must know (e.g. "replace the curve value", "server-side only").

Rules:

1. **Before porting, check the client.** Many facts Rust curated by hand are client data in 71346
   (a proc chance in `SpellAuraOptions`, a value in an effect or curve). Look first; port only
   what the client does not say.
2. **The client build wins over earlier notes.** An official note older than the change in the
   client data does not override it. A note that announces a value the client does not have
   (a server-side change) is a `port-value` with `official:` provenance.
3. **Official notes.** For `OfficialPatchNotes` facts, open the cited URL and confirm the value
   and date. Search Blizzard's WoW: Forever notes and blue posts when Rust gives none.
4. **Historical estimates** stay estimates: keep them only if Forever's data neither confirms nor
   contradicts them and a calculator needs them; name the historical source you could verify.
5. Accuracy over speed. Every verdict rests on evidence you actually looked at.

End with a short summary: counts per verdict, and the `needs-owner` rows in one line each.

## Second pass: settling the estimates without an in-game test

Rows whose `action` starts with `measure:` (listed in `MEASURE.md`) carry Rust's value as an
estimate. Settle each one from evidence, in this order:

1. **The client's attribute flags.** `node scripts/spell-attributes.mjs <spell ids>` prints a
   spell's `SpellMisc` flags by name (TrinityCore master's `SpellAttr0..15`, whose comments in
   `.cache/tc/SharedDefines.h` explain each flag). Forever runs Blizzard's modern engine, which
   acts on these flags: `COOLDOWN_ON_EVENT` (cooldown starts when the effect ends),
   `EXTRA_INITIAL_PERIOD` (a periodic aura ticks on apply), `CANT_CRIT`, `PERIODIC_CAN_CRIT`,
   `DOESNT_RESET_SWING_TIMER_IF_INSTANT`, `NO_ACTIVE_PETS`. Check the helper spells too (a
   totem's passive, a form's passive). A flag decides a question when its documented meaning
   answers it; say which flag.
2. **Effect rows.** Immunities are `MECHANIC_IMMUNITY` auras (77) whose misc value is the
   mechanic (disarm is 11 in `SpellMechanic`), proc rates are aura options, and so on.
3. **Published observations of Forever**, then of Classic Era, Season of Discovery or
   Hardcore (the same engine): Blizzard posts, Wowhead comments with numbers, Reddit or forum
   posts with combat logs, addon source code (e.g. swing-timer addons that list which spells
   reset the swing). Cite the URL and what it shows.
4. Classic emulators (CMaNGOS, vmangos) only as a historical fallback.

Then rewrite the row in your class file: keep the verdict (`port-rule`/`port-value`), set
`values` to what the evidence says (Rust's value if confirmed), and set `provenance` to
`client:<table and flag or row>` for client evidence, `official:<url>|<date>`,
`measured:<date>|<url, what was observed>` for a published in-game observation of Forever or
Classic Era with numbers or a log, or keep `historical:` when only emulator code supports it.
Replace `measure:` in `action` with `settled: <one line>` when decided, or keep it, prefixed
with the best evidence found, when nothing decides it. Change no other rows.

## Third pass: published Forever measurements (wowsims/forever)

`.cache/wowsims/evidence/` holds the 274 evidence files of wowsims/forever (pinned commit in
`.cache/wowsims/HEAD`): Forever combat-log and character-sheet measurements, each with its claim,
sources, game build and date. Many measure what the corrections hold as estimates (threat per
rank, damage shares, proc behaviour). For every `port-value`/`port-rule` row of your class whose
provenance is `historical:` or `assumption:`, search the evidence (`grep -ril` by spell name and
ID) and, where a file measures that fact on Forever:

- set `values` to the measured value or rule (keep the same `field`; extend the parameters when
  the measurement says more, e.g. threat as a multiple of damage instead of a flat bonus),
- set `provenance` to `measured:<the file's date, or its last date>|https://github.com/wowsims/forever/blob/master/docs/evidence/<file>`,
- say in `evidence` what the file measured (counts, levels) and how it differs from Rust,
- set `action` to `settled: <one line>`.

A measurement from Classic Era, Season of Discovery or another game (the file says so) is not a
Forever measurement: keep `historical:` and mention it. Where a file contradicts a `client-covers`
or `drop` row, do not change that row; list it at the end of your summary. Change only your file.
