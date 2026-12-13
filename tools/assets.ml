(* Every image the shipped data references, one tab-separated line each, sorted by path: the
   input of scripts/assets.mjs, which extracts them from the client into assets/.
     <path> <kind> <args>   kind 0: a whole file (FileDataID); 1: a region (FileDataID x y w h);
                            2: talent-frame quadrants (four FileDataIDs) *)
open Everforge

let () =
  let seen = Hashtbl.create 4096 in
  let add (i : Icon.t) =
    if i.name <> "" then
      Hashtbl.replace seen i.name (Id.File_data.to_int i.file_data_id)
  in
  add Icon.placeholder;
  List.iter (fun (c : Class.t) -> add c.icon) Class.all;
  List.iter
    (fun (l : Schema.skill_line) -> Option.iter add l.icon)
    (Skill_line.all ());
  Spell.iter (fun s -> add s.icon);
  List.iter (fun (a : Ability.t) -> add a.family.icon) (Ability.all ());
  Array.iter (fun (n : Talent.node) -> add n.icon) (Talent.nodes ());
  List.iter (fun (p : Curated.Legacy.perk) -> add p.icon) Curated.Legacy.all;
  Item.iter (fun i -> add i.icon);
  Array.iter (fun (e : Schema.enchant) -> Option.iter add e.icon) Enchant.all;
  List.iter (fun (f : Schema.creature_family) -> add f.icon) Creature_family.all;
  (* Talent tab icons are icons too. *)
  List.iter (fun (_, i, _) -> add i) Everforge_data.Art_data.talent_tabs;
  let jobs =
    Hashtbl.fold
      (fun name id acc -> ("icons/" ^ name ^ ".webp", 0, [| id |]) :: acc)
      seen []
    @ Array.to_list Everforge_data.Art_data.sources
  in
  List.sort (fun (a, _, _) (b, _, _) -> String.compare a b) jobs
  |> List.iter (fun (path, kind, args) ->
      Printf.printf "%s\t%d\t%s\n" path kind
        (String.concat " " (Array.to_list (Array.map string_of_int args))))
