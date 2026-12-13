(** Spell effects, decoded from [SpellEffect.Effect]. Generated in rung 4.1 from
    the opcodes the shipped spells use, named after the modern client's
    SpellEffectName (TrinityCore master), each checked against the example spell
    in its comment. Left as [Other n] on purpose:
    - 0: no effect: empty rows such as Seal of Fury
    - 359: scroll comprehension (Comprehend Scroll), no combat meaning
      test/opcode_audit.ml fails on any other [Other n] in the shipped data. *)

open Basics

type kind =
  | Instakill  (** 1: INSTAKILL: Sacrifice Rank 1 (7812). *)
  | School_damage  (** 2: SCHOOL_DAMAGE: Shield Bash Rank 1 (72). *)
  | Dummy  (** 3: DUMMY: Blizzard Rank 1 (10). *)
  | Apply_aura of Aura.kind  (** 6: APPLY_AURA: Blizzard Rank 1 (10). *)
  | Power_drain  (** 8: POWER_DRAIN: Dismiss Pet (2641). *)
  | Health_leech  (** 9: HEALTH_LEECH: Death Coil Rank 1 (6789). *)
  | Heal  (** 10: HEAL: Healing Wave Rank 1 (331). *)
  | Weapon_damage_noschool
      (** 17: WEAPON_DAMAGE_NOSCHOOL: Heroic Strike Rank 1 (78). *)
  | Add_extra_attacks
      (** 19: ADD_EXTRA_ATTACKS: Windfury Weapon Rank 1 (8233). *)
  | Dodge  (** 20: DODGE: Dodge Passive (81). *)
  | Parry  (** 22: PARRY: Parry Passive (3127). *)
  | Block  (** 23: BLOCK: Block Passive (107). *)
  | Create_item  (** 24: CREATE_ITEM: Conjure Food Rank 1 (587). *)
  | Weapon  (** 25: WEAPON: One-Handed Axes (196). *)
  | Defense  (** 26: DEFENSE: Defense (204). *)
  | Persistent_area_aura of Aura.kind
      (** 27: PERSISTENT_AREA_AURA: Frost Trap (13810). *)
  | Summon  (** 28: SUMMON: Eye of Kilrogg Summon (126). *)
  | Leap  (** 29: LEAP: Blink (1953). *)
  | Energize of Power.t  (** 30: ENERGIZE: Backstab Rank 1 (53). *)
  | Weapon_percent_damage
      (** 31: WEAPON_PERCENT_DAMAGE: Backstab Rank 1 (53). *)
  | Trigger_missile  (** 32: TRIGGER_MISSILE: Summon Hawk Rank 1 (1293241). *)
  | Open_lock  (** 33: OPEN_LOCK: Pick Lock (1804). *)
  | Apply_area_aura_party of Aura.kind
      (** 35: APPLY_AREA_AURA_PARTY: Devotion Aura Rank 1 (465). *)
  | Learn_spell  (** 36: LEARN_SPELL: Cower Rank 1 (1747). *)
  | Spell_defense  (** 37: SPELL_DEFENSE: SPELLDEFENSE (DND) (522). *)
  | Dispel  (** 38: DISPEL: Purge Rank 1 (370). *)
  | Language  (** 39: LANGUAGE: Common (668). *)
  | Dual_wield  (** 40: DUAL_WIELD: Dual Wield Passive (674). *)
  | Trade_skill  (** 47: TRADE_SKILL: Poisons (2842). *)
  | Trans_door  (** 50: TRANS_DOOR: Ritual of Summoning (698). *)
  | Enchant_item_temporary
      (** 54: ENCHANT_ITEM_TEMPORARY: Lesser Mana Oil (25120). *)
  | Tame_creature  (** 55: TAMECREATURE: Tame Beast (13481). *)
  | Summon_pet  (** 56: SUMMON_PET: Summon Imp Summon (688). *)
  | Weapon_damage  (** 58: WEAPON_DAMAGE: Auto Shot (75). *)
  | Proficiency  (** 60: PROFICIENCY: One-Handed Axes (196). *)
  | Send_event  (** 61: SEND_EVENT: Summoning (1278934). *)
  | Power_burn  (** 62: POWER_BURN: Feedback Rank 1 (6347). *)
  | Threat  (** 63: THREAT: Demoralizing Roar Rank 1 (99). *)
  | Trigger_spell  (** 64: TRIGGER_SPELL: Charge Rank 1 (100). *)
  | Apply_area_aura_raid of Aura.kind
      (** 65: APPLY_AREA_AURA_RAID: Strength of Earth Rank 1 (8076). *)
  | Heal_max_health  (** 67: HEAL_MAX_HEALTH: Lay on Hands Rank 1 (633). *)
  | Interrupt_cast  (** 68: INTERRUPT_CAST: Shield Bash Rank 1 (72). *)
  | Distract  (** 69: DISTRACT: Distract (1725). *)
  | Pickpocket  (** 71: PICKPOCKET: Pick Pocket (921). *)
  | Add_farsight  (** 72: ADD_FARSIGHT: Far Sight (6196). *)
  | Untrain_talents  (** 73: UNTRAIN_TALENTS: Adaptability (1225509). *)
  | Script_effect  (** 77: SCRIPT_EFFECT: Immolate Rank 1 (348). *)
  | Sanctuary  (** 79: SANCTUARY: Vanish Rank 1 (1856). *)
  | Activate_object  (** 86: ACTIVATE_OBJECT: Summoning (1278934). *)
  | Enchant_held_item  (** 92: ENCHANT_HELD_ITEM: Wild Strikes (433107). *)
  | Self_resurrect  (** 94: SELF_RESURRECT: Use Soulstone (3026). *)
  | Charge  (** 96: CHARGE: Charge Rank 1 (100). *)
  | Cast_button  (** 97: CAST_BUTTON: Call of the Elements (66842). *)
  | Knock_back  (** 98: KNOCK_BACK: Walking on Air (1259417). *)
  | Feed_pet  (** 101: FEED_PET: Feed Pet (6991). *)
  | Dismiss_pet  (** 102: DISMISS_PET: Dismiss Pet (2641). *)
  | Summon_object_slot1
      (** 104: SUMMON_OBJECT_SLOT1: Freezing Trap Rank 1 (1499). *)
  | Dispel_mechanic  (** 108: DISPEL_MECHANIC: Polymorph Rank 1 (118). *)
  | Resurrect_pet  (** 109: RESURRECT_PET: Revive Pet (982). *)
  | Destroy_all_totems  (** 110: DESTROY_ALL_TOTEMS: Totemic Recall (36936). *)
  | Taunt  (** 114: ATTACK_ME: Taunt, Growl. *)
  | Skill  (** 118: SKILL: Poisons (2842). *)
  | Apply_area_aura_pet of Aura.kind
      (** 119: APPLY_AREA_AURA_PET: Master Demonologist (23759). *)
  | Normalized_weapon_damage
      (** 121: NORMALIZED_WEAPON_DMG: Backstab Rank 1 (53). *)
  | Play_sound  (** 131: PLAY_SOUND: Track Humanoids (5225). *)
  | Heal_pct  (** 136: HEAL_PCT: Victory Rush (402927). *)
  | Energize_pct  (** 137: ENERGIZE_PCT: Mana Leech (401988). *)
  | Force_cast  (** 140: FORCE_CAST: Activate Primary Spec (63645). *)
  | Trigger_spell_with_value
      (** 142: TRIGGER_SPELL_WITH_VALUE: Avenging Wrath (407788). *)
  | Apply_area_aura_owner of Aura.kind
      (** 143: APPLY_AREA_AURA_OWNER: Grimoire of Synergy (426301). *)
  | Force_cast_2  (** 160: FORCE_CAST_2: Spectral Wolf Pack (1321233). *)
  | Talent_spec_select
      (** 162: TALENT_SPEC_SELECT: Activate Primary Spec (63645). *)
  | Update_player_phase  (** 167: UPDATE_PLAYER_PHASE: Sense Undead (5502). *)
  | Leap_behind  (** 175: Feral Charge (Cat). *)
  | Create_areatrigger  (** 179: CREATE_AREATRIGGER: Blizzard Rank 1 (10). *)
  | Remove_aura_2  (** 203: REMOVE_AURA_2: Spirit Bond (24529). *)
  | Teleport_units  (** 252: TELEPORT_UNITS: Astral Recall (556). *)
  | Salvage_item  (** 295: SALVAGE_ITEM: Salvaging - NYI (1225461). *)
  | Resurrect
      (** 329: Health in base points, mana in misc: Resurrection, Ancestral
          Spirit, Rebirth. *)
  | Weapon_imbue
      (** 360: Rogue poisons: duration in seconds as base points, enchant in
          misc. *)
  | Other of int

