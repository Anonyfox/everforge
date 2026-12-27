(** Spell modifiers: the client's generic mechanism behind most talents, set
    bonuses and buffs. An aura [SPELL_AURA_ADD_FLAT_MODIFIER] (107) or
    [ADD_PCT_MODIFIER] (108) names an operation ([EffectMiscValue_0], a
    SpellModOp) and a spell family mask ([EffectSpellClassMask]); every spell of
    that family gets the change. Replaces the per-ability "*Talents" structs of
    the Rust core with one data-driven rule. *)

type op =
  | Damage_and_healing  (** 0: Piercing Ice, Improved Cone of Cold *)
  | Duration  (** 1: Improved Pummel (flat ms), Improved Slice and Dice (%) *)
  | Threat  (** 2: Shadow Affinity *)
  | Effect1  (** 3: value of effect 1: Improved Power Word: Shield *)
  | Charges  (** 4: Improved Shield Block *)
  | Range  (** 5: Flame Throwing *)
  | Radius  (** 6: Booming Voice *)
  | Crit_chance  (** 7: Critical Mass, Improved Flamestrike *)
  | All_effects
      (** 8: value of every effect: Improved Battle Shout, Improved Charge *)
  | Pushback_resistance  (** 9: Burning Soul *)
  | Cast_time  (** 10: Improved Frostbolt (flat ms), Presence of Mind (-100%) *)
  | Cooldown  (** 11: Improved Fire Blast, Endurance *)
  | Effect2  (** 12: Improved Fire Ward *)
  | Target_resistance  (** 13: unused by shipped talents *)
  | Cost  (** 14: Improved Heroic Strike (flat, tenths of Rage), forms (%) *)
  | Crit_damage_bonus  (** 15: Ice Shards, Lethality *)
  | Hit_chance  (** 16: Arcane Focus, Shadow Focus *)
  | Chain_targets  (** 17: Shared Pain, Shadow Bolt Volley *)
  | Proc_chance  (** 18: Improved Poisons *)
  | Period  (** 19: unused by shipped talents *)
  | Chain_amplitude  (** 20: jump multiplier: Coherence *)
  | Global_cooldown  (** 21: Nature's Grace, Improved Slam *)
  | Periodic_damage_and_healing  (** 22: Piercing Ice, Arcane Power *)
  | Effect3  (** 23: Camouflage, Improved Kidney Shot *)
  | Bonus_coefficient  (** 24: spell power coefficient *)
  | Proc_frequency  (** 26: procs per minute *)
  | Amplitude
      (** 27: effect amplitude: Arcane Shielding (Mana Shield mana per damage)
      *)
  | Dispel_resistance  (** 28: Vile Poisons *)
  | Cost_on_miss  (** 30 *)
  | Doses  (** 31: max stacks of an application *)
  | Effect4  (** 32: Improved Health Funnel *)
  | Effect5  (** 33 *)
  | Chain_jump_distance  (** 35: Shared Pain, Burn *)
  | Max_aura_stacks  (** 37 *)
  | Proc_cooldown  (** 38: Moonkin Form *)
  | Max_targets  (** 40 *)
  | Other of int

(** The client's [SpellModOp] (the modern numbering; checked against the talents
    named on each constructor). *)
let op_of_client = function
  | 0 -> Damage_and_healing
  | 1 -> Duration
  | 2 -> Threat
  | 3 -> Effect1
  | 4 -> Charges
  | 5 -> Range
  | 6 -> Radius
  | 7 -> Crit_chance
  | 8 -> All_effects
  | 9 -> Pushback_resistance
  | 10 -> Cast_time
  | 11 -> Cooldown
  | 12 -> Effect2
  | 13 -> Target_resistance
  | 14 -> Cost
  | 15 -> Crit_damage_bonus
  | 16 -> Hit_chance
  | 17 -> Chain_targets
  | 18 -> Proc_chance
  | 19 -> Period
  | 20 -> Chain_amplitude
  | 21 -> Global_cooldown
  | 22 -> Periodic_damage_and_healing
  | 23 -> Effect3
  | 24 -> Bonus_coefficient
  | 26 -> Proc_frequency
  | 27 -> Amplitude
  | 28 -> Dispel_resistance
  | 30 -> Cost_on_miss
  | 31 -> Doses
  | 32 -> Effect4
  | 33 -> Effect5
  | 35 -> Chain_jump_distance
  | 37 -> Max_aura_stacks
  | 38 -> Proc_cooldown
  | 40 -> Max_targets
  | n -> Other n

let op_code = function
  | Damage_and_healing -> 0
  | Duration -> 1
  | Threat -> 2
  | Effect1 -> 3
  | Charges -> 4
  | Range -> 5
  | Radius -> 6
  | Crit_chance -> 7
  | All_effects -> 8
  | Pushback_resistance -> 9
  | Cast_time -> 10
  | Cooldown -> 11
  | Effect2 -> 12
  | Target_resistance -> 13
  | Cost -> 14
  | Crit_damage_bonus -> 15
  | Hit_chance -> 16
  | Chain_targets -> 17
  | Proc_chance -> 18
  | Period -> 19
  | Chain_amplitude -> 20
  | Global_cooldown -> 21
  | Periodic_damage_and_healing -> 22
  | Effect3 -> 23
  | Bonus_coefficient -> 24
  | Proc_frequency -> 26
  | Amplitude -> 27
  | Dispel_resistance -> 28
  | Cost_on_miss -> 30
  | Doses -> 31
  | Effect4 -> 32
  | Effect5 -> 33
  | Chain_jump_distance -> 35
  | Max_aura_stacks -> 37
  | Proc_cooldown -> 38
  | Max_targets -> 40
  | Other n -> n

