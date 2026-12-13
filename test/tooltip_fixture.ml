(* Writes the tooltip parity fixture:
   dune exec test/tooltip_fixture.exe > test/fixtures/tooltips-native.json *)
let esc s =
  let b = Buffer.create (String.length s + 2) in
  Buffer.add_char b '"';
  String.iter
    (function
      | '"' -> Buffer.add_string b "\\\""
      | '\\' -> Buffer.add_string b "\\\\"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | '\t' -> Buffer.add_string b "\\t"
      | c when Char.code c < 0x20 ->
          Buffer.add_string b (Printf.sprintf "\\u%04x" (Char.code c))
      | c -> Buffer.add_char b c)
    s;
  Buffer.add_char b '"';
  Buffer.contents b

let () =
  let v = Everforge.Selftest.tooltip_vector () in
  print_string "[";
  Array.iteri
    (fun i s -> Printf.printf "%s%s" (if i > 0 then ",\n" else "") (esc s))
    v;
  print_endline "]"
