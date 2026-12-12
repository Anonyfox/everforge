(** Magic resistance: average mitigation and the distribution of partial
    resists, from resistance points and the caster's level.

    Average: [R / (5 × caster level + R)]. Partials in 10% brackets, the model
    of the Wrath-era simulators (wowsims spell_resistances.go). Forever's beta
    PvP observations of 10% damage brackets agree with it (anonyfox.com
    magic_resistance.rs); the server roll is not in the client, so this is a
    historical estimate. *)

let constant ~caster_level = 5. *. float_of_int caster_level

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

let prevented ~resistance ~caster_level ~damage =
  damage *. average ~resistance ~caster_level

let source =
  Basics.Provenance.Historical_estimate
    {
      source =
        "wowsims spell_resistances.go; Forever beta PvP 10% brackets \
         (anonyfox.com)";
    }
