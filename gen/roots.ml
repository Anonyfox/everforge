(* Curated roots the generator cannot read from the client: which records are playable in
   Forever. Each list cites its evidence; change only with new evidence. *)

(* The eight original races plus the two Skyborne factions (distinct official race IDs 95 and
   96). Evidence: anonyfox.com forever crate, races.rs, checked against build 1.60.1.70009 and
   the Forever character creation screen (owner, 2026-09). *)
let playable_races = [ 1; 2; 3; 4; 5; 6; 7; 8; 95; 96 ]

let race_slug = function
  | 95 -> "high-order-skyborne"
  | 96 -> "windshaper-skyborne"
  | _ -> ""
