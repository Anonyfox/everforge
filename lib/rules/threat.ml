(** Threat. A creature switches targets when a challenger exceeds 110% of the
    current victim's threat in melee range, 130% outside it (CMaNGOS Classic
    ThreatContainer::selectNextVictim). Taunt sets the caster's threat to the
    highest entry. Per-point threat of healing, resource gains and damage are
    Classic rules; stance, form and talent multipliers come from the client's
    [MOD_THREAT] auras (mechanics, rung 4). All historical estimates until
    measured in Forever. *)

type range = Melee | Ranged

let pull_multiplier = function Melee -> 1.10 | Ranged -> 1.30
let pull_threshold range ~victim_threat = victim_threat *. pull_multiplier range

(** Damage threat: one per point, times the attacker's multiplier. *)
let of_damage ~amount ~multiplier = amount *. multiplier

let healing_threat_per_point = 0.5
let mana_gain_threat_per_point = 0.5
let rage_gain_threat_per_point = 5.0
let energy_gain_threat_per_point = 5.0

(** Healing threat lands on every enemy engaged with the healer, divided among
    them. *)
let of_healing ~amount ~enemies ~multiplier =
  amount *. healing_threat_per_point *. multiplier
  /. float_of_int (max 1 enemies)

let of_mana_gain ~amount ~enemies =
  amount *. mana_gain_threat_per_point /. float_of_int (max 1 enemies)

let of_rage_gain ~amount ~enemies =
  amount *. rage_gain_threat_per_point /. float_of_int (max 1 enemies)

(** Taunt: the caster's threat after a successful taunt. *)
let taunt ~caster_threat ~highest_threat =
  Float.max caster_threat highest_threat

let source =
  Basics.Provenance.Historical_estimate
    { source = "CMaNGOS Classic ThreatManager; anonyfox.com threat.rs" }
