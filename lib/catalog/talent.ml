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
  Array.fold_right
    (fun (n : node) acc -> if Id.Class.equal n.class_ c then n :: acc else acc)
    nodes []

let of_tab tab =
  Array.fold_right
    (fun (n : node) acc -> if Int.equal n.tab tab then n :: acc else acc)
    nodes []

let find id =
  Array.find_opt (fun (n : node) -> Id.Talent_node.equal n.id id) nodes

let by_path p = Array.find_opt (fun (n : node) -> String.equal n.path p) nodes

let by_slug c s =
  Array.find_opt
    (fun (n : node) -> Id.Class.equal n.class_ c && String.equal n.slug s)
    nodes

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

let effect_value (n : node) ~effect_index ~rank =
  match Spell.find n.spell with
  | None -> None
  | Some s -> (
      match Spell.effect_at s effect_index with
      | None -> None
      | Some e -> (
          let r = max 1 (min rank n.max_ranks) in
          match
            List.find_opt
              (fun (p : Schema.talent_points) ->
                Int.equal p.effect_index effect_index)
              n.rank_points
          with
          | Some p when r <= Array.length p.by_rank ->
              let v = p.by_rank.(r - 1) in
              Some (if p.multiply then e.base_points *. v else v)
          | _ -> Some e.base_points))

let grants (n : node) =
  let own =
    if Spell.mem n.spell && not (Spell.is_passive (Spell.get n.spell)) then
      [ n.spell ]
    else []
  in
  let taught =
    List.concat_map
      (fun s -> match Spell.find s with Some sp -> sp.learns | None -> [])
      (n.spell :: Array.to_list n.rank_spells)
  in
  List.sort_uniq Id.Spell.compare (own @ taught)

let points_required (n : node) = 5 * n.row
let first_level = 10
let point_cap = 51
let talented_first_level = Curated.Legacy.talented_first_level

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
