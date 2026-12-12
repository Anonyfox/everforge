(** Blizzard's numeric IDs, one type per client table.

    Every ID is the client's own number (a [Spell.ID] is a [Spell_id.t], an
    [Item.ID] an [Item_id.t]), so values can be looked up in any other WoW tool.
    The single-constructor types are unboxed: natively they are plain ints, and
    in JavaScript plain numbers. Mixing them up is a type error. *)

module type S = sig
  type t

  val v : int -> t
  (** [v 331] is the ID 331. No validation: use the catalog's [find] to check
      existence. *)

  val to_int : t -> int
  val equal : t -> t -> bool
  val compare : t -> t -> int
  val hash : t -> int
  val to_string : t -> string
end

module Ops (X : sig
  type t

  val to_int : t -> int
end) =
struct
  let equal a b = Int.equal (X.to_int a) (X.to_int b)
  let compare a b = Int.compare (X.to_int a) (X.to_int b)
  let hash a = X.to_int a
  let to_string a = string_of_int (X.to_int a)
end

(* One block per table. Kept explicit (no functor-generated abstract types) so generated data
   modules can build values with the constructor at zero cost. *)

module Spell = struct
  type t = Spell of int [@@unboxed]

  let v i = Spell i
  let to_int (Spell i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Item = struct
  type t = Item of int [@@unboxed]

  let v i = Item i
  let to_int (Item i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Class = struct
  type t = Class of int [@@unboxed]

  let v i = Class i
  let to_int (Class i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Race = struct
  type t = Race of int [@@unboxed]

  let v i = Race i
  let to_int (Race i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Faction = struct
  type t = Faction of int [@@unboxed]

  let v i = Faction i
  let to_int (Faction i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Skill_line = struct
  type t = Skill_line of int [@@unboxed]

  let v i = Skill_line i
  let to_int (Skill_line i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Talent_tree = struct
  (** [TraitTree.ID]. *)
  type t = Talent_tree of int [@@unboxed]

  let v i = Talent_tree i
  let to_int (Talent_tree i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Talent_node = struct
  (** [TraitNode.ID]. *)
  type t = Talent_node of int [@@unboxed]

  let v i = Talent_node i
  let to_int (Talent_node i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Item_set = struct
  type t = Item_set of int [@@unboxed]

  let v i = Item_set i
  let to_int (Item_set i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Enchant = struct
  (** [SpellItemEnchantment.ID]. *)
  type t = Enchant of int [@@unboxed]

  let v i = Enchant i
  let to_int (Enchant i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module File_data = struct
  (** A client file (texture, model). Icons are FileDataIDs. *)
  type t = File_data of int [@@unboxed]

  let v i = File_data i
  let to_int (File_data i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end

module Creature_family = struct
  type t = Creature_family of int [@@unboxed]

  let v i = Creature_family i
  let to_int (Creature_family i) = i

  include Ops (struct
    type nonrec t = t

    let to_int = to_int
  end)
end
