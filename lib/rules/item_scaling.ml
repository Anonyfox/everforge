open Basics

let todo f = Todo.todo ("Item_scaling." ^ f ^ " (rung 3.9)")
let stats (_ : Schema.item) : (Stat.item * int) list = todo "stats"
let armor (_ : Schema.item) : int = todo "armor"

let weapon_damage (_ : Schema.item) : (float * float) option =
  todo "weapon_damage"

let weapon_dps (i : Schema.item) =
  match weapon_damage i with
  | Some (lo, hi) when i.delay_ms > 0 ->
      Some ((lo +. hi) /. 2. /. (float_of_int i.delay_ms /. 1000.))
  | _ -> None
