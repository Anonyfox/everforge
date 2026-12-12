(** Physical damage reduction from armor. Port of anonyfox.com [armor_constant]
    / [physical_damage_reduction_with_constant] with its provenance (rung 3.3).
*)

let max_reduction = 0.75

(** The level-dependent constant K in [armor / (armor + K)]. *)
let constant ~attacker_level:(_ : int) : float =
  Basics.Todo.todo "Armor.constant (rung 3.3)"

let reduction ~attacker_level ~armor =
  let k = constant ~attacker_level in
  let a = Float.max 0. armor in
  Float.min max_reduction (a /. (a +. k))
