(** Spell effects, decoded from the client's [SpellEffect.Effect] opcodes. Every
    opcode the player-facing spells use gets a constructor; anything else stays
    [Other opcode] with the raw row still available, so nothing is silently
    lost. *)

open Basics

type kind =
  | Instakill  (** 1 *)
  | School_damage  (** 2 *)
  | Dummy
      (** 3: behaviour lives in server scripts; see [Curated.Correction]. *)
  | Teleport_units  (** 5 *)
  | Apply_aura of Aura.kind  (** 6 *)
  | Environmental_damage  (** 7 *)
  | Power_drain  (** 8 *)
  | Health_leech  (** 9 *)
  | Heal  (** 10 *)
  | Bind  (** 11 *)
  | Resurrect  (** 18, 113 *)
  | Add_extra_attacks  (** 19 *)
  | Dodge  (** 20 *)
  | Parry  (** 22 *)
  | Block  (** 25 *)
  | Create_item  (** 24 *)
  | Weapon  (** 26 *)
  | Persistent_area_aura  (** 27 *)
  | Summon  (** 28 *)
  | Leap  (** 29 *)
  | Energize of Power.t  (** 30 *)
  | Weapon_percent_damage  (** 31 *)
  | Trigger_missile  (** 32 *)
  | Learn_spell  (** 36 *)
  | Dispel  (** 38 *)
  | Dual_wield  (** 40 *)
  | Teleport_to_target  (** 43 *)
  | Skill_step  (** 44 *)
  | Energize_pct  (** 137 *)
  | Spawn  (** 46 *)
  | Trade_skill  (** 47 *)
  | Stealth  (** 48 *)
  | Detect  (** 49 *)
  | Trans_door  (** 50 *)
  | Threat  (** 63 *)
  | Trigger_spell  (** 64 *)
  | Healing_pct  (** 136 *)
  | Interrupt_cast  (** 68 *)
  | Distract  (** 69 *)
  | Pickpocket  (** 71 *)
  | Add_farsight  (** 72 *)
  | Summon_object  (** 76 *)
  | Script_effect  (** 77 *)
  | Attack  (** 78 *)
  | Sanctuary  (** 79 *)
  | Add_combo_points  (** 80 *)
  | Weapon_damage_noschool  (** 17 *)
  | Normalized_weapon_damage  (** 121 *)
  | Weapon_damage  (** 58 *)
  | Apply_area_aura of { party : bool }  (** 35, 65 *)
  | Enchant_item  (** 53 *)
  | Enchant_item_temporary  (** 54 *)
  | Tame_creature  (** 55 *)
  | Summon_pet  (** 56 *)
  | Learn_pet_spell  (** 57 *)
  | Open_lock  (** 33 *)
  | Taunt  (** 114 *)
  | Charge  (** 96 *)
  | Knock_back  (** 98 *)
  | Dispel_mechanic  (** 108 *)
  | Kill_credit  (** 90 *)
  | Durability_damage  (** 111 *)
  | Skin  (** 95 *)
  | Other of int

let decode (e : Schema.spell_effect) : kind =
  match e.opcode with
  | 1 -> Instakill
  | 2 -> School_damage
  | 3 -> Dummy
  | 5 -> Teleport_units
  | 6 -> Apply_aura (Aura.decode e)
  | 7 -> Environmental_damage
  | 8 -> Power_drain
  | 9 -> Health_leech
  | 10 -> Heal
  | 11 -> Bind
  | 17 -> Weapon_damage_noschool
  | 18 | 113 -> Resurrect
  | 19 -> Add_extra_attacks
  | 20 -> Dodge
  | 22 -> Parry
  | 24 -> Create_item
  | 25 -> Block
  | 26 -> Weapon
  | 27 -> Persistent_area_aura
  | 28 -> Summon
  | 29 -> Leap
  | 30 -> Energize (Power.of_client (fst e.misc))
  | 31 -> Weapon_percent_damage
  | 32 -> Trigger_missile
  | 33 -> Open_lock
  | 35 -> Apply_area_aura { party = true }
  | 36 -> Learn_spell
  | 38 -> Dispel
  | 40 -> Dual_wield
  | 43 -> Teleport_to_target
  | 44 -> Skill_step
  | 46 -> Spawn
  | 47 -> Trade_skill
  | 48 -> Stealth
  | 49 -> Detect
  | 50 -> Trans_door
  | 53 -> Enchant_item
  | 54 -> Enchant_item_temporary
  | 55 -> Tame_creature
  | 56 -> Summon_pet
  | 57 -> Learn_pet_spell
  | 58 -> Weapon_damage
  | 63 -> Threat
  | 64 -> Trigger_spell
  | 65 -> Apply_area_aura { party = false }
  | 68 -> Interrupt_cast
  | 69 -> Distract
  | 71 -> Pickpocket
  | 72 -> Add_farsight
  | 76 -> Summon_object
  | 77 -> Script_effect
  | 78 -> Attack
  | 79 -> Sanctuary
  | 80 -> Add_combo_points
  | 90 -> Kill_credit
  | 95 -> Skin
  | 96 -> Charge
  | 98 -> Knock_back
  | 108 -> Dispel_mechanic
  | 111 -> Durability_damage
  | 114 -> Taunt
  | 121 -> Normalized_weapon_damage
  | 136 -> Healing_pct
  | 137 -> Energize_pct
  | n -> Other n
(* TODO(rung 4.1): check every opcode used by the shipped closure against this build;
   `npm run audit:opcodes` must list zero [Other _] on player spells, or each one justified. *)

(** {1 Values} *)

type amount = { min : float; max : float }

(** The client's base value of an effect for a caster level and combo points,
    before spell power, talents and modifiers: basepoints + per-level growth
    (capped at the spell's max level) + per-combo-point bonus, spread by
    [variance]. *)
let base_amount (s : Schema.spell) (e : Schema.spell_effect) ~level
    ~combo_points : amount =
  let lvl = if s.levels.max > 0 then min level s.levels.max else level in
  let growth =
    e.real_points_per_level *. float_of_int (max 0 (lvl - s.levels.spell))
  in
  let v =
    e.base_points +. growth
    +. (e.points_per_combo_point *. float_of_int combo_points)
  in
  let spread = Float.abs v *. e.variance /. 2. in
  { min = v -. spread; max = v +. spread }
(* TODO(rung 4.2): verify rounding and the die-roll convention against client tooltips
   (Healing Wave rank 1 must show 34 to 44). *)
