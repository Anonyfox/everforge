(** How spell values scale with spell power and attack power.

    - Coefficients are the client's ([EffectBonusCoefficient],
      [BonusCoefficientFromAP]); Forever's rank tables already carry the
      low-level reduction in them (Lightning Bolt rank 1 has 0.429).
    - Where the client has none, the Classic cast-time rule is available as an
      explicit fallback ([cast_time_rule]); it is never applied silently.
    - Downranking (Forever, 2026-10-01 notes): an outdated rank keeps full spell
      power for 17 levels after it is learned, then loses 5 percentage points
      per level, down to 0. The highest rank available is never reduced. The
      curve is inferred from beta measurements (anonyfox.com
      spell_rank_scaling.rs); the same factor applied to class and talent proc
      chances is an unmeasured estimate. *)

open Basics

type coefficient = {
  spell_power : float;
  attack_power : float;
  source : Provenance.t;
}

val coefficient : Schema.spell_effect -> coefficient
(** The client's coefficients for one effect. *)

val cast_time_rule : cast_time_ms:int -> float
(** Classic fallback: cast time / 3.5 s, with casts clamped to 1.5 to 3.5 s. *)

val downrank_multiplier :
  learned_at:int -> caster_level:int -> is_highest:bool -> float
(** Multiplier on the spell-power contribution of a rank learned at [learned_at]
    when the caster is [caster_level]. *)

val rank_multiplier :
  Catalog.Ability.t -> Catalog.Ability.rank -> caster_level:int -> float
(** [downrank_multiplier] for a rank of a family, using the family's highest
    rank available at [caster_level]. *)

val effect_value :
  Schema.spell -> Schema.spell_effect -> caster_level:int -> float
(** The effect's base value at a caster level: base points plus growth per level
    above the spell level, capped at its maximum level. The midpoint of the
    roll; see [effect_range]. *)

val effect_range :
  Schema.spell -> Schema.spell_effect -> caster_level:int -> float * float
(** Lowest and highest roll: value × (1 ∓ variance / 2), as the client shows
    them (Lightning Bolt rank 1: 15 to 17). *)

val downrank_source : Provenance.t
