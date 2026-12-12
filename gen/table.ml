(* One DB2 table from the snapshot, with typed column access by header name. A missing column is
   a hard error: the generator must fail loudly when a build renames a field. *)

type t = {
  name : string;
  columns : (string, int) Hashtbl.t;
  rows : string array array;
}

let read_gz path =
  let ic = Unix.open_process_args_in "gzip" [| "gzip"; "-dc"; path |] in
  let s = In_channel.input_all ic in
  match Unix.close_process_in ic with
  | WEXITED 0 -> s
  | _ -> failwith ("gzip failed on " ^ path)

(* Hotfixes from the installed client (ingest/hotfixes.mjs), overlaid by ID:
   - status 1 (valid): replaces every column except localized text ([*_lang], which the cache
     holds in the client's locale, not English) and pseudo columns ([_Index]); a row the base
     export lacks is added with its localized text left empty;
   - status 2 (record removed): drops the row;
   - status 3 (invalidated) and 4 (not public): the base row stays.
   Every applied hotfix is counted in [hotfix_log] for the generator's report. *)
let hotfix_log : (string * int * string) list ref = ref []

let overlay ~dir name header rows =
  let path =
    Filename.concat (Filename.concat dir "hotfixes") (name ^ ".csv.gz")
  in
  if not (Sys.file_exists path) then rows
  else
    match Csv.parse (read_gz path) with
    | [] -> rows
    | hheader :: hrows -> (
        let hidx = Hashtbl.create 64 in
        Array.iteri (fun i c -> Hashtbl.replace hidx c i) hheader;
        let col c = Hashtbl.find hidx c in
        let id_col = Array.find_index (String.equal "ID") header in
        match id_col with
        | None -> rows
        | Some id_i ->
            let by_id = Hashtbl.create (Array.length rows) in
            Array.iteri (fun i r -> Hashtbl.replace by_id r.(id_i) i) rows;
            let rows = Array.map Array.copy rows in
            let removed = Hashtbl.create 64 and added = ref [] in
            let localized c =
              let n = String.length c in
              n > 5 && String.sub c (n - 5) 5 = "_lang"
            in
            List.iter
              (fun (h : string array) ->
                let id = h.(col "ID") and status = h.(col "HotfixStatus") in
                match status with
                | "1" -> (
                    let take r =
                      Array.iteri
                        (fun i c ->
                          if (not (localized c)) && c.[0] <> '_' then
                            r.(i) <- h.(col c))
                        header
                    in
                    match Hashtbl.find_opt by_id id with
                    | Some i ->
                        take rows.(i);
                        hotfix_log :=
                          (name, int_of_string id, "changed") :: !hotfix_log
                    | None ->
                        let r = Array.make (Array.length header) "" in
                        take r;
                        added := r :: !added;
                        hotfix_log :=
                          (name, int_of_string id, "added") :: !hotfix_log)
                | "2" ->
                    Hashtbl.replace removed id ();
                    hotfix_log :=
                      (name, int_of_string id, "removed") :: !hotfix_log
                | _ -> ())
              hrows;
            Array.append
              (Array.of_list
                 (List.filter
                    (fun r -> not (Hashtbl.mem removed r.(id_i)))
                    (Array.to_list rows)))
              (Array.of_list (List.rev !added)))

let load ~dir name =
  match Csv.parse (read_gz (Filename.concat dir (name ^ ".csv.gz"))) with
  | [] -> failwith ("empty table " ^ name)
  | header :: rows ->
      let columns = Hashtbl.create (Array.length header) in
      Array.iteri (fun i c -> Hashtbl.replace columns c i) header;
      { name; columns; rows = overlay ~dir name header (Array.of_list rows) }

let col t c =
  match Hashtbl.find_opt t.columns c with
  | Some i -> i
  | None -> failwith (Printf.sprintf "%s: no column %s" t.name c)

let has t c = Hashtbl.mem t.columns c

let str t c =
  let i = col t c in
  fun (r : string array) -> if i < Array.length r then r.(i) else ""

let int t c =
  let f = str t c in
  fun r -> match f r with "" -> 0 | s -> int_of_string s

let float t c =
  let f = str t c in
  fun r -> match f r with "" -> 0. | s -> float_of_string s

(* Rows keyed by an integer column; later rows win, matching how the client resolves duplicates. *)
let index t c =
  let key = int t c and h = Hashtbl.create (Array.length t.rows) in
  Array.iter (fun r -> Hashtbl.replace h (key r) r) t.rows;
  h

let group t c =
  let key = int t c and h = Hashtbl.create (Array.length t.rows) in
  Array.iter
    (fun r ->
      Hashtbl.replace h (key r)
        (r :: Option.value ~default:[] (Hashtbl.find_opt h (key r))))
    t.rows;
  Hashtbl.filter_map_inplace (fun _ l -> Some (List.rev l)) h;
  h
