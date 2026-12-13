(* Development dump: each talent's aura effects by rank, for fitting the sheet against profiles. *)
open Everforge

let () =
  Array.iter
    (fun (n : Talent.node) ->
      match Spell.find n.spell with
      | None -> ()
      | Some s ->
          Array.iter
            (fun (e : Everforge_basics.Schema.spell_effect) ->
              if e.opcode = 6 || e.opcode = 35 || e.opcode = 65 then
                let vals =
                  List.init n.max_ranks (fun r ->
                      match
                        Talent.effect_value n ~effect_index:e.index ~rank:(r + 1)
                      with
                      | Some v -> v
                      | None -> nan)
                in
                Printf.printf "%d\t%d\t%d\t%d\t%d\t%s\t%s\t%d\n" n.definition
                  (Id.Class.to_int n.class_) e.aura (fst e.misc) (snd e.misc)
                  (String.concat "," (List.map (Printf.sprintf "%g") vals))
                  (match s.equipped with
                  | Some (c, sc, _) -> Printf.sprintf "%d/%d" c sc
                  | None -> "")
                  (Array.fold_left (fun a w -> a lor w) 0 s.shapeshift_mask
                  + if Spell.is_passive s then 0 else 1 lsl 30))
            s.effects)
    (Talent.nodes ())
