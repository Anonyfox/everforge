(* The images, from OCaml: a talent tab's background and icon, a race portrait and a role
   icon, as installed files (library everforge.assets). *)
open Everforge

let show label (i : Art.image option) =
  match i with
  | Some i ->
      let file = Everforge_assets.file i in
      if not (Sys.file_exists file) then failwith ("missing " ^ file);
      Printf.printf "%-22s %-36s %dx%d\n" label i.path i.width i.height
  | None -> failwith ("no image for " ^ label)

let () =
  let tree = Talent.tree Class.shaman in
  List.iter
    (fun (tab, _, name) ->
      show (name ^ " background") (Art.talent_background ~tab);
      show (name ^ " icon") (Option.bind (Art.talent_tab_icon ~tab) Art.icon))
    tree.tabs;
  show "troll, female" (Art.race_portrait ~female:true Race.troll);
  show "healer" (Some (Art.role Healer));
  show "nature resistance" (Art.resistance School.Nature)
