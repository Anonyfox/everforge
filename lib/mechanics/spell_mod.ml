(** Spell modifiers: the client's generic mechanism behind most talents, set
    bonuses and buffs. An aura [SPELL_AURA_ADD_FLAT_MODIFIER] (107) or
    [ADD_PCT_MODIFIER] (108) names an operation ([EffectMiscValue_0], a
    SpellModOp) and a spell family mask ([EffectSpellClassMask]); every spell of
    that family gets the change. Replaces the per-ability "*Talents" structs of
    the Rust core with one data-driven rule. *)

type op =
  | Damage  (** 0 *)
  | Duration  (** 1 *)
  | Threat  (** 2 *)
  | Effect1  (** 3: first effect's value *)
  | Charges  (** 4 *)
  | Range  (** 5 *)
  | Radius  (** 6 *)
  | Crit_chance  (** 7 *)
  | All_effects  (** 8 *)
  | Not_lose_casting_time  (** 9: pushback *)
  | Casting_time  (** 10 *)
  | Cooldown  (** 11 *)
  | Effect2  (** 12 *)
  | Cost  (** 14 *)
  | Crit_damage_bonus  (** 15 *)
  | Resist_miss_chance  (** 16 *)
  | Jump_targets  (** 17 *)
  | Chance_of_success  (** 18 *)
  | Activation_time  (** 19 *)
  | Damage_multiplier  (** 20 *)
  | Global_cooldown  (** 21 *)
  | Dot  (** 22: periodic damage *)
  | Effect3  (** 23 *)
  | Bonus_multiplier  (** 24: spell power coefficient *)
  | Proc_per_minute  (** 26 *)
  | Value_multiplier  (** 27 *)
  | Resist_dispel_chance  (** 28 *)
  | Crit_damage_bonus_2  (** 29 *)
  | Other of int

let op_of_client = function
  | 0 -> Damage
  | 1 -> Duration
  | 2 -> Threat
  | 3 -> Effect1
  | 4 -> Charges
  | 5 -> Range
  | 6 -> Radius
  | 7 -> Crit_chance
  | 8 -> All_effects
  | 9 -> Not_lose_casting_time
  | 10 -> Casting_time
  | 11 -> Cooldown
  | 12 -> Effect2
  | 14 -> Cost
  | 15 -> Crit_damage_bonus
  | 16 -> Resist_miss_chance
  | 17 -> Jump_targets
  | 18 -> Chance_of_success
  | 19 -> Activation_time
  | 20 -> Damage_multiplier
  | 21 -> Global_cooldown
  | 22 -> Dot
  | 23 -> Effect3
  | 24 -> Bonus_multiplier
  | 26 -> Proc_per_minute
  | 27 -> Value_multiplier
  | 28 -> Resist_dispel_chance
  | 29 -> Crit_damage_bonus_2
  | n -> Other n
(* TODO(rung 4.1): confirm the enum against this build's talents (Improved Healing Wave must
   decode to Casting_time, Tidal Mastery to Crit_chance) before relying on the tail values. *)

let op_equal a b =
  match (a, b) with
  | Other x, Other y -> Int.equal x y
  | Other _, _ | _, Other _ -> false
  | _ -> a == b

type kind = Flat | Percent

type t = {
  op : op;
  kind : kind;
  value : float;
      (** Flat: client units (ms for times). Percent: +10 means +10%. *)
  set : int;  (** SpellClassSet of the spells it affects. *)
  mask : int array;
  source : Basics.Id.Spell.t;
      (** The aura spell (talent rank, buff, set bonus). *)
}

let of_effect ~(set : int) ~(source : Basics.Id.Spell.t)
    (e : Basics.Schema.spell_effect) =
  match e.aura with
  | 107 | 108 ->
      Some
        {
          op = op_of_client (fst e.misc);
          kind = (if e.aura = 107 then Flat else Percent);
          value = e.base_points;
          set;
          mask = e.class_mask;
          source;
        }
  | _ -> None

let applies m (s : Basics.Schema.spell) =
  Catalog.Spell.family_matches s ~set:m.set ~mask:m.mask

(** All modifiers active on a character, indexed for O(1) lookup per spell and
    op. Built once per character sheet; [apply] is the hot path of every
    evaluation. *)
module Table = struct
  type mod_ = t
  type t = mod_ list (* TODO(rung 4.1): index by op, then by mask bit. *)

  let empty : t = []
  let add (m : mod_) (t : t) : t = m :: t
  let of_list (l : mod_ list) : t = l

  (** [apply t spell op base] = (base + Σflat) × Π(1 + pct/100), the client's
      order. *)
  let apply (t : t) (s : Basics.Schema.spell) (op : op) (base : float) =
    let flat = ref 0. and pct = ref 1. in
    List.iter
      (fun m ->
        if op_equal m.op op && applies m s then
          match m.kind with
          | Flat -> flat := !flat +. m.value
          | Percent -> pct := !pct *. (1. +. (m.value /. 100.)))
      t;
    (base +. !flat) *. !pct
end
