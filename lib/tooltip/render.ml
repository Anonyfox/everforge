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
  known_spells : Id.Spell.t list;
  active_auras : Id.Spell.t list;
  overrides : (string * float) list;
}

let context ?(level = 60) () =
  {
    level;
    spell_power = 0.;
    healing_power = 0.;
    attack_power = 0.;
    ranged_attack_power = 0.;
    spirit = 0.;
    combo_points = 0;
    stacks = 1;
    female = false;
    known_spells = [];
    active_auras = [];
    overrides = [];
  }

type text = Description | Aura_description

type segment =
  | Plain of string
  | Number of { value : float; text : string }
  | Spell_link of Id.Spell.t

type missing = { var : string; why : string }

let todo f = Todo.todo ("Render." ^ f ^ " (rung 5.2)")
let formula ?text:_ (_ : Schema.spell) : string = todo "formula"

let values ?text:_ (_ : context) (_ : Schema.spell) :
    (string, missing list) result =
  todo "values"

let segments ?text:_ (_ : context) (_ : Schema.spell) :
    (segment list, missing list) result =
  todo "segments"
