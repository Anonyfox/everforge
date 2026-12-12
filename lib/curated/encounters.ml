(** Named enemy spells and debuffs used as worked examples (cures, mitigation,
    interrupts): Toxic Volley, Enervate, Wither, Arugal's Void Bolt, ... The
    spells themselves are client records in the catalog; this module only names
    them and adds what the client lacks (where they are cast, observed tick
    behaviour). Port from anonyfox.com [encounter_*.rs] (rung 2.6). *)

type t = {
  slug : string;
  spell : Basics.Id.Spell.t;
  caster : string;
  where : string;
  source : Basics.Provenance.t;
}

let all : t list = []
