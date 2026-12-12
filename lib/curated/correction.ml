(** Facts the client tables do not carry or carry wrongly, each with provenance:
    values from Blizzard's notes, measured behaviour, and Classic-era estimates
    the server may still use. The catalog never edits client records; consumers
    ask for the corrected value here, so the raw truth and the interpretation
    stay separate.

    Examples to port (rung 2.6): Bloodthrill proc chances 4..20% (official notes
    2026-09-24), Deep Wounds 20/40/60% (historical estimate), Sweeping Strikes
    damage model (CMaNGOS). *)

type field =
  | Proc_chance  (** Percent. *)
  | Effect_value of int  (** By effect index, per rank. *)
  | Coefficient of int
  | Cooldown_ms
  | Rule of string  (** A named mechanic that is not a number in any table. *)

type t = {
  spell : Basics.Id.Spell.t;
  field : field;
  values : float array;  (** One per rank or talent point. *)
  source : Basics.Provenance.t;
}

let all : t list = []

let same_field a b =
  match (a, b) with
  | Proc_chance, Proc_chance | Cooldown_ms, Cooldown_ms -> true
  | Effect_value i, Effect_value j | Coefficient i, Coefficient j ->
      Int.equal i j
  | Rule a, Rule b -> String.equal a b
  | _ -> false

let find spell field =
  List.find_opt
    (fun c -> Basics.Id.Spell.equal c.spell spell && same_field c.field field)
    all
