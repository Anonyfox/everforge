(** Spells exactly as the client defines them: one record per [Spell.ID], with
    every effect row, cost, cooldown, range, duration and the raw tooltip
    template.

    This is the ground truth layer. It holds every spell a player, a pet, an
    item, a talent or a curated encounter can reach, plus the spells those
    trigger (the transitive closure computed by the generator). For
    player-facing families with ranks use {!Ability}; to interpret opcodes use
    [Mechanics.Effect] and [Mechanics.Aura].

    {[
    let hw = Spell.get (Id.Spell.v 331) in
    (hw.name, hw.rank_text, hw.cast_time_ms (* "Healing Wave", "Rank 1", 1500 *))
    ]} *)

open Basics

type t = Schema.spell
type effect_row = Schema.spell_effect

val find : Id.Spell.t -> t option
(** O(log n) over the packed table; no allocation beyond the returned record. *)

val get : Id.Spell.t -> t
(** @raise Stdlib.Not_found *)

val mem : Id.Spell.t -> bool
val count : unit -> int
val iter : (t -> unit) -> unit

val search : string -> t list
(** Case-insensitive substring match on [name]; for tools, not hot paths. *)

(** {1 Facts} *)

val effect_at : t -> int -> effect_row option
(** By effect index. *)

val is_passive : t -> bool
(** [SPELL_ATTR0_PASSIVE]. *)

val is_channeled : t -> bool
val is_ranged_weapon_attack : t -> bool

val is_next_melee : t -> bool
(** Heroic Strike / Maul style: replaces the next main-hand swing. *)

val has_attribute : t -> word:int -> bit:int -> bool
(** Raw [SpellMisc.Attributes_<word>] test, for flags not yet named. *)

val triggered : t -> Id.Spell.t list
(** Spells this one triggers through its effects, in effect order. *)

val cooldown_ms : t -> int
(** Until this spell can be used again, before talents: the longer of its own
    cooldown and the one it puts on its category. Most of Forever's cooldowns
    sit on the category alone (Vanish 300,000 ms, the Shocks 6,000, the Hunter's
    traps 30,000), some on the spell (Shield Wall 900,000), a few on both
    (Riposte 6,000 and 1,000). An item can set its own instead:
    {!Item.effect_cooldown_ms}. *)

val duration_ms : t -> level:int -> int option
(** [None] for no timed aura; [Some (-1)] for "until cancelled". Applies
    per-level growth. *)

val family_matches : t -> set:int -> mask:int array -> bool
(** Does a [SpellClassMask] (from a talent or aura) select this spell? The
    client's "spell family" mechanism behind most talent modifiers. *)
