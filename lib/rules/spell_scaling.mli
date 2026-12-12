(** How spell values scale: spell power and attack power coefficients (from the
    client's [EffectBonusCoefficient] / [BonusCoefficientFromAP], or the
    cast-time rule where the client has none), the low-level-rank penalty
    (downranking), and target-level effects. Port of anonyfox.com
    [spell_rank_scaling.rs]. Rung 3.8. *)

open Basics

type coefficient = {
  spell_power : float;
  attack_power : float;
  source : Provenance.t;
}

val coefficient : Schema.spell -> Schema.spell_effect -> coefficient

val low_level_penalty : Schema.spell -> caster_level:int -> float
(** Multiplier (≤ 1) on the coefficient for ranks learned well below the
    caster's level. *)

val cast_time_rule : cast_time_ms:int -> float
(** The classic fallback: cast time / 3.5 s, clamped to [1.5, 3.5] s. *)
