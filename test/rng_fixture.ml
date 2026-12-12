(* Writes the parity fixture: dune exec test/rng_fixture.exe > test/fixtures/rng.json *)
let () =
  let seeds = [ 0; 1; 42; 2147483647 ] in
  print_string "{";
  List.iteri
    (fun i seed ->
      let r = Everforge.Rng.make seed in
      let words =
        List.init 2000 (fun _ ->
            string_of_int (Everforge.Rng.bits32 r land 0xffffffff))
      in
      Printf.printf "%s\"%d\":[%s]"
        (if i > 0 then "," else "")
        seed (String.concat "," words))
    seeds;
  print_endline "}"
