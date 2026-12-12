(** Damage schools. The client stores them as a bit mask
    ([SpellMisc.SchoolMask]); a spell may belong to several (Frostfire-style)
    schools at once. *)

type t = Physical | Holy | Fire | Nature | Frost | Shadow | Arcane

let all = [ Physical; Holy; Fire; Nature; Frost; Shadow; Arcane ]

let bit = function
  | Physical -> 1
  | Holy -> 2
  | Fire -> 4
  | Nature -> 8
  | Frost -> 16
  | Shadow -> 32
  | Arcane -> 64

let name = function
  | Physical -> "Physical"
  | Holy -> "Holy"
  | Fire -> "Fire"
  | Nature -> "Nature"
  | Frost -> "Frost"
  | Shadow -> "Shadow"
  | Arcane -> "Arcane"

(** A client school mask. *)
module Mask = struct
  type school = t
  type t = int

  let empty = 0
  let of_list l = List.fold_left (fun m s -> m lor bit s) 0 l
  let to_list m = List.filter (fun s -> m land bit s <> 0) all
  let mem s m = m land bit s <> 0
  let is_magic m = m land lnot 1 <> 0
end
