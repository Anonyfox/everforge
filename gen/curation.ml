(* Readers for curation/*.tsv: hand-kept generator inputs (D10, D11). Every line is validated;
   errors name the file and line. *)

let dir (ctx : Ctx.ctx) =
  Filename.concat (Filename.dirname (Filename.dirname ctx.dir)) "curation"

(* Tab-separated rows without the header and without comment lines. *)
let rows ctx name =
  let path = Filename.concat (dir ctx) name in
  if not (Sys.file_exists path) then []
  else
    In_channel.with_open_text path In_channel.input_lines
    |> List.mapi (fun i l -> (i + 1, l))
    |> List.filter (fun (i, l) -> i > 1 && l <> "" && l.[0] <> '#')
    |> List.map (fun (i, l) -> (Printf.sprintf "%s:%d" name i, String.split_on_char '\t' l))

(* curation/slugs.tsv: generated path -> published slug. *)
let slug_overrides ctx =
  rows ctx "slugs.tsv"
  |> List.map (function
    | _, generated :: slug :: _ -> (generated, slug)
    | where, _ -> failwith (where ^ ": expected generated_path, slug, note"))
