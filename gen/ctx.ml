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

let table ctx name =
  match Hashtbl.find_opt ctx.tables name with
  | Some t -> t
  | None ->
      let t = Table.load ~dir:ctx.dir name in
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
