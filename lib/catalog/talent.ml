open Basics

type node = Schema.talent_node
type tree = Schema.talent_tree

let todo f = Todo.todo ("Talent." ^ f ^ " (rung 2.5)")
let tree (_ : Id.Class.t) : tree = todo "tree"
let of_class (_ : Id.Class.t) : node list = todo "of_class"
let find (_ : Id.Talent_node.t) : node option = todo "find"
let of_spell (_ : Id.Spell.t) : (node * int) option = todo "of_spell"
let by_slug (_ : Id.Class.t) (_ : string) : node option = todo "by_slug"

let name (n : node) =
  if Array.length n.spells = 0 then "" else (Spell.get n.spells.(0)).name

let rank_spell (n : node) r =
  if r >= 1 && r <= Array.length n.spells then Spell.find n.spells.(r - 1)
  else None

let grants (_ : node) : Id.Spell.t list = todo "grants"
let points_required (n : node) = 5 * n.row
let first_level = 10
let points_at_level ?legacy:(_ = []) level = max 0 (level - first_level + 1)
(* TODO(rung 2.5): Forever's Talented legacy perk and the class point cap. *)
