(** A binary min-heap of timed events, the engine's clock. Ties break by
    insertion order, so runs are reproducible. Allocation-free after warm-up. *)

type 'a t = {
  mutable times : int array;
  mutable seqs : int array;
  mutable items : 'a option array;
  mutable size : int;
  mutable seq : int;
}

let create () =
  {
    times = Array.make 64 0;
    seqs = Array.make 64 0;
    items = Array.make 64 None;
    size = 0;
    seq = 0;
  }

let is_empty h = h.size = 0

let less h i j =
  h.times.(i) < h.times.(j)
  || (h.times.(i) = h.times.(j) && h.seqs.(i) < h.seqs.(j))

let swap h i j =
  let t = h.times.(i) and s = h.seqs.(i) and x = h.items.(i) in
  h.times.(i) <- h.times.(j);
  h.seqs.(i) <- h.seqs.(j);
  h.items.(i) <- h.items.(j);
  h.times.(j) <- t;
  h.seqs.(j) <- s;
  h.items.(j) <- x

let grow h =
  let n = 2 * Array.length h.times in
  let extend a z =
    Array.init n (fun i -> if i < Array.length a then a.(i) else z)
  in
  h.times <- extend h.times 0;
  h.seqs <- extend h.seqs 0;
  h.items <- extend h.items None

let push h time x =
  if h.size = Array.length h.times then grow h;
  let i = h.size in
  h.times.(i) <- time;
  h.seqs.(i) <- h.seq;
  h.items.(i) <- Some x;
  h.seq <- h.seq + 1;
  h.size <- h.size + 1;
  let rec up i =
    if i > 0 then
      let p = (i - 1) / 2 in
      if less h i p then (
        swap h i p;
        up p)
  in
  up i

let pop h =
  if h.size = 0 then None
  else
    let t = h.times.(0) and x = h.items.(0) in
    h.size <- h.size - 1;
    swap h 0 h.size;
    h.items.(h.size) <- None;
    let rec down i =
      let l = (2 * i) + 1 and r = (2 * i) + 2 in
      let m = if l < h.size && less h l i then l else i in
      let m = if r < h.size && less h r m then r else m in
      if m <> i then (
        swap h i m;
        down m)
    in
    down 0;
    Option.map (fun x -> (t, x)) x
