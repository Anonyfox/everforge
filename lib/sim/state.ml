open Basics

type t = { now : int; sheet : Player.Sheet.t }

let todo f = Todo.todo ("State." ^ f ^ " (rung 7.3)")
let now_ms s = s.now
let resource (_ : t) (_ : Power.t) : float = todo "resource"
let resource_max (_ : t) (_ : Power.t) : float = todo "resource_max"
let combo_points (_ : t) : int = todo "combo_points"
let cooldown_left_ms (_ : t) (_ : Id.Spell.t) : int = todo "cooldown_left_ms"
let gcd_left_ms (_ : t) : int = todo "gcd_left_ms"
let casting (_ : t) : Id.Spell.t option = todo "casting"

let aura_left_ms (_ : t) ~on:(_ : [ `Self | `Target ]) (_ : Id.Spell.t) :
    int option =
  todo "aura_left_ms"

let aura_stacks (_ : t) ~on:(_ : [ `Self | `Target ]) (_ : Id.Spell.t) : int =
  todo "aura_stacks"

let target_health_pct (_ : t) : float = todo "target_health_pct"
let sheet s = s.sheet
