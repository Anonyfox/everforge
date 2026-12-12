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
  let h = Heap.create () in
  List.iter
    (fun (t, x) -> Heap.push h t x)
    [ (30, "c"); (10, "a"); (20, "b"); (10, "a2") ];
  let order = List.init 4 (fun _ -> snd (Option.get (Heap.pop h))) in
  check "heap order with stable ties" (order = [ "a"; "a2"; "b"; "c" ]);
  check "expected crit"
    (Float.equal
       (Rules.Combat_table.expected_crit_multiplier ~crit_chance:0.2
          ~crit_multiplier:1.5)
       1.1);
  check "stubs fail loudly"
    (match
       Evaluate.time_to_oom (Obj.magic 0) (Obj.magic 0) ~casting_fraction:1.
     with
    | _ -> false
    | exception Not_implemented _ -> true);
  finish ()
[@@ocaml.warning "-102"]
