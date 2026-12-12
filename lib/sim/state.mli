(** The read-only view of a running fight that policies decide from: time,
    resources, cooldowns, auras on self and target, swing timers, cast in
    progress. *)

open Basics

type t

val now_ms : t -> int
val resource : t -> Power.t -> float
val resource_max : t -> Power.t -> float
val combo_points : t -> int
val cooldown_left_ms : t -> Id.Spell.t -> int
val gcd_left_ms : t -> int
val casting : t -> Id.Spell.t option
val aura_left_ms : t -> on:[ `Self | `Target ] -> Id.Spell.t -> int option
val aura_stacks : t -> on:[ `Self | `Target ] -> Id.Spell.t -> int
val target_health_pct : t -> float
val sheet : t -> Player.Sheet.t
