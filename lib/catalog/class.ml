type t = Basics.Schema.class_

let all = Data.Classes_data.all
let find id = List.find_opt (fun (c : t) -> Basics.Id.Class.equal c.id id) all
let get id = match find id with Some c -> c | None -> raise Not_found
let by_slug s = List.find_opt (fun (c : t) -> c.slug = s) all
let by_token s = List.find_opt (fun (c : t) -> c.token = s) all

let primary_power (c : t) =
  match c.powers with p :: _ -> p | [] -> Basics.Power.Mana

include (
  Data.Classes_data :
    sig
      val warrior : Basics.Id.Class.t
      val paladin : Basics.Id.Class.t
      val hunter : Basics.Id.Class.t
      val rogue : Basics.Id.Class.t
      val priest : Basics.Id.Class.t
      val shaman : Basics.Id.Class.t
      val mage : Basics.Id.Class.t
      val warlock : Basics.Id.Class.t
      val druid : Basics.Id.Class.t
    end)
