(** Everforge: World of Warcraft: Forever as a library.

    Game data under Blizzard's own IDs (classes, races, every rank of every
    player spell, talents, items, sets, enchants, icons with links to the
    originals), the game's formulas, tooltip rendering, an analytic evaluator
    and a deterministic combat engine. Pure: no I/O, no global state, no
    network. Native OCaml first; the same code runs in Node and browsers through
    one Melange-built bundle.

    {[
    open Everforge

    let shaman =
      Character.make ~class_:Class.shaman ~race:Race.troll ~level:60 ()
      |> Sheet.of_character

    let healing_wave = Ability.by_slug "healing-wave" |> Option.get

    let best =
      Evaluate.best_rank shaman healing_wave ~target:(Target.ally ())
        ~by:(fun o ->
          Outcome.per_resource o Power.Mana |> Option.value ~default:0.)
    ]}

    Layers, bottom to top: {!Id} and the basic enums; the {b catalog} (client
    records); {b mechanics} (decoded opcodes and spell modifiers); {!Rules}
    (formulas); {!Tooltip}; the {b player} (talents, gear, the sheet); the
    {b sim} (evaluate, engine). Each layer only uses the ones below it. *)

(** {1 Build} *)

module Build = struct
  let product = Data.Build_info.product
  let version = Data.Build_info.version
  let locale = Data.Build_info.locale
end

exception Not_implemented = Basics.Todo.Not_implemented

(** {1 Basics} *)

module Id = Basics.Id
module School = Basics.School
module Power = Basics.Power
module Stat = Basics.Stat
module Provenance = Basics.Provenance
module Schema = Basics.Schema

(** {1 Catalog} *)

module Icon = Catalog.Icon
module Class = Catalog.Class
module Race = Catalog.Race
module Faction = Catalog.Faction
module Power_type = Catalog.Power_type
module Skill_line = Catalog.Skill_line
module Spell = Catalog.Spell
module Ability = Catalog.Ability
module Talent = Catalog.Talent
module Item = Catalog.Item
module Enchant = Catalog.Enchant
module Creature_family = Catalog.Creature_family

module Curated = Curated
module Correction = Curated.Correction
(** Evidence the client does not carry: availability, corrections, base stats,
    Legacy perks, named encounter spells. *)

(** {1 Mechanics} *)

module Effect = Mechanics.Effect
module Aura = Mechanics.Aura
module Spell_mod = Mechanics.Spell_mod
module Proc = Mechanics.Proc

(** {1 Rules} *)

module Rules = Rules

(** {1 Tooltips} *)

module Tooltip = Tooltip

(** {1 Player} *)

module Talents = Player.Talents
module Loadout = Player.Loadout
module Character = Player.Character
module Sheet = Player.Sheet
module Reference = Player.Reference

(** {1 Simulation} *)

module Rng = Sim.Rng
module Target = Sim.Target
module Outcome = Sim.Outcome
module Evaluate = Sim.Evaluate
module State = Sim.State
module Policy = Sim.Policy
module Scenario = Sim.Scenario
module Report = Sim.Report
module Engine = Sim.Engine
module Monte_carlo = Sim.Monte_carlo
module Pursuit = Sim.Pursuit

module Heap = Sim.Heap
(** The engine's event queue, for custom engines. *)

(* Formula self-test vector for native/JS parity (tests only). *)
module Selftest = Selftest
