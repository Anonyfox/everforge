(** Who a spell or swing lands on: an enemy, or an ally for heals and buffs. *)

open Basics

type t = {
  level : int;
  health : float;
  armor : float;
  resistances : float array;  (** By school bit order. *)
  defense : float;
  creature_type : int;  (** Beast, Undead, ... ([CreatureType]); 7 humanoid. *)
  is_player : bool;
  debuffs : (Id.Spell.t * int) list;
  incoming_healing_pct : float;
      (** Mortal Strike-style reductions; 0 for none. *)
}

let dummy ?(level = 63) ?(armor = 3731.) () =
  {
    level;
    health = 1e9;
    armor;
    resistances = Array.make 7 0.;
    defense = float_of_int (level * 5);
    creature_type = 7;
    is_player = false;
    debuffs = [];
    incoming_healing_pct = 0.;
  }

let ally ?(level = 60) ?(health = 6000.) () =
  { (dummy ~level ()) with health; armor = 0.; is_player = true }
