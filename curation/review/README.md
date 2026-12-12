# Parity review: Rust core (builds 70009 to 70338) against everforge (build 71346)

Input per class: `curation/review/<class>.diffs.json`, produced by
`npm run parity:abilities && node scripts/triage-parity.mjs`. Each entry is one field of one
ability rank where the Rust core (anonyfox.com `data/forever`, exported in
`test/fixtures/rust/abilities.jsonl`) and everforge's generated data disagree, with the raw
client value in both builds:

| Key | Meaning |
| --- | --- |
| `slug`, `rank`, `spell` | Rust ability, rank number, client spell ID. |
| `field` | `cast_ms`, `cooldown_ms`, `gcd_ms`, `duration_ms`, `cost`, `required_level`, `description`, `aura_description`, `missing`, or `effect <index>.<column>`. |
| `rust` | Rust's value (integers: `variance` in millionths, `per_level` in thousandths, `sp`/`ap` coefficients in millionths). |
| `everforge` | everforge's value, as generated from build 71346. |
| `rust_build` | The client build the Rust file was taken from. **Each Rust ability file names its own build in its first lines** (`// Exact client build 1.60.1.70291`); files differ (70009, 70170, 70245, 70291, 70338). |
| `client_rust_build`, `client_71346` | The raw client value in the Rust file's build and in 71346, same units. |
| `verdict` | The automatic triage (below). |

Second input per class, when it exists: `curation/review/<class>.families.json`, the
differences in **rank families** (which spells form an ability, their rank numbers, their learn
levels), from `scripts/parity-families.mjs`:

| `kind` | Meaning |
| --- | --- |
| `ranks_differ` | Rust and everforge group different spells or rank numbers. Typical causes: an old rank the client still has but Forever no longer teaches (Holy Shock's classic ranks, a level-60 book rank), a rank Blizzard added (a new Ferocious Bite rank 1), or Rust curation. |
| `levels_differ` | Same ranks, different learn level. everforge's `learned_at` is the trainer level (`SpellLevels.SpellLevel`), Rust's `required_level` too. Talent-granted spells show 1 in everforge until talents land (rung 2.5): note them as `needs-talents`, no research. |
| `missing` | A Rust family everforge does not form. Spells that moved into the trait trees (Lava Burst) are `needs-talents`; spells with no rows left are `removed-or-moved`. |

For each, decide **which ranks a player can learn in Forever today** and cite the evidence: the
SkillLineAbility rows in both builds, trainer or patch notes, Rust's comments and
`ABILITY_AVAILABILITY.json` in anonyfox.com `data/forever`. Write one row per entry into the same
`<class>.tsv` with `field` = `family`, verdict one of `client-change`, `rust-correction`,
`removed-or-moved`, `needs-talents`, `needs-owner`, and in `action` the rank list that should ship
(`ranks: 13165,14318,...`) when it differs from everforge's.

## Automatic verdicts

- `client-change`: the Rust file's build matched Rust and build 71346 matches everforge. The client
  itself changed. Do not re-check these one by one; do check them against patch notes in
  aggregate (task 3).
- `rust-curated`: the Rust file's build already matched everforge, so Rust deliberately differs
  from its own client: a correction, an estimate, a normalisation, or a bug.
- `other`: not decidable mechanically: text changes, missing spells, levels, composite fields.

## Your job

Work only on the class you were given. **Do not build or run dune, npm or cargo; do not edit
anything outside the two output files.** Other workers run at the same time.

1. **Every entry whose verdict is not `client-change`:** decide what it is and write one TSV row.
   Read the Rust source for the ability (`~/projects/QuantumPylonLabs/anonyfox.com/data/forever/src/abilities/<class>/...`,
   found with `grep -rn '"<slug>"'`), its comments and the crate README
   (`data/forever/README.md`), which records provenance for deliberate corrections. Read the raw
   client rows yourself when needed: `inputs/wowf-1.60.1.71346/<Table>.csv.gz` (current) and
   `.cache/reference/wowf-1.60.1.<build>/<Table>.csv.gz` for each Rust build, with `gzip -dc`.
   Before calling Rust wrong, check the value in the Rust file's own build: a value that matches
   its build is not wrong, it is a `client-change`.
2. **Final verdicts:**
   - `client-change`: the client data changed between the builds; everforge is right.
   - `rust-normalised`: same fact, different representation (line endings, rounding, units, rank
     numbering). Nothing to do.
   - `rust-correction`: Rust deliberately overrides the client with evidence (official notes,
     in-game measurement). Say whether the evidence still applies to build 71346. If it does,
     propose a patch line (task 4).
   - `rust-estimate`: Rust used a historical or assumed value. Say whether it should carry over
     as a `historical` patch line or be dropped now that the client has a value.
   - `rust-wrong`: Rust was wrong for its own build. Nothing to carry over.
   - `everforge-wrong`: everforge reads, joins or roots the data wrong. Explain exactly (table,
     column, row) so it can be fixed in the generator.
   - `removed-or-moved`: the spell left the player data (for `missing`): say where it went (other
     skill line, other rank IDs, gone) with the row evidence. **First check that the spell still
     exists at all** (`SpellName` row in 71346): a SkillLineAbility row can outlive its spell
     (Blessing of Light 19977 has an orphaned row but no spell left), and a deleted spell is
     `removed-or-moved`, never an owner question.
   - `needs-owner`: you cannot decide from evidence. Say what would decide it.
3. **Patch notes.** Search Blizzard's official World of Warcraft: Forever patch notes and hotfix
   posts (worldofwarcraft.blizzard.com news, the official forums' blue posts) for this class's
   changes between the two builds (roughly September to December 2026). For each
   `client-change` group (e.g. "Lightning Bolt ranks rebalanced"), cite the note that announced it
   if one exists. Flag any note that announces a value the client does **not** have: that is a
   server-side change everforge needs as a patch line.
4. **Patch lines.** First check the client's hotfixes: `inputs/wowf-1.60.1.71346/hotfixes/<Table>.csv.gz`
   holds every row Blizzard hotfixed after the build (decoded from the installed client's
   cache, same columns as the base table plus `HotfixStatus`, 1 = valid, 2 = removed). everforge
   already applies them, so a note whose values are in that file needs no patch line; say
   `client-change (hotfix)` and cite the row. When the live game differs from build 71346 with evidence, write lines in the
   format of `curation/README.md` (section patches/) into `curation/review/<class>.patches.tsv`.
   Never invent values; every line carries its source. **Build 71346 is newer than any preview or
   beta note.** A note that predates it never overrides the client: Blizzard often changes values
   between a preview and the shipped build. Propose a patch line only for a live hotfix or note
   published after the build went live, or for an in-game measurement, and say why the client is
   out of date. Otherwise record the mismatch as `needs-owner` with both values.

## Output files

`curation/review/<class>.tsv`, tab-separated, with this header, one row per non-`client-change`
entry plus one row per patch-note group from task 3 (`field` = `notes`):

```
spell	slug	rank	field	rust	everforge	verdict	evidence	action
```

- `evidence`: concrete and checkable: a file and line, a table row (`SpellEffect ID 685706`), or a
  URL with its date. No guesses presented as facts.
- `action`: `none`, `patch` (a line is in the patches file), `generator: <what to change>`, or
  `owner: <question>`.

`curation/review/<class>.patches.tsv`: only if task 4 found anything.

End your run with a short summary: counts per verdict, the generator fixes you found, the
patch lines you proposed, and anything that needs the owner.
