(** Resource pools: maximum, peace/combat regeneration and the client's display
    divisor. *)

type t = Basics.Schema.power_type

let all = Data.Power_types_data.all
let find p = List.find_opt (fun (t : t) -> Basics.Power.equal t.power p) all
