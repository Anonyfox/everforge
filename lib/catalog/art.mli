(** The game's art beyond spell and item icons, as images under [assets/]: class
    and race portraits, faction emblems, talent tab backgrounds and tab icons,
    role icons, school and resistance icons. Every file is extracted from the
    client's own textures (atlases, the talent frame's quadrants, the group
    finder's role sheet) as lossless WebP.

    An image is a [path] relative to the assets folder and its size. Where the
    files come from is up to you: the npm package's [assetUrl] (jsDelivr by
    default, or your own copy), or the [everforge.assets] library's folder in
    OCaml. *)

open Basics

type image = Schema.image = { path : string; width : int; height : int }
type role = Tank | Healer | Damage

val icon : Schema.icon -> image option
(** An icon as an image: [icons/<texture>.webp], 64 x 64. [None] for an icon
    without a texture name. *)

val class_portrait : Id.Class.t -> image option
(** Character creation's class icon, 128 x 128. *)

val race_portrait : ?female:bool -> Id.Race.t -> image option
(** Character creation's race portrait (male unless [female]), 128 x 128, the
    Skyborne 256 x 256. *)

val faction_emblem : Id.Faction.t -> image option
(** The Alliance or Horde emblem, 256 x 256. *)

val talent_background : tab:int -> image option
(** A talent tab's background as the talent frame draws it, 320 x 384; by
    [TalentTab.ID] (the tabs of {!Talent.val-tree}). *)

val talent_tab_icon : tab:int -> Schema.icon option
(** A talent tab's icon. *)

val role : role -> image
(** The group finder's role icon, 64 x 64. *)

val role_slug : role -> string
val role_name : role -> string

val school : School.t -> image option
(** The character sheet's school icon, 16 x 16; [None] for Physical. *)

val resistance : School.t -> image option
(** The character sheet's resistance icon, 32 x 29; [None] for Physical and
    Holy. *)

val all : unit -> image list
(** Every image above, once each, by path. *)
