open Basics

type coefficient = {
  spell_power : float;
  attack_power : float;
  source : Provenance.t;
}

let client = Provenance.Client { build = "1.60.1.71346" }

let coefficient (e : Schema.spell_effect) =
  {
    spell_power = e.bonus_coefficient;
    attack_power = e.bonus_coefficient_from_ap;
    source = client;
  }

let cast_time_rule ~cast_time_ms =
  let t = Float.max 1500. (Float.min 3500. (float_of_int cast_time_ms)) in
  t /. 3500.

let is_healing (e : Schema.spell_effect) =
  e.opcode = 10 || e.aura = 8 || ((e.opcode = 35 || e.opcode = 65) && e.aura = 8)

let downrank_multiplier ~healing ~max_level ~caster_level =
  if not healing then 1.
  else
    Float.max 0.1
      (Float.min 1. (float_of_int (32 + max_level - caster_level) /. 20.))

let effect_downrank_multiplier (s : Schema.spell) (e : Schema.spell_effect)
    ~caster_level =
  downrank_multiplier ~healing:(is_healing e) ~max_level:s.levels.max
    ~caster_level

let proc_chance_multiplier ~learned_at ~caster_level ~is_highest =
  if is_highest then 1.
  else
    let outdated = max 0 (caster_level - learned_at - 17) in
    Float.max 0. (Float.min 1. (1. -. (0.05 *. float_of_int outdated)))

let proc_chance_rank_multiplier (a : Catalog.Ability.t)
    (r : Catalog.Ability.rank) ~caster_level =
  let highest =
    match Catalog.Ability.highest_rank a ~level:caster_level with
    | Some h -> r.number >= h.number
    | None -> true
  in
  proc_chance_multiplier ~learned_at:r.learned_at ~caster_level
    ~is_highest:highest

let effect_value (s : Schema.spell) (e : Schema.spell_effect) ~caster_level =
  if Float.equal e.real_points_per_level 0. then e.base_points
  else
    (* anonyfox.com client_levels.rs: clamp to the base level, cap at the maximum level,
       growth counted from the spell level. *)
    let level = max s.levels.base caster_level in
    let level = if s.levels.max > 0 then min level s.levels.max else level in
    e.base_points
    +. (e.real_points_per_level *. float_of_int (level - s.levels.spell))

let effect_range s (e : Schema.spell_effect) ~caster_level =
  let v = effect_value s e ~caster_level in
  let half = e.variance /. 2. in
  if Float.equal half 0. then (v, v)
  else (Float.round (v *. (1. -. half)), Float.round (v *. (1. +. half)))

let downrank_source =
  Provenance.Measured
    {
      date = "2026-12-01";
      note =
        "Forever logs: heals EV-0243 (priest) and EV-0274 (Regrowth Rank 5 \
         0.651), damage spells EV-0246; wowsims/forever \
         https://github.com/wowsims/forever/tree/master/docs/evidence";
    }

let proc_chance_source =
  Provenance.Historical_estimate
    {
      source =
        "Blizzard 2026-10-01 notes state the reduction (Rank 1 Frostbolt at \
         60: 0% Frostbite) without a formula; the curve is anonyfox.com's \
         inference from beta readings (spell_rank_scaling.rs)";
    }
