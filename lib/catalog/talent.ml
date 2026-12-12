open Basics

type node = Schema.talent_node
type tree = Schema.talent_tree

let nodes = Data.Talents_data.nodes
let trees = Data.Talents_data.trees

let tree c =
  match List.find_opt (fun (t : tree) -> Id.Class.equal t.class_ c) trees with
  | Some t -> t
  | None -> raise Not_found

let of_class c =
  Array.fold_right (fun (n : node) acc -> if Id.Class.equal n.class_ c then n :: acc else acc) nodes []

let of_tab tab = Array.fold_right (fun (n : node) acc -> if Int.equal n.tab tab then n :: acc else acc) nodes []
let find id = Array.find_opt (fun (n : node) -> Id.Talent_node.equal n.id id) nodes
let by_path p = Array.find_opt (fun (n : node) -> String.equal n.path p) nodes

let by_slug c s =
  Array.find_opt (fun (n : node) -> Id.Class.equal n.class_ c && String.equal n.slug s) nodes

let of_spell s =
  Array.find_map
    (fun (n : node) ->
      if Id.Spell.equal n.spell s then Some (n, 1)
      else
        let rec at i =
          if i >= Array.length n.rank_spells then None
          else if Id.Spell.equal n.rank_spells.(i) s then Some (n, i + 1)
          else at (i + 1)
        in
        at 0)
    nodes

let name (n : node) = n.name

let rank_spell (n : node) r =
  if r < 1 || r > n.max_ranks then None
  else if r <= Array.length n.rank_spells then Spell.find n.rank_spells.(r - 1)
  else Spell.find n.spell

let grants (n : node) =
  let own = if Spell.mem n.spell && not (Spell.is_passive (Spell.get n.spell)) then [ n.spell ] else [] in
  let taught =
    List.concat_map
      (fun s -> match Spell.find s with Some sp -> sp.learns | None -> [])
      (n.spell :: Array.to_list n.rank_spells)
  in
  List.sort_uniq Id.Spell.compare (own @ taught)

let points_required (n : node) = 5 * n.row
let first_level = 10
let point_cap = 51

(* Legacy "Talented" ranks 1 to 5 move the first point to levels 9 to 5 (anonyfox.com
   legacy.rs, trait definitions 141615 and 142131-142134, build 1.60.1.70338). *)
let talented_first_level = [| 10; 9; 8; 7; 6; 5 |]

let points_at_level ?(talented = 0) level =
  if level < 1 || level > 60 || talented < 0 || talented > 5 then 0
  else
    let first = talented_first_level.(talented) in
    if level < first then 0 else min point_cap (level - first + 1)

let level_for_row ?(talented = 0) row =
  (* A node in [row] needs 5 * row points spent in its tab plus one to take it. *)
  let needed = (5 * row) + 1 in
  let first = talented_first_level.(max 0 (min 5 talented)) in
  first + needed - 1
