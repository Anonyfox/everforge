open Basics

let todo f = Todo.todo ("Evaluate." ^ f ^ " (rung 7.2)")

let cast (_ : Player.Sheet.t) (_ : Schema.spell) ~target:(_ : Target.t) :
    Outcome.t =
  todo "cast"

let best_rank sheet (a : Catalog.Ability.t) ~target ~by =
  Catalog.Ability.ranks_at a ~level:sheet.Player.Sheet.character.level
  |> List.fold_left
       (fun best (r : Catalog.Ability.rank) ->
         let o = cast sheet (Catalog.Spell.get r.spell) ~target in
         match best with
         | Some (_, bo) when Float.compare (by bo) (by o) >= 0 -> best
         | _ -> Some (r, o))
       None

let stat_weights (_ : Player.Sheet.t) (_ : Player.Sheet.t -> float)
    (_ : Stat.item list) : (Stat.item * float) list =
  todo "stat_weights"

let time_to_oom (_ : Player.Sheet.t) (_ : Outcome.t)
    ~casting_fraction:(_ : float) : float option =
  todo "time_to_oom"