let decode (e : Schema.spell_effect) : kind =
  match e.opcode with
  | 1 -> Instakill
  | 2 -> School_damage
  | 3 -> Dummy
  | 6 -> Apply_aura (Aura.decode e)
  | 8 -> Power_drain
  | 9 -> Health_leech
  | 10 -> Heal
  | 17 -> Weapon_damage_noschool
  | 19 -> Add_extra_attacks
  | 20 -> Dodge
  | 22 -> Parry
  | 23 -> Block
  | 24 -> Create_item
  | 25 -> Weapon
  | 26 -> Defense
  | 27 -> Persistent_area_aura (Aura.decode e)
  | 28 -> Summon
  | 29 -> Leap
  | 30 -> Energize (Power.of_client (fst e.misc))
  | 31 -> Weapon_percent_damage
  | 32 -> Trigger_missile
  | 33 -> Open_lock
  | 35 -> Apply_area_aura_party (Aura.decode e)
  | 36 -> Learn_spell
  | 37 -> Spell_defense
  | 38 -> Dispel
  | 39 -> Language
  | 40 -> Dual_wield
  | 47 -> Trade_skill
  | 50 -> Trans_door
  | 54 -> Enchant_item_temporary
  | 55 -> Tame_creature
  | 56 -> Summon_pet
  | 58 -> Weapon_damage
  | 60 -> Proficiency
  | 61 -> Send_event
  | 62 -> Power_burn
  | 63 -> Threat
  | 64 -> Trigger_spell
  | 65 -> Apply_area_aura_raid (Aura.decode e)
  | 67 -> Heal_max_health
  | 68 -> Interrupt_cast
  | 69 -> Distract
  | 71 -> Pickpocket
  | 72 -> Add_farsight
  | 73 -> Untrain_talents
  | 77 -> Script_effect
  | 79 -> Sanctuary
  | 86 -> Activate_object
  | 92 -> Enchant_held_item
  | 94 -> Self_resurrect
  | 96 -> Charge
  | 97 -> Cast_button
  | 98 -> Knock_back
  | 101 -> Feed_pet
  | 102 -> Dismiss_pet
  | 104 -> Summon_object_slot1
  | 108 -> Dispel_mechanic
  | 109 -> Resurrect_pet
  | 110 -> Destroy_all_totems
  | 114 -> Taunt
  | 118 -> Skill
  | 119 -> Apply_area_aura_pet (Aura.decode e)
  | 121 -> Normalized_weapon_damage
  | 131 -> Play_sound
  | 136 -> Heal_pct
  | 137 -> Energize_pct
  | 140 -> Force_cast
  | 142 -> Trigger_spell_with_value
  | 143 -> Apply_area_aura_owner (Aura.decode e)
  | 160 -> Force_cast_2
  | 162 -> Talent_spec_select
  | 167 -> Update_player_phase
  | 175 -> Leap_behind
  | 179 -> Create_areatrigger
  | 203 -> Remove_aura_2
  | 252 -> Teleport_units
  | 295 -> Salvage_item
  | 329 -> Resurrect
  | 360 -> Weapon_imbue
  | n -> Other n

