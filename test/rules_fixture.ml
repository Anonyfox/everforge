(* Writes the formula parity fixture: dune exec test/rules_fixture.exe > test/fixtures/rules.json *)
let () =
  let v = Everforge.Selftest.rules_vector () in
  print_string "[";
  Array.iteri
    (fun i x -> Printf.printf "%s%.17g" (if i > 0 then "," else "") x)
    v;
  print_endline "]"
