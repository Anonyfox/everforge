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

let table = Data.Items_data.items
let sets = Data.Items_data.sets

(* The generator sorts by ID. *)
let find id =
  let k = Id.Item.to_int id in
  let rec go lo hi =
    if lo > hi then None
    else
      let mid = (lo + hi) lsr 1 in
      let c = Id.Item.to_int table.(mid).id in
      if c = k then Some table.(mid)
      else if c < k then go (mid + 1) hi
      else go lo (mid - 1)
  in
  go 0 (Array.length table - 1)

let get id = match find id with Some i -> i | None -> raise Not_found
let all = Array.to_list table
let count () = Array.length table
let by_slug s = Array.find_opt (fun (i : t) -> String.equal i.slug s) table
let of_group g = List.filter (fun (i : t) -> String.equal i.group g) all

let search q =
  let q = String.lowercase_ascii q in
  let n = String.length q in
  List.filter
    (fun (i : t) ->
      let s = String.lowercase_ascii i.name in
      let m = String.length s in
      let rec at k =
        k + n <= m && (String.equal (String.sub s k n) q || at (k + 1))
      in
      n = 0 || at 0)
    all

let iter f = Array.iter f table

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

let set (i : t) =
  match i.item_set with
  | Some s ->
      Array.find_opt
        (fun (x : Schema.item_set) -> Id.Item_set.equal x.id s)
        sets
  | None -> None

let set_by_slug s =
  Array.find_opt (fun (x : Schema.item_set) -> String.equal x.slug s) sets

let usable_by (i : t) ~class_ ~race =
  let classes =
    i.allowable_class = -1 || i.allowable_class = 0
    || i.allowable_class land (1 lsl (Id.Class.to_int class_ - 1)) <> 0
  in
  classes
  && (List.is_empty i.allowable_races
     || List.exists (Id.Race.equal race) i.allowable_races)

(* An item effect's cooldown: -1 in the client means "the spell's own cooldown". *)
let effect_cooldown_ms (e : item_effect) =
  let own = max e.cooldown_ms e.category_cooldown_ms in
  if e.cooldown_ms >= 0 && e.category_cooldown_ms >= 0 then own
  else
    match Spell.find e.spell with
    | Some s -> max s.cooldowns.recovery_ms s.cooldowns.category_recovery_ms
    | None -> max 0 own