let code = function
  | Instakill -> 1
  | School_damage -> 2
  | Dummy -> 3
  | Apply_aura _ -> 6
  | Power_drain -> 8
  | Health_leech -> 9
  | Heal -> 10
  | Weapon_damage_noschool -> 17
  | Add_extra_attacks -> 19
  | Dodge -> 20
  | Parry -> 22
  | Block -> 23
  | Create_item -> 24
  | Weapon -> 25
  | Defense -> 26
  | Persistent_area_aura _ -> 27
  | Summon -> 28
  | Leap -> 29
  | Energize _ -> 30
  | Weapon_percent_damage -> 31
  | Trigger_missile -> 32
  | Open_lock -> 33
  | Apply_area_aura_party _ -> 35
  | Learn_spell -> 36
  | Spell_defense -> 37
  | Dispel -> 38
  | Language -> 39
  | Dual_wield -> 40
  | Trade_skill -> 47
  | Trans_door -> 50
  | Enchant_item_temporary -> 54
  | Tame_creature -> 55
  | Summon_pet -> 56
  | Weapon_damage -> 58
  | Proficiency -> 60
  | Send_event -> 61
  | Power_burn -> 62
  | Threat -> 63
  | Trigger_spell -> 64
  | Apply_area_aura_raid _ -> 65
  | Heal_max_health -> 67
  | Interrupt_cast -> 68
  | Distract -> 69
  | Pickpocket -> 71
  | Add_farsight -> 72
  | Untrain_talents -> 73
  | Script_effect -> 77
  | Sanctuary -> 79
  | Activate_object -> 86
  | Enchant_held_item -> 92
  | Self_resurrect -> 94
  | Charge -> 96
  | Cast_button -> 97
  | Knock_back -> 98
  | Feed_pet -> 101
  | Dismiss_pet -> 102
  | Summon_object_slot1 -> 104
  | Dispel_mechanic -> 108
  | Resurrect_pet -> 109
  | Destroy_all_totems -> 110
  | Taunt -> 114
  | Skill -> 118
  | Apply_area_aura_pet _ -> 119
  | Normalized_weapon_damage -> 121
  | Play_sound -> 131
  | Heal_pct -> 136
  | Energize_pct -> 137
  | Force_cast -> 140
  | Trigger_spell_with_value -> 142
  | Apply_area_aura_owner _ -> 143
  | Force_cast_2 -> 160
  | Talent_spec_select -> 162
  | Update_player_phase -> 167
  | Leap_behind -> 175
  | Create_areatrigger -> 179
  | Remove_aura_2 -> 203
  | Teleport_units -> 252
  | Salvage_item -> 295
  | Resurrect -> 329
  | Weapon_imbue -> 360
  | Other n -> n

