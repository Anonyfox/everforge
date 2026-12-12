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

val tree : Id.Class.t -> tree

val of_class : Id.Class.t -> node list
(** Every node of the class, ordered by tab, row, column. *)

val find : Id.Talent_node.t -> node option

val of_spell : Id.Spell.t -> (node * int) option
(** The node and 1-based rank a talent spell belongs to. *)

val by_slug : Id.Class.t -> string -> node option
val name : node -> string
val rank_spell : node -> int -> Spell.t option

val grants : node -> Id.Spell.t list
(** Active abilities the node teaches (e.g. Mortal Strike), as opposed to
    passive modifiers. *)

val points_required : node -> int
(** Points that must already be spent in the tab: five per preceding row. *)

val first_level : int
(** The first level that grants a talent point (10). *)

val points_at_level : ?legacy:Curated.Legacy.perk list -> int -> int
(** Talent points available at a level, including Forever's Legacy perks. *)
