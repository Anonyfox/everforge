# Changelog

Versions follow semver. Each release names the client build its data comes from; a new build
is at least a minor version.

## Unreleased: client build wowf 1.60.1.71619

- Data: client build 71619 with Blizzard's hotfixes up to 22 December 2026 (0.1.0 had 71346 and 12
  December). Mage: Fireball +13%, Pyroblast +11%, Fire Blast +9%, Scorch +12%, Arcane Missiles +13%,
  Arcane Blast +14%, Arcane Wrath +19%. Paladin: Holy Shock heals twice as much, Oath of Light is free
  and stronger, Light's Vigil costs 20% less, Illumination refunds 70%. Priest: Penance heals twice as
  much, Soul Warding takes 60% off the cost, Power Infusion covers the Priest too. Shaman: Riptide,
  Purification, Tidal Focus, Mana Tide Totem. Warrior: Mortal Strike at 150% weapon damage, Spearing
  Strike generates 15 Rage, Enrage, Iron Will with three points. 296 items have a higher item level.
- Auras: `Mod_melee_attack_power_versus` (102) and `Mod_spell_damage_versus` (180), which hunters' and
  warlocks' pets now carry for their owner's bonuses against creature types.
- Armor: the constant is 400 + 85 × attacker level at every level, so 5,500 at 60 (was 5,882.5) and
  5,755 for a boss of level 63 (was 7,285). Combat logs read Faerie Fire's 505 armor as 506 with it.
- Learn levels: Sense Undead at 20, the level of its quest. The client has no level for it, so it stood
  at 1.
- Ranks: Deadly Poison V and the second ranks of Greater Blessing of Might and Wisdom are left out, as
  their books come from the Ruins of Ahn'Qiraj, a raid that is not open. Eviscerate rank 9 and Ferocious
  Bite rank 6 stay: their books drop in Upper Blackrock Spire.
- Hit: the first 1% of hit from gear counts against enemies three levels above too, so special attacks
  cannot miss a raid boss from 8% (was 9%).
- Crit per Agility and spell crit per Intellect are the client's own at every level. Below level 10 they
  had been guessed from Classic (a level 1 Priest's Intellect gives twice as much spell crit). Spell crit
  of Paladins at 18 (0.0441% a point, was 0.0764) and Warlocks at 45 (0.0229%, was 0.0296) no longer
  includes the Humans' racial 1%; Warlocks at 31, 38, 58 and 59 (interpolated before) move by 0.0003 at
  most, and the crit of some Hunter and Rogue levels by 0.0001. Dodge below level 10 follows from the
  same table.
- Crit against higher levels: creatures one and two levels above take 1 and 2 points off (was 0.2 and
  0.4): Classic Era logs show 2 at two levels, and one level follows the same rate. Three
  levels above it stays 3, plus up to 1.8 of the crit from gear, talents and buffs when you pass that
  part: `?aura_crit` in `Rules.Combat_table.melee`, `auraCrit` in JavaScript's `meleeTable`. Nobody has measured this in Forever yet.
- Presets (`Player.presets`, `presets()`): gear totals recomputed. Many sheets had been read before spells
  and effects on items were known, so healing was far too low (a Restoration Shaman at 60 has 543 bonus
  healing, was 286). Characters who share race and talents count once, and attack power, spell damage and
  healing now meet the median of the totals instead of adding up medians.
- Presets stand for everyone counted: items are known for a quarter of the characters, so the gear moves by
  the distance between their median sheet and everybody's. A Holy Paladin at 60 has 525 bonus healing (was
  363 from five characters; the real median is 531). Characters found in two lists counted twice: build
  counts are the real ones now, some builds changed, and the level 10 Restoration Shaman, seen once, is gone.
- `Character.worn` (new, `worn` in JavaScript): kinds of weapon and shield for a character whose items you do
  not know. Presets carry them, so talents that need a weapon count: Fury Warriors, Paladins and tanks had
  4 to 5% too little crit on their sheets.
- Sources: `Rules.Attributes.crit_curve_source` names the client; `dodge_curve_source ~level` (new) is
  measured from level 10. JavaScript's `rules.sources` gains `dodgeCurve` and `dodgeCurveBelow10`.
- Spell hit: 17% makes every spell land on a raid boss; Classic's last 1% of misses is gone (none in 1,751
  logged spells). Against players the 99% limit stays.
- Druid forms on the character sheet: attack power from the level and from Agility counted twice in
  Cat, Bear and Dire Bear Form, and the bears' extra health was missing.
  `Rules.Attributes.attack_power_from_level` lost its `?form`.
- Cooldowns: `Spell.cooldown_ms` (new) and JavaScript's `cooldownMs` are the longer of a spell's own
  cooldown and its category's, so Vanish, the Shocks, the Hunter's traps and every other spell that
  keeps it on the category no longer show 0.
- Texts changed by hotfixes: the generator notices when a hotfix changes the values a tooltip reads and
  takes the English text from `curation/text.tsv`. Fixes Explosive Trap (its burn is a spell of its own
  now), Life Tap (Improved Life Tap raises only the Mana) and Touch of the Grave.
