(** Many seeded runs of one scenario: mean, deviation and percentiles of any
    report metric. *)

type summary = {
  runs : int;
  mean : float;
  stddev : float;
  p5 : float;
  p50 : float;
  p95 : float;
}

let summarize xs =
  let n = Array.length xs in
  if n = 0 then invalid_arg "Monte_carlo.summarize: no runs";
  let a = Array.copy xs in
  Array.sort Float.compare a;
  let mean = Array.fold_left ( +. ) 0. a /. float_of_int n in
  let var =
    Array.fold_left (fun s x -> s +. ((x -. mean) ** 2.)) 0. a /. float_of_int n
  in
  let p q = a.(min (n - 1) (int_of_float (q *. float_of_int n))) in
  { runs = n; mean; stddev = sqrt var; p5 = p 0.05; p50 = p 0.5; p95 = p 0.95 }

let run ?(runs = 1000) ?(seed = 1) scenario policy ~metric =
  Array.init runs (fun i ->
      metric
        (Engine.run
           ~options:{ Engine.seed = seed + i; log = false }
           scenario policy))
  |> summarize
