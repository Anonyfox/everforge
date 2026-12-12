(** Float multiplication that rounds on its own, as JavaScript does.

    On arm64, ocamlopt fuses [a *. b +. c] into one multiply-add instruction
    (rounded once), while JavaScript rounds the product and the sum separately.
    The last bit then differs, and a simulation's [roll < chance] can flip
    between native and JS. Every library module opens this module (lib/dune
    [-open]), so each product is materialised first. The barrier is free:
    [Sys.opaque_identity] is a compiler primitive, and the function is inlined.
    PLAN D6; test/fixtures/rules.json checks the result bit for bit. *)

let[@inline always] ( *. ) a b = Sys.opaque_identity (Stdlib.( *. ) a b)