- Tooltips that failed or were wrong: description variables named `$1h` (Seal of Righteousness), `$apm`
  as attack power (Revenge, Victory Rush, Death Mark), effect numbers a spell no longer has (Piercing
  Howl, Contingency Plan, Shifting Power), "until canceled" (Find Treasure), talents not taken
  (Frost Ward, Ice Barrier, Life Tap), and Frost Warding's chance to negate, which was dropped.
  Exact halves now always round up.
- Tooltip inputs: `base_mana` and `home` in the context (`baseMana`, `home` in JavaScript), and
  JavaScript's `overrides`. A character's tooltip knows its stance, melee crit and weapon speed.
- Formulas print what a spell's own variables compute instead of their names ("APRatio").
- JavaScript: `corrections(spellId)`, the server facts the client lacks with source, date and note.
- JavaScript: `rules`, the combat formulas (armor, resistance, regeneration, rage, downranking, attack
  tables, attributes, threat) with their sources.
- Availability: an audit of every class, racial, pet and demon ability against the live build. 573
  abilities are verified now. Gone from the game: Berserk, Tiger's Fury, Voice of Truth, Improved Seal
  of Fury, Lava Burst, Lightwell, Research. Omen of Clarity, a trainer passive in Forever, is an ability
  again; the client's retired talent nodes had hidden it.
- Talents: Intimidation no longer requires Bestial Wrath, a talent two rows below it that requires
  Intimidation. Builds with Intimidation alone are legal again.
- Learn levels: a talent's ability is learned when its talent row opens (Stormstrike at 25, not 40;
  39 abilities moved), and Study at 20, the level of its quest (`curation/learn-levels.tsv`, new).
- Cast times: shots and stings are instant (0), no longer -1000000.
- Ranks: Holy Shock has its ranks 2 to 4 back, whose heals live logs show. Quarantined: the 22 top
  ranks taught only by books from the Ruins of Ahn'Qiraj, a raid Forever has not opened (Frostbolt 11,
  Fireball 12, Shadow Bolt 10, Healing Wave 10, ...), and Conjure Water 8, whose book is not in the
  client.
- Server facts: Grace of Air Totem stacks with Windfury and Flametongue Totem again (Blizzard,
  2026-10-15).
- Rules: energy gained makes 0.5 threat a point, not 5 (measured). `rage_from_damage_taken` takes
  `?attacker_uses_rage` and ends with `()`; JavaScript's `rageFromDamage` takes `attackerUsesRage`.
  Attackers that use mana or energy give half the rage.
- Items: Totem of Charged Flames and Mark of Urs'endris.
- Numbers: the client's 32-bit floats read as the decimals Blizzard typed (13.9, not
  13.89999961853), and exact halves in damage ranges round to even as documented.
- Tooltips: `$s` keeps its sign inside expressions, so Flash of Steel, Improved Fire Blast and Turn
  Evil no longer reduce anything by a negative number.
- Formulas: a talent's ranks are worked out one by one (Life Tap's "× 1.1/1.2", Improved Slam's
  "2.5/5.0 sec"), a range between two formulas reads "to" (Eviscerate), and growth counts from the
  base level like the values.
- Rules: `Spell_scaling.effect_value` and `effect_range` count level growth from the base level, like
  every tooltip, and spread only the base points.

## 0.1.0 (2026-12-23): client build wowf 1.60.1.71346

The first release of everforge, World of Warcraft: Forever as a library, on npm and opam.

- **Data** under Blizzard's IDs, from the pinned client build and its hotfixes: 9 classes, 10
  races, 4,665 spells, 1,333 ability families with learn levels and availability evidence, 467
  talent nodes in 9 trees, 69 curated items, 3 sets, 333 enchants, 26 creature families,
  7 demons, 21 Legacy perks.
- **Rules:** attributes and base stats (measured from real Forever characters), armor, attack
  tables, resistances, threat, regeneration and rage, spell scaling and downranking, item stats,
  armor and weapon damage, movement; 245 server facts the client lacks, each with its source.
- **Tooltips** as the client prints them, with numbers for any inputs or as formulas.
- **Players:** talent builds with build codes, loadouts, the character sheet with trained
  skills, 101 reference presets of typical real characters, tooltips per character.
- **OCaml:** the opam package is native only and needs no Melange; it runs on every 64-bit
  platform OCaml does.
- **JavaScript:** one self-contained bundle per format (ESM, CommonJS, global) with
  hand-written types; results identical to native OCaml.
- **Images in the same package:** 1,090 images extracted from the client as lossless WebP:
  every icon the data references, class and race portraits, faction emblems, talent tab
  backgrounds and icons, role, school and resistance icons (`Art` in OCaml). JavaScript gets
  `assetUrl` (jsDelivr by default, or your own base), `everforge/assets/*` for bundlers,
  `everforge/node` and `npx everforge copy-assets`; OCaml gets the library `everforge.assets`.
