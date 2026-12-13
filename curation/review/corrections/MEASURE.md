# Open measurements

Everything everforge still models without Forever evidence, as of 2026-12-13. Each item says what
it rests on now and what would settle it. Nothing else in `curation/corrections.tsv` is an
estimate: 143 rows are measured from Forever logs or character sheets, 44 come from Blizzard's
notes, 10 from client rows. A test keeps the provenance counts honest
(`test/mechanics_test.ml`).

The researched decisions of 2026-12-13 (shaman totems, Call of the Elements, Maelstrom Weapon,
Frenzied Regeneration, Holy Strike, the hotfix rows, trainer ranks, Vindication, the audit against
wowsims/forever's overrides) are recorded in the review rows themselves.

## From Warcraft Logs (needs API access)

The method for each is the one wowsims/forever's evidence files use (`docs/evidence`).

| What | Now | How to settle |
| --- | --- | --- |
| Frostbrand Weapon procs a minute (8033) | 9, Classic carry-over (`historical`) | Frostbrand Attack (16353) procs per landed main-hand hit, priced on weapon speed |
| Berserker Rage's extra rage from damage taken (18499) | ×1.3, emulator value (`historical`); wowsims assumes ×2 | Rage gained per damage taken with and without the buff, same warrior |
| Holy Strike two-hand normalized speed (679) | 3.3: the classic speed, after the measured 2026-12-03 return of one-hand 2.4 and dagger 1.7 | Logged attack power less sheet attack power with a sharpening stone on a two-hander, as EV-0086 does for one-handers |
| Hawk swing after the 2026-12-08 fix (1293248) | The measured 2026-12-04 swing (EV-0073) | Hawk melee hits after 2026-12-08 against the owner's logged attack power |
| Totem attacks read the shaman's stats per attack (3599, 8190) | Per attack, as the engine delegates; the measured exclusions hold | Magma pulses before and after an on-use spell-power effect starts within one drop |
| Call of the Elements cost rounding (66842) | One truncation of the discounted sum | Mana before and after a Call with Totemic Focus, on a sum that does not divide evenly |
| Unmeasured threat ranks | Heroic Strike 9 (175), Hamstring 2–3, Revenge 6, Shield Bash 2, Battle Shout 3 and 7 (`historical`); Slam 2–5 not modelled | Threat windows per rank, as EV-0004 |
| Rank expansions (38 rows, `assumption`) | The measured rank's share for the family's other ranks: Eviscerate, Garrote, Rupture, Deadly and Instant Poison, Maul, Overpower, Rend 7, Sunder Armor 2 | One reading on any other rank of each family |
| Rupture at 1–2 combo points (11275) | Pre-71309 reading × 1.175 | Rupture ticks at 1 and 2 combo points after build 71309 |
| Ice Lance ranks 3–5 (1240044–1240046) | Not modelled; ranks 1, 2 and 6 read 0.095, 0.113, 0.115 | Spell power share per rank |
| Serpent Sting attack power share (13552) | Not modelled; 0.05 was read on a build with other base damage | Tick amounts against ranged attack power in the current build |

## From Blizzard's Profile API (needs API access)

**Base attributes.** `curation/base-attributes.tsv` holds mangoszero's Classic 1.12 tables for
the 40 Classic race and class pairs (`historical`) and one measured row, level 60 Dwarf Shaman
(EV-0181). Unknown: the five new Classic-race pairs (Human Hunter, Orc Mage, Undead Paladin, Gnome
Priest, Troll Warlock), the ten Skyborne pairs (only level 1 offsets known, EV-0093), Dwarf Shaman
below 60, and whether the Classic rows hold in Forever at all. The mangos Human Spirit and Gnome
Intellect columns include the 1.12 racial 5%, which Forever replaced (The Human Spirit is +10%,
Expansive Mind raises mana instead). The statistics endpoint
(`/profile/wow/character/{realm}/{name}/statistics`, namespace `profile-forever-{region}`) gives
base and effective values per character: a sample across races, classes and levels settles all
of it, including the racial question.

## From the game client's tooltips (a screenshot each)

Rules the tooltip renderer infers from the client's templates; 60.tools and Wowhead render with
their own code, so only the game shows them:

- A bare token prints without its sign (Benediction "by 2%").
- At most two decimals in values mode.
- A scaled token on a roll uses the roll's midpoint (Seal of Command).
- A talent the template already multiplies by is not applied twice (Power Word: Shield with
  Improved Power Word: Shield).
