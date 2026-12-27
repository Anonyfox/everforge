(** Threat. A creature switches targets when a challenger exceeds 110% of the
    current victim's threat in melee range, 130% outside it (CMaNGOS Classic
    ThreatContainer::selectNextVictim). Taunt sets the caster's threat to the
    highest entry. Per-point threat of healing, resource gains and damage are
    Classic rules; stance, form and talent multipliers come from the client's
    [MOD_THREAT] auras (mechanics). Historical estimates except the heal, rage
    and energy rules marked as measured. *)

type range = Melee | Ranged

let pull_multiplier = function Melee -> 1.10 | Ranged -> 1.30
let pull_threshold range ~victim_threat = victim_threat *. pull_multiplier range

(** Damage threat: one per point, times the attacker's multiplier. *)
let of_damage ~amount ~multiplier = amount *. multiplier

let healing_threat_per_point = 0.5
let mana_gain_threat_per_point = 0.5
let rage_gain_threat_per_point = 5.0
let energy_gain_threat_per_point = 0.5

(** Threat a point healed for a heal spell: 0.25 for the Paladin's Holy Light,
    Flash of Light and Holy Shock (measured in Forever, wowsims/forever EV-0057
    and EV-0058), 0.5 for every other heal. *)
let healing_threat_per_point_of (s : Basics.Schema.spell) =
  match s.name with
  | "Holy Light" | "Flash of Light" | "Holy Shock" -> 0.25
  | _ -> healing_threat_per_point

(** Healing threat lands on every enemy engaged with the healer, divided among
    them. *)
let of_healing ~amount ~enemies ~multiplier =
  amount *. healing_threat_per_point *. multiplier
  /. float_of_int (max 1 enemies)

let of_mana_gain ~amount ~enemies =
  amount *. mana_gain_threat_per_point /. float_of_int (max 1 enemies)

type rage_source =
  | From_ability  (** Bloodrage, talents, Shield Specialization... *)
  | From_damage  (** White hits dealt and damage taken. *)
  | Before_pull

(** Rage gained makes 5 threat a point, split among engaged enemies, when it
    comes from an ability; rage from white hits and damage taken, and any rage
    gained before the pull, makes none (Forever logs, wowsims/forever EV-0044).
*)
let of_rage_gain ?(source = From_ability) ~amount ~enemies () =
  match source with
  | From_ability ->
      amount *. rage_gain_threat_per_point /. float_of_int (max 1 enemies)
  | From_damage | Before_pull -> 0.

(** Taunt: the caster's threat after a successful taunt. *)
let taunt ~caster_threat ~highest_threat =
  Float.max caster_threat highest_threat

let source =
  Basics.Provenance.Historical_estimate
    { source = "CMaNGOS Classic ThreatManager; anonyfox.com threat.rs" }

(** The heal, rage and energy threat rules measured in Forever. *)
let measured_source =
  Basics.Provenance.Measured
    {
      date = "2026-11-06";
      note =
        "Forever: heal threat EV-0057/EV-0058, rage threat EV-0044, energy \
         threat EV-0035; wowsims/forever \
         https://github.com/wowsims/forever/tree/master/docs/evidence";
    }
