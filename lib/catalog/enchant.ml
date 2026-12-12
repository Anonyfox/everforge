(** Weapon and armor enchantments ([SpellItemEnchantment]): permanent enchants,
    oils, stones, poisons and the temporary imbues Shaman weapons get (Windfury,
    Flametongue, ...). Every enchantment a shipped spell applies is here, plus
    the ones [curation/scope/enchants.tsv] lists. *)

open Basics

type t = Schema.enchant

let all = Data.Enchants_data.all
let find id = Array.find_opt (fun (e : t) -> Id.Enchant.equal e.id id) all

let spells (e : t) =
  List.filter_map
    (fun (x : Schema.enchant_effect) ->
      if (x.kind = 1 || x.kind = 3 || x.kind = 7) && x.arg > 0 then
        Some (Id.Spell.v x.arg)
      else None)
    e.effects
