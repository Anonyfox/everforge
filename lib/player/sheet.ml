open Basics

type t = {
  character : Character.t;
  health : float;
  mana : float;
  primary : float array;
  armor : float;
  resistances : float array;
  attack_power : float;
  ranged_attack_power : float;
  spell_power : float array;
  healing_power : float;
  melee_crit : float;
  ranged_crit : float;
  spell_crit : float array;
  melee_hit : float;
  spell_hit : float;
  melee_haste : float;
  spell_haste : float;
  defense : float;
  dodge : float;
  parry : float;
  block : float;
  block_value : float;
  mp5 : float;
  mana_regen_casting : float;
  spirit_mana_per_second : float;
  weapon_main : (float * float * int) option;
  weapon_off : (float * float * int) option;
  weapon_ranged : (float * float * int) option;
  mods : Mechanics.Spell_mod.Table.t;
}

let of_character (_ : Character.t) : t =
  Todo.todo "Sheet.of_character (rung 6.4)"

let with_extra (s : t) extra =
  of_character { s.character with extra = s.character.extra @ extra }

let crit_multiplier (_ : t) = function
  | `Melee -> 2.0
  | `Spell -> 1.5
  | `Heal -> 1.5
(* TODO(rung 6.4): crit damage modifiers (Spell_mod Crit_damage_bonus, meta effects). Values are
   the Classic baselines (anonyfox.com BASE_*_CRIT_MULTIPLIER). *)
