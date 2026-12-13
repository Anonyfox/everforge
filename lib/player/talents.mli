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

val assign : t -> Id.Talent_node.t -> int -> t
(** Sets ranks without checking, for builds read from elsewhere in any order (a
    profile, a saved list); validate the result with [check]. *)

val spent : t -> int

val spent_in_tab : t -> int -> int
(** Points in a tab, by [TalentTab.ID]. *)

val check : ?talented:int -> t -> level:int -> (unit, error list) result
(** Every rule, including the points a level grants ([talented] is the Legacy
    perk's rank, which moves the first point from 10 down to 5). [add] and [set]
    already enforce the rest, so only the level can fail here for a build made
    through them. *)

val nodes : t -> (Catalog.Talent.node * int) list
(** The taken nodes with their ranks, by tab, row and column. *)

val rank_spells : t -> Id.Spell.t list
(** The talent rank spells this build has, i.e. the auras it applies. *)

val to_string : t -> string
(** A compact, URL-safe code: [<class>.<tab>.<tab>.<tab>], one digit per node of
    a tab in row and column order, trailing zeros dropped. *)

val of_string : string -> (t, error) result
(** Reads a code back; checks every rule but the level. *)

val error_to_string : error -> string
(** "Vindication needs 10 points in the rows above it, 5 spent". *)
