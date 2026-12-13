(* Writes the sheet parity fixture: dune exec test/sheet_fixture.exe > test/fixtures/sheets-native.json *)
let () =
  let v = Everforge.Selftest.sheet_vector () in
  print_string "[";
  Array.iteri
    (fun i x -> Printf.printf "%s%.17g" (if i > 0 then "," else "") x)
    v;
  print_endline "]"
