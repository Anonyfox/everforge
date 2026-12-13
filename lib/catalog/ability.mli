(** Abilities: what a player learns, as families of ranks. An ability groups the
    client spells that replace one another ([SkillLineAbility.SupercedesSpell]
    chains), says who owns it and at which level each rank is learned, and
    carries its availability evidence.

    {[
    let hw = Ability.by_path "shaman/restoration/healing-wave" |> Option.get in
    let best = Ability.highest_rank hw ~level:40 |> Option.get in
    (Ability.spell best).rank_text (* "Rank 7" *)
    ]} *)

open Basics

type owner = Schema.ability_owner =
  | Class_tab of {
      class_ : Id.Class.t;
      skill_line : Id.Skill_line.t;
      tab : int;  (** [TalentTab.ID]. *)
    }  (** A spell of one of the class's three talent tabs. *)
  | Class_utility of { class_ : Id.Class.t; skill_line : Id.Skill_line.t }
      (** Class spells outside a tab: Beast Training, Poisons, Runes, ... *)
  | Racial of { skill_line : Id.Skill_line.t }
      (** Racial traits; [family.races] says whose. *)
  | Hunter_pet of Id.Creature_family.t list
      (** Taught to these Hunter pet families; empty for every family. *)
  | Demon of Id.Skill_line.t  (** The demon's skill line; see [Demon]. *)
  | General of Id.Skill_line.t
      (** Weapon, armor, language, riding and other shared lines. *)

type rank = Schema.ability_rank = {
  number : int;  (** 1-based. Passives and single-rank spells have rank 1. *)
  spell : Id.Spell.t;
  learned_at : int;
      (** Earliest level: trainer level, or the talent tier's level for the
          first rank of a talent-granted ability. *)
  replaces : Id.Spell.t option;
  skill_line_ability : int;  (** [SkillLineAbility.ID]. *)
}

type family = Schema.ability = {
  path : string;
      (** Unique address, e.g. ["shaman/restoration/healing-wave"],
          ["hunter/pets/claw"], ["races/orc/blood-fury"]; the same paths
          anonyfox.com uses. *)
  slug : string;  (** Kebab-case name, unique within its scope. *)
  name : string;
  icon : Schema.icon;
  owner : owner;
  classes : Id.Class.t list;  (** Who may learn it; empty for every class. *)
  races : Id.Race.t list;  (** Who may learn it; empty for every race. *)
  talent : Id.Talent_node.t option;
      (** The talent node that grants it; its row gates the first rank. *)
  ranks : rank array;
}

type t = {
  family : family;
  availability : Curated.Availability.status;
      (** Evidence that a player can learn it in Forever. *)
}

val all : unit -> t list
val count : unit -> int

val by_path : string -> t option
(** By unique path: ["shaman/restoration/healing-wave"]. *)

val by_slug : ?class_:Id.Class.t -> string -> t option
(** The first family with this slug, optionally of one class. Slugs repeat
    across scopes ([charge] is a Warrior spell and a Hunter pet skill), so
    prefer [by_path] when it matters. *)

val of_spell : Id.Spell.t -> (t * rank) option
(** The family and rank a spell belongs to. *)

val of_class : Id.Class.t -> t list
val of_race : Id.Race.t -> t list
val of_skill_line : Id.Skill_line.t -> t list

val racials : unit -> t list
(** Every racial family, of all races. *)

val general : unit -> t list
(** Families of shared lines: weapons, armor, languages, professions, riding. *)

val pet_abilities : Id.Creature_family.t -> t list
(** Hunter pet and demon abilities of a creature family. *)

val unlock_level : ?talented:int -> t -> rank -> int
(** The first level a character can have this rank: the trainer level, and for
    the first rank of a talent-granted ability the level its talent row opens
    ([Talent.level_for_row]) instead, since the talent grants it (Counterattack
    rank 1 at 25 on row 4, though its client SpellLevel still says 30).
    [talented] is the Legacy perk's rank. *)

val ranks_at : ?talented:int -> t -> level:int -> rank list
(** Ranks available at [level], lowest first. *)

val highest_rank : ?talented:int -> t -> level:int -> rank option
val rank : t -> int -> rank option
val spell : rank -> Spell.t

val playable : t -> bool
(** False for quarantined and removed families (see [Curated.Availability]). *)
