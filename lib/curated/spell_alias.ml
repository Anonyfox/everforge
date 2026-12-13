(** Tooltip references to spells the client no longer ships, resolved to the
    spell that now carries the value.

    Build 71346's templates name 22 spells the client does not have (55
    references). Only these three reach text a Forever player reads. The rest
    sit in helper spells and superseded copies whose own text the game never
    shows (the player versions of Prayer of Mending, Mind Sear and Starfall
    carry complete templates), and in Season of Discovery engraving text. Those
    render as missing, which [test/tooltip_test.ml] pins by reason.

    An alias never edits a client record: the renderer reads the alias target
    only where the client's own reference cannot resolve. *)

open Basics

type t = {
  missing : Id.Spell.t;  (** The spell the template names. *)
  target : Id.Spell.t;  (** The spell that carries the value now. *)
  source : Provenance.t;
}

let v missing target build =
  {
    missing = Id.Spell.v missing;
    target = Id.Spell.v target;
    source = Provenance.Client { build };
  }

let all =
  [
    (* Riposte: "disarms the target for $19718d". 14251 applies the Disarm aura
       itself (6,000 ms); Wowhead's Forever tooltip reads "disarms the target
       for 6 sec" and its buff "6 seconds remaining". *)
    v 19718 14251
      "1.60.1.71346: Riposte 14251 applies its Disarm aura itself, duration \
       6000 ms; Wowhead Forever tooltip 2026-12-13 reads 6 sec";
    (* Berserking: "for $26635d". 20554 applies the haste auras itself
       (15,000 ms); Wowhead's Forever tooltip reads "by 10% for 15 sec". *)
    v 26635 20554
      "1.60.1.71346: Berserking 20554 applies its haste auras itself, duration \
       15000 ms; Wowhead Forever tooltip 2026-12-13 reads 15 sec";
    (* Flamestrike rank 1's aura text: "$279985m1 Fire damage every $t3", a
       dropped leading digit of its tick spell 1279985 (21 a tick, the "84 Fire
       damage over 8 sec" of its description). The aura has no icon, so the
       game never shows this text; the alias keeps a reader of it correct. *)
    v 279985 1279985
      "1.60.1.71346: Flamestrike 2121's description reads $1279985m1 for the \
       same tick; 279985 is not a spell";
  ]

let find id =
  List.find_map
    (fun a -> if Id.Spell.equal a.missing id then Some a.target else None)
    all
