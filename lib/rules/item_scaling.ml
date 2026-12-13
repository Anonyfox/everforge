open Basics
module T = Data.Item_tables_data

(* The row of an item-level table, or None past its range. *)
let at (table : (int * float array) array) level =
  let rec go lo hi =
    if lo > hi then None
    else
      let mid = (lo + hi) lsr 1 in
      let l, v = table.(mid) in
      if l = level then Some v
      else if l < level then go (mid + 1) hi
      else go lo (mid - 1)
  in
  go 0 (Array.length table - 1)

(* ITEM_FLAG2_CASTER_WEAPON: caster weapons use the lower *Caster damage tables. *)
let caster (i : Schema.item) =
  Array.length i.flags > 1 && i.flags.(1) land 0x200 <> 0

(* The weapon subclass decides one- or two-hand damage, not the slot: a two-handed sword
   (subclass 8) listed as one-hand still uses the two-hand table (Forever item 215235). *)
let two_handed_subclass i = List.exists (Int.equal i) [ 1; 5; 6; 8; 10; 20 ]

let damage_table (i : Schema.item) =
  if not (Int.equal i.class_id 2) then None
  else
    match i.inventory_type with
    | (17 | 13 | 21 | 22 | 23) when two_handed_subclass i.subclass_id ->
        Some (if caster i then T.two_hand_caster else T.two_hand)
    | 17 -> Some (if caster i then T.two_hand_caster else T.two_hand)
    | 13 | 21 | 22 | 23 ->
        Some (if caster i then T.one_hand_caster else T.one_hand)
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
      | Some q
        when i.quality >= 0 && i.quality < Array.length q && i.delay_ms > 0 ->
          let avg = q.(i.quality) *. float_of_int i.delay_ms /. 1000. in
          let half = i.damage_variance /. 2. in
          Some
            ( Float.floor (avg *. (1. -. half)),
              Float.floor ((avg *. (1. +. half)) +. 0.5) )
      | _ -> None)

let weapon_dps (i : Schema.item) =
  match weapon_damage i with
  | Some (lo, hi) when i.delay_ms > 0 ->
      Some ((lo +. hi) /. 2. /. (float_of_int i.delay_ms /. 1000.))
  | _ -> None

(* --- stats --------------------------------------------------------------------------- *)

let budget_index (i : Schema.item) =
  match i.inventory_type with
  | 1 | 5 | 7 | 17 | 20 -> Some 0
  | 3 | 6 | 8 | 10 | 12 -> Some 1
  | 2 | 9 | 11 | 14 | 16 | 23 -> Some 2
  | 13 | 21 | 22 -> Some 3
  | 15 | 25 | 26 | 28 -> Some 4
  | _ -> None

(* RandPropPoints rows: EpicF_0..4, SuperiorF_0..4, GoodF_0..4. *)
let budget (i : Schema.item) =
  match (budget_index i, at T.rand_prop_points i.item_level) with
  | Some k, Some row ->
      let column =
        match i.quality with q when q >= 4 -> 0 | 3 -> 5 | _ -> 10
      in
      Some row.(column + k)
  | _ -> None

let stats (i : Schema.item) =
  match budget i with
  | None -> []
  | Some b ->
      List.map
        (fun (stat, alloc) ->
          (stat, int_of_float (Float.round (float_of_int alloc *. b /. 10000.))))
        i.stat_alloc

let rating_column = function
  | Stat.Defense_skill -> Some "Defense Skill"
  | Dodge -> Some "Dodge"
  | Parry -> Some "Parry"
  | Block -> Some "Block"
  | Hit_melee | Hit -> Some "Hit - Melee"
  | Hit_ranged -> Some "Hit - Ranged"
  | Hit_spell -> Some "Hit - Spell"
  | Crit_melee | Crit -> Some "Crit - Melee"
  | Crit_ranged -> Some "Crit - Ranged"
  | Crit_spell -> Some "Crit - Spell"
  | Haste -> Some "Haste - Melee"
  | _ -> None

let rating_per_percent stat ~level =
  match rating_column stat with
  | None -> None
  | Some name -> (
      match
        Array.find_index (String.equal name)
          Data.Game_tables_data.combat_rating_names
      with
      | Some c
        when level >= 1
             && level < Array.length Data.Game_tables_data.combat_ratings ->
          let v = Data.Game_tables_data.combat_ratings.(level).(c) in
          if v > 0. then Some v else None
      | _ -> None)

let percent stat value ~level =
  Option.map
    (fun per -> float_of_int value /. per)
    (rating_per_percent stat ~level)

(* --- armor --------------------------------------------------------------------------- *)

let armor (i : Schema.item) =
  if not (Int.equal i.class_id 4) then 0
  else
    let q = max 0 (min 6 i.quality) in
    if Int.equal i.subclass_id 6 then
      match at T.armor_shield i.item_level with
      | Some row -> int_of_float (Float.round row.(q))
      | None -> 0
    else
      (* Cloaks are cloth; miscellaneous and cosmetic armor (subclass 0 and 5) take their
         type from the material: 7 cloth, 8 leather, 5 chain, 6 plate. *)
      let kind =
        if Int.equal i.inventory_type 16 then Some 0
        else
          match i.subclass_id with
          | 1 -> Some 0
          | 2 -> Some 1
          | 3 -> Some 2
          | 4 -> Some 3
          | _ -> (
              match i.material with
              | 7 -> Some 0
              | 8 -> Some 1
              | 5 -> Some 2
              | 6 -> Some 3
              | _ -> None)
      in
      let location =
        if Int.equal i.inventory_type 20 then 5 else i.inventory_type
      in
      let find table key =
        Array.find_map
          (fun (k, v) -> if Int.equal k key then Some v else None)
          table
      in
      match
        ( kind,
          at T.armor_total i.item_level,
          find T.armor_location location,
          find T.armor_quality i.item_level )
      with
      | Some k, Some total, Some loc, Some qual ->
          int_of_float (Float.round (total.(k) *. loc.(k) *. qual.(q)))
      | _ -> 0

(* Caster weapons carry spell power the tooltip shows but ItemSparse stores no stat for:
   Flags_4 0x200 gives spell damage and healing of 2 × the budget (column 0 of the
   quality, whatever the slot); 0x400 is the healer variant, 1.25 × damage and 3.75 ×
   healing. Fitted to 2,199 Forever character sheets (Blizzard Profile API, 2026-12-13). *)
let caster_spell_power (i : Schema.item) =
  if Array.length i.flags < 5 then None
  else
    let f = i.flags.(4) in
    match at T.rand_prop_points i.item_level with
    | None -> None
    | Some row ->
        let column =
          match i.quality with q when q >= 4 -> 0 | 3 -> 5 | _ -> 10
        in
        let b = row.(column) in
        if f land 0x400 <> 0 then
          Some (Float.floor (1.25 *. b), Float.floor (3.75 *. b))
        else if f land 0x200 <> 0 then Some (2. *. b, 2. *. b)
        else None
