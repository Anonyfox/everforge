# Open measurements

Everything everforge still models without Forever evidence, as of 2026-12-13 (base attributes settled the same day). Each item says what
it rests on now and what would settle it. Nothing else in `curation/corrections.tsv` is an
estimate: 143 rows are measured from Forever logs or character sheets, 44 come from Blizzard's
notes, 10 from client rows. A test keeps the provenance counts honest
(`test/mechanics_test.ml`).

The researched decisions of 2026-12-13 (shaman totems, Call of the Elements, Maelstrom Weapon,
Frenzied Regeneration, Holy Strike, the hotfix rows, trainer ranks, Vindication, the audit against
wowsims/forever's overrides) are recorded in the review rows themselves.

## Decided estimates (2026-12-13)

Frostbrand Weapon is measured (8.8 procs a minute in Forever logs; 9 kept). The rest are
modelled as follows and closed: Warcraft Logs' public pages carry no attack or spell power,
threat, rage from damage taken or mana spent, so none of them can be read without an API client.
Each keeps its provenance label, so a consumer can tell it is an estimate.

| What | Decision | Why |
| --- | --- | --- |
| Berserker Rage's extra rage from damage taken (18499) | ×1.3 | The Classic server value; nothing in Forever's notes changes it |
| Holy Strike two-hand speed (679) | 3.3 | Forever returned one-hand and dagger to the classic speeds (measured), two-hand follows |
| Hawk swing (1293248) | The 2026-12-04 measurement | Blizzard's 12-08 fix changed no client row and gave no number |
| Totem attacks and owner stats (3599, 8190) | Read per attack | How the engine delegates totem damage to its owner; the measured exclusions hold |
| Call of the Elements rounding (66842) | One truncation of the discounted sum | The engine's integer cost |
| Unmeasured threat ranks | Historical values (Heroic Strike 9 at 175 and the others) | Threat is not in combat logs |
| Rank expansions (38 rows) | The measured rank's share for the family | Every family read on several ranks has one share |
| Rupture at 1-2 combo points | Pre-71309 reading ×1.175 | The raise measured at 3-5 points |
| Ice Lance ranks 3-5, Serpent Sting share | Not modelled | No reading; ranks 1, 2 and 6 bracket Ice Lance |

## Base attributes below level 10

Settled 2026-12-13 from Blizzard's Profile API (`scripts/profiles`): levels 10 to 60 of
all 56 race and class pairs are measured. Hunter and Shaman at levels 1 to 9, which the API does
not index (characters below 10 are not listed), are decided (2026-12-13), not measured: Classic's
class rows, as Forever's differ from them by 0 or 1 at levels 10 to 12; the per-level crit, dodge
and spell-crit rates interpolate from Classic's level 1 to the first measured level. A naked
level 1 to 9 Hunter or Shaman sheet would replace the estimate, if one ever turns up.

## From the game client's tooltips (a screenshot each)

Rules the tooltip renderer infers from the client's templates; 60.tools and Wowhead render with
their own code, so only the game shows them:

- A bare token prints without its sign (Benediction "by 2%").
- At most two decimals in values mode.
- A scaled token on a roll uses the roll's midpoint (Seal of Command).
- A talent the template already multiplies by is not applied twice (Power Word: Shield with
  Improved Power Word: Shield).

## Chain Lightning's cast time

Blizzard's class deep dive (2026-10-07) announced a 2 second cast; build 71346 (newer) and
Wowhead's Forever tooltip both say 2.5 seconds. A note older than the build never overrides it,
so everforge keeps 2.5 s. A Forever combat log with Chain Lightning casts settles it.
