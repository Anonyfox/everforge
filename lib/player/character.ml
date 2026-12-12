open Basics

type t = {
  class_ : Id.Class.t;
  race : Id.Race.t;
  level : int;
  talents : Talents.t;
  gear : Loadout.t;
  buffs : (Id.Spell.t * int) list;
  legacy : Curated.Legacy.perk list;
  form : int option;
  extra : (Stat.item * float) list;
}

let make ~class_ ~race ~level ?talents ?(gear = Loadout.empty) ?(buffs = [])
    ?(legacy = []) ?form ?(extra = []) () =
  {
    class_;
    race;
    level;
    talents = Option.value talents ~default:(Talents.empty class_);
    gear;
    buffs = List.map (fun b -> (b, 1)) buffs;
    legacy;
    form;
    extra;
  }

let known_spells (_ : t) : Id.Spell.t list =
  Todo.todo "Character.known_spells (rung 6.3)"
