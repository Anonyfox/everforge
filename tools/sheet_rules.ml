(* Development dump: everforge's per-class, per-level sheet formulas, for checking against profiles. *)
open Everforge
module A = Rules.Attributes

let () =
  List.iter
    (fun c ->
      let class_ = Id.Class.v c in
      for level = 1 to 60 do
        let b = Curated.Base_stats.get ~class_ ~race:(Id.Race.v 1) ~level in
        Printf.printf "%d\t%d\t%d\t%d\t%g\t%g\t%g\t%g\t%g\t%s\n" c level
          b.health b.mana
          (A.melee_attack_power ~class_ ~strength:1. ~agility:0. ())
          (A.melee_attack_power ~class_ ~strength:0. ~agility:1. ())
          (A.ranged_attack_power ~class_ ~agility:1.)
          (A.agility_per_melee_crit ~class_ ~level)
          (A.agility_per_dodge ~class_ ~level)
          (match A.intellect_per_spell_crit ~class_ ~level with
          | Some x -> Printf.sprintf "%g" x
          | None -> "")
      done)
    [ 1; 2; 3; 4; 5; 7; 8; 9; 11 ]
