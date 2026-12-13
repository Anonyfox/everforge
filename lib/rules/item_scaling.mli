(** Item numbers this client derives instead of storing them.

    - Stats: [round (allocation × budget / 10000)], where the budget is
      [RandPropPoints] at the item level, in the quality's column (Good,
      Superior, Epic) and the slot's index (0 head, chest, legs, two-hand; 1
      shoulders, waist, feet, hands, trinket; 2 neck, wrists, finger, back,
      shield, off-hand item; 3 one-hand weapons; 4 ranged, thrown, wands,
      relics).
    - Ratings become percentages with the client's [combatratings] table at the
      character's level (14 crit rating and 10 hit rating per 1% at 60).
    - Armor: [round (ItemArmorTotal × ArmorLocation × ItemArmorQuality)] by
      armor type, slot and quality; shields from [ItemArmorShield]; cloaks as
      cloth; miscellaneous and cosmetic armor by material (7 cloth, 8 leather, 5
      chain, 6 plate). Bonus armor is the stat [Armor_bonus], shown as its own
      "+N Armor" line.
    - Weapon damage: the subclass picks one- or two-hand tables (a two-handed
      sword in a one-hand slot uses the two-hand table).
    - Weapon damage from the [ItemDamage*] tables (see [weapon_damage]).

    Verified exactly against Forever tooltips: Lionheart Helm, Thunderfury, six
    two-handed weapons, and the rules exam's reference sample of 210 items
    across slots, armor types, weapon types and qualities
    (test/tooltip_exam.ml). *)

open Basics

val budget_index : Schema.item -> int option
(** The [RandPropPoints] column for the slot; [None] for items without one. *)

val budget : Schema.item -> float option

val stats : Schema.item -> (Stat.item * int) list
(** Stat values, in the item's order. Ratings stay ratings (see [percent]). *)

val rating_per_percent : Stat.item -> level:int -> float option
(** Rating points for 1% (or 1 skill point for Defense) at a level; [None] for
    stats that are not ratings. *)

val percent : Stat.item -> int -> level:int -> float option
(** A rating's value in percent at a level. *)

val armor : Schema.item -> int
(** Base armor; 0 for items without. *)

val weapon_damage : Schema.item -> (float * float) option
(** Min and max per swing; [None] for non-weapons. *)

val weapon_dps : Schema.item -> float option

val caster_spell_power : Schema.item -> (float * float) option
(** Hidden spell damage and healing of a caster weapon (ItemSparse Flags_4
    0x200, or 0x400 for healer weapons), from the item's [RandPropPoints]
    budget; [None] for other items. *)
