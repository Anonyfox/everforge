(* The folder holding everforge's images, as installed by opam or built by dune. *)

let dir () =
  match Sites.Sites.assets with
  | d :: _ -> d
  | [] -> failwith "everforge.assets: the images are not installed"

let file (i : Everforge.Art.image) = Filename.concat (dir ()) i.path
let icon i = Option.map file (Everforge.Art.icon i)
