(** Reference characters: the typical real Forever character per class, role and
    level band, so tools have defaults that mean something.

    Each preset is the most common talent build of real characters at or a
    little below the band's level, legal without Legacy perks, with the median
    of their gear totals as flat stats ([curation/presets.tsv], from Blizzard's
    Profile API, 2026-12-13). A preset is still a modelling choice, so its
    source is a {!Basics.Provenance.Assumption} that says how it was made.

    {[
    let healer = Reference.find ~class_:Class.shaman ~role:Healer ~level:60 in
    Option.map
      (fun (p : Reference.preset) -> Sheet.of_character p.character)
      healer
    ]} *)

open Basics

type role = Tank | Healer | Melee | Ranged | Caster

type preset = {
  name : string;  (** ["Healer level 60"]. *)
  role : role;
  level : int;
  character : Character.t;
      (** The class's first race in client order; pick another with
          {!with_race}. *)
  source : Provenance.t;
}

val role_name : role -> string
val role_of_string : string -> role option

val presets : class_:Id.Class.t -> preset list
(** Every preset of a class, by role and level band. *)

val find : class_:Id.Class.t -> role:role -> level:int -> preset option
(** The preset of the highest band at or below the level, else the lowest band.
*)

val with_race : preset -> Id.Race.t -> preset
(** The same build and gear on another race (base attributes move a few points).
*)
