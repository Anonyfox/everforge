(** Skill lines: class talent tabs and spell schools, racial lines, professions,
    pet families. *)

type t = Basics.Schema.skill_line

let all = Data.Skill_lines_data.all

let find id =
  List.find_opt (fun (s : t) -> Basics.Id.Skill_line.equal s.id id) all

(** Rows of [SkillLineAbility]: which spells a line teaches. PLAN rung 2.2. *)
let abilities (_ : t) : Basics.Schema.skill_line_ability list =
  Basics.Todo.todo "Skill_line.abilities (rung 2.2)"
