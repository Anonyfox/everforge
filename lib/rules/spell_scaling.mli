(** How spell values scale with spell power and attack power.

    - Coefficients are the client's ([EffectBonusCoefficient],
      [BonusCoefficientFromAP]); Forever's rank tables already carry the
      low-level reduction in them (Lightning Bolt rank 1 has 0.429).
    - Where the client has none, the Classic cast-time rule is available as an
      explicit fallback ([cast_time_rule]); it is never applied silently.
    - Downranking, measured in Forever logs (wowsims/forever): a heal keeps
      [clamp ((32 + MaxLevel − caster level) / 20, 0.1, 1)] of its spell power
      coefficient, MaxLevel being the rank's [SpellLevels.MaxLevel] (priest
      heals EV-0243; Regrowth Rank 5 at level 60 measures 0.651, the formula
      0.65). Damage spells keep their whole coefficient at any level (EV-0246:
      0.93 to 1.08 on 17 spells; Frostbolt, Shadow Bolt and Holy Nova Rank 1
      keep less as spell power rises, unexplained).
    - Blizzard's 2026-10-01 notes also cut the chance of low ranks to trigger
      class and talent procs (Rank 1 Frostbolt at 60: no Frostbite) without a
      formula; [proc_chance_multiplier] keeps the curve anonyfox.com inferred
      (full for 17 levels, then −5% a level), an estimate. *)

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

val is_healing : Schema.spell_effect -> bool
(** A heal or a heal over time (direct, aura, or area aura). *)

val downrank_multiplier :
  healing:bool -> max_level:int -> caster_level:int -> float
(** Share of the spell power coefficient a rank keeps: 1 for damage; for heals
    [clamp ((32 + max_level − caster_level) / 20, 0.1, 1)]. *)

val effect_downrank_multiplier :
  Schema.spell -> Schema.spell_effect -> caster_level:int -> float
(** [downrank_multiplier] for one effect of a rank, from its spell levels. *)

val proc_chance_multiplier :
  learned_at:int -> caster_level:int -> is_highest:bool -> float
(** Estimated multiplier on class and talent proc chances from a low rank. *)

val proc_chance_rank_multiplier :
  Catalog.Ability.t -> Catalog.Ability.rank -> caster_level:int -> float
(** [proc_chance_multiplier] for a rank, using the family's highest rank
    available at [caster_level]. *)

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
val proc_chance_source : Provenance.t
