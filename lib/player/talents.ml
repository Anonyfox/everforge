open Basics
module T = Catalog.Talent

type t = { class_ : Id.Class.t; points : (Id.Talent_node.t * int) list }
(* [points] holds only nodes with at least one rank, newest first. *)

type error =
  | Wrong_class of Id.Talent_node.t
  | Over_max_rank of { node : Id.Talent_node.t; max : int }
  | Row_locked of { node : Id.Talent_node.t; needed : int; spent : int }
  | Missing_prerequisite of {
      node : Id.Talent_node.t;
      requires : Id.Talent_node.t;
      ranks : int;
    }
  | Not_enough_points of { available : int; spent : int }
  | Bad_code of string

let empty class_ = { class_; points = [] }
let class_ t = t.class_

let ranks t n =
  match List.find_opt (fun (m, _) -> Id.Talent_node.equal m n) t.points with
  | Some (_, r) -> r
  | None -> 0

let node_exn n =
  match T.find n with
  | Some x -> x
  | None -> invalid_arg "Talents: unknown node"

let spent t = List.fold_left (fun a (_, r) -> a + r) 0 t.points

let spent_in_tab t tab =
  List.fold_left
    (fun a (n, r) -> if Int.equal (node_exn n).tab tab then a + r else a)
    0 t.points

