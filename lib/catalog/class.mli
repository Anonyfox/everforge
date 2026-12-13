(** The nine playable classes.

    {[
    let paladin = Class.get Class.paladin in
    (paladin.name, Class.primary_power paladin (* "Paladin", Mana *))
    ]} *)

type t = Basics.Schema.class_

val all : t list
(** In client ID order. *)

val find : Basics.Id.Class.t -> t option

val get : Basics.Id.Class.t -> t
(** @raise Stdlib.Not_found for an ID that is not a class of this build. *)

val by_slug : string -> t option
(** ["paladin"], ["death-knight"]-style lower-case slugs. *)

val by_token : string -> t option
(** The client token, e.g. ["PALADIN"]. *)

val primary_power : t -> Basics.Power.t

(** {1 Named IDs} *)

val warrior : Basics.Id.Class.t
val paladin : Basics.Id.Class.t
val hunter : Basics.Id.Class.t
val rogue : Basics.Id.Class.t
val priest : Basics.Id.Class.t
val shaman : Basics.Id.Class.t
val mage : Basics.Id.Class.t
val warlock : Basics.Id.Class.t
val druid : Basics.Id.Class.t
