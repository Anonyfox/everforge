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

let load ~dir name =
  match Csv.parse (read_gz (Filename.concat dir (name ^ ".csv.gz"))) with
  | [] -> failwith ("empty table " ^ name)
  | header :: rows ->
      let columns = Hashtbl.create (Array.length header) in
      Array.iteri (fun i c -> Hashtbl.replace columns c i) header;
      { name; columns; rows = Array.of_list rows }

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
