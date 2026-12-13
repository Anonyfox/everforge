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

let all_slots =
  [
    Head;
    Neck;
    Shoulder;
    Back;
    Chest;
    Wrist;
    Hands;
    Waist;
    Legs;
    Feet;
    Finger1;
    Finger2;
    Trinket1;
    Trinket2;
    Main_hand;
    Off_hand;
    Ranged;
    Relic;
  ]

let slot_name = function
  | Head -> "head"
  | Neck -> "neck"
  | Shoulder -> "shoulder"
  | Back -> "back"
  | Chest -> "chest"
  | Wrist -> "wrist"
  | Hands -> "hands"
  | Waist -> "waist"
  | Legs -> "legs"
  | Feet -> "feet"
  | Finger1 -> "finger 1"
  | Finger2 -> "finger 2"
  | Trinket1 -> "trinket 1"
  | Trinket2 -> "trinket 2"
  | Main_hand -> "main hand"
  | Off_hand -> "off hand"
  | Ranged -> "ranged"
  | Relic -> "relic"

let same_slot a b = String.equal (slot_name a) (slot_name b)
let empty = []

let get t s =
  List.find_map (fun (s', p) -> if same_slot s s' then Some p else None) t

let pieces t =
  List.filter_map (fun s -> Option.map (fun p -> (s, p)) (get t s)) all_slots

let remove t s = List.filter (fun (s', _) -> not (same_slot s s')) t

(* Where an item of a client InventoryType may go. *)
let fits (i : Schema.item) s =
  match (i.inventory_type, s) with
  | 1, Head
  | 2, Neck
  | 3, Shoulder
  | 16, Back
  | (5 | 20), Chest
  | 9, Wrist
  | 10, Hands
  | 6, Waist
  | 7, Legs
  | 8, Feet
  | 11, (Finger1 | Finger2)
  | 12, (Trinket1 | Trinket2) ->
      true
  | (13 | 21 | 17), Main_hand -> true
  | (13 | 14 | 22 | 23), Off_hand -> true
  | (15 | 25 | 26), Ranged -> true
  | 28, Relic -> true
  | _ -> false

let two_handed (i : Schema.item) = Int.equal i.inventory_type 17
let is_weapon (i : Schema.item) = Int.equal i.class_id 2

(* ITEM_FLAG_UNIQUE_EQUIPPABLE in ItemSparse.Flags_0. *)
let unique_equipped (i : Schema.item) =
  Array.length i.flags > 0 && i.flags.(0) land 0x80000 <> 0

let item id =
  match Catalog.Item.find id with
  | Some i -> Ok i
  | None ->
      Error (Printf.sprintf "item %d is not in the catalog" (Id.Item.to_int id))

let equip t s ?enchant id =
  Result.bind (item id) (fun (i : Schema.item) ->
      if not (fits i s) then
        Error
          (Printf.sprintf "%s does not go in the %s slot" i.name (slot_name s))
      else
        let other =
          match s with
          | Finger1 -> Some Finger2
          | Finger2 -> Some Finger1
          | Trinket1 -> Some Trinket2
          | Trinket2 -> Some Trinket1
          | _ -> None
        in
        let clash =
          match other with
          | Some o -> (
              match get t o with
              | Some p -> Id.Item.equal p.item id && unique_equipped i
              | None -> false)
          | None -> false
        in
        if clash then Error (Printf.sprintf "%s is unique-equipped" i.name)
        else
          let main_two_handed =
            match get t Main_hand with
            | Some p -> (
                match Catalog.Item.find p.item with
                | Some m -> two_handed m
                | None -> false)
            | None -> false
          in
          match s with
          | Off_hand when main_two_handed ->
              Error
                (Printf.sprintf
                   "%s needs the main hand free of a two-handed weapon" i.name)
          | _ ->
              let t = remove t s in
              let t =
                if same_slot s Main_hand && two_handed i then remove t Off_hand
                else t
              in
              Ok ((s, { item = id; enchant; temporary = None }) :: t))

let weapon_slot = function Main_hand | Off_hand | Ranged -> true | _ -> false

let imbue t s e =
  if not (weapon_slot s) then Error (slot_name s ^ " takes no temporary enchant")
  else
    match get t s with
    | None -> Error ("nothing in the " ^ slot_name s)
    | Some p -> Ok ((s, { p with temporary = Some e }) :: remove t s)

let of_list l =
  List.fold_left
    (fun acc (s, i) -> Result.bind acc (fun t -> equip t s i))
    (Ok empty) l

(* {1 Who may wear it} *)

(* The skill line an item needs: armor types, Shield, weapon types (client ItemSubClass). *)
let skill_of (i : Schema.item) =
  match (i.class_id, i.subclass_id) with
  | 4, 1 -> Some 415
  | 4, 2 -> Some 414
  | 4, 3 -> Some 413
  | 4, 4 -> Some 293
  | 4, 6 -> Some 433
  | 2, 0 -> Some 44
  | 2, 1 -> Some 172
  | 2, 2 -> Some 45
  | 2, 3 -> Some 46
  | 2, 4 -> Some 54
  | 2, 5 -> Some 160
  | 2, 6 -> Some 229
  | 2, 7 -> Some 43
  | 2, 8 -> Some 55
  | 2, 10 -> Some 136
  | 2, 13 -> Some 473
  | 2, 15 -> Some 173
  | 2, 16 -> Some 176
  | 2, 18 -> Some 226
  | 2, 19 -> Some 228
  | _ -> None

let race_in_masks race m0 m1 =
  let bit =
    match Catalog.Race.find race with
    | Some (r : Schema.race) -> r.race_bit
    | None -> -1
  in
  if bit < 0 then false
  else if bit < 32 then Int.equal m0 (-1) || m0 land (1 lsl bit) <> 0
  else Int.equal m1 (-1) || Int.equal m0 (-1) || m1 land (1 lsl (bit - 32)) <> 0

(** Whether a class and race may use an equipment skill (an armor or weapon
    type, Dual Wield, Shield) at a level: the client's SkillRaceClassInfo rows.
*)
let can_use_skill ~class_ ~race ~level skill =
  let cbit = 1 lsl (Id.Class.to_int class_ - 1) in
  Array.exists
    (fun (s, cm, m0, m1, _avail, min_level) ->
      Int.equal s skill
      && cm land cbit <> 0
      && race_in_masks race m0 m1 && level >= min_level)
    Data.Skill_access_data.rows

(** Every equipment skill a class and race may use at a level, in one pass over
    the table. *)
let usable_skills ~class_ ~race ~level =
  let cbit = 1 lsl (Id.Class.to_int class_ - 1) in
  let bit =
    match Catalog.Race.find race with
    | Some (r : Schema.race) -> r.race_bit
    | None -> -1
  in
  let race_ok m0 m1 =
    if bit < 0 then false
    else if bit < 32 then Int.equal m0 (-1) || m0 land (1 lsl bit) <> 0
    else
      Int.equal m1 (-1) || Int.equal m0 (-1) || m1 land (1 lsl (bit - 32)) <> 0
  in
  Array.fold_left
    (fun acc (s, cm, m0, m1, _avail, min_level) ->
      if
        cm land cbit <> 0
        && race_ok m0 m1 && level >= min_level
        && not (List.exists (Int.equal s) acc)
      then s :: acc
      else acc)
    [] Data.Skill_access_data.rows

let check t ~class_ ~race ~level =
  let errs =
    List.concat_map
      (fun (s, p) ->
        match Catalog.Item.find p.item with
        | None ->
            [
              Printf.sprintf "item %d is not in the catalog"
                (Id.Item.to_int p.item);
            ]
        | Some (i : Schema.item) ->
            let who =
              if Catalog.Item.usable_by i ~class_ ~race then []
              else [ Printf.sprintf "%s is not for this class or race" i.name ]
            in
            let lvl =
              if i.required_level > level then
                [ Printf.sprintf "%s needs level %d" i.name i.required_level ]
              else []
            in
            let skill =
              match skill_of i with
              | Some k when not (can_use_skill ~class_ ~race ~level k) ->
                  [
                    Printf.sprintf "this character cannot use %s at level %d"
                      i.name level;
                  ]
              | _ -> []
            in
            let dual =
              if
                same_slot s Off_hand && is_weapon i
                && not (can_use_skill ~class_ ~race ~level 118)
              then
                [ Printf.sprintf "%s in the off hand needs Dual Wield" i.name ]
              else []
            in
            who @ lvl @ skill @ dual)
      (pieces t)
  in
  match errs with [] -> Ok () | e -> Error e
