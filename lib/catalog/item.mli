(** Items: equipment, weapons, consumables, reagents, books and quest items,
    from [Item] and [ItemSparse] with their on-use, on-equip and chance-on-hit
    spells.

    This client stores stat budgets, not stat values: an item's [stat_alloc] is
    turned into numbers by [Rules.Item_scaling], which also derives armor and
    weapon damage from item level.

    {[
    let tf = Item.get (Id.Item.v 19019) in
    ( tf.name,
      tf.item_level,
      tf.delay_ms (* "Thunderfury, Blessed Blade of the Windseeker", 80, 1900 *)
    )
    ]} *)

open Basics

type t = Schema.item
type item_effect = Schema.item_effect

type slot =
  | Head
  | Neck
  | Shoulder
  | Back
  | Chest
  | Shirt
  | Tabard
  | Wrist
  | Hands
  | Waist
  | Legs
  | Feet
  | Finger
  | Trinket
  | Main_hand
  | Off_hand
  | Two_hand
  | One_hand
  | Ranged
  | Relic
  | Ammo
  | Bag
  | Not_equippable

val find : Id.Item.t -> t option
val get : Id.Item.t -> t
val by_slug : string -> t option
val search : string -> t list
val iter : (t -> unit) -> unit
val slot : t -> slot
val is_weapon : t -> bool
val equip_spells : t -> Id.Spell.t list
val use_spells : t -> Id.Spell.t list
val chance_on_hit_spells : t -> Id.Spell.t list
val set : t -> Schema.item_set option
val usable_by : t -> class_:Id.Class.t -> race:Id.Race.t -> bool
