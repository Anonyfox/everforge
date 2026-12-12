(** Creature families with a pet skill line: Hunter pet families (wolf, cat,
    boar, ...) and Warlock demons, with their diets, skill lines and summon
    spells. Their abilities are [Ability.pet_abilities]. *)

open Basics

type t = Schema.creature_family

let all = Array.to_list Data.Creature_families_data.all

let find id =
  List.find_opt (fun (f : t) -> Id.Creature_family.equal f.id id) all

let by_slug s = List.find_opt (fun (f : t) -> String.equal f.slug s) all
let hunter_pets = List.filter (fun (f : t) -> not f.demon) all
let demons = List.filter (fun (f : t) -> f.demon) all

(** Pet food types: 1 meat, 2 fish, 3 cheese, 4 bread, 5 fungus, 6 fruit, 7 raw
    meat, 8 raw fish. *)
let eats (f : t) food = food >= 1 && f.diet_mask land (1 lsl (food - 1)) <> 0

(** Warlock demons; see [Schema.demon]. *)
module Demon = struct
  type t = Schema.demon

  let all = Array.to_list Data.Demons_data.all
  let by_slug s = List.find_opt (fun (d : t) -> String.equal d.slug s) all

  let of_skill_line l =
    List.find_opt (fun (d : t) -> Id.Skill_line.equal d.skill_line l) all
end
