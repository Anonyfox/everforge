(** A fight to simulate: who, against what, for how long, with which external
    events (incoming damage for healers and tanks, movement windows, adds, buffs
    falling off). *)

open Basics

type incoming = {
  every_ms : int;
  amount : float;
  school : School.t;
  jitter : float;
}

type t = {
  sheet : Player.Sheet.t;
  target : Target.t;
  duration_ms : int;
  incoming : incoming list;  (** Damage to the player or the healed ally. *)
  pre_buffs : (Id.Spell.t * int) list;
  start_resources : (Power.t * float) list;
      (** Default: full mana, 0 rage, full energy. *)
}

let make ?(target = Target.dummy ()) ?(duration_ms = 180_000) ?(incoming = [])
    ?(pre_buffs = []) ?(start_resources = []) sheet =
  { sheet; target; duration_ms; incoming; pre_buffs; start_resources }
