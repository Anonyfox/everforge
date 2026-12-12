(** A talent build: points per node for one class, checked against the tree's
    rules (row gates, prerequisites, max ranks, points available at a level).
    Immutable; every change returns a new build or an error that says why.

    {[
    Talents.empty Class.shaman
    |> Talents.add_exn (node "tidal-focus") 5
    |> Talents.to_string (* compact, URL-safe build code *)
    ]} *)

open Basics

type t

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

val empty : Id.Class.t -> t
val class_ : t -> Id.Class.t
val ranks : t -> Id.Talent_node.t -> int
val add : t -> Id.Talent_node.t -> int -> (t, error) result
val add_exn : t -> Id.Talent_node.t -> int -> t
val set : t -> Id.Talent_node.t -> int -> (t, error) result
val spent : t -> int
val spent_in_tab : t -> int -> int
val check : t -> level:int -> (unit, error list) result

val rank_spells : t -> Id.Spell.t list
(** The talent rank spells this build has, i.e. the auras it applies. *)

val to_string : t -> string
val of_string : string -> (t, error) result
