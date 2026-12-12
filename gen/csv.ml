(* RFC 4180 reader for wago.tools DB2 exports: comma separated, double-quote quoting with ""
   escapes, CRLF or LF records, and quoted fields that may span lines. *)

let parse (s : string) : string array list =
  let n = String.length s in
  let rows = ref [] and row = ref [] and field = Buffer.create 64 in
  let end_field () =
    row := Buffer.contents field :: !row;
    Buffer.clear field
  in
  let end_row () =
    end_field ();
    rows := Array.of_list (List.rev !row) :: !rows;
    row := []
  in
  let rec plain i =
    if i >= n then (if Buffer.length field > 0 || !row <> [] then end_row ())
    else
      match s.[i] with
      | ',' ->
          end_field ();
          plain (i + 1)
      | '\n' ->
          end_row ();
          plain (i + 1)
      | '\r' -> plain (i + 1)
      | '"' when Buffer.length field = 0 -> quoted (i + 1)
      | c ->
          Buffer.add_char field c;
          plain (i + 1)
  and quoted i =
    if i >= n then failwith "csv: unterminated quoted field"
    else
      match s.[i] with
      | '"' when i + 1 < n && s.[i + 1] = '"' ->
          Buffer.add_char field '"';
          quoted (i + 2)
      | '"' -> plain (i + 1)
      | c ->
          Buffer.add_char field c;
          quoted (i + 1)
  in
  plain 0;
  List.rev !rows
