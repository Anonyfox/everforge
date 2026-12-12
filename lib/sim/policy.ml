(** What to do next: a function from the fight state to a decision. Policies are
    plain OCaml (or JS) functions, so any rotation, priority list or optimizer
    can drive the engine.

    {[
    let shaman_heal =
      Policy.priority
        [
          Policy.when_
            (fun s -> State.target_health_pct s < 0.5)
            (Id.Spell.v 10396);
          Policy.always (Id.Spell.v 10468);
        ]
    ]} *)

open Basics

type decision =
  | Cast of { spell : Id.Spell.t; on : [ `Self | `Target ] }
  | Wait of int
      (** Do nothing for this many ms (or until an event, whichever is first).
      *)
  | Stop

type t = State.t -> decision
type rule = State.t -> Id.Spell.t option

let always spell : rule = fun _ -> Some spell
let when_ cond spell : rule = fun s -> if cond s then Some spell else None

(** First rule whose spell is ready and affordable; waits for the GCD otherwise.
*)
let priority (_ : rule list) : t = Todo.todo "Policy.priority (rung 7.4)"
