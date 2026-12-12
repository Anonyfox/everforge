(** Analytic evaluation: the expected result of one cast from a character sheet,
    with no randomness and no simulation. Microseconds per call; this is what
    calculators, rank pickers and stat weights use. Mirrors the client's order:
    base amount → spell/attack power coefficient → low-level penalty → flat and
    percent modifiers → target mitigation → hit and crit.

    {[
    let sheet = Sheet.of_character shaman in
    let o =
      Evaluate.cast sheet
        (Spell.get (Id.Spell.v 10396))
        ~target:(Target.ally ())
    in
    Outcome.per_resource o Power.Mana (* healing per mana *)
    ]} *)

open Basics

val cast : Player.Sheet.t -> Schema.spell -> target:Target.t -> Outcome.t

val best_rank :
  Player.Sheet.t ->
  Catalog.Ability.t ->
  target:Target.t ->
  by:(Outcome.t -> float) ->
  (Catalog.Ability.rank * Outcome.t) option
(** The learnable rank that maximizes [by] (e.g. per-mana under a throughput
    floor). *)

val stat_weights :
  Player.Sheet.t ->
  (Player.Sheet.t -> float) ->
  Stat.item list ->
  (Stat.item * float) list
(** Marginal value of one point of each stat for any metric, by finite
    difference on the sheet. *)

val time_to_oom :
  Player.Sheet.t -> Outcome.t -> casting_fraction:float -> float option
(** Seconds of chain-casting until the mana pool is empty, with regeneration. *)
