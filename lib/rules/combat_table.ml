type melee = {
  miss : float;
  dodge : float;
  parry : float;
  glancing : float;
  block : float;
  crit : float;
  hit : float;
}

type attack_kind = White_one_hand | White_dual_wield | Yellow | Ranged

let melee (_ : attack_kind) ~attacker_level:_ ~weapon_skill:_ ~hit_bonus:_
    ~crit_chance:_ ~defender_level:_ ~defender_is_player:_ ~from_behind:_ :
    melee =
  Basics.Todo.todo "Combat_table.melee (rung 3.4)"

let glancing_damage ~attacker_level:_ ~weapon_skill:_ ~defender_level:_ : float
    =
  Basics.Todo.todo "Combat_table.glancing_damage (rung 3.4)"

let spell_hit ~attacker_level:_ ~defender_level:_ ~hit_bonus:_ : float =
  Basics.Todo.todo "Combat_table.spell_hit (rung 3.4)"

let expected_crit_multiplier ~crit_chance ~crit_multiplier =
  1. +. (Float.min 1. (Float.max 0. crit_chance) *. (crit_multiplier -. 1.))
