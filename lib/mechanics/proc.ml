(** Procs: when an aura fires. Decodes [SpellAuraOptions.ProcTypeMask]
    (PROC_FLAG_ bits) and holds the chance model (flat percent or procs per
    minute scaled by weapon speed). *)

type trigger =
  | Melee_hit_done
  | Melee_hit_taken
  | Ranged_hit_done
  | Ranged_hit_taken
  | Spell_hit_done
  | Spell_hit_taken
  | Heal_done
  | Heal_taken
  | Periodic_tick_done
  | Periodic_tick_taken
  | Kill
  | Killed
  | Other of int

type chance = Percent of float | Per_minute of float

let triggers (_mask : int array) : trigger list =
  Basics.Todo.todo "Proc.triggers (rung 4.3)"

(** Per-hit chance of a [Per_minute] proc on a weapon of the given speed: ppm ×
    speed / 60. *)
let chance_per_hit chance ~weapon_speed_ms =
  match chance with
  | Percent p -> p /. 100.
  | Per_minute ppm -> ppm *. (float_of_int weapon_speed_ms /. 1000.) /. 60.
