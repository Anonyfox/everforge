(** Physical damage reduction from armor: [armor / (armor + K)], capped at 75%.

    K = 400 + 85 × attacker level, at every level. At 20 a Warrior with 1,208
    armor reads 36.52% on the character sheet. At 60 Faerie Fire's 505 armor
    reads 506 in the median of 2,264 attacker and enemy pairs with K = 5,500
    (wowsims/forever EV-0256, Warcraft Logs, 26 November to 4 December 2026).
    CMaNGOS raises K above level 59 to 5,882.5 at 60, which would read the same
    505 armor as 541. Attackers above 60 (a boss of level 63) follow the same
    line, unmeasured. The client's [armormitigationbylvl] game table is a retail
    leftover and not used: it is a fifth of the measured constant at every
    level. *)

let max_reduction = 0.75
let constant ~attacker_level = 400. +. (85. *. float_of_int attacker_level)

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
    {
      date = "2026-12";
      note =
        "level-20 Warrior: 1,208 armor reads 36.52%; level 60: K = 5,500 in \
         combat logs (EV-0256)";
    }
