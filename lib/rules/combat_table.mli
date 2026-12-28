(** Attack tables: how a swing, a special attack or a spell resolves into miss,
    dodge, parry, glancing, block, crit or hit.

    Forever's server rules are not in the client, so these are Classic 1.12
    rules (CMaNGOS Unit.cpp, and the community measurements known as the Classic
    mechanics compendium), a historical estimate:
    - Skill gap [d] = defender defense − attacker weapon skill (a creature's
      defense is 5 × level).
    - Miss: 5% + 0.1% × d up to d = 10; beyond that 5% + 0.2% × d. Against a
      level-63 boss with 300 skill that is 8% miss and an 8% hit cap: Classic
      ignored the first 1% of hit from gear there, Forever does not. Warriors at
      8 to 8.9% hit missed 0 of 7,589 special attacks on raid bosses
      (askmrrobot.com/forever/mechanics/hit-cap). Dual-wield white swings add
      19%. Players: 5% + 0.04% × d either way.
    - Dodge and parry (creatures, front only for parry): 5% + 0.1% × d; level-63
      bosses parry 14%.
    - Glancing (white swings against creatures): 10% + 2% × (5 × defender level
      − min(attacker skill, 5 × attacker level)); 40% against a boss. Damage:
      between [1.3 − 0.05 d] (at most 0.91) and [1.2 − 0.03 d] (0.2 to 0.99).
    - Crit suppression against creatures: 0.2% × d, so 1, 2 and 3 points one,
      two and three levels up. Against targets 3 or more levels above, crit from
      auras (all but the class base and Agility) loses up to 1.8 points more.
      Classic Era logs, not Forever: 1.94 ± 0.48 points against level 62 and
      4.26 ± 0.35 against level 63, where the two parts make 4.8
      (wowsims/forever EV-0090, whose 1.8 is a community test's; its own logs
      read about 1.3). One level up is the same 0.2% a point, not measured.
      Weapon skill above 5 × attacker level lowers the loss here; wowsims counts
      it only up to that. Nobody has measured any of this in Forever.
    - The white table is one roll in that order; crit only fills what remains.
      Special (yellow) attacks have no glancing and roll crit on hits.
    - Spells: 4% miss against equal levels, +1% per level up to +2, then +11%
      per level against creatures (+7% against players); never below 1%. *)

type melee = {
  miss : float;
  dodge : float;
  parry : float;
  glancing : float;
  block : float;
  crit : float;
  hit : float;  (** Ordinary hits; all fields sum to 1. *)
}

type attack_kind = White_one_hand | White_dual_wield | Yellow | Ranged

type defender = {
  level : int;
  defense : int;  (** 5 × level for creatures. *)
  is_player : bool;
  can_parry : bool;
      (** False from behind, and for creatures that never parry. *)
  can_block : bool;  (** Shield wearers, from the front. *)
  block_chance : float;  (** Base block when it can block (creatures: 5%). *)
}

val creature : ?from_behind:bool -> ?blocks:bool -> int -> defender
(** A creature of this level: defense 5 × level, parries from the front. *)

val skill_gap : weapon_skill:int -> defender -> int

val miss :
  attack_kind -> weapon_skill:int -> hit_bonus:float -> defender -> float
(** As fractions (0.05 = 5%). [hit_bonus] in fractions too. *)

val dodge : weapon_skill:int -> defender -> float
val parry : weapon_skill:int -> defender -> float

val glancing :
  attack_kind -> attacker_level:int -> weapon_skill:int -> defender -> float

val crit_suppression : weapon_skill:int -> defender -> float
(** Crit lost to a creature's level, whatever the crit comes from. *)

val aura_crit_suppression :
  attacker_level:int -> aura_crit:float -> defender -> float
(** Crit lost on top against creatures 3 or more levels above: [aura_crit], at
    most 1.8%. *)

val melee :
  attack_kind ->
  attacker_level:int ->
  weapon_skill:int ->
  hit_bonus:float ->
  crit_chance:float ->
  ?aura_crit:float ->
  defender ->
  melee
(** [crit_chance] is the whole crit chance; [aura_crit] the part of it from
    gear, talents and buffs, not from the class base or Agility. Left out, it
    counts as 0 and nothing of {!aura_crit_suppression} applies. *)

val glancing_damage :
  attacker_level:int -> weapon_skill:int -> defender -> float
(** Average damage multiplier of a glancing blow. *)

val spell_hit :
  attacker_level:int ->
  defender_level:int ->
  defender_is_player:bool ->
  hit_bonus:float ->
  float
(** Chance to land a spell: up to 100% on creatures (counted in logs, 17% hit on
    a raid boss), at most 99% on players (Classic's rule, not counted in
    Forever). Resistance partials are [Resistance]. *)

val expected_crit_multiplier :
  crit_chance:float -> crit_multiplier:float -> float
(** [1 + c × (m − 1)]: the factor an average hit gains from crits. *)

val source : Basics.Provenance.t
