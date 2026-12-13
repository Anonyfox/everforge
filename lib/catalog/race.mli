(** The playable races of Forever: the eight original races and the two Skyborne
    factions, which are distinct client races (95 and 96). *)

type t = Basics.Schema.race

val all : t list
val find : Basics.Id.Race.t -> t option
val get : Basics.Id.Race.t -> t
val by_slug : string -> t option
val of_faction : Basics.Id.Faction.t -> t list

val classes : t -> Basics.Id.Class.t list
(** Classes this race may play, in class ID order: the pairs the base attribute
    table holds. *)

(** {1 Named IDs} *)

val human : Basics.Id.Race.t
val orc : Basics.Id.Race.t
val dwarf : Basics.Id.Race.t
val night_elf : Basics.Id.Race.t
val undead : Basics.Id.Race.t
val tauren : Basics.Id.Race.t
val gnome : Basics.Id.Race.t
val troll : Basics.Id.Race.t
val high_order_skyborne : Basics.Id.Race.t
val windshaper_skyborne : Basics.Id.Race.t
