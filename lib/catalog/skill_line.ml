(** Skill lines: class talent tabs and spell schools, racial lines, professions,
    pet families. *)

type t = Basics.Schema.skill_line

let all = Data.Skill_lines_data.all

let find id =
  List.find_opt (fun (s : t) -> Basics.Id.Skill_line.equal s.id id) all

(** Rows of [SkillLineAbility]: which spells a line teaches, in client row
    order. Recipe lines are only present when [curation/scope] lists them. *)
let abilities (l : t) : Basics.Schema.skill_line_ability list =
  Array.fold_right
    (fun (r : Basics.Schema.skill_line_ability) acc ->
      if Basics.Id.Skill_line.equal r.skill_line l.id then r :: acc else acc)
    Data.Skill_line_abilities_data.all []
