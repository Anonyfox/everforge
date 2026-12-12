(** Attack tables: how a swing or a spell resolves into miss, dodge, parry,
    glancing, block, crit or hit, from attacker skill and level against defender
    level and defense. Rung 3.4. *)

type melee = {
  miss : float;
  dodge : float;
  parry : float;
  glancing : float;
  block : float;
  crit : float;
  hit : float;  (** Whatever is left; all fields sum to 1. *)
}

type attack_kind = White_one_hand | White_dual_wield | Yellow | Ranged

val melee :
  attack_kind ->
  attacker_level:int ->
  weapon_skill:int ->
  hit_bonus:float ->
  crit_chance:float ->
  defender_level:int ->
  defender_is_player:bool ->
  from_behind:bool ->
  melee

val glancing_damage :
  attacker_level:int -> weapon_skill:int -> defender_level:int -> float
(** Average damage multiplier of a glancing blow. *)

val spell_hit :
  attacker_level:int -> defender_level:int -> hit_bonus:float -> float
(** Chance to land a spell (resistance-based partial resists are [Resistance]).
*)

val expected_crit_multiplier :
  crit_chance:float -> crit_multiplier:float -> float
(** [1 + c × (m − 1)]: the factor an average hit gains from crits. *)
