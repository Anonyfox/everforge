(** Hunter pet families (wolf, cat, boar, ...) and the skills each can learn. *)

open Basics

type t = {
  id : Id.Creature_family.t;
  name : string;
  icon : Icon.t;
  skill_line : Id.Skill_line.t;
}

let all : t list = []
(* PLAN rung 2.8: from CreatureFamily. *)
