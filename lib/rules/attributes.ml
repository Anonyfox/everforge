open Basics

type rates = {
  health_per_stamina : float;
  mana_per_intellect : float;
  armor_per_agility : float;
  attack_power_per_strength : float;
  attack_power_per_agility : float;
  ranged_attack_power_per_agility : float;
  agility_per_melee_crit : float;
  intellect_per_spell_crit : float;
  agility_per_dodge : float;
  source : Provenance.t;
}

let rates ~class_:(_ : Id.Class.t) ~level:(_ : int) : rates =
  Todo.todo "Attributes.rates (rung 3.2)"

let block_value_per_strength = 0.05
