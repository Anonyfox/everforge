open Basics

type t = Schema.item
type item_effect = Schema.item_effect

type slot =
  | Head
  | Neck
  | Shoulder
  | Back
  | Chest
  | Shirt
  | Tabard
  | Wrist
  | Hands
  | Waist
  | Legs
  | Feet
  | Finger
  | Trinket
  | Main_hand
  | Off_hand
  | Two_hand
  | One_hand
  | Ranged
  | Relic
  | Ammo
  | Bag
  | Not_equippable

let todo f = Todo.todo ("Item." ^ f ^ " (rung 2.7)")
let find (_ : Id.Item.t) : t option = todo "find"
let get id = match find id with Some i -> i | None -> raise Not_found
let by_slug (_ : string) : t option = todo "by_slug"
let search (_ : string) : t list = todo "search"
let iter (_ : t -> unit) : unit = todo "iter"

(* [InventoryType] enum of this client. *)
let slot (i : t) =
  match i.inventory_type with
  | 1 -> Head
  | 2 -> Neck
  | 3 -> Shoulder
  | 4 -> Shirt
  | 5 | 20 -> Chest
  | 6 -> Waist
  | 7 -> Legs
  | 8 -> Feet
  | 9 -> Wrist
  | 10 -> Hands
  | 11 -> Finger
  | 12 -> Trinket
  | 13 -> One_hand
  | 14 | 23 -> Off_hand
  | 15 | 25 | 26 -> Ranged
  | 16 -> Back
  | 17 -> Two_hand
  | 18 -> Bag
  | 19 -> Tabard
  | 21 -> Main_hand
  | 22 -> Off_hand
  | 24 -> Ammo
  | 28 -> Relic
  | _ -> Not_equippable

let is_weapon (i : t) = Int.equal i.class_id 2

let spells_with trigger (i : t) =
  List.filter_map
    (fun (e : item_effect) ->
      if Int.equal e.trigger trigger then Some e.spell else None)
    i.effects

let equip_spells = spells_with 1
let use_spells = spells_with 0
let chance_on_hit_spells = spells_with 2
let set (_ : t) : Schema.item_set option = todo "set"

let usable_by (i : t) ~class_ ~race =
  let bit m id = m = -1 || m land (1 lsl (id - 1)) <> 0 in
  bit i.allowable_class (Id.Class.to_int class_)
  && bit i.allowable_race (Id.Race.to_int race)
