(** Equipment: one item per slot, with permanent and temporary enchants (oils,
    stones, Shaman imbues). Two-hand and off-hand exclusivity and class/race
    restrictions are checked. *)

open Basics

type slot =
  | Head
  | Neck
  | Shoulder
  | Back
  | Chest
  | Wrist
  | Hands
  | Waist
  | Legs
  | Feet
  | Finger1
  | Finger2
  | Trinket1
  | Trinket2
  | Main_hand
  | Off_hand
  | Ranged
  | Relic

type piece = {
  item : Id.Item.t;
  enchant : Id.Enchant.t option;
  temporary : Id.Enchant.t option;
}

type t

val empty : t
val all_slots : slot list
val slot_name : slot -> string

val equip :
  t -> slot -> ?enchant:Id.Enchant.t -> Id.Item.t -> (t, string) result
(** Puts a catalog item in a slot, replacing what was there. Fails when the item
    does not fit the slot, when an off hand meets a two-handed main hand, or a
    unique-equipped ring or trinket is already worn; a two-handed main hand
    clears the off hand. *)

val imbue : t -> slot -> Id.Enchant.t -> (t, string) result
(** A temporary enchant (oil, stone, poison, Shaman imbue) on a weapon slot. *)

val get : t -> slot -> piece option

val skill_of : Schema.item -> int option
(** The skill line an item needs: its armor type, Shield, or weapon type (client
    ItemSubClass to SkillLine). *)

val pieces : t -> (slot * piece) list
val of_list : (slot * Id.Item.t) list -> (t, string) result

val check :
  t ->
  class_:Id.Class.t ->
  race:Id.Race.t ->
  level:int ->
  (unit, string list) result
(** Whether a character may wear all of it: the item's class and race
    restrictions, its required level, the armor or weapon skill
    (SkillRaceClassInfo: Plate Mail at 40 for Warriors and Paladins, Mail at 40
    for Hunters and Shamans), and Dual Wield for a weapon in the off hand. *)

val can_use_skill :
  class_:Id.Class.t -> race:Id.Race.t -> level:int -> int -> bool
(** An equipment skill line (an armor or weapon type, Dual Wield 118, Shield
    433) for a class and race at a level. *)

val usable_skills : class_:Id.Class.t -> race:Id.Race.t -> level:int -> int list
(** Every equipment skill line {!can_use_skill} allows, computed in one pass. *)
