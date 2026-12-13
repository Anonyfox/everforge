(* Development: a spell's equipment requirement and each effect's class mask. *)
open Everforge

let () =
  let s = Spell.get (Id.Spell.v (int_of_string Sys.argv.(1))) in
  Printf.printf "%s equipped %s\n" s.name
    (match s.equipped with
    | Some (a, b, c) -> Printf.sprintf "%d/%d/%d" a b c
    | None -> "none");
  Array.iter
    (fun (e : Everforge_basics.Schema.spell_effect) ->
      Printf.printf "  effect %d aura %d misc %d,%d class mask %s\n" e.index
        e.aura (fst e.misc) (snd e.misc)
        (String.concat ","
           (Array.to_list (Array.map string_of_int e.class_mask))))
    s.effects
