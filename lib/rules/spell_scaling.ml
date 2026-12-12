open Basics

type coefficient = {
  spell_power : float;
  attack_power : float;
  source : Provenance.t;
}

let coefficient (_ : Schema.spell) (e : Schema.spell_effect) =
  {
    spell_power = e.bonus_coefficient;
    attack_power = e.bonus_coefficient_from_ap;
    source = Client { build = Data.Build_info.version };
  }
(* TODO(rung 3.8): fall back to the cast-time rule only where the build has no coefficient and
   a verified source says the server applies one; record which. *)

let low_level_penalty (_ : Schema.spell) ~caster_level:(_ : int) : float =
  Todo.todo "Spell_scaling.low_level_penalty (rung 3.8)"

let cast_time_rule ~cast_time_ms =
  Float.min 3500. (Float.max 1500. (float_of_int cast_time_ms)) /. 3500.
