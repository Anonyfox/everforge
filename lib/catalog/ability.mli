(** Abilities: what a player learns, as families of ranks. An ability groups the
    client spells that replace one another ([SkillLineAbility.SupercedesSpell]
    chains), says who owns it and at which level each rank is learned, and
    carries its availability evidence.

    {[
    let hw = Ability.by_slug "healing-wave" |> Option.get in
    let best = Ability.highest_rank hw ~level:40 |> Option.get in
    (Spell.get best.spell).rank_text (* "Rank 7" *)
    ]} *)

open Basics

type owner =
  | Class of { class_ : Id.Class.t; skill_line : Id.Skill_line.t }
  | Race of Id.Race.t  (** Racial traits and spells. *)
  | Race_class of { race : Id.Race.t; class_ : Id.Class.t }
      (** Race-gated class spells (Priest racials). *)
  | Class_utility of Id.Class.t
      (** Shared class utility outside a talent tab. *)
  | Pet of Id.Creature_family.t  (** Hunter pet family skills. *)
  | Demon of int  (** Warlock demon, by creature entry. *)
  | Talent of Id.Talent_node.t  (** Granted by a talent node. *)
  | Item of Id.Item.t
      (** Learned from or granted by an item (books, tablets). *)

type rank = {
  number : int;  (** 1-based. Passives and single-rank spells have rank 1. *)
  spell : Id.Spell.t;
  learned_at : int;
      (** Level at which a player can learn it (includes talent gates). *)
  replaces : Id.Spell.t option;
  skill_line_ability : int;
      (** [SkillLineAbility.ID], 0 when not from a skill line. *)
}

type t = {
  slug : string;  (** Stable kebab-case name, unique within the catalog. *)
  name : string;
  icon : Icon.t;
  owner : owner;
  ranks : rank array;
  availability : Curated.Availability.status;
}

val all : t list
val by_slug : string -> t option

val of_spell : Id.Spell.t -> (t * rank) option
(** The family and rank a spell belongs to. *)

val of_class : Id.Class.t -> t list
val of_race : Id.Race.t -> t list
val of_skill_line : Id.Skill_line.t -> t list
val pet_abilities : Id.Creature_family.t -> t list

val ranks_at : t -> level:int -> rank list
(** Ranks learnable at [level], lowest first. *)

val highest_rank : t -> level:int -> rank option
val rank : t -> int -> rank option
val spell : rank -> Spell.t

val playable : t -> bool
(** False for quarantined and removed families (see [Curated.Availability]). *)
