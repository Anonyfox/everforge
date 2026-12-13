open Basics

type image = Schema.image = { path : string; width : int; height : int }
type role = Tank | Healer | Damage

let find_by f key l = List.find_map (fun x -> f key x) l

let class_portrait id =
  let k = Id.Class.to_int id in
  find_by
    (fun k (c, i) -> if Int.equal c k then Some i else None)
    k Data.Art_data.classes

let race_portrait ?(female = false) id =
  let k = Id.Race.to_int id in
  find_by
    (fun k (r, m, f) ->
      if Int.equal r k then Some (if female then f else m) else None)
    k Data.Art_data.races

let faction_emblem id =
  let k = Id.Faction.to_int id in
  find_by
    (fun k (f, i) -> if Int.equal f k then Some i else None)
    k Data.Art_data.factions

let tab tab =
  List.find_opt (fun (t, _, _) -> Int.equal t tab) Data.Art_data.talent_tabs

let talent_background ~tab:t = Option.map (fun (_, _, i) -> i) (tab t)
let talent_tab_icon ~tab:t = Option.map (fun (_, i, _) -> i) (tab t)

let role_slug = function
  | Tank -> "tank"
  | Healer -> "healer"
  | Damage -> "damage"

let role_name = function
  | Tank -> "Tank"
  | Healer -> "Healer"
  | Damage -> "Damage"

let role r =
  match
    List.find_opt
      (fun (s, _, _) -> String.equal s (role_slug r))
      Data.Art_data.roles
  with
  | Some (_, _, i) -> i
  | None -> invalid_arg "Art.role"

let school_entry s =
  List.find_opt
    (fun (b, _, _) -> Int.equal b (School.bit s))
    Data.Art_data.schools

let school s = Option.map (fun (_, i, _) -> i) (school_entry s)
let resistance s = Option.bind (school_entry s) (fun (_, _, r) -> r)

let icon (i : Schema.icon) =
  if String.equal i.name "" then None
  else Some { path = "icons/" ^ i.name ^ ".webp"; width = 64; height = 64 }

let all () =
  let open Data.Art_data in
  List.map snd classes
  @ List.concat_map (fun (_, m, f) -> [ m; f ]) races
  @ List.map snd factions
  @ List.map (fun (_, _, i) -> i) talent_tabs
  @ List.map (fun (_, _, i) -> i) roles
  @ List.concat_map (fun (_, i, r) -> i :: Option.to_list r) schools
  |> List.sort_uniq (fun a b -> String.compare a.path b.path)
