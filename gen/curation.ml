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
    |> List.map (fun (i, l) ->
        (Printf.sprintf "%s:%d" name i, String.split_on_char '\t' l))

(* curation/slugs.tsv: generated path -> published slug. *)
let slug_overrides ctx =
  rows ctx "slugs.tsv"
  |> List.map (function
    | _, generated :: slug :: _ -> (generated, slug)
    | where, _ -> failwith (where ^ ": expected generated_path, slug, note"))

type availability = {
  spell : int;
  status : string;
  date : string;
  source : string;
  note : string;
}

(* curation/availability.tsv: per-spell evidence that a player can (or cannot) learn it. *)
let availability ctx =
  rows ctx "availability.tsv"
  |> List.map (function
    | where, spell :: status :: date :: source :: rest ->
        let spell =
          match int_of_string_opt spell with
          | Some n -> n
          | None -> failwith (where ^ ": spell must be a client spell ID")
        in
        if
          not
            (List.mem status
               [ "verified"; "unverified"; "quarantined"; "removed" ])
        then
          failwith
            (where
           ^ ": status must be verified, unverified, quarantined or removed");
        { spell; status; date; source; note = String.concat " " rest }
    | where, _ ->
        failwith (where ^ ": expected spell, status, date, source, note"))

let removed ctx =
  let h = Hashtbl.create 64 in
  List.iter
    (fun a -> if a.status = "removed" then Hashtbl.replace h a.spell ())
    (availability ctx);
  h

(* Ranks a family must not ship: removed, or quarantined (no learning path shown). *)
let quarantined ctx =
  let h = Hashtbl.create 64 in
  List.iter
    (fun a -> if a.status = "quarantined" then Hashtbl.replace h a.spell ())
    (availability ctx);
  h

let availability_module ctx b =
  Printf.bprintf b
    "let all : (int * string * string * string * string) list = [\n";
  List.iter
    (fun a ->
      Printf.bprintf b "  (%d, %S, %S, %S, %S);\n" a.spell a.status a.date
        a.source a.note)
    (availability ctx);
  Printf.bprintf b "]\n"

(* curation/base-attributes.tsv: race, class, level, five attributes, source. *)
let base_attributes ctx b =
  Printf.bprintf b
    "(* race, class, level, [| Str; Agi; Sta; Int; Spi |] *)\n\
     let rows : (int * int * int * int array) array = [|\n";
  List.iter
    (function
      | where, r :: c :: l :: s :: a :: st :: i :: sp :: _ ->
          let n x =
            match int_of_string_opt x with
            | Some v -> v
            | None -> failwith (where ^ ": not a number")
          in
          Printf.bprintf b "  (%d, %d, %d, [|%d; %d; %d; %d; %d|]);\n" (n r)
            (n c) (n l) (n s) (n a) (n st) (n i) (n sp)
      | where, _ ->
          failwith
            (where ^ ": expected race, class, level, 5 attributes, source"))
    (rows ctx "base-attributes.tsv");
  Printf.bprintf b "|]\n"
