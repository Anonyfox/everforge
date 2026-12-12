(** What the five attributes are worth, per class: Strength and Agility to
    attack power, Agility to crit, dodge and armor, Intellect to mana and spell
    crit, Stamina to health, Spirit to regeneration. Port of anonyfox.com
    [attributes.rs] ([ClassStatRates], [*Gain]); every rate carries its
    provenance. Rung 3.2. *)

open Basics

type rates = {
  health_per_stamina : float;
  mana_per_intellect : float;
  armor_per_agility : float;
  attack_power_per_strength : float;
  attack_power_per_agility : float;
  ranged_attack_power_per_agility : float;
  agility_per_melee_crit : float;
      (** Agility for 1% melee crit at this level. *)
  intellect_per_spell_crit : float;
  agility_per_dodge : float;
  source : Provenance.t;
}

val rates : class_:Id.Class.t -> level:int -> rates
val block_value_per_strength : float
