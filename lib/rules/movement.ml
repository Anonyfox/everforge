(** Movement speeds and their modifiers: base run 7 yd/s, swim 4.72 yd/s,
    mounts, forms, snares (strongest wins), speed buffs (strongest wins), and
    travel-time helpers. Port of anonyfox.com [movement.rs] and [travel.rs].
    Rung 3.10. *)

let base_run_yards_per_second = 7.0
let base_swim_yards_per_second = 4.722222
(* TODO(rung 3.10): port the verified value from anonyfox.com movement.rs. *)

(** Speed after the strongest increase and the strongest snare, as the client
    combines them. *)
let speed ~base ~increases ~snares =
  let best l = List.fold_left Float.max 0. l in
  base *. (1. +. (best increases /. 100.)) *. (1. -. (best snares /. 100.))

let travel_seconds ~yards ~yards_per_second = yards /. yards_per_second
