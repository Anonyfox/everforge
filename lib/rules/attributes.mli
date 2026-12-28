(** What the five attributes are worth: Strength and Agility to attack power,
    Agility to crit, dodge and armor, Intellect to mana and spell crit, Stamina
    to health, Spirit to regeneration (see [Regen]), Defense to avoidance.

    Sources, per value:
    - Attack power per Strength and Agility: the client ([ChrClasses]); Cat Form
      adds 1 per Agility.
    - Health and mana per point, the 20-point break, armor per Agility, block
      value per Strength, Defense at 0.04% per point: measured on Forever
      character sheets (anonyfox.com attributes.rs: a level-13 Shaman, a
      level-16 Druid and a level-20 Warrior).
    - Melee crit per Agility and spell crit per Intellect: the client
      ([PlayerExpectedStat]), per class and level.
    - Dodge per Agility: measured per class and level on 14,006 Forever
      character sheets of level 10 to 60. It is the crit rate, or twice it for
      Hunters and Rogues; below level 10, where Blizzard lists no character,
      that ratio gives it.
    - Class bases of dodge and spell crit: measured on the same sheets. The base
      of melee crit is dodge's. *)

open Basics

type form = Humanoid | Cat | Bear | Other_form

val health_per_stamina : float
val stamina_source : Basics.Provenance.t
val mana_per_intellect : float
val armor_per_agility : float
val block_value_per_strength : float

val defense_per_point : float
(** Percent of dodge, block, parry and enemy hit and crit reduction per Defense
    point. *)

val health_from_stamina : float -> float
(** The first 20 Stamina give 1 health each, the rest 15 (Blizzard's hotfix of
    2026-12-01; 10 before it, which the client's table still says). *)

val mana_from_intellect : class_:Id.Class.t -> float -> float
(** The first 20 Intellect give 1 mana each, the rest 15; 0 for classes without
    mana. *)

val uses_mana : Id.Class.t -> bool

val melee_attack_power :
  class_:Id.Class.t ->
  ?form:form ->
  strength:float ->
  agility:float ->
  unit ->
  float

val ranged_attack_power : class_:Id.Class.t -> agility:float -> float
val armor_from_agility : float -> float

val block_value_from_strength : float -> float
(** Displayed block value: whole points only ([floor (strength / 20)]). *)

val agility_per_melee_crit : class_:Id.Class.t -> level:int -> float
(** Agility for 1% physical crit at this level. *)

val agility_per_dodge : class_:Id.Class.t -> level:int -> float
val melee_crit_from_agility : class_:Id.Class.t -> level:int -> float -> float
val dodge_from_agility : class_:Id.Class.t -> level:int -> float -> float

val intellect_per_spell_crit : class_:Id.Class.t -> level:int -> float option
(** [None] for classes whose Intellect gives none (Warrior, Rogue). *)

val spell_crit_from_intellect :
  class_:Id.Class.t -> level:int -> float -> float option

val basic_attack_crit_rage_multiplier : Id.Class.t -> float
(** 2 for Warriors and Druids (Forever beta notes, 2026-10-08), else 1. *)

val attack_power_from_level : class_:Id.Class.t -> level:int -> float
(** The level part of melee attack power: 3 × level − 20 for Warriors and
    Paladins, 2 × level − 20 for Hunters, Rogues and Shamans, −10 for Priests,
    Mages and Warlocks, −20 for Druids. A druid's form adds its own attack power
    through its passive spell. Measured on Forever profiles. *)

val ranged_attack_power_from_level : class_:Id.Class.t -> level:int -> float

val base_melee_crit : class_:Id.Class.t -> level:int -> float
(** Percent, before Agility. *)

val base_spell_crit : class_:Id.Class.t -> level:int -> float
val base_dodge : class_:Id.Class.t -> level:int -> float

val crit_curve_source : Provenance.t
(** Melee crit per Agility and spell crit per Intellect, every level. *)

val dodge_curve_source : level:int -> Provenance.t
(** Dodge per Agility: measured from level 10, derived from crit below. *)

val sheet_source : Provenance.t
