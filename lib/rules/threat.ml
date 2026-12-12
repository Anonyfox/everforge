(** Threat: per-point threat of damage, healing (split across enemies) and
    resource gains, stance/form multipliers, and the 110% melee / 130% ranged
    pull thresholds. Port of anonyfox.com [threat.rs] ([AggroRange]). Rung 3.6.
*)

type range = Melee | Ranged

let pull_threshold = function Melee -> 1.10 | Ranged -> 1.30
let healing_threat_per_point = 0.5
let mana_gain_threat_per_point = 0.5
let rage_gain_threat_per_point = 5.0

(** Threat a heal generates on each of [enemies] engaged enemies. *)
let of_healing ~amount ~enemies ~multiplier =
  amount *. healing_threat_per_point *. multiplier
  /. float_of_int (max 1 enemies)
(* TODO(rung 3.6): confirm the constants above for Forever (they are the Classic values);
   tag each with provenance in the port. *)
