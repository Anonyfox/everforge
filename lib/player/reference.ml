(** Reference characters: sensible sample builds per class, role and level band
    (gear, talents, buffs), so tools have defaults that mean something. Replaces
    the per-page preset tables of the anonyfox.com guides (about 24 duplicated
    "sample character by level" tables). Every preset is an [Assumption] and
    says so. Rung 6.5. *)

open Basics

type role = Tank | Healer | Melee | Ranged | Caster

type preset = {
  name : string;
  role : role;
  level : int;
  character : Character.t;
  source : Provenance.t;
}

let presets ~class_:(_ : Id.Class.t) : preset list =
  Todo.todo "Reference.presets (rung 6.5)"
