type t = Basics.Schema.race

let all = Data.Races_data.all
let find id = List.find_opt (fun (r : t) -> Basics.Id.Race.equal r.id id) all
let get id = match find id with Some r -> r | None -> raise Not_found
let by_slug s = List.find_opt (fun (r : t) -> r.slug = s) all

let of_faction f =
  List.filter (fun (r : t) -> Basics.Id.Faction.equal r.faction f) all

let classes (_ : t) = Basics.Todo.todo "Race.classes (rung 2.1)"

include (
  Data.Races_data :
    sig
      val human : Basics.Id.Race.t
      val orc : Basics.Id.Race.t
      val dwarf : Basics.Id.Race.t
      val night_elf : Basics.Id.Race.t
      val undead : Basics.Id.Race.t
      val tauren : Basics.Id.Race.t
      val gnome : Basics.Id.Race.t
      val troll : Basics.Id.Race.t
      val high_order_skyborne : Basics.Id.Race.t
      val windshaper_skyborne : Basics.Id.Race.t
    end)
