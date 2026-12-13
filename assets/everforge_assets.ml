(* The folder holding everforge-assets' icons, as installed by opam or built by dune. *)

let dir () =
  match Sites.Sites.assets with
  | d :: _ -> Filename.concat d "icons"
  | [] -> failwith "everforge-assets: icons are not installed"

let icon_path (i : Everforge.Icon.t) =
  if String.equal i.name "" then None
  else Some (Filename.concat (dir ()) (i.name ^ ".webp"))
