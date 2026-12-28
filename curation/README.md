# curation

Hand-kept inputs to the generator: what everforge knows that the client tables do not say. Plain
tab-separated text, one fact a line, each with its source. The generator (`gen/`) validates every
line against the snapshot in `inputs/` and fails with the file and line when something does not
resolve. Blizzard's own later changes need no file here: the client's hotfix tables
(`inputs/<build>/hotfixes/`) carry them and the generator applies them.

| File | What it holds | Made by |
| --- | --- | --- |
| `scope/` | Which items, sets, enchants, recipes and extra spells ship | Hand |
| `availability.tsv` | Whether a player can learn a spell in Forever: verified, quarantined, removed | Hand, plus `scripts/apply-reviews.mjs` from `review/<class>.tsv` |
| `corrections.tsv` | Server facts the client lacks (threat, coefficients, rules) | `scripts/port-corrections.mjs` from `review/corrections/` |
| `base-attributes.tsv` | Base Strength to Spirit per race, class and level | `scripts/profiles/` (Blizzard's Profile API) |
| `sheet-curves.tsv` | Per class and level: dodge and crit per Agility, spell crit per Intellect, bases | `scripts/profiles/curves/` |
| `presets.tsv` | Typical real characters per class, role and level band | `scripts/profiles/presets.py` |
| `learn-levels.tsv` | The level a player gets a spell where the client's level is not it | Hand |
| `slugs.tsv` | Public slugs that differ from the generated ones | Hand |
| `text.tsv` | English text the exports lack: rows and changed templates that only hotfixes carry, in German | Hand |
| `review/` | The evidence behind availability and corrections | Hand (closed reviews) |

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

## availability.tsv

`spell	status	date	source	note`. A spell row, a tooltip or a SkillLineAbility row does not make
an ability playable; this ledger does. `verified` (seen in Forever), `quarantined` (in the client,
no way to learn it in Forever), `removed` (gone). Spells without a row are `Unverified`. Read into
`Curated.Availability`.

## corrections.tsv

Facts the client does not carry: server behaviour from Blizzard's notes, Forever measurements
(wowsims/forever evidence), Classic-era estimates the server may still use, and modelling
assumptions, each with its provenance. Read into `Curated.Correction`; the catalog never edits
client records.

Do not edit it by hand. It is built from the per-class reviews in `review/corrections/`
(verdicts `port-value` and `port-rule`) by `node scripts/port-corrections.mjs`, and `npm test`
fails when the two disagree. To change a fact, change its review row (with evidence) and rerun
the script. `review/corrections/MEASURE.md` lists what is estimated rather than measured.

## text.tsv

English text the client does not provide. Rows that exist only through the client's hotfixes
carry the client's locale (German on the owner's machine), and wago.tools has no export
of them (they are encrypted in the build), so their `*_lang` columns are empty. One line fills
one cell:

```
table	id	column	text	source
ItemSparse	280931	Display_lang	Justice Gloves	https://www.60.tools/items/280931-justice-gloves
```

A hotfix can also change what the template of an exported row reads (Explosive Trap's burn moved to
a spell of its own), and then the English export names values the spell no longer has. The generator
compares the values both texts read, prints every shipped spell whose English text is out of date,
and takes the corrected text from a line here.

The generator fails when a line targets a missing row, a cell that already has text no hotfix
changed (an export started carrying it: delete the line), or reads other values than the hotfix. Every scoped item must end up with an English name;
`test/catalog_test.ml` checks it.

## base-attributes.tsv, sheet-curves.tsv, presets.tsv

Measured from real Forever characters through Blizzard's Profile API; how is in
[`scripts/profiles/README.md`](../scripts/profiles/README.md). The API lists
no character below level 10: base attributes there are Classic's values, dodge follows from crit, and
the `source` column says so. Crit per Agility and spell crit per Intellect are the client's own
(`PlayerExpectedStat`) at every level.

## learn-levels.tsv

`spell	level	source`. An ability's learn level is the client's spell level, or its talent's row; a
line here replaces the client's level for a spell a quest gives later (Mage Study). `level` is the
quest's level, as pages about the quest state it. Only proven cases, each with its source.

## slugs.tsv

`generated_path	slug	note`: a public slug for an ability whose client name makes a poor one
(Moonkin Form's spell is "Moonkin Form (Shapeshift)"). Slugs are stable once published.

## review/

The closed reviews whose verdicts feed the files above: `<class>.tsv` and `items.tsv` record, per
ability rank, how the Rust core of anonyfox.com and the client build 71346 differed and which one
the evidence supports; `corrections/` holds the facts from outside the client with their sources.
They are the provenance behind `availability.tsv` and `corrections.tsv`, kept as evidence.
