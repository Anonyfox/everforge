(** Forever's travel network beyond flight paths: boat routes and the Druids'
    Nighthaven flights. Content the client only partly carries, ported with its
    evidence from anonyfox.com travel.rs. Stops describe connectivity, not
    sailing times or a player's unlocked flight paths. *)

open Basics

type stop =
  | Stormwind
  | Auberdine
  | Menethil
  | Southshore
  | Steamwheedle_port
  | Powderfuse_port

let stop_name = function
  | Stormwind -> "Stormwind"
  | Auberdine -> "Auberdine"
  | Menethil -> "Menethil"
  | Southshore -> "Southshore"
  | Steamwheedle_port -> "Steamwheedle Port"
  | Powderfuse_port -> "Powderfuse Port"

type boat = { stops : stop list; connects : string }

(** Blizzard's Found Photos panel recap (2026-09-13); the three-stop order is
    confirmed by beta travellers. *)
let boats =
  [
    {
      stops = [ Stormwind; Auberdine ];
      connects = "Eastern Kingdoms to Kalimdor";
    };
    {
      stops = [ Menethil; Southshore; Auberdine ];
      connects = "Wetlands, Hillsbrad, Darkshore";
    };
    {
      stops = [ Steamwheedle_port; Powderfuse_port ];
      connects = "Tanaris to Riverglades";
    };
  ]

let boats_source =
  Provenance.Official_notes
    {
      url =
        "https://worldofwarcraft.blizzard.com/en-gb/news/24304071/world-of-warcraft-forever-found-photos-panel-recap";
      date = "2026-09-13";
    }

type druid_flight = {
  faction : Id.Faction.t;
  npc : int;
  npc_name : string;
  taxi_path : int;
  destination : string;
  cost_copper : int;
}

(** The Nighthaven Druid flights: TaxiPath 315 and 316 with zero fare (build
    1.60.1.70291 SEND_TAXI helpers); NPC permissions follow Classic server
    records. *)
let druid_flights =
  [
    {
      faction = Id.Faction.v 2;
      npc = 11800;
      npc_name = "Silva Fil'naveth";
      taxi_path = 315;
      destination = "Rut'theran Village";
      cost_copper = 0;
    };
    {
      faction = Id.Faction.v 3;
      npc = 11798;
      npc_name = "Bunthen Plainswind";
      taxi_path = 316;
      destination = "Thunder Bluff";
      cost_copper = 0;
    };
  ]
