(** Alliance and Horde ([FactionGroup]). *)

type t = Basics.Schema.faction

let all = Data.Factions_data.all
let find id = List.find_opt (fun (f : t) -> Basics.Id.Faction.equal f.id id) all
let alliance = Basics.Id.Faction.v 2
let horde = Basics.Id.Faction.v 3
