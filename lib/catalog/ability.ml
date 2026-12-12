open Basics

type owner =
  | Class of { class_ : Id.Class.t; skill_line : Id.Skill_line.t }
  | Race of Id.Race.t
  | Race_class of { race : Id.Race.t; class_ : Id.Class.t }
  | Class_utility of Id.Class.t
  | Pet of Id.Creature_family.t
  | Demon of int
  | Talent of Id.Talent_node.t
  | Item of Id.Item.t

type rank = {
  number : int;
  spell : Id.Spell.t;
  learned_at : int;
  replaces : Id.Spell.t option;
  skill_line_ability : int;
}

type t = {
  slug : string;
  name : string;
  icon : Icon.t;
  owner : owner;
  ranks : rank array;
  availability : Curated.Availability.status;
}

let todo f = Todo.todo ("Ability." ^ f ^ " (rung 2.4)")
let all : t list = []
let by_slug s = List.find_opt (fun a -> String.equal a.slug s) all
let of_spell (_ : Id.Spell.t) : (t * rank) option = todo "of_spell"
let of_class (_ : Id.Class.t) : t list = todo "of_class"
let of_race (_ : Id.Race.t) : t list = todo "of_race"
let of_skill_line (_ : Id.Skill_line.t) : t list = todo "of_skill_line"
let pet_abilities (_ : Id.Creature_family.t) : t list = todo "pet_abilities"

let ranks_at a ~level =
  Array.to_list a.ranks |> List.filter (fun r -> r.learned_at <= level)

let highest_rank a ~level =
  List.fold_left (fun _ r -> Some r) None (ranks_at a ~level)

let rank a n = Array.find_opt (fun r -> Int.equal r.number n) a.ranks
let spell r = Spell.get r.spell

let playable a =
  match a.availability with
  | Curated.Availability.Quarantined _ | Removed _ -> false
  | Verified _ | Unverified -> true
