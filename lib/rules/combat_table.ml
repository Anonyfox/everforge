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

type defender = {
  level : int;
  defense : int;
  is_player : bool;
  can_parry : bool;
  can_block : bool;
  block_chance : float;
}

let creature ?(from_behind = false) ?(blocks = false) level =
  {
    level;
    defense = 5 * level;
    is_player = false;
    can_parry = not from_behind;
    can_block = blocks && not from_behind;
    block_chance = 0.05;
  }

let clamp01 x = Float.max 0. (Float.min 1. x)
let skill_gap ~weapon_skill d = d.defense - weapon_skill

let miss kind ~weapon_skill ~hit_bonus d =
  let gap = float_of_int (skill_gap ~weapon_skill d) in
  let base =
    if d.is_player then 0.05 +. (0.0004 *. gap)
    else if gap > 10. then 0.05 +. (0.002 *. gap)
    else 0.05 +. (0.001 *. gap)
  in
  let base = match kind with White_dual_wield -> base +. 0.19 | _ -> base in
  clamp01 (base -. hit_bonus)

let dodge ~weapon_skill d =
  clamp01 (0.05 +. (0.001 *. float_of_int (skill_gap ~weapon_skill d)))

let parry ~weapon_skill d =
  if not d.can_parry then 0.
  else if (not d.is_player) && skill_gap ~weapon_skill d >= 15 then 0.14
  else clamp01 (0.05 +. (0.001 *. float_of_int (skill_gap ~weapon_skill d)))

let glancing kind ~attacker_level ~weapon_skill d =
  match kind with
  | (White_one_hand | White_dual_wield) when not d.is_player ->
      let skill = min weapon_skill (5 * attacker_level) in
      clamp01 (0.10 +. (0.02 *. float_of_int ((5 * d.level) - skill)))
  | _ -> 0.

let glancing_damage ~attacker_level:_ ~weapon_skill d =
  let gap = float_of_int (skill_gap ~weapon_skill d) in
  let low = Float.min 0.91 (1.3 -. (0.05 *. gap)) in
  let high = Float.max 0.2 (Float.min 0.99 (1.2 -. (0.03 *. gap))) in
  (Float.min low high +. high) /. 2.

let crit_suppression ~weapon_skill d =
  if d.is_player then 0.
  else 0.002 *. Float.max 0. (float_of_int (skill_gap ~weapon_skill d))

let aura_crit_suppression ~attacker_level ~aura_crit d =
  if d.is_player || d.level - attacker_level < 3 then 0.
  else Float.max 0. (Float.min 0.018 aura_crit)

let melee kind ~attacker_level ~weapon_skill ~hit_bonus ~crit_chance
    ?(aura_crit = 0.) d =
  let room = ref 1. in
  let take x =
    let x = Float.min !room (Float.max 0. x) in
    room := !room -. x;
    x
  in
  let miss = take (miss kind ~weapon_skill ~hit_bonus d) in
  let dodge = take (dodge ~weapon_skill d) in
  let parry =
    match kind with Ranged -> 0. | _ -> take (parry ~weapon_skill d)
  in
  let glancing = take (glancing kind ~attacker_level ~weapon_skill d) in
  let block = if d.can_block then take d.block_chance else 0. in
  let crit_chance =
    Float.max 0.
      (crit_chance
      -. crit_suppression ~weapon_skill d
      -. aura_crit_suppression ~attacker_level ~aura_crit d)
  in
  let crit =
    match kind with
    | Yellow | Ranged -> take (crit_chance *. !room)
    | White_one_hand | White_dual_wield -> take crit_chance
  in
  { miss; dodge; parry; glancing; block; crit; hit = !room }

let spell_hit ~attacker_level ~defender_level ~defender_is_player ~hit_bonus =
  let gap = defender_level - attacker_level in
  let miss =
    if gap <= 2 then 0.04 +. (0.01 *. float_of_int gap)
    else
      0.06
      +. ((if defender_is_player then 0.07 else 0.11) *. float_of_int (gap - 2))
  in
  (* Classic always kept 1% of misses. Forever does not against creatures: mages with 17% hit or more
     missed none of 1,751 spells on raid bosses (askmrrobot.com/forever/mechanics/spell-hit-cap,
     15 December 2026). Against players nobody has counted, so Classic's rule stands. *)
  let least = if defender_is_player then 0.01 else 0. in
  let miss = Float.max least (Float.max 0.01 miss -. hit_bonus) in
  1. -. miss

let expected_crit_multiplier ~crit_chance ~crit_multiplier =
  1. +. (crit_chance *. (crit_multiplier -. 1.))

let source =
  Basics.Provenance.Historical_estimate
    {
      source =
        "Classic 1.12 rules: CMaNGOS Unit.cpp and community measurements; crit \
         lost to a creature's level: Classic Era logs (wowsims/forever \
         EV-0090)";
    }
