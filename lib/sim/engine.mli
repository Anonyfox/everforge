(** The discrete-event combat engine: casts, global cooldown, swing timers,
    auras with ticks and expiry, procs, resources and regeneration, all
    scheduled on one heap. No real-time loop and no idle work: a three-minute
    fight is a few thousand events, well under a millisecond per run natively.
    Deterministic for a seed. *)

type options = { seed : int; log : bool }

val default : options
val run : ?options:options -> Scenario.t -> Policy.t -> Report.t
