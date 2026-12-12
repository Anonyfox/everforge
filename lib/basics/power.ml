(** Resources ("power types" in the client), keyed by [PowerType.PowerTypeEnum].
    In this build: 0 Mana, 1 Rage, 2 Focus, 3 Energy, 4 Combo Points, 27
    Happiness. *)

type t =
  | Mana
  | Rage
  | Focus
  | Energy
  | Happiness  (** Hunter pets. *)
  | Combo_points
  | Health  (** Costs paid in health, client value -2. *)
  | Other of int

let of_client = function
  | 0 -> Mana
  | 1 -> Rage
  | 2 -> Focus
  | 3 -> Energy
  | 4 -> Combo_points
  | 27 -> Happiness
  | -2 -> Health
  | n -> Other n

let to_client = function
  | Mana -> 0
  | Rage -> 1
  | Focus -> 2
  | Energy -> 3
  | Combo_points -> 4
  | Happiness -> 27
  | Health -> -2
  | Other n -> n

let name = function
  | Mana -> "Mana"
  | Rage -> "Rage"
  | Focus -> "Focus"
  | Energy -> "Energy"
  | Happiness -> "Happiness"
  | Combo_points -> "Combo Points"
  | Health -> "Health"
  | Other n -> "Power " ^ string_of_int n

(** The client stores Rage in tenths: 100 client units are 10 Rage. *)
let display_divisor = function Rage -> 10 | _ -> 1

let equal a b = Int.equal (to_client a) (to_client b)
