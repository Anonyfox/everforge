(** Forever's account-wide Legacy perks (Talented, Permanence, Reagent Economy,
    The Quick and the Dead, ...). They change talent budgets, durations and
    reagent use, so the character model takes them as inputs. Port from
    anonyfox.com [legacy.rs] (rung 2.6). *)

type perk = {
  slug : string;
  name : string;
  spell : Basics.Id.Spell.t option;
  source : Basics.Provenance.t;
}

let all : perk list = []
