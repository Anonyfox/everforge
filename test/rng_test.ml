open Everforge
open Check

let () =
  (* Determinism: same seed, same stream. Parity with JS is checked in js/test/rng.test.mjs. *)
  let a = Rng.make 42 and b = Rng.make 42 in
  check "rng deterministic"
    (List.init 1000 (fun _ -> Rng.bits32 a)
    = List.init 1000 (fun _ -> Rng.bits32 b));
  let r = Rng.make 7 in
  let xs = Array.init 100_000 (fun _ -> Rng.float r) in
  let mean = Array.fold_left ( +. ) 0. xs /. 100_000. in
  check "rng uniform mean" (Float.abs (mean -. 0.5) < 0.01);
  check "rng in range" (Array.for_all (fun x -> x >= 0. && x < 1.) xs);
  finish ()
[@@ocaml.warning "-102"]
