(** Facts the client tables do not carry or carry wrongly, each with provenance:
    values from Blizzard's notes, measured behaviour, and Classic-era estimates
    the server may still use. The catalog never edits client records; consumers
    ask for the corrected value here, so the raw truth and the interpretation
    stay separate.

    The facts live in [curation/corrections.tsv], ported in rung 4.5 from the
    Rust core's hand-sourced records after checking each against build 71346
    (reviews in [curation/review/corrections/]). *)

type field =
  | Proc_chance  (** Percent. *)
  | Effect_value of int  (** By effect index, per rank. *)
  | Coefficient of int
  | Cooldown_ms
  | Rule of string
      (** A named mechanic that is not one number; see [params]. *)

type t = {
  spell : Basics.Id.Spell.t;
  field : field;
  values : float array;  (** One per rank or talent point; empty for rules. *)
  params : string;  (** A rule's parameters as JSON; empty for values. *)
  source : Basics.Provenance.t;
  note : string;
  origin : string;
      (** Where the fact was ported from (the Rust file and line), for review.
      *)
}

let field_of_string s =
  match String.index_opt s ':' with
  | None -> (
      match s with
      | "proc_chance" -> Proc_chance
      | "cooldown_ms" -> Cooldown_ms
      | _ -> invalid_arg ("Correction field " ^ s))
  | Some i -> (
      let k = String.sub s 0 i
      and v = String.sub s (i + 1) (String.length s - i - 1) in
      match k with
      | "effect_value" -> Effect_value (int_of_string v)
      | "coefficient" -> Coefficient (int_of_string v)
      | "rule" -> Rule v
      | _ -> invalid_arg ("Correction field " ^ s))

(* Built on first use (Data defers its large tables). *)
let all_ : t list Lazy.t =
  lazy (List.map
    (fun (spell, field, values, params, source, note, origin) ->
      {
        spell = Basics.Id.Spell.v spell;
        field = field_of_string field;
        values;
        params;
        source;
        note;
        origin;
      })
    (Lazy.force Data.Corrections_data.all))

let all () = Lazy.force all_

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
    (all ())

let of_spell spell =
  List.filter (fun c -> Basics.Id.Spell.equal c.spell spell) (all ())

(** The corrected value at a 1-based rank (clamped to the values given). *)
let value spell field ~rank =
  match find spell field with
  | Some c when Array.length c.values > 0 ->
      let i = max 0 (min (rank - 1) (Array.length c.values - 1)) in
      Some (c.values.(i), c.source)
  | _ -> None
