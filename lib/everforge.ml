(** Everforge: World of Warcraft: Forever as a library.

    Game data under Blizzard's own IDs (classes, races, every rank of every
    player spell, talents, the items, sets and enchants that matter, icons with
    links to the originals), the game's formulas, tooltip rendering and the
    character sheet. Pure: no I/O, no global state, no network. Native OCaml
    first; the same code runs in Node and browsers through one Melange-built
    bundle.

    {[
    open Everforge

    (* A level 60 Troll Shaman: 5 points in Tidal Focus, Hammerbone in both hands. *)
    let talents = Talents.of_string "7...05" |> Result.get_ok

    let gear =
      Loadout.(equip empty Main_hand (Id.Item.v 270018)) |> Result.get_ok

    let sheet =
      Character.make ~class_:Class.shaman ~race:Race.troll ~level:60 ~talents
        ~gear ()
      |> Sheet.of_character

    (* Healing Wave's highest rank at 60, as this Shaman's tooltip reads. *)
    let text =
      let hw =
        Ability.by_slug ~class_:Class.shaman "healing-wave" |> Option.get
      in
      let rank = Ability.highest_rank hw ~level:60 |> Option.get in
      Sheet.tooltip sheet (Ability.spell rank)
    (* Ok "Heals a friendly target for 1508 to 1722." *)
    ]}

    The same program runs as [examples/quickstart.ml].

    Layers, bottom to top: {!Id} and the basic enums; the {b catalog} (client
    records); {b mechanics} (decoded opcodes and spell modifiers); {!Rules}
    (formulas); {!Tooltip}; the {b player} (talents, gear, the sheet). Each
    layer only uses the ones below it. Simulations are built on top, by you:
    {!Rng} gives the same random stream natively and in JavaScript. *)

(** {1 Build} *)

module Build = struct
  let product = Data.Build_info.product
  let version = Data.Build_info.version
  let locale = Data.Build_info.locale
end

(** {1 Basics} *)

module Id = Basics.Id
module School = Basics.School
module Power = Basics.Power
module Stat = Basics.Stat
module Provenance = Basics.Provenance
module Schema = Basics.Schema

(** {1 Catalog} *)

module Icon = Catalog.Icon
module Art = Catalog.Art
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
    Legacy perks. *)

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

(** {1 Utilities} *)

module Rng = Rng
(** Deterministic random numbers, identical natively and in JavaScript. *)

(**/**)

(* Self-test vectors for the native/JavaScript parity tests; not API. *)
module Selftest = Selftest
