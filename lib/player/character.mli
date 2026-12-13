(** A character: class, race, level, talents, gear, buffs and Forever's Legacy
    perks. Plain data; build it once, then derive a {!Sheet} (all stats) from
    it.

    {[
    let shaman =
      Character.make ~class_:Class.shaman ~race:Race.troll ~level:60 ~talents
        ~gear
        ~buffs:[ Id.Spell.v 25898 (* Greater Blessing of Kings *) ]
        ()
    ]} *)

open Basics

type t = {
  class_ : Id.Class.t;
  race : Id.Race.t;
  level : int;
  talents : Talents.t;
  gear : Loadout.t;
  buffs : (Id.Spell.t * int) list;  (** Aura spell and stacks. *)
  legacy : Curated.Legacy.ranks;  (** Legacy perks with the rank taken. *)
  form : int option;
      (** Active shapeshift form, client [SpellShapeshiftForm.ID]. *)
  extra : (Stat.item * float) list;
      (** Flat additions for "what if" questions. *)
  skills : (int * int) list;
      (** Trained skill by client skill line (95 Defense, 43 Swords, 54 Maces,
          ...), where it is below the level's maximum. A skill not listed is at
          the maximum, 5 × level: what a character has once it has used the
          weapon or been hit for a while. *)
}

val make :
  class_:Id.Class.t ->
  race:Id.Race.t ->
  level:int ->
  ?talents:Talents.t ->
  ?gear:Loadout.t ->
  ?buffs:Id.Spell.t list ->
  ?legacy:Curated.Legacy.ranks ->
  ?form:int ->
  ?extra:(Stat.item * float) list ->
  ?skills:(int * int) list ->
  unit ->
  t

val max_skill : t -> int
(** The level's skill cap, 5 × level. *)

val skill : t -> int -> int
(** The trained value of a skill line, clamped to 1 .. [max_skill]. *)

val known_spells : t -> Id.Spell.t list
(** Every rank the character can have learned at its level, plus talent grants.
*)
