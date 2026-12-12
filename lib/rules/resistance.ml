(** Magic resistance: average mitigation and the partial-resist distribution
    (0/25/50/75/100%), from resistance, caster level and penetration. Port of
    anonyfox.com [MagicResistance] ([average_percent], [partial_resist_chance],
    [prevented_hps]). Rung 3.5. *)

type partials = {
  none : float;
  quarter : float;
  half : float;
  three_quarters : float;
  full : float;
}

let average ~resistance:(_ : float) ~caster_level:(_ : int) : float =
  Basics.Todo.todo "Resistance.average (rung 3.5)"

let partials ~resistance:(_ : float) ~caster_level:(_ : int) : partials =
  Basics.Todo.todo "Resistance.partials (rung 3.5)"
