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

type t = (slot * piece) list

let empty = []

let equip (_ : t) (_ : slot) ?enchant:_ (_ : Id.Item.t) : (t, string) result =
  Todo.todo "Loadout.equip (rung 6.2)"

let imbue (_ : t) (_ : slot) (_ : Id.Enchant.t) : t =
  Todo.todo "Loadout.imbue (rung 6.2)"

let get t s = List.assoc_opt s t [@@ocaml.warning "-102"]
let pieces t = t

let of_list l =
  List.fold_left
    (fun acc (s, i) -> Result.bind acc (fun t -> equip t s i))
    (Ok empty) l
