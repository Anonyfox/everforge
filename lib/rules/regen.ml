(** Resource regeneration: spirit-based mana and health regen per class, the
    five-second rule, MP5, Energy and Rage, and conversions between per-tick,
    per-second and per-five-seconds. Port of anonyfox.com [SpiritRegen] /
    [ManaSpiritRule]. Rung 3.7. *)

let per_five_to_per_second x = x /. 5.
let per_second_to_per_five x = x *. 5.

(** Mana per second from Spirit while outside the five-second rule. *)
let spirit_mana ~class_:(_ : Basics.Id.Class.t) ~spirit:(_ : float)
    ~level:(_ : int) : float =
  Basics.Todo.todo "Regen.spirit_mana (rung 3.7)"

let spirit_health ~class_:(_ : Basics.Id.Class.t) ~spirit:(_ : float)
    ~level:(_ : int) : float =
  Basics.Todo.todo "Regen.spirit_health (rung 3.7)"

let five_second_rule_ms = 5000