let op_equal a b = Int.equal (op_code a) (op_code b)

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

let family_set (s : Basics.Schema.spell) =
  match s.class_options with Some o -> o.set | None -> 0

(** The modifiers a spell's auras carry, at their base points (buffs, set
    bonuses, forms). *)
let of_spell (s : Basics.Schema.spell) =
  Array.to_list s.effects
  |> List.filter_map (of_effect ~set:(family_set s) ~source:s.id)

(** The modifiers a talent carries at a rank: each 107/108 effect of the node's
    spell, valued by [Catalog.Talent.effect_value] (the rank's curve value, else
    the base points). [except] leaves out effects by index: a tooltip whose
    template already applies one. *)
let of_talent ?(except = fun _ -> false) (n : Basics.Schema.talent_node) ~rank =
  match Catalog.Spell.find n.spell with
  | None -> []
  | Some s ->
      Array.to_list s.effects
      |> List.filter_map (fun (e : Basics.Schema.spell_effect) ->
          match of_effect ~set:(family_set s) ~source:s.id e with
          | None -> None
          | Some _ when except e.index -> None
          | Some m -> (
              match
                Catalog.Talent.effect_value n ~effect_index:e.index ~rank
              with
              | Some v -> Some { m with value = v }
              | None -> Some m))

(** All modifiers active on a character, indexed by (op, family set, mask bit):
    [apply] looks up only the bits the spell has (one to three in practice), so
    it costs the same with 5 or 500 modifiers. Built once per character sheet;
    [apply] is the hot path of every evaluation. *)
module Table = struct
  type mod_ = t

  type t = {
    mods : mod_ list;  (** In insertion order, for listing. *)
    index : (int * int * int, mod_ list) Hashtbl.t;
        (** (op code, set, word × 32 + bit) → modifiers with that bit. *)
  }

  let bits (mask : int array) f =
    Array.iteri
      (fun w m ->
        let m = m land 0xFFFFFFFF in
        if m <> 0 then
          for b = 0 to 31 do
            if m land (1 lsl b) <> 0 then f ((w * 32) + b)
          done)
      mask

  let of_list (l : mod_ list) : t =
    let index = Hashtbl.create 64 in
    List.iter
      (fun m ->
        bits m.mask (fun bit ->
            let k = (op_code m.op, m.set, bit) in
            Hashtbl.replace index k
              (m :: Option.value ~default:[] (Hashtbl.find_opt index k))))
      l;
    { mods = l; index }

  let empty = of_list []
  let add (m : mod_) (t : t) : t = of_list (t.mods @ [ m ])
  let to_list t = t.mods

  (** The modifiers of an op that select a spell, each once. *)
  let matching (t : t) (s : Basics.Schema.spell) (op : op) =
    match s.class_options with
    | None -> []
    | Some o ->
        let code = op_code op and found = ref [] in
        bits o.mask (fun bit ->
            match Hashtbl.find_opt t.index (code, o.set, bit) with
            | None -> ()
            | Some ms ->
                List.iter
                  (fun m ->
                    if not (List.memq m !found) then found := m :: !found)
                  ms);
        List.rev !found

  (** [apply t spell op base] = (base + Σ flat) × Π (1 + pct / 100): flat
      modifiers first, percentages multiply, as the server applies them
      (TrinityCore [Player::GetSpellModValues] and [ApplySpellMod]), with its
      two special cases:
      - a flat crit modifier of 100 or more (a guaranteed crit) is used alone;
      - a cast-time modifier of -100% or less (Presence of Mind, Nature's
        Swiftness) skips casts of 10 seconds or more.

      Percent modifiers are skipped when [base + flat] is 0, as the server does.
  *)
  let apply (t : t) (s : Basics.Schema.spell) (op : op) (base : float) =
    let ms = matching t s op in
    let guaranteed =
      match op with
      | Crit_chance ->
          List.exists (fun m -> m.kind = Flat && m.value >= 100.) ms
      | _ -> false
    in
    if guaranteed then base +. 100.
    else
      let flat =
        List.fold_left
          (fun acc m -> if m.kind = Flat then acc +. m.value else acc)
          0. ms
      in
      if Float.equal (base +. flat) 0. then base +. flat
      else
        let pct =
          List.fold_left
            (fun acc m ->
              match m.kind with
              | Flat -> acc
              | Percent ->
                  let instant_skip =
                    (match op with Cast_time -> true | _ -> false)
                    && base >= 10000. && m.value <= -100.
                  in
                  if instant_skip then acc else acc *. (1. +. (m.value /. 100.)))
            1. ms
        in
        (base +. flat) *. pct
end
