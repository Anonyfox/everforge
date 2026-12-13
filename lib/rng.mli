(** Deterministic random numbers that produce the same sequence natively and in
    JavaScript: xoshiro128** on 32-bit words kept in the low bits of [int]
    (Melange [int] is 32-bit, native [int] is 63-bit; every operation is masked
    so both agree). Same seed, same fight. *)

type t

val make : int -> t
val copy : t -> t

val bits32 : t -> int
(** Next raw word, 0 .. 2³²−1 natively, the same bits as a signed value in JS.
*)

val float : t -> float
(** Uniform from 0 (inclusive) to 1 (exclusive), 24 bits of precision, identical
    on both targets. *)

val chance : t -> float -> bool
(** [chance r p] is true with probability [p]. *)

val range : t -> float -> float -> float
