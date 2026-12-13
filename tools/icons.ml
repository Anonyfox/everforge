(* Every icon the shipped data references, one "<FileDataID>\t<texture name>" line each, sorted
   by name: the input of scripts/assets.mjs, which builds the everforge-assets package. *)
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
  Hashtbl.fold (fun name id acc -> (name, id) :: acc) seen []
  |> List.sort (fun (a, _) (b, _) -> String.compare a b)
  |> List.iter (fun (name, id) -> Printf.printf "%d\t%s\n" id name)
