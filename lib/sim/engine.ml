type options = { seed : int; log : bool }

let default = { seed = 1; log = false }

let run ?options:(_ = default) (_ : Scenario.t) (_ : Policy.t) : Report.t =
  Basics.Todo.todo "Engine.run (rung 7.5)"
