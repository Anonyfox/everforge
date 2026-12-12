(* Shared generator context: lazily loaded tables, icon names, and small helpers. *)

open Printf

let slugify s =
  let b = Buffer.create (String.length s) in
  let dash = ref false in
  String.iter
    (fun c ->
      match Char.lowercase_ascii c with
      | ('a' .. 'z' | '0' .. '9') as c ->
          if !dash && Buffer.length b > 0 then Buffer.add_char b '-';
          dash := false;
          Buffer.add_char b c
      | '\'' -> ()
      | _ -> dash := true)
    s;
  Buffer.contents b

(* Signed 32-bit, so masks behave the same natively and in JavaScript. *)
let i32 n = Int32.to_int (Int32.of_int n)

type ctx = { dir : string; tables : (string, Table.t) Hashtbl.t }

(* English text the client does not provide: rows that exist only through hotfixes carry the
   client's locale (deDE), so their *_lang columns are empty. curation/text.tsv fills them:
   table, ID, column, English text, source. A line whose cell already has text is an error, so
   stale lines surface when an export starts carrying the row. *)
let text_overrides dir =
  let path =
    Filename.concat
      (Filename.dirname (Filename.dirname dir))
      "curation/text.tsv"
  in
  if not (Sys.file_exists path) then []
  else
    In_channel.with_open_text path In_channel.input_lines
    |> List.mapi (fun i l -> (i + 1, l))
    |> List.filter (fun (i, l) -> i > 1 && l <> "" && l.[0] <> '#')
    |> List.map (fun (i, l) ->
        match String.split_on_char '\t' l with
        | t :: id :: col :: text :: _ -> (t, int_of_string id, col, text, i)
        | _ ->
            failwith
              (sprintf
                 "curation/text.tsv:%d: expected table, id, column, text, \
                  source"
                 i))

let table ctx name =
  match Hashtbl.find_opt ctx.tables name with
  | Some t -> t
  | None ->
      let t = Table.load ~dir:ctx.dir name in
      List.iter
        (fun (tn, id, col, text, line) ->
          if String.equal tn name then begin
            let ci = Table.col t col and ii = Table.col t "ID" in
            match
              Array.find_opt (fun r -> int_of_string r.(ii) = id) t.rows
            with
            | None ->
                failwith
                  (sprintf "curation/text.tsv:%d: %s has no row %d" line name id)
            | Some r ->
                if r.(ci) <> "" then
                  failwith
                    (sprintf
                       "curation/text.tsv:%d: %s %d %s already has text %S; \
                        delete the line"
                       line name id col r.(ci));
                r.(ci) <- text
          end)
        (text_overrides ctx.dir);
      Hashtbl.replace ctx.tables name t;
      t

(* Icons: FileDataID -> lower-case texture name from ManifestInterfaceData. *)
let icon_names = ref None

let icon_name ctx fdid =
  let h =
    match !icon_names with
    | Some h -> h
    | None ->
        let t = table ctx "ManifestInterfaceData" in
        let id = Table.int t "ID" and name = Table.str t "FileName" in
        let h = Hashtbl.create 200_000 in
        Array.iter
          (fun r ->
            let n = String.lowercase_ascii (name r) in
            let n =
              if Filename.check_suffix n ".blp" then
                Filename.chop_suffix n ".blp"
              else n
            in
            Hashtbl.replace h (id r) n)
          t.rows;
        icon_names := Some h;
        h
  in
  Option.value ~default:"" (Hashtbl.find_opt h fdid)

let icon ctx fdid =
  sprintf "{ file_data_id = Id.File_data.File_data %d; name = %S }" fdid
    (icon_name ctx fdid)

(* anonyfox.com's slug rule: lower case, every run of other characters (apostrophes too) is
   one dash. "Light's Vigil" -> "light-s-vigil". *)
let rust_slug s =
  let b = Buffer.create (String.length s) in
  let dash = ref false in
  String.iter
    (fun c ->
      match Char.lowercase_ascii c with
      | ('a' .. 'z' | '0' .. '9') as c ->
          if !dash && Buffer.length b > 0 then Buffer.add_char b '-';
          dash := false;
          Buffer.add_char b c
      | _ -> dash := true)
    s;
  Buffer.contents b
