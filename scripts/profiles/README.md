# Base attributes from Forever's character profiles

How `curation/base-attributes.tsv` is made (2026-12-13). Blizzard's Profile API gives each
character's base attributes (`/profile/wow/character/{key}/statistics`, `base`, namespace
`profile-forever-eu`): before gear and before percentage racials.

1. `guilds.py` probes guild slugs and keeps the rosters that exist (210 guilds, about 14,000
   characters).
2. `collect.py` fetches the statistics of every member at level 10 or above (the API indexes no
   lower level) into `.cache/profiles/stats2.jsonl` (gitignored: character data stays local).
3. `fit.py` fits base = class row (class, level) + race offset. The ten race offsets are Classic's
   and the Skyborne ones of EV-0093, each confirmed by the data; the class rows are read per level.
4. `emit.py` writes the table for the 56 legal pairs: levels 10-60 measured, levels 1-9 from the
   Classic class rows (`.cache/profiles/mangos-base-attributes.tsv`, the earlier mangoszero table).

Findings: Warrior, Paladin, Rogue, Priest, Mage and Druid keep Classic's class rows; Hunter and
Shaman have new ones (level 60: Hunter Agility 122, Stamina 92, Intellect 62; Shaman Strength 88,
Agility 52, Intellect 87); mangoszero's Human Spirit and Gnome Intellect columns include the 1.12
racial 5%, which the base values do not. Credentials: `bn.py` reads `BLIZZARD_CLIENT_ID` and
`BLIZZARD_CLIENT_SECRET` (a free client from <https://develop.battle.net>) and never prints them.

## Sheets, curves and presets (2026-12-13)

- `talents.py`, `sheets.py`, `stats_talents.py` fetch talent builds, full sheets with equipment,
  and statistics with talents (no names kept) into `.cache/profiles/`.
- `sheet_fixture.py` writes `test/fixtures/profiles/sheets.tsv`, the sheet exam's input.
- `curves/` makes the per-level rates (2026-12-28): after `dune exec tools/talent_auras.exe >
  .cache/profiles/talent_auras.tsv` and `dune exec tools/sheet_rules.exe >
  .cache/profiles/sheet_rules.tsv`, run `python3 scripts/profiles/curves/tables.py` (class bases),
  `node scripts/profiles/curves/client_rates.mjs` (the installed client's `PlayerExpectedStat`: melee
  crit per Agility and spell crit per Intellect, every level) and `curves/emit_curves.py`. Dodge per
  Agility is read per class and level (10-60) from the characters that agree; it is the client's crit
  rate, or twice it for Hunters and Rogues, at every one of those levels, so the ratio gives levels
  1-9. The profiles' own spell crit rates equal the client's at every level measured. Standing racials
  (Night Elves' Quickness, +1% dodge; Humans' Ruthless, +1% crit) come off before a rate is read, or
  the most common race of a level decides it.
- `presets.py` writes `curation/presets.tsv` after `dune exec tools/talent_tabs.exe >
  .cache/profiles/talent_tabs.tsv`.
