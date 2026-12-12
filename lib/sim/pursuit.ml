(** Movement scenarios: kiting under snares and roots, closing distance,
    escaping, travel routes. Time-stepped geometry only on demand (Earthbind
    kiting, Frost Shock escapes, Cheetah/Travel Form routes from the
    anonyfox.com guides). Rung 7.6. *)

type step = {
  at_ms : int;
  distance : float;
  enemy_speed : float;
  player_speed : float;
}

let kite ~enemy_speed:(_ : float) ~player_speed:(_ : float)
    ~start_distance:(_ : float) ~snares:(_ : (int * int * float) list)
    ~duration_ms:(_ : int) : step list =
  Basics.Todo.todo "Pursuit.kite (rung 7.6)"
