(** Auras, decoded from [SpellEffect.EffectAura]. Generated from the codes the
    shipped spells use: every code has the modern client's name (TrinityCore
    master's AuraType, which this client's numbering follows) and was checked
    against the example spell in its comment. Codes the modern enum leaves
    unnamed got names from their spells. These stay [Other n] on purpose:
    - 386: rested experience (Well Rested)
    - 563: internal pet tuning (Tamed Pet Passive, DND)
    - 593: pet scaling internals (Hunter and Warlock Pet Scaling)
    - 601: unclear: Cat Form passive and Improved Hammer of Wrath, both with
      value 0 or a cooldown reset handled by server scripts
    - 608: allows periodic or Consecration damage to crit (Wrath, Despair);
      semantics in server scripts
    - 620: vendor and flight discounts (Bartering, Frequent Flier)
    - 635: magical darkness (Enchanted Flare)
    - 656: rested experience cap (Well Rested)
    - 657: tradeskill skill-up chance (Working Overtime)
    - 668: stance and form marker with value 0 (Defensive Stance, Bear Form,
      Righteous Fury) test/opcode_audit.ml fails on any other [Other n] in the
      shipped data. *)

open Basics

type kind =
  | Bind_sight  (** 1: BIND_SIGHT: Mind Vision Rank 1 (2096). *)
  | Mod_possess  (** 2: MOD_POSSESS: Mind Control Rank 1 (605). *)
  | Periodic_damage  (** 3: PERIODIC_DAMAGE: Hot Foot (TEST) (12). *)
  | Dummy  (** 4: DUMMY: Eye of Kilrogg Summon (126). *)
  | Mod_confuse  (** 5: MOD_CONFUSE: Polymorph Rank 1 (118). *)
  | Mod_charm  (** 6: MOD_CHARM: Subjugate Demon Rank 1 (1098). *)
  | Mod_fear  (** 7: MOD_FEAR: Scare Beast Rank 1 (1513). *)
  | Periodic_heal  (** 8: PERIODIC_HEAL: Mend Pet Rank 1 (136). *)
  | Mod_attack_speed
      (** 9: MOD_ATTACKSPEED: Seal of the Crusader Rank 2 (20162). *)
  | Mod_threat  (** 10: MOD_THREAT: Health Funnel Rank 1 (755). *)
  | Mod_taunt  (** 11: MOD_TAUNT: Taunt (355). *)
  | Mod_stun  (** 12: MOD_STUN: Kidney Shot Rank 1 (408). *)
  | Mod_damage_done of School.Mask.t
      (** 13: MOD_DAMAGE_DONE: Curse of Weakness Rank 1 (702). *)
  | Mod_damage_taken of School.Mask.t
      (** 14: MOD_DAMAGE_TAKEN: Dampen Magic Rank 1 (604). *)
  | Damage_shield  (** 15: DAMAGE_SHIELD: Thorns Rank 1 (467). *)
  | Mod_stealth  (** 16: MOD_STEALTH: Stealth Rank 1 (1784). *)
  | Mod_stealth_detect  (** 17: MOD_STEALTH_DETECT: Distract (1725). *)
  | Mod_invisibility  (** 18: MOD_INVISIBILITY: Lesser Invisibility (7870). *)
  | Mod_invisibility_detect
      (** 19: MOD_INVISIBILITY_DETECT: Detect Invisibility Rank 1 (132). *)
  | Obs_mod_health  (** 20: OBS_MOD_HEALTH: Fel Stamina (18790). *)
  | Obs_mod_power  (** 21: OBS_MOD_POWER: Fel Energy (18792). *)
  | Mod_resistance of School.Mask.t
      (** 22: MOD_RESISTANCE: Demon Armor Rank 1 (706). *)
  | Periodic_trigger_spell
      (** 23: PERIODIC_TRIGGER_SPELL: Abolish Disease (552). *)
  | Periodic_energize  (** 24: PERIODIC_ENERGIZE: Feed Pet Effect (1539). *)
  | Mod_pacify  (** 25: MOD_PACIFY: Divine Protection Rank 1 (498). *)
  | Mod_root  (** 26: MOD_ROOT: Frost Nova Rank 1 (122). *)
  | Mod_silence  (** 27: MOD_SILENCE: Silence (15487). *)
  | Mod_stat of Stat.primary option
      (** 29: MOD_STAT: Curse of Idiocy Rank 1 (1010). *)
  | Mod_skill  (** 30: MOD_SKILL: Anticipation (12297). *)
  | Mod_increase_speed  (** 31: MOD_INCREASE_SPEED: Swiftness (11). *)
  | Mod_increase_mounted_speed
      (** 32: MOD_INCREASE_MOUNTED_SPEED: Mount Speed Mod: Standard Ground Mount
          (86457). *)
  | Mod_decrease_speed  (** 33: MOD_DECREASE_SPEED: Frostbolt Rank 1 (116). *)
  | Mod_increase_health
      (** 34: MOD_INCREASE_HEALTH: Great Stamina Rank 1 (4187). *)
  | Mod_increase_energy  (** 35: MOD_INCREASE_ENERGY: Vigor (14983). *)
  | Mod_shapeshift of int  (** 36: MOD_SHAPESHIFT: Defensive Stance (71). *)
  | School_immunity  (** 39: SCHOOL_IMMUNITY: Divine Protection Rank 1 (498). *)
  | Dispel_immunity  (** 41: DISPEL_IMMUNITY: Faerie Fire Rank 1 (770). *)
  | Proc_trigger_spell  (** 42: PROC_TRIGGER_SPELL: Frost Armor Rank 1 (168). *)
  | Proc_trigger_damage
      (** 43: PROC_TRIGGER_DAMAGE: Holy Shield Rank 1 (20925). *)
  | Track_creatures  (** 44: TRACK_CREATURES: Track Beasts (1494). *)
  | Track_resources  (** 45: TRACK_RESOURCES: Track Beasts (1494). *)
  | Mod_parry_percent  (** 47: MOD_PARRY_PERCENT: Deflection (13713). *)
  | Mod_dodge_percent  (** 49: MOD_DODGE_PERCENT: Evasion (5277). *)
  | Mod_critical_healing_amount
      (** 50: MOD_CRITICAL_HEALING_AMOUNT: Holy Power (5923). *)
  | Mod_block_percent  (** 51: MOD_BLOCK_PERCENT: Shield Block (2565). *)
  | Mod_weapon_crit_percent
      (** 52: MOD_WEAPON_CRIT_PERCENT: Cruelty (12320). *)
  | Periodic_leech  (** 53: PERIODIC_LEECH: Drain Life Rank 1 (689). *)
  | Mod_hit_chance  (** 54: MOD_HIT_CHANCE: Scorpid Sting (3043). *)
  | Mod_spell_hit_chance  (** 55: MOD_SPELL_HIT_CHANCE: Precision (13705). *)
  | Transform  (** 56: TRANSFORM: Polymorph Rank 1 (118). *)
  | Mod_spell_crit_chance
      (** 57: MOD_SPELL_CRIT_CHANCE: Increase Fire Dam Rank 1 (23480). *)
  | Mod_increase_swim_speed
      (** 58: MOD_INCREASE_SWIM_SPEED: Aquatic Form (Passive) Passive (5421). *)
  | Mod_damage_done_creature
      (** 59: MOD_DAMAGE_DONE_CREATURE: 1.60.0 - Item - Tier 1 - Shaman -
          Elemental 4P Bonus - SP vs. Elementals (1301092). *)
  | Mod_pacify_silence  (** 60: MOD_PACIFY_SILENCE: Dispersion (425294). *)
  | Mod_scale  (** 61: MOD_SCALE: Bestial Wrath (19574). *)
  | Periodic_mana_leech
      (** 64: PERIODIC_MANA_LEECH: Viper Sting Rank 1 (3034). *)
  | Mod_casting_speed
      (** 65: MOD_CASTING_SPEED: Subjugate Demon Rank 1 (1098). *)
  | Feign_death  (** 66: FEIGN_DEATH: Feign Death (5384). *)
  | Mod_disarm  (** 67: MOD_DISARM: Disarm (676). *)
  | Mod_stalked  (** 68: MOD_STALKED: Hunter's Mark Rank 1 (1130). *)
  | School_absorb of School.Mask.t
      (** 69: SCHOOL_ABSORB: Power Word: Shield Rank 1 (17). *)
  | Mod_power_cost_school_pct
      (** 72: MOD_POWER_COST_SCHOOL_PCT: Shadowform (15473). *)
  | Reflect_spells_school
      (** 74: REFLECT_SPELLS_SCHOOL: Fire Ward Rank 1 (543). *)
  | Mod_language  (** 75: MOD_LANGUAGE: Curse of Tongues Rank 1 (1714). *)
  | Mechanic_immunity  (** 77: MECHANIC_IMMUNITY: Cat Form Shapeshift (768). *)
  | Mounted  (** 78: MOUNTED: Brown Horse (458). *)
  | Mod_damage_percent_done of School.Mask.t
      (** 79: MOD_DAMAGE_PERCENT_DONE: Divine Shield Rank 1 (642). *)
  | Mod_percent_stat of Stat.primary option
      (** 80: MOD_PERCENT_STAT: Balefire Bolt (428878). *)
  | Split_damage_pct  (** 81: SPLIT_DAMAGE_PCT: OLDSoul Link Effect (18814). *)
  | Water_breathing  (** 82: WATER_BREATHING: Water Breathing (131). *)
  | Mod_power_regen  (** 85: MOD_POWER_REGEN: Drink (430). *)
  | Channel_death_item  (** 86: CHANNEL_DEATH_ITEM: Drain Soul Rank 1 (1120). *)
  | Mod_damage_percent_taken of School.Mask.t
      (** 87: MOD_DAMAGE_PERCENT_TAKEN: Shield Wall (871). *)
  | Mod_health_regen_percent
      (** 88: MOD_HEALTH_REGEN_PERCENT: Health Funnel Rank 1 (755). *)
  | Mod_detect_range  (** 91: MOD_DETECT_RANGE: Mind Soothe Rank 1 (453). *)
  | Prevents_fleeing
      (** 92: PREVENTS_FLEEING: Curse of Recklessness Rank 1 (704). *)
  | Mod_unattackable  (** 93: MOD_UNATTACKABLE: Phase Shift (4511). *)
  | Interrupt_regen  (** 94: INTERRUPT_REGEN: Enrage (5229). *)
  | Spell_magnet  (** 96: SPELL_MAGNET: Grounding Totem Rank 1 (8178). *)
  | Mana_shield  (** 97: MANA_SHIELD: Mana Shield Rank 1 (1463). *)
  | Mod_skill_talent
      (** 98: MOD_SKILL_TALENT: Sword Specialization (442813). *)
  | Mod_attack_power
      (** 99: MOD_ATTACK_POWER: Demoralizing Roar Rank 1 (99). *)
  | Mod_resistance_pct  (** 101: MOD_RESISTANCE_PCT: Tame Beast (1515). *)
  | Mod_melee_attack_power_versus
      (** 102: MOD_MELEE_ATTACK_POWER_VERSUS, misc a creature type mask: Hunter
          Pet Scaling (415429). *)
  | Mod_total_threat  (** 103: MOD_TOTAL_THREAT: Fade Rank 1 (586). *)
  | Water_walk  (** 104: WATER_WALK: Water Walking (546). *)
  | Feather_fall  (** 105: FEATHER_FALL: Slow Fall (130). *)
  | Hover  (** 106: HOVER: Levitate (1706). *)
  | Add_flat_modifier
      (** 107: ADD_FLAT_MODIFIER: Bear Form (Passive) Passive (1178). *)
  | Add_pct_modifier
      (** 108: ADD_PCT_MODIFIER: Bear Form (Passive) Passive (1178). *)
  | Add_target_trigger  (** 109: ADD_TARGET_TRIGGER: Improved Scorch (11095). *)
  | Mod_power_regen_percent
      (** 110: MOD_POWER_REGEN_PERCENT: Rapid Fire (3045). *)
  | Override_class_scripts
      (** 112: OVERRIDE_CLASS_SCRIPTS: Burning Shadow (18789). *)
  | Mod_ranged_damage_taken
      (** 113: MOD_RANGED_DAMAGE_TAKEN: Windwall Rank 1 (15108). *)
  | Mod_healing  (** 115: MOD_HEALING: Dampen Magic Rank 1 (604). *)
  | Mod_regen_during_combat
      (** 116: MOD_REGEN_DURING_COMBAT: Regeneration Racial Passive (20555). *)
  | Mod_mechanic_resistance
      (** 117: MOD_MECHANIC_RESISTANCE: Focused Casting (27828). *)
  | Mod_healing_pct  (** 118: MOD_HEALING_PCT: Devotion Aura Rank 1 (465). *)
  | Untrackable  (** 120: UNTRACKABLE: Aspect of the Beast Rank 1 (13161). *)
  | Empathy  (** 121: EMPATHY: Beast Lore (1462). *)
  | Mod_offhand_damage_pct
      (** 122: MOD_OFFHAND_DAMAGE_PCT: Dual Wield Specialization (13715). *)
  | Mod_target_resistance
      (** 123: MOD_TARGET_RESISTANCE: Arcane Subtlety (11210). *)
  | Mod_ranged_attack_power
      (** 124: MOD_RANGED_ATTACK_POWER: Aspect of the Hawk Rank 1 (13165). *)
  | Ranged_attack_power_attacker_bonus
      (** 127: RANGED_ATTACK_POWER_ATTACKER_BONUS: Hunter's Mark Rank 1 (1130).
      *)
  | Mod_speed_always
      (** 129: MOD_SPEED_ALWAYS: Quickness Racial Passive (20582). *)
  | Mod_increase_energy_percent
      (** 132: MOD_INCREASE_ENERGY_PERCENT: Tamed Pet Passive (DND) (18739). *)
  | Mod_increase_health_percent
      (** 133: MOD_INCREASE_HEALTH_PERCENT: Tamed Pet Passive (DND) (7000). *)
  | Mod_mana_regen_interrupt
      (** 134: MOD_MANA_REGEN_INTERRUPT: Rapid Fire (3045). *)
  | Mod_healing_done
      (** 135: MOD_HEALING_DONE: Increased Mana Regen (25115). *)
  | Mod_healing_done_percent
      (** 136: MOD_HEALING_DONE_PERCENT: Power Infusion (10060). *)
  | Mod_total_stat_percentage of Stat.primary option
      (** 137: MOD_TOTAL_STAT_PERCENTAGE: Vindication Rank 1 (67). *)
  | Force_reaction  (** 139: FORCE_REACTION: Walk on Air Racial (1259416). *)
  | Mod_ranged_haste  (** 140: MOD_RANGED_HASTE: Rapid Fire (3045). *)
  | Mod_base_resistance_pct
      (** 142: MOD_BASE_RESISTANCE_PCT: Bear Form (Passive) Passive (1178). *)
  | Safe_fall  (** 144: SAFE_FALL: Safe Fall Passive (1860). *)
  | Reduce_pushback  (** 149: REDUCE_PUSHBACK: Concentration Aura (19746). *)
  | Track_stealthed  (** 151: TRACK_STEALTHED: Track Hidden (19885). *)
  | Mod_stealth_level
      (** 154: MOD_STEALTH_LEVEL: Master of Deception (13958). *)
  | Mod_water_breathing
      (** 155: MOD_WATER_BREATHING: Underwater Breathing Racial Passive (5227).
      *)
  | Mod_reputation_gain  (** 156: MOD_REPUTATION_GAIN: Diplomat (1225485). *)
  | Mod_health_regen_in_combat
      (** 161: MOD_HEALTH_REGEN_IN_COMBAT: Demon Skin Rank 1 (687). *)
  | Mod_attack_power_pct
      (** 166: MOD_ATTACK_POWER_PCT: Berserker Stance Passive (7381). *)
  | Mod_ranged_attack_power_pct
      (** 167: MOD_RANGED_ATTACK_POWER_PCT: Blood Fury Racial (20572). *)
  | Mod_damage_done_versus
      (** 168: MOD_DAMAGE_DONE_VERSUS: Track Beasts (1494). *)
  | Mod_mounted_speed_not_stack
      (** 172: MOD_MOUNTED_SPEED_NOT_STACK: Pursuit of Justice (26022). *)
  | Mod_spell_damage_of_stat_percent
      (** 174: MOD_SPELL_DAMAGE_OF_STAT_PERCENT: Spiritual Guidance (14901). *)
  | Mod_spell_healing_of_stat_percent
      (** 175: MOD_SPELL_HEALING_OF_STAT_PERCENT: Spiritual Guidance (14901). *)
  | Mod_max_power_pct  (** 178: MOD_MAX_POWER_PCT: Fel Vitality (18731). *)
  | Mod_spell_damage_versus
      (** 180: MOD_FLAT_SPELL_DAMAGE_VERSUS, misc a creature type mask: Warlock
          Pet Scaling (1337545). *)
  | Mod_attacker_melee_hit_chance
      (** 184: MOD_ATTACKER_MELEE_HIT_CHANCE: Elune's Grace (2651). *)
  | Mod_attacker_ranged_hit_chance
      (** 185: MOD_ATTACKER_RANGED_HIT_CHANCE: Elune's Grace (2651). *)
  | Mod_attacker_spell_hit_chance
      (** 186: MOD_ATTACKER_SPELL_HIT_CHANCE: Heightened Senses (30894). *)
  | Mod_attacker_melee_crit_chance
      (** 187: MOD_ATTACKER_MELEE_CRIT_CHANCE: Just a Flesh Wound (400014). *)
  | Mod_rating
      (** 189: MOD_RATING: 1.60.0 - Item - Tier 1 - Paladin - Protection 4P
          Bonus - Expertise (1301083). *)
  | Mod_target_absorb_school
      (** 194: MOD_TARGET_ABSORB_SCHOOL: Chaos Bolt (403630). *)
  | Mod_attacker_crit_chance
      (** 197: MOD_ATTACKER_SPELL_AND_WEAPON_CRIT_CHANCE: Sleight of Hand
          (30892). *)
  | Mod_xp_pct  (** 200: MOD_XP_PCT: Well Fed XP Boost (1243969). *)
  | Mod_rage_from_damage_dealt
      (** 213: MOD_RAGE_FROM_DAMAGE_DEALT: Endless Rage (403218). *)
  | Arena_preparation  (** 215: ARENA_PREPARATION: Reagent Economy (1225503). *)
  | Mod_spell_slow_no_stack
      (** 216: MOD_SPELL_SLOW_NO_STACK: Lava Breath Rank 1 (444678). *)
  | Periodic_dummy  (** 226: PERIODIC_DUMMY: Blizzard Rank 1 (10). *)
  | Periodic_trigger_spell_with_value
      (** 227: PERIODIC_TRIGGER_SPELL_WITH_VALUE: Regeneration (401417). *)
  | Mod_max_health
      (** 230: MOD_MAX_HEALTH: Bear Form (Passive) Passive (1178). *)
  | Proc_trigger_spell_with_value
      (** 231: PROC_TRIGGER_SPELL_WITH_VALUE: Improved Expose Armor (14168). *)
  | Mechanic_duration_mod
      (** 232: MECHANIC_DURATION_MOD: Unyielding Faith (9453). *)
  | Mechanic_duration_mod_not_stack
      (** 234: MECHANIC_DURATION_MOD_NOT_STACK: Shield Mastery (426980). *)
  | Mod_expertise  (** 240: MOD_EXPERTISE: Weapon Expertise (30919). *)
  | No_reagent_use  (** 256: NO_REAGENT_USE: Decimation (440873). *)
  | Mod_hot_pct  (** 259: MOD_HOT_PCT: Spire of Sacrifice (1231681). *)
  | Ability_ignore_aurastate
      (** 262: ABILITY_IGNORE_AURASTATE: Fingers of Frost (400669). *)
  | Mod_armor_pct_from_stat
      (** 268: MOD_ARMOR_PCT_FROM_STAT: Arcane Resilience (28574). *)
  | Mod_school_mask_damage_from_caster
      (** 270: MOD_SCHOOL_MASK_DAMAGE_FROM_CASTER: Kidney Shot Rank 1 (408). *)
  | Mod_spell_damage_from_caster
      (** 271: MOD_SPELL_DAMAGE_FROM_CASTER: Bane of Agony Rank 1 (980). *)
  | Mod_block_value_pct
      (** 272: MOD_BLOCK_VALUE_PCT: Shield Specialization Rank 1 (16253). *)
  | Mod_ignore_shapeshift
      (** 275: MOD_IGNORE_SHAPESHIFT: Furious Thunder (403219). *)
  | Mod_armor_penetration_pct
      (** 280: MOD_ARMOR_PENETRATION_PCT: Weaponmaster (12284). *)
  | Mod_crit_pct  (** 290: MOD_CRIT_PCT: Recklessness (1719). *)
  | Mod_xp_quest_pct  (** 291: MOD_XP_QUEST_PCT: Well Fed XP Boost (1243969). *)
  | Mod_creature_aoe_damage_avoidance
      (** 310: MOD_CREATURE_AOE_DAMAGE_AVOIDANCE: Avoidance (427743). *)
  | Mod_spell_power_pct
      (** 317: MOD_SPELL_POWER_PCT: Blood Fury Racial (20572). *)
  | Mod_melee_haste_no_regen
      (** 319: MOD_MELEE_HASTE_NO_REGEN: Mind Control Rank 1 (605). *)
  | Trigger_spell_on_power_pct
      (** 328: TRIGGER_SPELL_ON_POWER_PCT: Consumed By Rage (425418). *)
  | Cast_while_walking
      (** 330: CAST_WHILE_WALKING: Chronostatic Preservation (443369). *)
  | Override_actionbar_spells
      (** 332: OVERRIDE_ACTIONBAR_SPELLS: Improved Slam (12862). *)
  | Mod_durability_loss  (** 338: MOD_DURABILITY_LOSS: Reinforce (1225497). *)
  | Mod_spell_category_cooldown
      (** 341: MOD_SPELL_CATEGORY_COOLDOWN: Field Guide (1225479). *)
  | Mod_melee_ranged_haste_no_regen
      (** 342: MOD_MELEE_RANGED_HASTE_NO_REGEN: Rage of the Farseer (425336). *)
  | Mod_autoattack_damage
      (** 344: MOD_AUTOATTACK_DAMAGE: Hunter Pet Scaling (415429). *)
  | Mod_currency_gain  (** 349: MOD_CURRENCY_GAIN: For Great Honor (1225501). *)
  | Mod_possess_pet  (** 378: MOD_POSSESS_PET: Eyes of the Beast (1002). *)
  | Mod_taxi_flight_speed
      (** 388: MOD_TAXI_FLIGHT_SPEED: Frequent Flier (1225490). *)
  | Can_turn_while_falling
      (** 409: CAN_TURN_WHILE_FALLING: Walk on Air Racial (1259416). *)
  | Mod_max_power  (** 418: MOD_MAX_POWER: Distilled Wisdom (17627). *)
  | Linked_summon
      (** 428: LINKED_SUMMON: Spirit of the Spectral Wolf Pack (1323902). *)
  | Mod_leech  (** 443: MOD_LEECH: Spire of Sacrifice (1231681). *)
  | Mod_bonus_armor_pct
      (** 466: MOD_BONUS_ARMOR_PCT: Bear Form (Passive) Passive (1178). *)
  | Allow_blocking_spells
      (** 528: ALLOW_BLOCKING_SPELLS: Shieldsworn (1328551). *)
  | Mod_damage_percent_versus_creature
      (** 547: Damage and critical damage against a creature type mask: Humanoid
          Slaying. *)
  | Add_combo_points  (** 560: Premeditation. *)
  | Transfer_damage_flat
      (** 562: Blessing of Sacrifice: damage per hit moved to the caster. *)
  | Mod_ranged_attack_power_of_stat_percent of Stat.primary option
      (** 580: Ranged attack power from a stat: Careful Aim (Intellect), its
          only user. *)
  | Mod_dispel_resistance  (** 588: Pain Suppression. *)
  | Mod_attack_power_of_stat_percent of Stat.primary option
      (** 598: Attack power from a stat: Cat Form (Agility), Mental Dexterity
          and Careful Aim (Intellect). *)
  | Mod_exploration_experience
      (** 637: MOD_EXPLORATION_EXPERIENCE: Well Fed XP Boost (1243969). *)
  | Mod_armor
      (** 674: Flat armor (school mask always 1): Devotion Aura, Inner Fire,
          Frost Armor, Faerie Fire. This client moved armor off
          [Mod_resistance]. *)
  | Other of int

let decode (e : Schema.spell_effect) : kind =
  let m0 = fst e.misc in
  let stat () =
    match m0 with
    | 0 -> Some Stat.Strength
    | 1 -> Some Agility
    | 2 -> Some Stamina
    | 3 -> Some Intellect
    | 4 -> Some Spirit
    | _ -> None
  in
  match e.aura with
  | 1 -> Bind_sight
  | 2 -> Mod_possess
  | 3 -> Periodic_damage
  | 4 -> Dummy
  | 5 -> Mod_confuse
  | 6 -> Mod_charm
  | 7 -> Mod_fear
  | 8 -> Periodic_heal
  | 9 -> Mod_attack_speed
  | 10 -> Mod_threat
  | 11 -> Mod_taunt
  | 12 -> Mod_stun
  | 13 -> Mod_damage_done m0
  | 14 -> Mod_damage_taken m0
  | 15 -> Damage_shield
  | 16 -> Mod_stealth
  | 17 -> Mod_stealth_detect
  | 18 -> Mod_invisibility
  | 19 -> Mod_invisibility_detect
  | 20 -> Obs_mod_health
  | 21 -> Obs_mod_power
  | 22 -> Mod_resistance m0
  | 23 -> Periodic_trigger_spell
  | 24 -> Periodic_energize
  | 25 -> Mod_pacify
  | 26 -> Mod_root
  | 27 -> Mod_silence
  | 29 -> Mod_stat (stat ())
  | 30 -> Mod_skill
  | 31 -> Mod_increase_speed
  | 32 -> Mod_increase_mounted_speed
  | 33 -> Mod_decrease_speed
  | 34 -> Mod_increase_health
  | 35 -> Mod_increase_energy
  | 36 -> Mod_shapeshift m0
  | 39 -> School_immunity
  | 41 -> Dispel_immunity
  | 42 -> Proc_trigger_spell
  | 43 -> Proc_trigger_damage
  | 44 -> Track_creatures
  | 45 -> Track_resources
  | 47 -> Mod_parry_percent
  | 49 -> Mod_dodge_percent
  | 50 -> Mod_critical_healing_amount
  | 51 -> Mod_block_percent
  | 52 -> Mod_weapon_crit_percent
  | 53 -> Periodic_leech
  | 54 -> Mod_hit_chance
  | 55 -> Mod_spell_hit_chance
  | 56 -> Transform
  | 57 -> Mod_spell_crit_chance
  | 58 -> Mod_increase_swim_speed
  | 59 -> Mod_damage_done_creature
  | 60 -> Mod_pacify_silence
  | 61 -> Mod_scale
  | 64 -> Periodic_mana_leech
  | 65 -> Mod_casting_speed
  | 66 -> Feign_death
  | 67 -> Mod_disarm
  | 68 -> Mod_stalked
  | 69 -> School_absorb m0
  | 72 -> Mod_power_cost_school_pct
  | 74 -> Reflect_spells_school
  | 75 -> Mod_language
  | 77 -> Mechanic_immunity
  | 78 -> Mounted
  | 79 -> Mod_damage_percent_done m0
  | 80 -> Mod_percent_stat (stat ())
  | 81 -> Split_damage_pct
  | 82 -> Water_breathing
  | 85 -> Mod_power_regen
  | 86 -> Channel_death_item
  | 87 -> Mod_damage_percent_taken m0
  | 88 -> Mod_health_regen_percent
  | 91 -> Mod_detect_range
  | 92 -> Prevents_fleeing
  | 93 -> Mod_unattackable
  | 94 -> Interrupt_regen
  | 96 -> Spell_magnet
  | 97 -> Mana_shield
  | 98 -> Mod_skill_talent
  | 99 -> Mod_attack_power
  | 101 -> Mod_resistance_pct
  | 102 -> Mod_melee_attack_power_versus
  | 103 -> Mod_total_threat
  | 104 -> Water_walk
  | 105 -> Feather_fall
  | 106 -> Hover
  | 107 -> Add_flat_modifier
  | 108 -> Add_pct_modifier
  | 109 -> Add_target_trigger
  | 110 -> Mod_power_regen_percent
  | 112 -> Override_class_scripts
  | 113 -> Mod_ranged_damage_taken
  | 115 -> Mod_healing
  | 116 -> Mod_regen_during_combat
  | 117 -> Mod_mechanic_resistance
  | 118 -> Mod_healing_pct
  | 120 -> Untrackable
  | 121 -> Empathy
  | 122 -> Mod_offhand_damage_pct
  | 123 -> Mod_target_resistance
  | 124 -> Mod_ranged_attack_power
  | 127 -> Ranged_attack_power_attacker_bonus
  | 129 -> Mod_speed_always
  | 132 -> Mod_increase_energy_percent
  | 133 -> Mod_increase_health_percent
  | 134 -> Mod_mana_regen_interrupt
  | 135 -> Mod_healing_done
  | 136 -> Mod_healing_done_percent
  | 137 -> Mod_total_stat_percentage (stat ())
  | 139 -> Force_reaction
  | 140 -> Mod_ranged_haste
  | 142 -> Mod_base_resistance_pct
  | 144 -> Safe_fall
  | 149 -> Reduce_pushback
  | 151 -> Track_stealthed
  | 154 -> Mod_stealth_level
  | 155 -> Mod_water_breathing
  | 156 -> Mod_reputation_gain
  | 161 -> Mod_health_regen_in_combat
  | 166 -> Mod_attack_power_pct
  | 167 -> Mod_ranged_attack_power_pct
  | 168 -> Mod_damage_done_versus
  | 172 -> Mod_mounted_speed_not_stack
  | 174 -> Mod_spell_damage_of_stat_percent
  | 175 -> Mod_spell_healing_of_stat_percent
  | 178 -> Mod_max_power_pct
  | 180 -> Mod_spell_damage_versus
  | 184 -> Mod_attacker_melee_hit_chance
  | 185 -> Mod_attacker_ranged_hit_chance
  | 186 -> Mod_attacker_spell_hit_chance
  | 187 -> Mod_attacker_melee_crit_chance
  | 189 -> Mod_rating
  | 194 -> Mod_target_absorb_school
  | 197 -> Mod_attacker_crit_chance
  | 200 -> Mod_xp_pct
  | 213 -> Mod_rage_from_damage_dealt
  | 215 -> Arena_preparation
  | 216 -> Mod_spell_slow_no_stack
  | 226 -> Periodic_dummy
  | 227 -> Periodic_trigger_spell_with_value
  | 230 -> Mod_max_health
  | 231 -> Proc_trigger_spell_with_value
  | 232 -> Mechanic_duration_mod
  | 234 -> Mechanic_duration_mod_not_stack
  | 240 -> Mod_expertise
  | 256 -> No_reagent_use
  | 259 -> Mod_hot_pct
  | 262 -> Ability_ignore_aurastate
  | 268 -> Mod_armor_pct_from_stat
  | 270 -> Mod_school_mask_damage_from_caster
  | 271 -> Mod_spell_damage_from_caster
  | 272 -> Mod_block_value_pct
  | 275 -> Mod_ignore_shapeshift
  | 280 -> Mod_armor_penetration_pct
  | 290 -> Mod_crit_pct
  | 291 -> Mod_xp_quest_pct
  | 310 -> Mod_creature_aoe_damage_avoidance
  | 317 -> Mod_spell_power_pct
  | 319 -> Mod_melee_haste_no_regen
  | 328 -> Trigger_spell_on_power_pct
  | 330 -> Cast_while_walking
  | 332 -> Override_actionbar_spells
  | 338 -> Mod_durability_loss
  | 341 -> Mod_spell_category_cooldown
  | 342 -> Mod_melee_ranged_haste_no_regen
  | 344 -> Mod_autoattack_damage
  | 349 -> Mod_currency_gain
  | 378 -> Mod_possess_pet
  | 388 -> Mod_taxi_flight_speed
  | 409 -> Can_turn_while_falling
  | 418 -> Mod_max_power
  | 428 -> Linked_summon
  | 443 -> Mod_leech
  | 466 -> Mod_bonus_armor_pct
  | 528 -> Allow_blocking_spells
  | 547 -> Mod_damage_percent_versus_creature
  | 560 -> Add_combo_points
  | 562 -> Transfer_damage_flat
  | 580 -> Mod_ranged_attack_power_of_stat_percent (stat ())
  | 588 -> Mod_dispel_resistance
  | 598 -> Mod_attack_power_of_stat_percent (stat ())
  | 637 -> Mod_exploration_experience
  | 674 -> Mod_armor
  | n -> Other n

(** The client code back from a kind. *)
let code = function
  | Bind_sight -> 1
  | Mod_possess -> 2
  | Periodic_damage -> 3
  | Dummy -> 4
  | Mod_confuse -> 5
  | Mod_charm -> 6
  | Mod_fear -> 7
  | Periodic_heal -> 8
  | Mod_attack_speed -> 9
  | Mod_threat -> 10
  | Mod_taunt -> 11
  | Mod_stun -> 12
  | Mod_damage_done _ -> 13
  | Mod_damage_taken _ -> 14
  | Damage_shield -> 15
  | Mod_stealth -> 16
  | Mod_stealth_detect -> 17
  | Mod_invisibility -> 18
  | Mod_invisibility_detect -> 19
  | Obs_mod_health -> 20
  | Obs_mod_power -> 21
  | Mod_resistance _ -> 22
  | Periodic_trigger_spell -> 23
  | Periodic_energize -> 24
  | Mod_pacify -> 25
  | Mod_root -> 26
  | Mod_silence -> 27
  | Mod_stat _ -> 29
  | Mod_skill -> 30
  | Mod_increase_speed -> 31
  | Mod_increase_mounted_speed -> 32
  | Mod_decrease_speed -> 33
  | Mod_increase_health -> 34
  | Mod_increase_energy -> 35
  | Mod_shapeshift _ -> 36
  | School_immunity -> 39
  | Dispel_immunity -> 41
  | Proc_trigger_spell -> 42
  | Proc_trigger_damage -> 43
  | Track_creatures -> 44
  | Track_resources -> 45
  | Mod_parry_percent -> 47
  | Mod_dodge_percent -> 49
  | Mod_critical_healing_amount -> 50
  | Mod_block_percent -> 51
  | Mod_weapon_crit_percent -> 52
  | Periodic_leech -> 53
  | Mod_hit_chance -> 54
  | Mod_spell_hit_chance -> 55
  | Transform -> 56
  | Mod_spell_crit_chance -> 57
  | Mod_increase_swim_speed -> 58
  | Mod_damage_done_creature -> 59
  | Mod_pacify_silence -> 60
  | Mod_scale -> 61
  | Periodic_mana_leech -> 64
  | Mod_casting_speed -> 65
  | Feign_death -> 66
  | Mod_disarm -> 67
  | Mod_stalked -> 68
  | School_absorb _ -> 69
  | Mod_power_cost_school_pct -> 72
  | Reflect_spells_school -> 74
  | Mod_language -> 75
  | Mechanic_immunity -> 77
  | Mounted -> 78
  | Mod_damage_percent_done _ -> 79
  | Mod_percent_stat _ -> 80
  | Split_damage_pct -> 81
  | Water_breathing -> 82
  | Mod_power_regen -> 85
  | Channel_death_item -> 86
  | Mod_damage_percent_taken _ -> 87
  | Mod_health_regen_percent -> 88
  | Mod_detect_range -> 91
  | Prevents_fleeing -> 92
  | Mod_unattackable -> 93
  | Interrupt_regen -> 94
  | Spell_magnet -> 96
  | Mana_shield -> 97
  | Mod_skill_talent -> 98
  | Mod_attack_power -> 99
  | Mod_resistance_pct -> 101
  | Mod_melee_attack_power_versus -> 102
  | Mod_total_threat -> 103
  | Water_walk -> 104
  | Feather_fall -> 105
  | Hover -> 106
  | Add_flat_modifier -> 107
  | Add_pct_modifier -> 108
  | Add_target_trigger -> 109
  | Mod_power_regen_percent -> 110
  | Override_class_scripts -> 112
  | Mod_ranged_damage_taken -> 113
  | Mod_healing -> 115
  | Mod_regen_during_combat -> 116
  | Mod_mechanic_resistance -> 117
  | Mod_healing_pct -> 118
  | Untrackable -> 120
  | Empathy -> 121
  | Mod_offhand_damage_pct -> 122
  | Mod_target_resistance -> 123
  | Mod_ranged_attack_power -> 124
  | Ranged_attack_power_attacker_bonus -> 127
  | Mod_speed_always -> 129
  | Mod_increase_energy_percent -> 132
  | Mod_increase_health_percent -> 133
  | Mod_mana_regen_interrupt -> 134
  | Mod_healing_done -> 135
  | Mod_healing_done_percent -> 136
  | Mod_total_stat_percentage _ -> 137
  | Force_reaction -> 139
  | Mod_ranged_haste -> 140
  | Mod_base_resistance_pct -> 142
  | Safe_fall -> 144
  | Reduce_pushback -> 149
  | Track_stealthed -> 151
  | Mod_stealth_level -> 154
  | Mod_water_breathing -> 155
  | Mod_reputation_gain -> 156
  | Mod_health_regen_in_combat -> 161
  | Mod_attack_power_pct -> 166
  | Mod_ranged_attack_power_pct -> 167
  | Mod_damage_done_versus -> 168
  | Mod_mounted_speed_not_stack -> 172
  | Mod_spell_damage_of_stat_percent -> 174
  | Mod_spell_healing_of_stat_percent -> 175
  | Mod_max_power_pct -> 178
  | Mod_spell_damage_versus -> 180
  | Mod_attacker_melee_hit_chance -> 184
  | Mod_attacker_ranged_hit_chance -> 185
  | Mod_attacker_spell_hit_chance -> 186
  | Mod_attacker_melee_crit_chance -> 187
  | Mod_rating -> 189
  | Mod_target_absorb_school -> 194
  | Mod_attacker_crit_chance -> 197
  | Mod_xp_pct -> 200
  | Mod_rage_from_damage_dealt -> 213
  | Arena_preparation -> 215
  | Mod_spell_slow_no_stack -> 216
  | Periodic_dummy -> 226
  | Periodic_trigger_spell_with_value -> 227
  | Mod_max_health -> 230
  | Proc_trigger_spell_with_value -> 231
  | Mechanic_duration_mod -> 232
  | Mechanic_duration_mod_not_stack -> 234
  | Mod_expertise -> 240
  | No_reagent_use -> 256
  | Mod_hot_pct -> 259
  | Ability_ignore_aurastate -> 262
  | Mod_armor_pct_from_stat -> 268
  | Mod_school_mask_damage_from_caster -> 270
  | Mod_spell_damage_from_caster -> 271
  | Mod_block_value_pct -> 272
  | Mod_ignore_shapeshift -> 275
  | Mod_armor_penetration_pct -> 280
  | Mod_crit_pct -> 290
  | Mod_xp_quest_pct -> 291
  | Mod_creature_aoe_damage_avoidance -> 310
  | Mod_spell_power_pct -> 317
  | Mod_melee_haste_no_regen -> 319
  | Trigger_spell_on_power_pct -> 328
  | Cast_while_walking -> 330
  | Override_actionbar_spells -> 332
  | Mod_durability_loss -> 338
  | Mod_spell_category_cooldown -> 341
  | Mod_melee_ranged_haste_no_regen -> 342
  | Mod_autoattack_damage -> 344
  | Mod_currency_gain -> 349
  | Mod_possess_pet -> 378
  | Mod_taxi_flight_speed -> 388
  | Can_turn_while_falling -> 409
  | Mod_max_power -> 418
  | Linked_summon -> 428
  | Mod_leech -> 443
  | Mod_bonus_armor_pct -> 466
  | Allow_blocking_spells -> 528
  | Mod_damage_percent_versus_creature -> 547
  | Add_combo_points -> 560
  | Transfer_damage_flat -> 562
  | Mod_ranged_attack_power_of_stat_percent _ -> 580
  | Mod_dispel_resistance -> 588
  | Mod_attack_power_of_stat_percent _ -> 598
  | Mod_exploration_experience -> 637
  | Mod_armor -> 674
  | Other n -> n

(** Codes deliberately left as [Other], with the reason. *)
let justified_other =
  [
    (386, "rested experience (Well Rested)");
    (563, "internal pet tuning (Tamed Pet Passive, DND)");
    (593, "pet scaling internals (Hunter and Warlock Pet Scaling)");
    ( 601,
      "unclear: Cat Form passive and Improved Hammer of Wrath, both with value \
       0 or a cooldown reset handled by server scripts" );
    ( 608,
      "allows periodic or Consecration damage to crit (Wrath, Despair); \
       semantics in server scripts" );
    (620, "vendor and flight discounts (Bartering, Frequent Flier)");
    (635, "magical darkness (Enchanted Flare)");
    (656, "rested experience cap (Well Rested)");
    (657, "tradeskill skill-up chance (Working Overtime)");
    ( 668,
      "stance and form marker with value 0 (Defensive Stance, Bear Form, \
       Righteous Fury)" );
  ]
