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
  unit ->
  t

val known_spells : t -> Id.Spell.t list
(** Every rank the character can have learned at its level, plus talent grants.
*)
