(** Talents: Forever's three trees per class, as the client's trait graph
    ([TraitTree], [TraitNode], [TraitEdge], [TraitCond]) joined with the legacy
    [Talent] rows for tab, row and column. A node's ranks are spells; what they
    do lives in those spells' effects (usually [SPELL_AURA_ADD_FLAT_MODIFIER] /
    [ADD_PCT_MODIFIER] auras on a spell family).

    {[
    Talent.of_class Class.shaman
    |> List.filter (fun (n : Talent.node) -> n.tab_name = "Restoration")
    ]} *)

open Basics

type node = Schema.talent_node
type tree = Schema.talent_tree

val trees : unit -> tree list
(** The nine live class trees. *)

val nodes : unit -> node array
(** Every node of the nine live class trees, ordered by class, tab, row, column.
*)

val tree : Id.Class.t -> tree
(** @raise Stdlib.Not_found for a class without a talent tree. *)

val of_class : Id.Class.t -> node list
(** Every node of the class, ordered by tab, row, column. *)

val of_tab : int -> node list
(** By [TalentTab.ID]. *)

val find : Id.Talent_node.t -> node option

val by_path : string -> node option
(** ["shaman/restoration/improved-healing-wave"]. *)

val by_slug : Id.Class.t -> string -> node option

val of_spell : Id.Spell.t -> (node * int) option
(** The node whose spell this is, with rank 1 (the node spell carries every
    rank). Legacy rank IDs do not match: most now name other spells. *)

val name : node -> string

val rank_spell : node -> int -> Spell.t option
(** The spell of rank [r] (1 to max ranks): the node's spell, which carries
    every rank through its curves ([effect_value]). The legacy
    [Talent.SpellRank_N] IDs are stale in this build: of the 11 the client still
    has beyond rank 1, 10 now name other spells (Arcane Geometry's rank 2,
    12606, is Magic Attunement). *)

val effect_value : node -> effect_index:int -> rank:int -> float option
(** The value of the node spell's effect at a rank (clamped to 1..max ranks):
    the rank's curve value where the client defines one
    ([TraitDefinitionEffectPoints]; Nature's Reach 10 then 20), else the
    effect's base points, which then hold at every rank. This is the server's
    rule (TrinityCore [SpellEffectInfo::CalcValue]). [None] if the spell or the
    effect does not exist. *)

val grants : node -> Id.Spell.t list
(** Active spells the node teaches (e.g. Mana Tide Totem), as opposed to passive
    modifiers. *)

val points_required : node -> int
(** Points that must already be spent in the tab: five per preceding row. *)

val first_level : int
(** The first level that grants a talent point without Legacy perks (10). *)

val point_cap : int
(** At most 51 class talent points. *)

val points_at_level : ?talented:int -> int -> int
(** Talent points available at a level. [talented] is the rank (0 to 5) of the
    Legacy perk "Talented", which moves the first point from level 10 to level 9
    down to 5. *)

val level_for_row : ?talented:int -> int -> int
(** The first level at which a node of this row can be taken, if every point
    goes into its tab: row 0 at 10, row 6 at 40. *)
