open Basics

type node = Schema.talent_node
type tree = Schema.talent_tree

(* Built on first use (Data defers its large tables). *)
let nodes () = Lazy.force Data.Talents_data.nodes
let trees () = Lazy.force Data.Talents_data.trees

let tree c =
  match
    List.find_opt (fun (t : tree) -> Id.Class.equal t.class_ c) (trees ())
  with
  | Some t -> t
  | None -> raise Not_found

let of_class c =
  Array.fold_right
    (fun (n : node) acc -> if Id.Class.equal n.class_ c then n :: acc else acc)
    (nodes ()) []

let of_tab tab =
  Array.fold_right
    (fun (n : node) acc -> if Int.equal n.tab tab then n :: acc else acc)
    (nodes ()) []

(* Nodes by ID, sorted once for binary search: sheets and builds look nodes up constantly. *)
let by_id =
  lazy
    (let a = Array.copy (nodes ()) in
     Array.stable_sort
       (fun (x : node) (y : node) ->
         Int.compare (Id.Talent_node.to_int x.id) (Id.Talent_node.to_int y.id))
       a;
     a)

let find id =
  let a = Lazy.force by_id and k = Id.Talent_node.to_int id in
  let rec go lo hi =
    if lo > hi then None
    else
      let mid = (lo + hi) lsr 1 in
      let m = Id.Talent_node.to_int a.(mid).id in
      if Int.equal m k then Some a.(mid)
      else if m < k then go (mid + 1) hi
      else go lo (mid - 1)
  in
  go 0 (Array.length a - 1)

let by_path p =
  Array.find_opt (fun (n : node) -> String.equal n.path p) (nodes ())

let by_slug c s =
  Array.find_opt
    (fun (n : node) -> Id.Class.equal n.class_ c && String.equal n.slug s)
    (nodes ())

(* Only node spells: the legacy rank IDs are stale (see [rank_spell]). *)
let of_spell s =
  Array.find_map
    (fun (n : node) -> if Id.Spell.equal n.spell s then Some (n, 1) else None)
    (nodes ())

let name (n : node) = n.name

let rank_spell (n : node) r =
  if r < 1 || r > n.max_ranks then None else Spell.find n.spell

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

let compute_grants (n : node) =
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

(* What each node grants, computed once per node in the order of [by_id]. *)
let grants_by_id = lazy (Array.map compute_grants (Lazy.force by_id))

let grants (n : node) =
  let a = Lazy.force by_id and k = Id.Talent_node.to_int n.id in
  let rec go lo hi =
    if lo > hi then compute_grants n
    else
      let mid = (lo + hi) lsr 1 in
      let m = Id.Talent_node.to_int a.(mid).id in
      if Int.equal m k then (Lazy.force grants_by_id).(mid)
      else if m < k then go (mid + 1) hi
      else go lo (mid - 1)
  in
  go 0 (Array.length a - 1)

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
