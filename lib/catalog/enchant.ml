(** Weapon and armor enchantments ([SpellItemEnchantment]): permanent enchants,
    oils, stones, and the temporary imbues Shaman weapons get (Windfury,
    Flametongue, ...). *)

open Basics

type t = Schema.enchant

let find (_ : Id.Enchant.t) : t option = Todo.todo "Enchant.find (rung 2.7)"
