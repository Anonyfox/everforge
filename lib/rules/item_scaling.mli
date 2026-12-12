(** Item numbers this client derives instead of storing: stat values from
    [StatPercentEditor] shares and the item-level budget ([RandPropPoints]),
    armor from [ItemArmorQuality] / [ItemArmorTotal] / [ArmorLocation] /
    [ItemArmorShield], weapon damage from the [ItemDamage*] tables and
    [DmgVariance]. Must reproduce the in-game tooltip exactly for every item
    (exam: rung 3.9). *)

open Basics

val stats : Schema.item -> (Stat.item * int) list
val armor : Schema.item -> int

val weapon_damage : Schema.item -> (float * float) option
(** Min and max per swing; [None] for non-weapons. *)

val weapon_dps : Schema.item -> float option
