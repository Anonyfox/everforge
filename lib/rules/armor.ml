(** Physical damage reduction from armor: [armor / (armor + K)], capped at 75%.

    K = 400 + 85 × attacker level, measured in Forever: a level-20 Warrior with
    1,208 armor reads 36.52% (anonyfox.com attributes.rs). For attackers above
    level 59 Classic adds 4.5 × 85 per level (CMaNGOS
    Unit::CalcArmorReducedDamage), a historical estimate that matters for
    level-63 bosses. The client's [armormitigationbylvl] game table is a retail
    leftover and not used: it is a fifth of the measured constant at every
    level. *)

let max_reduction = 0.75

let constant ~attacker_level =
  let l = float_of_int attacker_level in
  let k = 400. +. (85. *. l) in
  if attacker_level > 59 then k +. (4.5 *. 85. *. (l -. 59.)) else k

let reduction_with_constant ~constant ~armor =
  let a = Float.max 0. armor in
  Float.min max_reduction (a /. (a +. constant))

let reduction ~attacker_level ~armor =
  reduction_with_constant ~constant:(constant ~attacker_level) ~armor

(** Armor needed for a given reduction (below the cap). *)
let armor_for ~attacker_level ~reduction =
  let r = Float.min max_reduction reduction in
  r *. constant ~attacker_level /. (1. -. r)

let measured_source =
  Basics.Provenance.Measured
    { date = "2026-10"; note = "level-20 Warrior: 1,208 armor reads 36.52%" }
