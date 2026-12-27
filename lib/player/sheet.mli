(** The character sheet: every number a calculation needs, derived once from a
    {!Character}. Base stats, gear (via [Rules.Item_scaling]), enchants, buffs,
    talents, forms and Legacy perks are folded in the client's order. Also holds
    the character's spell modifier table, so evaluating a spell never searches
    talents again.

    Sheets are values: copy-and-update ([with_]) for what-if comparisons and
    stat weights. *)

open Basics

type t = {
  character : Character.t;
  health : float;
  mana : float;
  primary : float array;  (** Strength, Agility, Stamina, Intellect, Spirit. *)
  armor : float;
  resistances : float array;  (** By school bit order, Physical unused. *)
  attack_power : float;
  ranged_attack_power : float;
  spell_power : float array;  (** By school. *)
  healing_power : float;
  melee_crit : float;  (** 0..1 *)
  ranged_crit : float;
  spell_crit : float array;
  melee_hit : float;  (** Main hand. *)
  melee_hit_off : float;
      (** Off hand: the main hand's plus off-hand-only bonuses. *)
  ranged_hit : float;
      (** Ranged weapons: general hit plus ranged-only bonuses (scopes, bows).
      *)
  spell_hit : float;
  melee_haste : float;  (** Multiplier, 1.0 = none. *)
  spell_haste : float;
  defense : float;  (** Defense skill: trained (Character.skills) plus gear. *)
  weapon_skill : float;
      (** Main-hand weapon skill (unarmed without one; the level's maximum in a
          form). Each point below 5 × level lowers melee crit by 0.04%. *)
  ranged_skill : float;  (** Ranged weapon skill; 0 without one. *)
  dodge : float;
  parry : float;
  block : float;
      (** As the character sheet shows it, for every class that may use a
          shield; blocks happen only with one worn ([shield]). *)
  shield : bool;
  block_value : float;
  mp5 : float;
  mana_regen_casting : float;
      (** Fraction of spirit regen kept while casting. *)
  spirit_mana_per_second : float;
  weapon_main : (float * float * int) option;  (** Min, max, speed ms. *)
  weapon_off : (float * float * int) option;
  weapon_ranged : (float * float * int) option;
  mods : Mechanics.Spell_mod.Table.t;
}

type gear = {
  stats : (Stat.item * float) list;  (** Item and enchant stats. *)
  item_armor : float;
      (** The items' own armor, which percent armor auras scale. *)
  shield : bool;
  main : (float * float * int) option;  (** Min, max, speed ms. *)
  off : (float * float * int) option;
  ranged : (float * float * int) option;
  spells : Id.Spell.t list;
      (** Equip spells, enchant equip spells, active set bonuses. *)
  worn : (int * int) list;
      (** Item class and subclass of each item worn: spells that need a weapon
          type (Hack and Slash with a dagger) count only with one. *)
}
(** What the equipment adds before any aura. *)

val no_gear : gear

val enchant_parts :
  Id.Enchant.t option ->
  (Stat.item * float) list * Id.Spell.t list * float * float
(** An enchant's stats, equip spells, weapon damage and armor; armor from an
    enchant is base armor on the server (Toughness scales it). *)

val gear_of : Loadout.t -> gear
(** From catalog items: [Rules.Item_scaling] stats and armor, weapon damage,
    enchants, equip spells, set bonuses by pieces worn. *)

val compute : Character.t -> gear -> t
(** The fold with gear given directly, e.g. a profile's server-side item stats.
*)

val of_character : Character.t -> t
(** [compute c (gear_of c.gear)]. *)

val with_extra : t -> (Stat.item * float) list -> t
(** Re-derive with extra stats; for stat weights and comparisons. *)

val crit_multiplier :
  ?spell:Schema.spell -> t -> [ `Melee | `Spell | `Heal ] -> float
(** 2 for melee and ranged, 1.5 for spells and heals; with [spell], the
    character's crit damage modifiers for it raise the bonus part (Impale +20%:
    2.2). *)

(** {1 Tooltips} *)

val tooltip_context : ?spell:Schema.spell -> t -> Tooltip.Render.context
(** The tooltip inputs this sheet gives: level, spell power (the best of the
    spell's schools when [spell] is given), healing, attack powers, Spirit,
    known spells, buffs and the stance or form as active auras, talent ranks,
    base mana, melee crit chance and the main-hand weapon's speed. *)

val tooltip :
  ?text:Tooltip.Render.text ->
  t ->
  Schema.spell ->
  (string, Tooltip.Render.missing list) result
(** A spell's tooltip as this character sees it in game:
    [Sheet.tooltip sheet (Spell.get id)]. *)
