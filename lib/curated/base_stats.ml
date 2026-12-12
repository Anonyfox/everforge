(** Per-level base values: base health and base mana come from the client's own
    game tables ([basehp], [basemp]); the five base attributes are server data
    the client does not ship, so they come from the mangoszero Classic tables
    ([curation/base-attributes.tsv]) as a historical estimate until measured in
    Forever. The Skyborne races have no attribute table yet, nor do the race and
    class pairs Forever added (Dwarf Shaman and others): the one exception is the
    level 60 Dwarf Shaman, measured from a Forever character sheet log
    (wowsims/forever EV-0181: 90, 48, 98, 86, 99). Deriving the others as
    class base plus racial offset misses that measurement by up to 3 points, so
    they stay unknown ([None]) until measured. *)

open Basics

type t = {
  health : int;  (** Base health before Stamina. *)
  mana : int;  (** Base mana before Intellect; 0 for classes without mana. *)
  attributes : int array option;
      (** Strength, Agility, Stamina, Intellect, Spirit; [None] where no source
          has them (the Skyborne races). *)
}

let level_ok level = level >= 1 && level <= 60

let base_mana ~class_ ~level =
  let c = Id.Class.to_int class_ in
  if level_ok level && c < Array.length Data.Game_tables_data.basemp then
    let row = Data.Game_tables_data.basemp.(c) in
    if level < Array.length row then row.(level) else 0
  else 0

let base_health ~class_ ~level =
  let c = Id.Class.to_int class_ in
  if level_ok level && c < Array.length Data.Game_tables_data.basehp then
    let row = Data.Game_tables_data.basehp.(c) in
    if level < Array.length row then row.(level) else 0
  else 0

let attributes ~class_ ~race ~level =
  let c = Id.Class.to_int class_ and r = Id.Race.to_int race in
  Array.find_map
    (fun (r', c', l, a) ->
      if r = r' && c = c' && l = level then Some (Array.copy a) else None)
    Data.Base_attributes_data.rows

let get ~class_ ~race ~level =
  {
    health = base_health ~class_ ~level;
    mana = base_mana ~class_ ~level;
    attributes = attributes ~class_ ~race ~level;
  }

(** Integer mana of a cost given as a percent of base mana: the client truncates
    (anonyfox.com base_mana.rs, checked against tooltips). *)
let mana_cost ~class_ ~level ~percent =
  int_of_float (Float.of_int (base_mana ~class_ ~level) *. percent /. 100.)

let health_source =
  Provenance.Client { build = "1.60.1.71346 gametables/basehp.txt" }

let mana_source =
  Provenance.Client { build = "1.60.1.71346 gametables/basemp.txt" }

let attributes_source =
  Provenance.Historical_estimate
    {
      source =
        "mangoszero player_levelstats (Classic 1.12), \
         curation/base-attributes.tsv";
    }

(** Experience to reach the next level, from the client's [xp] game table
    (column Total); 0 at the level cap. *)
let experience_to_next ~level =
  let t = Data.Game_tables_data.xp_total in
  if level >= 1 && level < 60 && level < Array.length t then
    int_of_float t.(level)
  else 0
