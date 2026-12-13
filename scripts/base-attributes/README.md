# Base attributes from Forever's character profiles

How `curation/base-attributes.tsv` is made (2026-12-13). Blizzard's Profile API gives each
character's base attributes (`/profile/wow/character/{key}/statistics`, `base`, namespace
`profile-forever-eu`): before gear and before percentage racials.

1. `guilds.py` probes guild slugs and keeps the rosters that exist (210 guilds, about 14,000
   characters).
2. `collect2.py` fetches the statistics of every member at level 10 or above (the API indexes no
   lower level) into `.cache/profiles/stats2.jsonl` (gitignored: character data stays local).
3. `fit.py` fits base = class row (class, level) + race offset. The ten race offsets are Classic's
   and the Skyborne ones of EV-0093, each confirmed by the data; the class rows are read per level.
4. `emit.py` writes the table for the 56 legal pairs: levels 10-60 measured, levels 1-9 from the
   Classic class rows (`.cache/profiles/mangos-base-attributes.tsv`, the earlier mangoszero table).

Findings: Warrior, Paladin, Rogue, Priest, Mage and Druid keep Classic's class rows; Hunter and
Shaman have new ones (level 60: Hunter Agility 122, Stamina 92, Intellect 62; Shaman Strength 88,
Agility 52, Intellect 87); mangoszero's Human Spirit and Gnome Intellect columns include the 1.12
racial 5%, which the base values do not. Credentials: `bn.py` reuses the Battle.net client of
the owner's lykos repository and never prints it.
