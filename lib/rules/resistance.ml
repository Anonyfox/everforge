(** Magic resistance: average mitigation and the distribution of partial
    resists, from resistance points and the caster's level. Measured on Forever
    by wowsims/forever (EV-0091, EV-0142):

    - Average: [R / (R + 8 × caster level + 19)], a fit to Spell Piercing logs
      from levels 20 to 51 and to mobs casting at players of known resistance.
    - Partials: 10% steps around the average (the roll the simulators use), but
      no partial resist takes more than 75% of a hit.
    - Binary spells (a damage row that also carries a non-damage aura, an
      interrupt, a dummy, script, energize or area trigger effect) resist all or
      nothing, with the average as the chance, and a landed hit takes no partial
      resist.
    - Damage shields take no resist. *)

let constant ~caster_level = (8. *. float_of_int caster_level) +. 19.

let average ~resistance ~caster_level =
  let r = Float.max 0. resistance in
  r /. (constant ~caster_level +. r)

(** Chance that a landed, non-binary hit loses [percent] (0, 10, ... 100) of its
    damage. The chances sum to 1 and their mean is [average]. *)
let partial ~resistance ~caster_level ~percent =
  if percent < 0 || percent > 100 || percent mod 10 <> 0 then 0.
  else
    let a = average ~resistance ~caster_level in
    let p = float_of_int percent /. 100. in
    if a <= 0.1 then
      match percent with
      | 0 -> 1. -. (7.5 *. a)
      | 10 -> 5. *. a
      | 20 -> 2.5 *. a
      | _ -> 0.
    else if a >= 0.9 then
      let rest = 1. -. a in
      match percent with
      | 100 -> 1. -. (7.5 *. rest)
      | 90 -> 5. *. rest
      | 80 -> 2.5 *. rest
      | _ -> 0.
    else Float.max 0. (0.5 -. (2.5 *. Float.abs (p -. a)))

(** All eleven brackets, 0% to 100%. *)
let partials ~resistance ~caster_level =
  Array.init 11 (fun i -> partial ~resistance ~caster_level ~percent:(10 * i))

(** The share of damage a partial resist of [percent] removes: at most 75%. *)
let resisted_share ~percent = Float.min 0.75 (float_of_int percent /. 100.)

(** Average share a landed, non-binary hit loses, with the 75% cap. *)
let mean_resisted ~resistance ~caster_level =
  let ps = partials ~resistance ~caster_level in
  let acc = ref 0. in
  Array.iteri
    (fun i p -> acc := !acc +. (p *. resisted_share ~percent:(10 * i)))
    ps;
  !acc

(** Chance a binary spell lands (it is resisted whole at the average). *)
let binary_hit_chance ~resistance ~caster_level =
  1. -. average ~resistance ~caster_level

(** Expected damage a non-binary spell loses to partial resists. *)
let prevented ~resistance ~caster_level ~damage =
  damage *. mean_resisted ~resistance ~caster_level

let source =
  Basics.Provenance.Measured
    {
      date = "2026-11-27";
      note =
        "Forever logs: wowsims/forever EV-0091 (constant 8L + 19), EV-0142 \
         (binary spells, 75% step) \
         https://github.com/wowsims/forever/tree/master/docs/evidence";
    }
