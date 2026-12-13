(* Native benchmarks: one line per workload, median ns per call over warm runs. Workloads are
   added with each rung (PLAN.md "Performance budgets"); budgets.json holds the limits. *)

let time_ns ~runs f =
  let samples =
    Array.init 15 (fun _ ->
        let t0 = Unix.gettimeofday () in
        for _ = 1 to runs do
          ignore (Sys.opaque_identity (f ()))
        done;
        (Unix.gettimeofday () -. t0) *. 1e9 /. float_of_int runs)
  in
  Array.sort Float.compare samples;
  samples.(7)

let workloads =
  let open Everforge in
  [
    ("class.find", fun () -> ignore (Class.find Class.druid));
    ("race.by_slug", fun () -> ignore (Race.by_slug "windshaper-skyborne"));
    ("spell.find", fun () -> ignore (Spell.find (Id.Spell.v 25292)));
    ( "rng.float x1000",
      fun () ->
        let r = Rng.make 1 in
        for _ = 1 to 1000 do
          ignore (Rng.float r)
        done );
  ]

(* Tooltips: the self-test vector renders 2,227 tooltips (formula and values modes over the
   sampled spells and talents); the line is the cost per tooltip. *)
let tooltip_per_render () =
  let n = Array.length (Everforge.Selftest.tooltip_vector ()) in
  let t = time_ns ~runs:1 (fun () -> Everforge.Selftest.tooltip_vector ()) in
  t /. float_of_int n

let () =
  List.iter
    (fun (name, f) ->
      Printf.printf "%-24s %10.1f ns\n" name (time_ns ~runs:10_000 f))
    workloads;
  Printf.printf "%-24s %10.1f ns\n" "tooltip.render" (tooltip_per_render ())
