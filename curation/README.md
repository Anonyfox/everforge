# curation

Hand-kept inputs to the generator: **what** the library ships beyond the automatic spell
closure (`scope/`), and **which client values Blizzard has changed** since the pinned build or
never put in the tables (`patches/`). Plain tab-separated text, so adding an item or a patch
note is one line and a rebuild. The generator validates every line against the snapshot and
fails with the file and line number when something does not resolve.

Typed evidence that is code rather than a value (a mechanic no table can express, Legacy perks,
base stats) lives in `lib/curated` instead. Planned in PLAN.md, decisions D10 and D11; the
generator starts reading these files in rung 2.6 (patches) and 2.7 (scope).

## scope/

Player spells need no scope: every class, race, pet, talent and profession spell is reached
from the client's own skill lines and trait trees. Scope lists the rest, the things only worth
shipping when someone cares about them.

| File | Columns | A line pulls in |
| --- | --- | --- |
| `items.tsv` | `id`, `slug`, `group`, `note` | the item, its effects' spells, its set, its icon |
| `item-sets.tsv` | `id`, `slug`, `note` | the set, all its items and its bonus spells |
| `enchants.tsv` | `id`, `slug`, `note` | the enchant, its spell, the items that apply it |
| `professions.tsv` | `skill_line`, `slug`, `recipes` | `all`, `none` or `listed` (then `recipes.tsv`) |
| `recipes.tsv` | `spell`, `note` | the recipe, its reagents and its result item |
| `spells.tsv` | `id`, `slug`, `group`, `note` | extra spells: encounter abilities, world buffs |

`group` is a short word used for listings (`weapon`, `armor`, `relic`, `consumable`,
`reagent`, `skill-book`, `travel`, `encounter`, ...). `slug` is the public, stable name; it never
changes once published. Lines starting with `#` are comments.

Rules the generator enforces:

- The ID exists in the snapshot. When `ItemSparse` holds rescaled duplicates (Thunderfury is
  19019 at item level 80 and 289294 at 45), the line names the live row and the note says why.
- Slugs are unique per file and lower-case kebab.
- Removing a line is a breaking change for users of that slug, so it goes in the changelog.

## patches/

One file per source, named `<date>-<slug>.tsv`, for example
`2026-09-24-warrior-tuning.tsv`. The header says where the values come from; each line
overrides one field. The generator applies the overrides to the generated records, so every
consumer sees the patched value at zero runtime cost, and it writes a ledger
(`Patches.all`) that keeps the client's original value and the source of each override.

```
# source	official	https://worldofwarcraft.blizzard.com/en-us/news/...	2026-09-24
# title	Warrior class tuning
#
# target	field	values	was	note
ability:bloodthrill	aura.proc_chance	4,8,12,16,20	0,0,0,0,0	Rank 1 to 5
spell:12294	effect.0.base_points	85		Mortal Strike
item:19019	delay_ms	1900	1900	unchanged speed, listed for the note
```

- **`source`:** `official <url> <date>` (Blizzard's notes), `measured <date> <note>` (in game,
  combat log), or `historical <source>` (Classic-era estimate; flagged as unverified
  everywhere it shows).
- **`target`:** `spell:<id>`, `item:<id>`, `enchant:<id>`, or `ability:<slug>`, which spreads
  comma-separated values over the ability's ranks in order.
- **`field`:** one of a closed list the generator knows (`cast_time_ms`, `cooldown_ms`,
  `gcd_ms`, `duration_ms`, `range_yards`, `cost.<power>`, `effect.<i>.base_points`,
  `effect.<i>.coefficient`, `effect.<i>.period_ms`, `aura.proc_chance`, `aura.ppm`,
  `aura.max_stacks`, `item.delay_ms`, `item.stat.<code>`, `item.armor`, ...). An unknown field
  is an error, never ignored.
- **`was`** (optional): the client value the override was written against. When a new client
  build changes that value, `npm run patches:check` says so, and it lists every override the
  client now carries itself, so it can be deleted.

## text.tsv

English text the client does not provide. Rows that exist only through the client's hotfixes
(D15) carry the client's locale (German on the owner's machine), and wago.tools has no export
of them (they are encrypted in the build), so their `*_lang` columns are empty. One line fills
one cell:

```
table	id	column	text	source
ItemSparse	280931	Display_lang	Justice Gloves	https://www.60.tools/items/280931-justice-gloves
```

The generator fails when a line targets a missing row, or a cell that already has text (an export
started carrying it: delete the line). Every scoped item must end up with an English name;
`test/catalog_test.ml` checks it.

## corrections.tsv

Facts the client does not carry: server behaviour from Blizzard's notes, Classic-era estimates
the server may still use, and modelling assumptions, each with its provenance. Read by the
generator into `Correction` (`lib/curated/correction.ml`); the catalog never edits client
records.

Do not edit it by hand. It is built from the per-class reviews in `review/corrections/`
(verdicts `port-value` and `port-rule`) by `node scripts/port-corrections.mjs`, and
`npm test` fails when the two disagree. To change a fact, change its review row (with
evidence) and rerun the script. `review/corrections/MEASURE.md` lists the estimates an in-game
measurement would confirm.
