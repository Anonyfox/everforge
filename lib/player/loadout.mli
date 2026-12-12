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

val equip :
  t -> slot -> ?enchant:Id.Enchant.t -> Id.Item.t -> (t, string) result

val imbue : t -> slot -> Id.Enchant.t -> t
val get : t -> slot -> piece option
val pieces : t -> (slot * piece) list
val of_list : (slot * Id.Item.t) list -> (t, string) result
