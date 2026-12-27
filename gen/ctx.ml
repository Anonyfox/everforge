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

(* What a tooltip template reads, whatever its language: its [$] tokens and [${...}]
   expressions, sorted. Word forms ([$lpoint:points;], [$gthis:that;]) are language, not values. *)
let template_values s =
  let n = String.length s in
  let is_digit c = c >= '0' && c <= '9' in
  let is_alpha c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') in
  let rec skip f i = if i < n && f s.[i] then skip f (i + 1) else i in
  let rec closing i depth =
    if i >= n then n
    else
      match s.[i] with
      | '{' -> closing (i + 1) (depth + 1)
      | '}' -> if depth = 1 then i + 1 else closing (i + 1) (depth - 1)
      | _ -> closing (i + 1) depth
  in
  let rec form_end i colon =
    if i >= n then None
    else
      match s.[i] with
      | ':' -> form_end (i + 1) true
      | ';' -> if colon then Some (i + 1) else None
      | '$' | '\n' -> None
      | _ -> form_end (i + 1) colon
  in
  let token i =
    (* The end of the token whose '$' is just before [i]. *)
    match s.[i] with
    | '{' -> closing i 0
    | '?' -> skip (fun c -> c <> '[') i
    | '<' -> min n (skip (fun c -> c <> '>') i + 1)
    | '@' -> skip (fun c -> is_alpha c || is_digit c) (i + 1)
    | c ->
        let i =
          if c = '/' || c = '*' then
            min n (skip (fun c -> is_digit c || c = '.') (i + 1) + 1)
          else i
        in
        let letter = skip is_digit i in
        if letter < n && is_alpha s.[letter] then skip is_digit (letter + 1)
        else i
  in
  let rec go i acc =
    match String.index_from_opt s i '$' with
    | Some d when d + 1 < n -> (
        let i = d + 1 in
        let form =
          match s.[i] with
          | 'l' | 'L' | 'g' | 'G' -> form_end (i + 1) false
          | _ -> None
        in
        match form with
        | Some e -> go e acc
        | None ->
            let e = max i (token i) in
            let t =
              String.sub s i (e - i)
              |> String.to_seq
              |> Seq.filter (fun c -> c <> ' ')
              |> String.of_seq
            in
            go e (if t = "" then acc else t :: acc))
    | _ -> List.sort compare acc
  in
  if n = 0 then [] else go 0 []

(* Did a hotfix change what this cell's template reads? The hotfix text is in the client's
   language, so only the values are compared. *)
let text_is_stale (t : Table.t) id col text =
  match Hashtbl.find_opt t.hotfix_text (id, col) with
  | Some h -> template_values h <> template_values text
  | None -> false

(* English text the client does not provide (curation/text.tsv: table, ID, column, English text,
   source): rows that exist only through hotfixes carry the client's locale (deDE), so their
   *_lang columns are empty; and a hotfix can change the template of a row the export has, so the
   English text reads values the spell no longer carries. A line for a cell with text no hotfix
   changed is an error, so stale lines surface when an export catches up, and so is a line that
   reads other values than the hotfix it stands for. *)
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
                if r.(ci) <> "" && not (text_is_stale t id col r.(ci)) then
                  failwith
                    (sprintf
                       "curation/text.tsv:%d: %s %d %s already has text %S; \
                        delete the line"
                       line name id col r.(ci));
                if text_is_stale t id col text then
                  failwith
                    (sprintf
                       "curation/text.tsv:%d: %s %d %s reads other values than \
                        the hotfix: %S"
                       line name id col
                       (Hashtbl.find t.hotfix_text (id, col)));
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