(* Points in the tab's rows above [row]: what a node on [row] needs five per row of. *)
let spent_below t ~tab ~row =
  List.fold_left
    (fun a (n, r) ->
      let x = node_exn n in
      if Int.equal x.tab tab && x.row < row then a + r else a)
    0 t.points

(* The structural rules, in a stable order: class, max rank, row gate, prerequisites. A build
   is valid when every taken node passes them against the whole build, which makes the result
   independent of the order the points went in. *)
let structural t =
  List.concat_map
    (fun (n, r) ->
      match T.find n with
      | None -> [ Wrong_class n ]
      | Some x ->
          if not (Id.Class.equal x.class_ t.class_) then [ Wrong_class n ]
          else
            let over =
              if r > x.max_ranks then
                [ Over_max_rank { node = n; max = x.max_ranks } ]
              else []
            in
            let needed = T.points_required x in
            let below = spent_below t ~tab:x.tab ~row:x.row in
            let row =
              if below < needed then
                [ Row_locked { node = n; needed; spent = below } ]
              else []
            in
            (* TraitEdge type 2 is "sufficient for availability": one parent with the ranks
               opens the node (Intimidation has two, one above it and Bestial Wrath beside it). *)
            let pre =
              match x.edges with
              | [] -> []
              | edges ->
                  if
                    List.exists
                      (fun (Schema.Requires { node = p; ranks = k; _ }) ->
                        ranks t p >= k)
                      edges
                  then []
                  else
                    let (Schema.Requires { node = p; ranks = k; _ }) =
                      List.hd edges
                    in
                    [
                      Missing_prerequisite { node = n; requires = p; ranks = k };
                    ]
            in
            over @ row @ pre)
    (List.rev t.points)

let with_ranks t n r =
  let rest =
    List.filter (fun (m, _) -> not (Id.Talent_node.equal m n)) t.points
  in
  { t with points = (if r > 0 then (n, r) :: rest else rest) }

let set t n r =
  match T.find n with
  | None -> Error (Wrong_class n)
  | Some x when not (Id.Class.equal x.class_ t.class_) -> Error (Wrong_class n)
  | Some x when r < 0 || r > x.max_ranks ->
      Error (Over_max_rank { node = n; max = x.max_ranks })
  | Some _ -> (
      let t' = with_ranks t n r in
      match structural t' with [] -> Ok t' | e :: _ -> Error e)

let add t n r = set t n (ranks t n + r)
let assign t n r = with_ranks t n (max 0 r)

let add_exn t n r =
  match add t n r with Ok t -> t | Error _ -> invalid_arg "Talents.add_exn"

let check ?(talented = 0) t ~level =
  let budget =
    let available = T.points_at_level ~talented level and s = spent t in
    if s > available then [ Not_enough_points { available; spent = s } ] else []
  in
  match structural t @ budget with [] -> Ok () | es -> Error es

let by_position (a : T.node) (b : T.node) =
  let c = Int.compare a.tab b.tab in
  if c <> 0 then c
  else
    let c = Int.compare a.row b.row in
    if c <> 0 then c else Int.compare a.column b.column

let nodes t =
  List.rev_map (fun (n, r) -> (node_exn n, r)) t.points
  |> List.sort (fun (a, _) (b, _) -> by_position a b)

let rank_spells t = List.map (fun ((x : T.node), _) -> x.spell) (nodes t)

(* {1 Build codes}

   [<class>.<tab>.<tab>.<tab>]: the class ID, then per tab, in the client's tab order, one digit
   per node in row and column order (its ranks), trailing zeros dropped. Digits, letters and
   dots only, so a code is safe in a URL as it is. A Shaman with five points in Tidal Focus
   (Restoration, the third tab, second node): "7...05". *)

let tab_nodes class_ =
  let tree = T.tree class_ in
  List.map
    (fun (tab, _, _) ->
      List.filter (fun (x : T.node) -> Int.equal x.tab tab) (T.of_class class_)
      |> List.sort by_position)
    tree.tabs

let to_string t =
  let tabs =
    List.map
      (fun ns ->
        let digits =
          List.map (fun (x : T.node) -> string_of_int (ranks t x.id)) ns
        in
        let s = String.concat "" digits in
        let n = ref (String.length s) in
        while !n > 0 && s.[!n - 1] = '0' do
          decr n
        done;
        String.sub s 0 !n)
      (tab_nodes t.class_)
  in
  String.concat "." (string_of_int (Id.Class.to_int t.class_) :: tabs)

let of_string code =
  let bad why = Error (Bad_code (Printf.sprintf "%S: %s" code why)) in
  match String.split_on_char '.' code with
  | [] | [ _ ] -> bad "expected <class>.<tab>.<tab>.<tab>"
  | c :: tabs -> (
      match int_of_string_opt c with
      | None -> bad "the class is not a number"
      | Some ci -> (
          let class_ = Id.Class.v ci in
          match tab_nodes class_ with
          | exception Not_found -> bad "no talent tree for that class"
          | trees ->
              if List.length tabs > List.length trees then bad "too many tabs"
              else
                let rec fill t = function
                  | [], _ -> Ok t
                  | _, [] -> Ok t
                  | s :: ss, ns :: nss ->
                      if String.length s > List.length ns then
                        bad "a tab has more digits than nodes"
                      else
                        let rec go t i = function
                          | [] -> Ok t
                          | (x : T.node) :: rest ->
                              if i >= String.length s then Ok t
                              else
                                let ch = s.[i] in
                                if ch < '0' || ch > '9' then
                                  bad "ranks are digits"
                                else
                                  let r = Char.code ch - 48 in
                                  if r > x.max_ranks then
                                    Error
                                      (Over_max_rank
                                         { node = x.id; max = x.max_ranks })
                                  else
                                    go
                                      (if r > 0 then with_ranks t x.id r else t)
                                      (i + 1) rest
                        in
                        Result.bind (go t 0 ns) (fun t -> fill t (ss, nss))
                in
                Result.bind
                  (fill (empty class_) (tabs, trees))
                  (fun t ->
                    match structural t with [] -> Ok t | e :: _ -> Error e)))

let error_to_string =
  let name n =
    match T.find n with Some x -> x.name | None -> "an unknown talent"
  in
  function
  | Wrong_class n -> Printf.sprintf "%s is not a talent of this class" (name n)
  | Over_max_rank { node; max } ->
      Printf.sprintf "%s has %d ranks at most" (name node) max
  | Row_locked { node; needed; spent } ->
      Printf.sprintf "%s needs %d points in the rows above it, %d spent"
        (name node) needed spent
  | Missing_prerequisite { node; requires; ranks } ->
      Printf.sprintf "%s needs %d points in %s" (name node) ranks
        (name requires)
  | Not_enough_points { available; spent } ->
      Printf.sprintf "%d talent points spent, %d available at this level" spent
        available
  | Bad_code s -> "bad build code " ^ s
