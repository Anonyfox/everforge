(** What a simulated fight produced: totals and per-spell breakdowns of damage,
    healing (and overhealing), threat and resources, aura uptimes, and an
    optional event log. *)

open Basics

type line = {
  spell : Id.Spell.t;
  casts : int;
  hits : int;
  crits : int;
  misses : int;
  amount : float;
  overheal : float;
  threat : float;
}

type t = {
  duration_ms : int;
  damage : float;
  healing : float;
  overhealing : float;
  threat : float;
  lines : line list;
  uptimes : (Id.Spell.t * float) list;
  resource_spent : (Power.t * float) list;
  resource_gained : (Power.t * float) list;
  ran_out_of_mana_at_ms : int option;
  log : (int * string) list;  (** Only when the run asked for it. *)
}

let dps r = r.damage /. (float_of_int r.duration_ms /. 1000.)
let hps r = r.healing /. (float_of_int r.duration_ms /. 1000.)
let tps r = r.threat /. (float_of_int r.duration_ms /. 1000.)