(** Codes deliberately left as [Other], with the reason. *)
let justified_other =
  [
    (0, "no effect: empty rows such as Seal of Fury");
    (359, "scroll comprehension (Comprehend Scroll), no combat meaning");
  ]

(** {1 Values} *)

type amount = { min : float; max : float }

(** The levels of per-level growth: from the spell's base level up to the
    caster level, which stops at the spell's max level (0 means no cap); never
    negative.

    Base level, not spell level: Forever's logs show it (wowsims/forever
    EV-0257, 2026-11-11 to 12-02, 9,637 hits). Frost Oil and Shadow Oil, base
    level 0 and spell levels 8 and 12, land for 39 to 44 and 63 to 72 at their
    caps, as counting from 0 gives; counting from the spell level would give 33
    to 38 and 52 to 61. 48 spells of the closure have the two levels apart
    (Cower, Prowl, Vindication's debuff 440667). *)
let growth_levels (s : Schema.spell) ~level =
  let l = if s.levels.max > 0 then min level s.levels.max else level in
  max 0 (l - s.levels.base)

(** The client's value of an effect for a caster level and combo points, before
    spell power, talents and modifiers.

    - Variance spreads the base points only: [base × (1 ∓ variance / 2)].
    - Per-level growth is added after:
      [points_per_level × growth_levels].
    - Combo points add [points_per_combo_point × combo_points].

    The order is the Rust core's, measured on Healing Touch tooltips (build
    70338), and reproduces this build's tooltips: Lightning Bolt rank 1 at level
    1 is 15 to 17, Healing Wave rank 1 is 34 to 44, Eviscerate rank 1 with one
    combo point 7 to 11 (6 to 10 before build 71346 raised the per-point value
    from 5 to 6). *)
let base_amount (s : Schema.spell) (e : Schema.spell_effect) ~level
    ~combo_points : amount =
  let growth = e.real_points_per_level *. float_of_int (growth_levels s ~level) in
  let extra =
    growth +. (e.points_per_combo_point *. float_of_int combo_points)
  in
  let half = e.variance /. 2. in
  {
    min = (e.base_points *. (1. -. half)) +. extra;
    max = (e.base_points *. (1. +. half)) +. extra;
  }

(** Rounds to the nearest whole number, ties to even: the client's tooltip
    rounding. Holy Strike rank 1 rolls 10.5 to 13.5, which Forever's tooltip
    shows as 10 to 14 (60.tools), and scaled by its 25% weapon percent as 2 to 4
    (in game, wowsims/forever EV-0101): only ties to even give both. *)
let round_even x =
  let f = Float.floor x in
  let d = x -. f in
  if Float.abs (d -. 0.5) < 1e-9 then
    if Float.equal (Float.rem f 2.) 0. then f else f +. 1.
  else if d > 0.5 then f +. 1.
  else f

(** The whole numbers a tooltip shows for an amount: each end rounded to the
    nearest, ties to even ([round_even]). *)
let shown (a : amount) =
  (Float.to_int (round_even a.min), Float.to_int (round_even a.max))
