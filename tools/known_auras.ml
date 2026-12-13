(* Development: known passives of a class, race and level that carry given aura codes. *)
open Everforge

let () =
  let c = int_of_string Sys.argv.(1)
  and r = int_of_string Sys.argv.(2)
  and l = int_of_string Sys.argv.(3) in
  let auras = List.map int_of_string (String.split_on_char ',' Sys.argv.(4)) in
  let ch =
    Character.make ~class_:(Id.Class.v c) ~race:(Id.Race.v r) ~level:l ()
  in
  List.iter
    (fun id ->
      match Spell.find id with
      | Some s when Spell.is_passive s ->
          Array.iter
            (fun (e : Everforge_basics.Schema.spell_effect) ->
              if List.mem e.aura auras then
                Printf.printf "%d %s aura %d value %g misc %d\n"
                  (Id.Spell.to_int id) s.name e.aura e.base_points (fst e.misc))
            s.effects
      | _ -> ())
    (Character.known_spells ch)
