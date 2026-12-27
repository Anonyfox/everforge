(** Rendering a spell's tooltip. Three modes:

    - [formula]: readable formulas, no character needed ("causes 18 +
      (min(character level, 5) − 1) × 0.2 + spell power × 0.429 Fire damage");
    - [values]: the numbers for a character context, as the client prints them
      (["14 to 22"] for a roll, durations with units, talents applied); fails,
      naming every missing input, instead of guessing;
    - [segments]: the same as structured pieces, so a UI can style numbers and
      link spells.

    {2 What a token reads}

    [$s1] is effect 1's value at the context's level (base points, variance and
    level growth; [Mechanics.Effect.base_amount]) plus attack power and, for
    spells that are not purely physical, spell power times the client's
    coefficients, on damage, heal, leech, absorb and damage-shield effects; low
    heal ranks keep less ([Rules.Spell_scaling]). Coefficients Blizzard
    announced for the server come from [Curated.Correction]. [$m1]/[$M1] are the
    ends of the roll, [$o1] the tick times the ticks in the duration. A strike's
    flat weapon damage is scaled by its weapon percent (wowsims/forever
    EV-0101).

    Talents in [context.talents] give a talent spell's value at its rank, count
    as known and active for conditions, and modify the spells they name, as the
    in-game tooltip shows (Improved Fire Ward raises Fire Ward's reflect
    chance); a template that reads one of the talent's effects itself applies
    that effect once. A talent not taken adds nothing to a sum
    ([1+$18182m1/100]); a text about the talent's own value needs its rank.
    Active auras modify spells the same way.

    An effect number past the end of a spell with a single effect means that
    effect ([$a2] on Piercing Howl), unless the text already reads the same
    quantity by its own number.

    {2 How numbers print}

    A roll prints "lo to hi", each end rounded to the nearest, ties to even. A
    bare token prints its size, an expression keeps signs (Benediction's "$m1%"
    holds -2 and reads 2%). Values print at most two decimals; formulas keep
    six. Durations get units ("30 sec", "5 min", "1 hour"); one without an end
    reads "until canceled". Rendering does no I/O; every rule is checked in
    [test/tooltip_test.ml] against Forever's own tooltips and the Rust core's
    renderer. *)

open Basics

type context = {
  level : int;
  spell_power : float;
  healing_power : float;  (** Bonus healing, [$bh]. *)
  attack_power : float;
  ranged_attack_power : float;
  spirit : float;
  base_mana : int option;
      (** The class's base mana, for costs in percent of it ([$c]);
          [Curated.Base_stats.base_mana]. *)
  home : string option;  (** Where the character's hearthstone is set ([$z]). *)
  combo_points : int;
  stacks : int;  (** [$N]. *)
  female : bool;  (** [$gmale:female;]. *)
  known_spells : Id.Spell.t list;  (** [$?s123]. *)
  active_auras : Id.Spell.t list;  (** [$?a123]. *)
  talents : (Id.Talent_node.t * int) list;
      (** Talent ranks: the values of a talent's spell ([$11094s1]) and [$?s]
          conditions on talents read them. *)
  overrides : (string * float) list;
      (** Values the server computes, by name: description variables
          ([frostdamage], [mult]) and globals: [mws] the main-hand weapon's
          speed in seconds, [mcrit] the melee crit chance in percent. A
          [Player.Sheet] fills in both. *)
}

val context : ?level:int -> unit -> context
(** Level 60, no stats, no known spells. *)

type text = Description | Aura_description

type segment =
  | Plain of string
  | Number of { value : float; text : string }
  | Spell_link of Id.Spell.t  (** [$@spellname123]; prints the name. *)

type missing = { var : string; why : string }

val formula : ?text:text -> Schema.spell -> string
(** Never fails: what has no value prints as a name ("character level", "spell
    power", a variable's name). A roll prints its midpoint, and the text ends
    with "Actual amount varies.". *)

val values :
  ?text:text -> context -> Schema.spell -> (string, missing list) result

val segments :
  ?text:text -> context -> Schema.spell -> (segment list, missing list) result

val format_number : float -> string
(** Formula-mode numbers: up to six decimals, trailing zeros dropped ([139.5],
    [2.482759], [15]). *)
