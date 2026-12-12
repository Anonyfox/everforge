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
