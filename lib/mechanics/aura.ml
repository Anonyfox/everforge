(** Auras, decoded from [SpellEffect.EffectAura] (SPELL_AURA_* ). Same rule as
    [Effect]: named when a player-facing spell uses it, [Other n] otherwise. *)

open Basics

type kind =
  | Bind_sight  (** 1 *)
  | Mod_possess  (** 2 *)
  | Periodic_damage  (** 3 *)
  | Dummy  (** 4 *)
  | Mod_confuse  (** 5 *)
  | Mod_fear  (** 7 *)
  | Periodic_heal  (** 8 *)
  | Mod_attack_speed  (** 9 *)
  | Mod_threat  (** 10 *)
  | Mod_taunt  (** 11 *)
  | Mod_stun  (** 12 *)
  | Mod_damage_done of School.Mask.t  (** 13 *)
  | Mod_damage_taken of School.Mask.t  (** 14 *)
  | Damage_shield  (** 15 *)
  | Mod_stealth  (** 16 *)
  | Mod_invisibility  (** 18 *)
  | Obs_mod_health  (** 20 *)
  | Obs_mod_power  (** 21 *)
  | Mod_resistance of School.Mask.t  (** 22 *)
  | Periodic_trigger_spell  (** 23 *)
  | Periodic_energize  (** 24 *)
  | Mod_pacify  (** 25 *)
  | Mod_root  (** 26 *)
  | Mod_silence  (** 27 *)
  | Reflect_spells  (** 28 *)
  | Mod_stat of Stat.primary option  (** 29; [None] is all stats *)
  | Mod_skill  (** 30 *)
  | Mod_increase_speed  (** 31 *)
  | Mod_increase_mounted_speed  (** 32 *)
  | Mod_decrease_speed  (** 33 *)
  | Mod_increase_health  (** 34 *)
  | Mod_increase_energy  (** 35 *)
  | Mod_shapeshift of int  (** 36 *)
  | Effect_immunity  (** 37 *)
  | State_immunity  (** 38 *)
  | School_immunity  (** 39 *)
  | Damage_immunity  (** 40 *)
  | Dispel_immunity  (** 41 *)
  | Proc_trigger_spell  (** 42 *)
  | Proc_trigger_damage  (** 43 *)
  | Track_creatures  (** 44 *)
  | Mod_parry_percent  (** 47 *)
  | Mod_dodge_percent  (** 49 *)
  | Mod_block_percent  (** 51 *)
  | Mod_crit_percent  (** 52 *)
  | Periodic_leech  (** 53 *)
  | Mod_hit_chance  (** 54 *)
  | Mod_spell_hit_chance  (** 55 *)
  | Transform  (** 56 *)
  | Mod_spell_crit_chance  (** 57 *)
  | Mod_increase_swim_speed  (** 58 *)
  | Mod_pacify_silence  (** 60 *)
  | Mod_scale  (** 61 *)
  | Periodic_health_funnel  (** 62 *)
  | Periodic_mana_leech  (** 64 *)
  | Mod_casting_speed  (** 65 *)
  | Disarm  (** 67 *)
  | School_absorb of School.Mask.t  (** 69 *)
  | Mod_power_cost_school_pct  (** 72 *)
  | Mod_power_cost_school  (** 73 *)
  | Mod_language  (** 75 *)
  | Mechanic_immunity  (** 77 *)
  | Mounted  (** 78 *)
  | Mod_damage_percent_done of School.Mask.t  (** 79 *)
  | Mod_percent_stat of Stat.primary option  (** 80 *)
  | Split_damage_pct  (** 81 *)
  | Water_breathing  (** 82 *)
  | Mod_base_resistance  (** 83 *)
  | Mod_regen  (** 84 *)
  | Mod_power_regen  (** 85 *)
  | Mod_damage_percent_taken of School.Mask.t  (** 87 *)
  | Mod_health_regen_percent  (** 88 *)
  | Periodic_damage_percent  (** 89 *)
  | Mod_detect_range  (** 91 *)
  | Prevents_fleeing  (** 92 *)
  | Interrupt_regen  (** 94 *)
  | Ghost  (** 95 *)
  | Mana_shield  (** 97 *)
  | Mod_skill_talent  (** 98 *)
  | Mod_attack_power  (** 99 *)
  | Mod_resistance_pct  (** 101 *)
  | Mod_melee_attack_power_versus  (** 102 *)
  | Mod_total_threat  (** 103 *)
  | Water_walk  (** 104 *)
  | Feather_fall  (** 105 *)
  | Hover  (** 106 *)
  | Add_flat_modifier  (** 107: see [Spell_mod] *)
  | Add_pct_modifier  (** 108 *)
  | Add_target_trigger  (** 109 *)
  | Mod_power_regen_percent  (** 110 *)
  | Add_caster_hit_trigger  (** 111 *)
  | Mod_mechanic_resistance  (** 117 *)
  | Mod_healing_pct  (** 118 *)
  | Mod_ranged_attack_power  (** 124 *)
  | Mod_melee_damage_taken  (** 125 *)
  | Mod_melee_damage_taken_pct  (** 126 *)
  | Mod_possess_pet  (** 128 *)
  | Mod_speed_always  (** 129 *)
  | Mod_mounted_speed_always  (** 130 *)
  | Mod_increase_energy_percent  (** 132 *)
  | Mod_increase_health_percent  (** 133 *)
  | Mod_mana_regen_interrupt  (** 134: five-second rule *)
  | Mod_healing_done  (** 135 *)
  | Mod_healing_done_percent  (** 136 *)
  | Mod_total_stat_percentage  (** 137 *)
  | Mod_melee_haste  (** 138 *)
  | Mod_ranged_haste  (** 140 *)
  | Mod_base_health_pct  (** 142 *)
  | Safe_fall  (** 144 *)
  | Mod_spell_damage_of_stat_percent  (** 174 *)
  | Mod_spell_healing_of_stat_percent  (** 175 *)
  | Mod_attack_power_pct  (** 166 *)
  | Mod_power_cost_school_pct_2
      (** placeholder for Forever-only codes, audited in rung 4.1 *)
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
  | 18 -> Mod_invisibility
  | 20 -> Obs_mod_health
  | 21 -> Obs_mod_power
  | 22 -> Mod_resistance m0
  | 23 -> Periodic_trigger_spell
  | 24 -> Periodic_energize
  | 25 -> Mod_pacify
  | 26 -> Mod_root
  | 27 -> Mod_silence
  | 28 -> Reflect_spells
  | 29 -> Mod_stat (stat ())
  | 30 -> Mod_skill
  | 31 -> Mod_increase_speed
  | 32 -> Mod_increase_mounted_speed
  | 33 -> Mod_decrease_speed
  | 34 -> Mod_increase_health
  | 35 -> Mod_increase_energy
  | 36 -> Mod_shapeshift m0
  | 37 -> Effect_immunity
  | 38 -> State_immunity
  | 39 -> School_immunity
  | 40 -> Damage_immunity
  | 41 -> Dispel_immunity
  | 42 -> Proc_trigger_spell
  | 43 -> Proc_trigger_damage
  | 44 -> Track_creatures
  | 47 -> Mod_parry_percent
  | 49 -> Mod_dodge_percent
  | 51 -> Mod_block_percent
  | 52 -> Mod_crit_percent
  | 53 -> Periodic_leech
  | 54 -> Mod_hit_chance
  | 55 -> Mod_spell_hit_chance
  | 56 -> Transform
  | 57 -> Mod_spell_crit_chance
  | 58 -> Mod_increase_swim_speed
  | 60 -> Mod_pacify_silence
  | 61 -> Mod_scale
  | 62 -> Periodic_health_funnel
  | 64 -> Periodic_mana_leech
  | 65 -> Mod_casting_speed
  | 67 -> Disarm
  | 69 -> School_absorb m0
  | 72 -> Mod_power_cost_school_pct
  | 73 -> Mod_power_cost_school
  | 75 -> Mod_language
  | 77 -> Mechanic_immunity
  | 78 -> Mounted
  | 79 -> Mod_damage_percent_done m0
  | 80 -> Mod_percent_stat (stat ())
  | 81 -> Split_damage_pct
  | 82 -> Water_breathing
  | 83 -> Mod_base_resistance
  | 84 -> Mod_regen
  | 85 -> Mod_power_regen
  | 87 -> Mod_damage_percent_taken m0
  | 88 -> Mod_health_regen_percent
  | 89 -> Periodic_damage_percent
  | 91 -> Mod_detect_range
  | 92 -> Prevents_fleeing
  | 94 -> Interrupt_regen
  | 95 -> Ghost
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
  | 111 -> Add_caster_hit_trigger
  | 117 -> Mod_mechanic_resistance
  | 118 -> Mod_healing_pct
  | 124 -> Mod_ranged_attack_power
  | 125 -> Mod_melee_damage_taken
  | 126 -> Mod_melee_damage_taken_pct
  | 128 -> Mod_possess_pet
  | 129 -> Mod_speed_always
  | 130 -> Mod_mounted_speed_always
  | 132 -> Mod_increase_energy_percent
  | 133 -> Mod_increase_health_percent
  | 134 -> Mod_mana_regen_interrupt
  | 135 -> Mod_healing_done
  | 136 -> Mod_healing_done_percent
  | 137 -> Mod_total_stat_percentage
  | 138 -> Mod_melee_haste
  | 140 -> Mod_ranged_haste
  | 142 -> Mod_base_health_pct
  | 144 -> Safe_fall
  | 166 -> Mod_attack_power_pct
  | 174 -> Mod_spell_damage_of_stat_percent
  | 175 -> Mod_spell_healing_of_stat_percent
  | n -> Other n
(* TODO(rung 4.1): this list is the Classic/TBC enum. Modern clients renumbered several auras;
   audit each code against a known spell of this build before trusting the name. *)
