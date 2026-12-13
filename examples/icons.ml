(* everforge-assets: where the icon files are, and one class's icon among them. *)
open Everforge

let () =
  let druid = Class.get Class.druid in
  match Everforge_assets.icon_path druid.icon with
  | Some path when Sys.file_exists path ->
      Printf.printf "%s\n" (Filename.basename path)
  | Some path -> failwith ("missing " ^ path)
  | None -> failwith "no icon"
