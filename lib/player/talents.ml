open Basics

type t = { class_ : Id.Class.t; points : (Id.Talent_node.t * int) list }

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

let todo f = Todo.todo ("Talents." ^ f ^ " (rung 6.1)")
let empty class_ = { class_; points = [] }
let class_ t = t.class_

let ranks t n =
  match List.find_opt (fun (m, _) -> Id.Talent_node.equal m n) t.points with
  | Some (_, r) -> r
  | None -> 0

let add (_ : t) (_ : Id.Talent_node.t) (_ : int) : (t, error) result =
  todo "add"

let add_exn t n r =
  match add t n r with Ok t -> t | Error _ -> invalid_arg "Talents.add_exn"

let set (_ : t) (_ : Id.Talent_node.t) (_ : int) : (t, error) result =
  todo "set"

let spent t = List.fold_left (fun a (_, r) -> a + r) 0 t.points
let spent_in_tab (_ : t) (_ : int) : int = todo "spent_in_tab"
let check (_ : t) ~level:(_ : int) : (unit, error list) result = todo "check"
let rank_spells (_ : t) : Id.Spell.t list = todo "rank_spells"
let to_string (_ : t) : string = todo "to_string"
let of_string (_ : string) : (t, error) result = todo "of_string"
