(** Per-level base values the client does not ship (they are server data): base
    health, base mana and the five base attributes by class, race and level.
    Ported with provenance from anonyfox.com's [base_mana.rs] and
    [attributes.rs], then verified in game (rung 3.1). *)

open Basics

type t = {
  health : int;
  mana : int;
  primary : int array (* Str Agi Sta Int Spi *);
}

let get ~(class_ : Id.Class.t) ~(race : Id.Race.t) ~(level : int) : t =
  ignore (class_, race, level);
  Todo.todo "Base_stats.get (rung 3.1)"

let source : Provenance.t =
  Historical_estimate
    { source = "Classic 1.12 player_levelstats / player_classlevelstats" }
