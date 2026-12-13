(** Per-level base values: base health and base mana come from the client's own
    game tables ([basehp], [basemp]); the five base attributes are server data
    the client does not ship ([curation/base-attributes.tsv]).

    The attributes are measured from Forever's character profiles at levels 10
    to 60 (Blizzard's Profile API, 11,009 characters, 2026-12-13;
    [scripts/base-attributes]): a class row per level plus a race offset, for
    all 56 legal race and class pairs, the Skyborne races and the pairs Forever
    added included. Six classes keep Classic's rows; Hunter and Shaman have new
    ones (the level 60 Dwarf Shaman reads 90, 48, 98, 86, 99, as wowsims/forever
    EV-0181 measured). Below level 10, which the API does not index, the rows
    are Classic's class rows with Forever's race offsets.

    Values are before percentage racials: The Human Spirit and the like apply
    on top (mangoszero's Classic table had the 1.12 5% racials baked into Human
    Spirit and Gnome Intellect). *)

open Basics

type t = {
  health : int;  (** Base health before Stamina. *)
  mana : int;  (** Base mana before Intellect; 0 for classes without mana. *)
  attributes : int array option;
      (** Strength, Agility, Stamina, Intellect, Spirit, before percentage
          racials; [None] only for a race and class pair the game does not
          allow. *)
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

(** Where a level's attributes come from: measured from Forever's profiles at
    10 and above, Classic's class rows below. *)
let attributes_source ~level =
  if level >= 10 then
    Provenance.Measured
      {
        date = "2026-12-13";
        note =
          "Blizzard Profile API base attributes of 11,009 Forever characters \
           (scripts/base-attributes), class row plus race offset";
      }
  else
    Provenance.Historical_estimate
      {
        source =
          "Classic class row (mangoszero player_levelstats) with Forever's race \
           offset; the Profile API indexes no character below level 10";
      }

(** Experience to reach the next level, from the client's [xp] game table
    (column Total); 0 at the level cap. *)
let experience_to_next ~level =
  let t = Data.Game_tables_data.xp_total in
  if level >= 1 && level < 60 && level < Array.length t then
    int_of_float t.(level)
  else 0
