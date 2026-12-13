(* xoshiro128** (Blackman & Vigna). State: four 32-bit words. *)

type t = { mutable a : int; mutable b : int; mutable c : int; mutable d : int }

let mask = 0xffffffff
let rotl x k = (x lsl k) lor (x lsr (32 - k)) land mask

(* 32-bit multiply that wraps identically on both targets. *)
let mul32 a b =
  let lo = a land 0xffff * b in
  let hi = (a lsr 16) * b land 0xffff in
  (lo + (hi lsl 16)) land mask

let bits32 s =
  let result = mul32 (rotl (mul32 s.b 5) 7) 9 in
  let t = (s.b lsl 9) land mask in
  s.c <- s.c lxor s.a;
  s.d <- s.d lxor s.b;
  s.b <- s.b lxor s.c;
  s.a <- s.a lxor s.d;
  s.c <- s.c lxor t;
  s.d <- rotl s.d 11;
  result

(* splitmix32 to spread a small seed over the state. *)
let make seed =
  let z = ref (seed land mask) in
  let next () =
    z := (!z + 0x9e3779b9) land mask;
    let x = !z in
    let x = mul32 (x lxor (x lsr 16)) 0x85ebca6b in
    let x = mul32 (x lxor (x lsr 13)) 0xc2b2ae35 in
    x lxor (x lsr 16)
  in
  let a = next () in
  let b = next () in
  let c = next () in
  let d = next () in
  { a; b; c; d = (if a lor b lor c lor d = 0 then 1 else d) }

let copy s = { a = s.a; b = s.b; c = s.c; d = s.d }
let float s = float_of_int ((bits32 s land mask) lsr 8) /. 16777216.
let chance s p = float s < p
let range s lo hi = lo +. ((hi -. lo) *. float s)
(* Parity: test/fixtures/rng.json (native) is checked in js/test/rng.test.mjs. Kept for reference: the first words for seeds 0, 1 and 2^31-1 must be
   identical natively and in Node. On JS, [land mask] with mask = -1 keeps signed values;
   [lsr] must compile to [>>>]. Verify mul32 against Math.imul. *)
