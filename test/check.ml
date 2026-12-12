(* Minimal assertion helpers shared by the native tests. *)
let failures = ref 0

let check name cond =
  if not cond then begin
    incr failures;
    Printf.printf "FAIL %s\n" name
  end

let eq_int name a b =
  check (Printf.sprintf "%s: expected %d, got %d" name b a) (Int.equal a b)

let eq_str name a b =
  check (Printf.sprintf "%s: expected %S, got %S" name b a) (String.equal a b)

let finish () =
  if !failures > 0 then (
    Printf.printf "%d failure(s)\n" !failures;
    exit 1)
