(** What one cast does, in expectation and in shape. Pure data; [Evaluate]
    produces it. *)

type tick = { at_ms : int; amount : float }

type t = {
  spell : Basics.Id.Spell.t;
  cast_ms : int;  (** After haste and modifiers. *)
  gcd_ms : int;
  cooldown_ms : int;
  cost : (Basics.Power.t * float) list;
  hit_chance : float;
  crit_chance : float;
  crit_multiplier : float;
  direct : Mechanics.Effect.amount option;
      (** Per hit before crits, after all modifiers. *)
  periodic : tick list;  (** Expected per tick, schedule from cast end. *)
  expected : float;  (** Direct + periodic, including hit and crit. *)
  threat : float;
  resource_gain : (Basics.Power.t * float) list;
}

let per_second o =
  let t = float_of_int (max o.cast_ms o.gcd_ms) /. 1000. in
  if t <= 0. then o.expected else o.expected /. t

let per_resource o power =
  match List.find_opt (fun (p, _) -> Basics.Power.equal p power) o.cost with
  | Some (_, c) when c > 0. -> Some (o.expected /. c)
  | _ -> None
