open Basics

let todo f = Todo.todo ("Item_scaling." ^ f ^ " (rung 3.9)")
let stats (_ : Schema.item) : (Stat.item * int) list = todo "stats"
let armor (_ : Schema.item) : int = todo "armor"

module T = Data.Item_tables_data

(* The row of an item-level table, or None past its range. *)
let at (table : (int * float array) array) level =
  let rec go lo hi =
    if lo > hi then None
    else
      let mid = (lo + hi) lsr 1 in
      let l, v = table.(mid) in
      if l = level then Some v else if l < level then go (mid + 1) hi else go lo (mid - 1)
  in
  go 0 (Array.length table - 1)

(* ITEM_FLAG2_CASTER_WEAPON: caster weapons use the lower *Caster damage tables. *)
let caster (i : Schema.item) = Array.length i.flags > 1 && i.flags.(1) land 0x200 <> 0

let damage_table (i : Schema.item) =
  if not (Int.equal i.class_id 2) then None
  else
    match i.inventory_type with
    | 17 -> Some (if caster i then T.two_hand_caster else T.two_hand)
    | 13 | 21 | 22 -> Some (if caster i then T.one_hand_caster else T.one_hand)
    | 15 -> Some T.ranged
    | 25 -> Some T.thrown
    | 26 -> Some (if Int.equal i.subclass_id 19 then T.wand else T.ranged)
    | _ -> None

(* Verified against tooltips of six two-handers from item level 15 to 63 (anonyfox.com
   items.rs): average = DPS x speed; min rounds down, max rounds half up. *)
let weapon_damage (i : Schema.item) =
  match damage_table i with
  | None -> None
  | Some t -> (
      match at t i.item_level with
      | Some q when i.quality >= 0 && i.quality < Array.length q && i.delay_ms > 0 ->
          let avg = q.(i.quality) *. float_of_int i.delay_ms /. 1000. in
          let half = i.damage_variance /. 2. in
          Some (Float.floor (avg *. (1. -. half)), Float.floor ((avg *. (1. +. half)) +. 0.5))
      | _ -> None)

let weapon_dps (i : Schema.item) =
  match weapon_damage i with
  | Some (lo, hi) when i.delay_ms > 0 ->
      Some ((lo +. hi) /. 2. /. (float_of_int i.delay_ms /. 1000.))
  | _ -> None
