(** Rendering a spell's tooltip. Three modes, matching what the site's pages
    needed:

    - [formula]: readable formulas, no character needed ("heals 34 to 44 (+
      85.7% of Spell Power)");
    - [values]: exact numbers for a character context; fails, naming what is
      missing, instead of guessing;
    - [segments]: the same as structured pieces, so a UI can style numbers and
      link spells.

    The parse of each template is cached by spell ID; rendering does no I/O. *)

open Basics

type context = {
  level : int;
  spell_power : float;
  healing_power : float;
  attack_power : float;
  ranged_attack_power : float;
  spirit : float;
  combo_points : int;
  stacks : int;
  female : bool;
  known_spells : Id.Spell.t list;  (** For [$?s123] conditionals. *)
  active_auras : Id.Spell.t list;
  overrides : (string * float) list;
      (** Values the client computes server-side. *)
}

val context : ?level:int -> unit -> context
(** Level 60, no stats, no known spells. *)

type text = Description | Aura_description

type segment =
  | Plain of string
  | Number of { value : float; text : string }
  | Spell_link of Id.Spell.t

type missing = { var : string; why : string }

val formula : ?text:text -> Schema.spell -> string

val values :
  ?text:text -> context -> Schema.spell -> (string, missing list) result

val segments :
  ?text:text -> context -> Schema.spell -> (segment list, missing list) result
