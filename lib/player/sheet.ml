open Basics
module A = Rules.Attributes

type t = {
  character : Character.t;
  health : float;
  mana : float;
  primary : float array;
  armor : float;
  resistances : float array;
  attack_power : float;
  ranged_attack_power : float;
  spell_power : float array;
  healing_power : float;
  melee_crit : float;
  ranged_crit : float;
  spell_crit : float array;
  melee_hit : float;
  melee_hit_off : float;
  ranged_hit : float;
  spell_hit : float;
  melee_haste : float;
  spell_haste : float;
  defense : float;
  weapon_skill : float;
  ranged_skill : float;
  dodge : float;
  parry : float;
  block : float;
  shield : bool;
  block_value : float;
  mp5 : float;
  mana_regen_casting : float;
  spirit_mana_per_second : float;
  weapon_main : (float * float * int) option;
  weapon_off : (float * float * int) option;
  weapon_ranged : (float * float * int) option;
  mods : Mechanics.Spell_mod.Table.t;
}

(* {1 Gear totals} What the equipment adds, before any aura: item stats, armor, weapons, and the
   spells it carries (equip effects, enchant equip spells, active set bonuses). *)

type gear = {
  stats : (Stat.item * float) list;
  item_armor : float;
      (** The items' own armor: the base a percent armor aura scales. *)
  shield : bool;
  main : (float * float * int) option;
  off : (float * float * int) option;
  ranged : (float * float * int) option;
  spells : Id.Spell.t list;
  worn : (int * int) list;
      (** Item class and subclass of each item worn, for equip-gated spells. *)
}

let no_gear =
  {
    stats = [];
    item_armor = 0.;
    shield = false;
    main = None;
    off = None;
    ranged = None;
    spells = [];
    worn = [];
  }

(* An enchant's parts: stats, equip spells, weapon damage, and armor, which the server counts as
   the item's base armor (a percent armor talent such as Toughness scales it). *)
let enchant_parts (e : Id.Enchant.t option) =
  match Option.bind e Catalog.Enchant.find with
  | None -> ([], [], 0., 0.)
  | Some (en : Schema.enchant) ->
      List.fold_left
        (fun (st, sp, dmg, armor) (x : Schema.enchant_effect) ->
          let v = float_of_int x.points in
          match x.kind with
          | 5 -> ((Stat.item_of_client x.arg, v) :: st, sp, dmg, armor)
          | 4 -> (
              match List.nth_opt School.all x.arg with
              | Some School.Physical -> (st, sp, dmg, armor +. v)
              | Some s -> ((Stat.Resistance s, v) :: st, sp, dmg, armor)
              | None -> (st, sp, dmg, armor))
          | 3 -> (st, Id.Spell.v x.arg :: sp, dmg, armor)
          | 2 -> (st, sp, dmg +. v, armor)
          | _ -> (st, sp, dmg, armor))
        ([], [], 0., 0.) en.effects

let gear_of (lo : Loadout.t) =
  let set_counts = Hashtbl.create 8 in
  let g =
    List.fold_left
      (fun g (slot, (p : Loadout.piece)) ->
        match Catalog.Item.find p.item with
        | None -> g
        | Some (i : Schema.item) -> (
            (match i.item_set with
            | Some s ->
                Hashtbl.replace set_counts s
                  (1 + Option.value ~default:0 (Hashtbl.find_opt set_counts s))
            | None -> ());
            let st1, sp1, d1, a1 = enchant_parts p.enchant
            and st2, sp2, d2, a2 = enchant_parts p.temporary in
            let caster =
              match Rules.Item_scaling.caster_spell_power i with
              | Some (d, h) ->
                  [ (Stat.Spell_damage, d); (Stat.Spell_healing, h) ]
              | None -> []
            in
            let stats =
              List.map
                (fun (s, v) -> (s, float_of_int v))
                (Rules.Item_scaling.stats i)
              @ caster @ st1 @ st2
            in
            let weapon =
              Option.map
                (fun (lo, hi) -> (lo +. d1 +. d2, hi +. d1 +. d2, i.delay_ms))
                (Rules.Item_scaling.weapon_damage i)
            in
            let g =
              {
                g with
                stats = stats @ g.stats;
                item_armor =
                  g.item_armor
                  +. float_of_int (Rules.Item_scaling.armor i)
                  +. a1 +. a2;
                spells = Catalog.Item.equip_spells i @ sp1 @ sp2 @ g.spells;
                shield = g.shield || (i.class_id = 4 && i.subclass_id = 6);
                worn = (i.class_id, i.subclass_id) :: g.worn;
              }
            in
            match slot with
            | Loadout.Main_hand -> { g with main = weapon }
            | Loadout.Off_hand -> { g with off = weapon }
            | Loadout.Ranged -> { g with ranged = weapon }
            | _ -> g))
      no_gear (Loadout.pieces lo)
  in
  let set_spells =
    Hashtbl.fold
      (fun s n acc ->
        match
          Array.find_opt
            (fun (x : Schema.item_set) -> Id.Item_set.equal x.id s)
            Catalog.Item.sets
        with
        | None -> acc
        | Some x ->
            List.filter_map
              (fun (k, sp) -> if n >= k then Some sp else None)
              x.bonuses
            @ acc)
      set_counts []
  in
  (* Set bonuses are cast without an item, so the same spell from two sets (Vestments of Prophecy
     and a Forever set both give spell 18679, +8 resistances) applies once; equip spells of
     different items stack. *)
  let set_spells = List.sort_uniq Id.Spell.compare set_spells in
  { g with spells = set_spells @ g.spells }

(* {1 Aura accumulation} *)

type acc = {
  flat : float array;  (** Primary flat (total value). *)
  base_pct : float array;  (** Multipliers on the base attributes (aura 80). *)
  total_pct : float array;
      (** Multipliers on the total (aura 137, Kings, racials). *)
  mutable health : float;
  mutable health_pct : float;
  mutable mana : float;
  mutable mana_pct : float;
  mutable armor_flat : float;
  mutable armor_base_pct : float;
  mutable bonus_armor : float;
      (** Items' and enchants' "+N Armor" (the Armor_bonus stat). *)
  mutable bonus_armor_pct : float;
      (** Aura 466: Paladins' Toughness raises bonus armor too. *)
  mutable armor_total_pct : float;
  resist : float array;
  mutable ap : float;
  mutable ap_pct : float;
  mutable rap : float;
  mutable rap_pct : float;
  spell_power : float array;
  mutable healing : float;
  mutable melee_crit : float;
  mutable ranged_crit : float;
  spell_crit : float array;
  mutable melee_hit : float;
  mutable melee_hit_off : float;
      (** Hit with off-hand attacks only (Furious Precision). *)
  mutable melee_hit_only : float;
      (** Hit with melee attacks only (melee hit rating). *)
  mutable ranged_hit_only : float;
      (** Hit with ranged weapons only (scopes' and bows' equip spells). *)
  mutable spell_hit : float;
  mutable melee_haste : float;
  mutable ranged_haste : float;
  mutable spell_haste : float;
  mutable defense : float;
  mutable dodge : float;
  mutable parry : float;
  mutable block : float;
  mutable block_value : float;
  mutable block_value_pct : float;
  mutable mp5 : float;
  mutable casting_regen : float;
  mutable mods : Mechanics.Spell_mod.t list;
  mutable of_stat : (from_stat * int * float) list;
      (** Numbers from a primary stat's final value: what, the stat index, the
          percent. *)
}

and from_stat =
  | Spell_damage of int  (** School mask; aura 174. *)
  | Healing  (** 175 *)
  | Melee_ap  (** 598 *)
  | Ranged_ap  (** 580 *)
  | Armor_of  (** 268 *)

let new_acc () =
  {
    flat = Array.make 5 0.;
    base_pct = Array.make 5 1.;
    total_pct = Array.make 5 1.;
    health = 0.;
    health_pct = 1.;
    mana = 0.;
    mana_pct = 1.;
    armor_flat = 0.;
    armor_base_pct = 1.;
    bonus_armor = 0.;
    bonus_armor_pct = 1.;
    armor_total_pct = 1.;
    resist = Array.make 7 0.;
    ap = 0.;
    ap_pct = 1.;
    rap = 0.;
    rap_pct = 1.;
    spell_power = Array.make 7 0.;
    healing = 0.;
    melee_crit = 0.;
    ranged_crit = 0.;
    spell_crit = Array.make 7 0.;
    melee_hit = 0.;
    melee_hit_off = 0.;
    melee_hit_only = 0.;
    ranged_hit_only = 0.;
    spell_hit = 0.;
    melee_haste = 1.;
    ranged_haste = 1.;
    spell_haste = 1.;
    defense = 0.;
    dodge = 0.;
    parry = 0.;
    block = 0.;
    block_value = 0.;
    block_value_pct = 1.;
    mp5 = 0.;
    casting_regen = 0.;
    mods = [];
    of_stat = [];
  }

let primary_index = function
  | Stat.Strength -> 0
  | Agility -> 1
  | Stamina -> 2
  | Intellect -> 3
  | Spirit -> 4

(* School bit order: 0 physical, 1 holy, 2 fire, 3 nature, 4 frost, 5 shadow, 6 arcane. *)
let school_bits mask f =
  for b = 0 to 6 do
    if mask land (1 lsl b) <> 0 then f b
  done

let school_index (s : School.t) =
  match s with
  | Physical -> 0
  | Holy -> 1
  | Fire -> 2
  | Nature -> 3
  | Frost -> 4
  | Shadow -> 5
  | Arcane -> 6

let rating_percent stat v ~level =
  match Rules.Item_scaling.percent stat (int_of_float v) ~level with
  | Some p -> p
  | None -> v

(* Item stats: flat totals, ratings turned into percent at the character's level. *)
let add_stat a ~level (s : Stat.item) v =
  match s with
  | Primary p -> a.flat.(primary_index p) <- a.flat.(primary_index p) +. v
  | Health -> a.health <- a.health +. v
  | Mana -> a.mana <- a.mana +. v
  | Armor_bonus -> a.bonus_armor <- a.bonus_armor +. v
  | Resistance sc ->
      a.resist.(school_index sc) <- a.resist.(school_index sc) +. v
  | Attack_power ->
      a.ap <- a.ap +. v;
      a.rap <- a.rap +. v
  | Ranged_attack_power -> a.rap <- a.rap +. v
  | Spell_damage ->
      for b = 1 to 6 do
        a.spell_power.(b) <- a.spell_power.(b) +. v
      done
  | Spell_power ->
      (* "Increases damage and healing done by magical spells and effects": both. *)
      for b = 1 to 6 do
        a.spell_power.(b) <- a.spell_power.(b) +. v
      done;
      a.healing <- a.healing +. v
  | Spell_healing -> a.healing <- a.healing +. v
  | Mana_regeneration -> a.mp5 <- a.mp5 +. v
  | Defense_skill -> a.defense <- a.defense +. v
  | Block_value -> a.block_value <- a.block_value +. v
  | Crit_melee -> a.melee_crit <- a.melee_crit +. rating_percent s v ~level
  | Crit_ranged -> a.ranged_crit <- a.ranged_crit +. rating_percent s v ~level
  | Crit_spell ->
      let p = rating_percent s v ~level in
      for b = 1 to 6 do
        a.spell_crit.(b) <- a.spell_crit.(b) +. p
      done
  | Crit ->
      let p = rating_percent s v ~level in
      a.melee_crit <- a.melee_crit +. p;
      a.ranged_crit <- a.ranged_crit +. p;
      for b = 1 to 6 do
        a.spell_crit.(b) <- a.spell_crit.(b) +. p
      done
  | Hit_melee ->
      a.melee_hit_only <- a.melee_hit_only +. rating_percent s v ~level
  | Hit_ranged ->
      a.ranged_hit_only <- a.ranged_hit_only +. rating_percent s v ~level
  | Hit_spell -> a.spell_hit <- a.spell_hit +. rating_percent s v ~level
  | Hit ->
      let p = rating_percent s v ~level in
      a.melee_hit <- a.melee_hit +. p;
      a.spell_hit <- a.spell_hit +. p
  | Dodge -> a.dodge <- a.dodge +. rating_percent s v ~level
  | Parry -> a.parry <- a.parry +. rating_percent s v ~level
  | Block -> a.block <- a.block +. rating_percent s v ~level
  | Haste | Health_regeneration | Spell_penetration | Other _ -> ()

(* The primary stats an aura names: misc -1 every stat; 137 may carry a stat mask in misc 2
   (Strength 1, Agility 2, Stamina 4, Intellect 8, Spirit 16). *)
let stats_of (e : Schema.spell_effect) =
  let m0, m1 = e.misc in
  if m0 = -1 then [ 0; 1; 2; 3; 4 ]
  else if e.aura = 137 && m1 > 0 then
    List.filter (fun i -> m1 land (1 lsl i) <> 0) [ 0; 1; 2; 3; 4 ]
  else if m0 >= 0 && m0 <= 4 then [ m0 ]
  else []

(* One aura effect at value [v]. Codes are the client's SPELL_AURA numbers (Mechanics.Aura).
   [weapon_only]: the spell needs a weapon worn, so its crit is for attacks with it, not spells. *)
let add_aura ?(weapon_only = false) ?(off_hand = false) ?(ranged = false) a
    (e : Schema.spell_effect) v =
  let m0, _ = e.misc and pct = 1. +. (v /. 100.) in
  match e.aura with
  | 29 -> List.iter (fun i -> a.flat.(i) <- a.flat.(i) +. v) (stats_of e)
  | 80 ->
      List.iter (fun i -> a.base_pct.(i) <- a.base_pct.(i) *. pct) (stats_of e)
  | 137 ->
      List.iter
        (fun i -> a.total_pct.(i) <- a.total_pct.(i) *. pct)
        (stats_of e)
  | 22 ->
      school_bits m0 (fun b ->
          if b = 0 then a.armor_flat <- a.armor_flat +. v
          else a.resist.(b) <- a.resist.(b) +. v)
  | 83 -> if m0 land 1 <> 0 then a.armor_flat <- a.armor_flat +. v
  | 101 -> if m0 land 1 <> 0 then a.armor_total_pct <- a.armor_total_pct *. pct
  | 142 -> if m0 land 1 <> 0 then a.armor_base_pct <- a.armor_base_pct *. pct
  | 466 -> a.bonus_armor_pct <- a.bonus_armor_pct *. pct
  | 99 -> a.ap <- a.ap +. v
  | 124 -> a.rap <- a.rap +. v
  | 166 -> a.ap_pct <- a.ap_pct *. pct
  | 167 -> a.rap_pct <- a.rap_pct *. pct
  | 13 ->
      school_bits m0 (fun b ->
          if b > 0 then a.spell_power.(b) <- a.spell_power.(b) +. v)
  | 135 -> a.healing <- a.healing +. v
  | 52 when ranged -> a.ranged_crit <- a.ranged_crit +. v
  | 52 ->
      a.melee_crit <- a.melee_crit +. v;
      a.ranged_crit <- a.ranged_crit +. v
  | 57 ->
      for b = 1 to 6 do
        a.spell_crit.(b) <- a.spell_crit.(b) +. v
      done
  | 71 ->
      school_bits m0 (fun b ->
          if b > 0 then a.spell_crit.(b) <- a.spell_crit.(b) +. v)
  | 290 ->
      a.melee_crit <- a.melee_crit +. v;
      a.ranged_crit <- a.ranged_crit +. v;
      ignore weapon_only;
      for b = 1 to 6 do
        a.spell_crit.(b) <- a.spell_crit.(b) +. v
      done
  | 54 when ranged -> a.ranged_hit_only <- a.ranged_hit_only +. v
  | 54 ->
      if off_hand then a.melee_hit_off <- a.melee_hit_off +. v
      else a.melee_hit <- a.melee_hit +. v
  | 55 -> a.spell_hit <- a.spell_hit +. v
  | 49 -> a.dodge <- a.dodge +. v
  | 47 -> a.parry <- a.parry +. v
  | 51 -> a.block <- a.block +. v
  | 30 -> if m0 = 95 then a.defense <- a.defense +. v
  | 34 | 230 -> a.health <- a.health +. v
  | 133 -> a.health_pct <- a.health_pct *. pct
  | 35 -> if m0 = 0 then a.mana <- a.mana +. v
  | 132 -> if m0 = 0 then a.mana_pct <- a.mana_pct *. pct
  (* MOD_MAX_POWER_PCT: Expansive Mind (+5%), the Warlock talent's 5/10/15%; they multiply. *)
  | 178 -> if m0 = 0 then a.mana_pct <- a.mana_pct *. pct
  | 85 -> if m0 = 0 then a.mp5 <- a.mp5 +. v
  | 134 -> a.casting_regen <- a.casting_regen +. v
  | 138 -> a.melee_haste <- a.melee_haste *. pct
  | 140 -> a.ranged_haste <- a.ranged_haste *. pct
  | 65 -> a.spell_haste <- a.spell_haste *. pct
  (* Spell damage and healing from a stat's final value (Holy Guidance-like Paladin talent: 60% of
     Intellect; Spiritual Guidance: of Spirit). 174: school mask, stat; 175: stat. *)
  | 174 -> a.of_stat <- (Spell_damage m0, snd e.misc, v) :: a.of_stat
  | 175 -> a.of_stat <- (Healing, m0, v) :: a.of_stat
  (* Attack power from Intellect (Shamans' Mental Dexterity: melee, 598; Hunters' Careful Aim:
     melee 598 and ranged 580); armor from Intellect (Mages' Arcane Resilience, 268). Forever
     profiles: 310 Hunter and Shaman sheets miss their Intellect in attack power without them. *)
  | 598 -> a.of_stat <- (Melee_ap, m0, v) :: a.of_stat
  | 580 -> a.of_stat <- (Ranged_ap, m0, v) :: a.of_stat
  | 268 -> a.of_stat <- (Armor_of, m0, v) :: a.of_stat
  | 158 -> a.block_value <- a.block_value +. v
  | 150 -> a.block_value_pct <- a.block_value_pct *. pct
  | _ -> ()

let applies_aura (e : Schema.spell_effect) =
  match e.opcode with 6 | 35 | 65 | 143 -> true | _ -> false

(* A spell's auras at the caster's level (buffs, passives, gear spells, set bonuses), [stacks]
   times. *)
(* A spell that needs a shapeshift form or stance counts only in it (Bear Form's passive armor,
   Predatory Strikes in Cat and Bear Form, stance talents). *)
let form_ok ~form (s : Schema.spell) =
  let required = Array.exists (fun w -> w <> 0) s.shapeshift_mask in
  (not required)
  ||
  match form with
  | Some f when f >= 1 && f <= 64 ->
      let w = (f - 1) / 32 and b = (f - 1) mod 32 in
      w < Array.length s.shapeshift_mask
      && s.shapeshift_mask.(w) land (1 lsl b) <> 0
  | _ -> false

(* A spell that needs an item type worn (Hack and Slash's crit with a dagger or fist weapon, Axe
   Specialization) counts only when such an item is worn: [SpellEquippedItems] names the item
   class and a mask of its subclasses. *)
let equip_ok ~worn (s : Schema.spell) =
  match s.equipped with
  | None -> true
  | Some (cls, sub_mask, _) when cls < 0 || sub_mask = 0 -> true
  | Some (cls, sub_mask, _) ->
      List.exists (fun (c, sc) -> c = cls && sub_mask land (1 lsl sc) <> 0) worn

let needs_weapon (s : Schema.spell) =
  match s.equipped with Some (2, m, _) -> m <> 0 | _ -> false

(* A spell whose required inventory types are only off-hand weapons (InventoryType 22, Furious
   Precision) is about off-hand attacks. *)
let off_hand_only (s : Schema.spell) =
  match s.equipped with Some (_, _, inv) -> inv = 1 lsl 22 | None -> false

(* A spell that needs a ranged weapon (bows, guns, thrown, crossbows, wands: "Improves your
   chance to hit with ranged weapons by 1%") is about ranged attacks. *)
let ranged_only (s : Schema.spell) =
  let ranged_mask =
    (1 lsl 2) lor (1 lsl 3) lor (1 lsl 16) lor (1 lsl 18) lor (1 lsl 19)
  in
  match s.equipped with
  | Some (2, m, _) -> m <> 0 && m land lnot ranged_mask = 0
  | _ -> false

(* Effects the server leaves off the sheet although the client lists them (Correction
   rule:sheet_effect_inactive, measured on Forever profiles: Maelstrom Weapon's spell hit). *)
let inactive (s : Schema.spell) (e : Schema.spell_effect) =
  match
    Curated.Correction.find s.id
      (Curated.Correction.Rule "sheet_effect_inactive")
  with
  | Some c ->
      let key = "\"effect\":" ^ string_of_int e.index in
      let n = String.length key and p = c.params in
      let rec go i =
        i + n <= String.length p
        && (String.equal (String.sub p i n) key || go (i + 1))
      in
      go 0
  | None -> false

let rec add_spell a ~level ~form ?worn ?stacks ?scale ?mods id =
  match Catalog.Spell.find id with
  | Some s -> add_spell_record a ~level ~form ?worn ?stacks ?scale ?mods s
  | None -> ()

and add_spell_record a ~level ~form ?(worn = []) ?(stacks = 1) ?(scale = 1.)
    ?mods (s : Schema.spell) =
  match s with
  | s when not (form_ok ~form s && equip_ok ~worn s) -> ()
  | s ->
      let weapon_only = needs_weapon s in
      Array.iter
        (fun (e : Schema.spell_effect) ->
          if applies_aura e && not (inactive s e) then begin
            let amt = Mechanics.Effect.base_amount s e ~level ~combo_points:0 in
            let v = (amt.min +. amt.max) /. 2. in
            (* A buff of the character's own class takes its talents' effect modifiers (Elemental
               Weapons on Rockbiter Weapon's attack power): the talents' modifiers name only their
               class's spell family, so another class's buff is left alone. *)
            let v =
              match mods with
              | None -> v
              | Some t ->
                  let module M = Mechanics.Spell_mod in
                  let op =
                    match e.index with
                    | 0 -> Some M.Effect1
                    | 1 -> Some M.Effect2
                    | 2 -> Some M.Effect3
                    | 3 -> Some M.Effect4
                    | 4 -> Some M.Effect5
                    | _ -> None
                  in
                  let v =
                    match op with
                    | Some op -> M.Table.apply t s op v
                    | None -> v
                  in
                  M.Table.apply t s M.All_effects v
            in
            add_aura ~weapon_only ~off_hand:(off_hand_only s)
              ~ranged:(ranged_only s) a e
              (scale *. float_of_int stacks *. v)
          end)
        s.effects;
      a.mods <- Mechanics.Spell_mod.of_spell s @ a.mods

(* A talent's spell counts while it is passive; an active one (Holy Shield, Mana Tide Totem) is a
   spell the character casts, not a standing bonus. *)
let add_talent a ~form ~worn (n : Catalog.Talent.node) rank =
  match Catalog.Spell.find n.spell with
  | Some (s : Schema.spell) when not (form_ok ~form s && equip_ok ~worn s) -> ()
  | Some (s : Schema.spell) when not (Catalog.Spell.is_passive s) -> ()
  | None -> ()
  | Some (s : Schema.spell) ->
      Array.iter
        (fun (e : Schema.spell_effect) ->
          if applies_aura e && not (inactive s e) then
            match Catalog.Talent.effect_value n ~effect_index:e.index ~rank with
            | Some v ->
                add_aura ~weapon_only:(needs_weapon s)
                  ~off_hand:(off_hand_only s) ~ranged:(ranged_only s) a e v
            | None -> ())
        s.effects;
      a.mods <- Mechanics.Spell_mod.of_talent n ~rank @ a.mods

(* Passives a talent grants (Hack and Slash's crit with a dagger) carry the top rank's value; the
   talent's rank scales them (rank 2 of 5: 2 of 5 percent, as Forever profiles show). *)
let talent_grants (n : Catalog.Talent.node) =
  List.filter
    (fun id ->
      match Catalog.Spell.find id with
      | Some s -> Catalog.Spell.is_passive s
      | None -> false)
    (Catalog.Talent.grants n)

(* {1 The fold} *)

(* Parry: the Parry passive (Warriors, Paladins, Hunters, Rogues), or for Shamans the talent
   Spirit Weapons (16268): Forever profiles show parry on every Shaman with it and on none without. *)
let parry_spells = [ Id.Spell.v 3127; Id.Spell.v 16268 ]
let block_spell = Id.Spell.v 107

let compute (c : Character.t) (g : gear) =
  let level = c.level and class_ = c.class_ in
  let a = new_acc () in
  List.iter (fun (s, v) -> add_stat a ~level s v) (g.stats @ c.extra);
  let known = Character.known_spells c in
  (* Each known spell resolved once. *)
  let known_records = List.filter_map Catalog.Spell.find known in
  let taken = Talents.nodes c.talents in
  let talent_spells =
    let a =
      Array.of_list
        (List.map Id.Spell.to_int
           (Talents.rank_spells c.talents
           @ List.concat_map (fun (n, _) -> talent_grants n) taken))
    in
    Array.stable_sort Int.compare a;
    a
  in
  let is_talent_spell id =
    let k = Id.Spell.to_int id in
    let rec go lo hi =
      lo <= hi
      &&
      let mid = (lo + hi) lsr 1 in
      let m = talent_spells.(mid) in
      Int.equal m k || if m < k then go (mid + 1) hi else go lo (mid - 1)
    in
    go 0 (Array.length talent_spells - 1)
  in
  let form = c.form in
  (* Stance and form passives: the stance applies them server-side, and the client links them only
     by name ("Berserker Stance" and its +3% crit "Berserker Stance Passive", "Bear Form" and
     "Bear Form (Passive)"). Such a passive counts only in its form. *)
  let forms =
    List.filter_map
      (fun (s : Schema.spell) ->
        Array.find_map
          (fun (e : Schema.spell_effect) ->
            if e.opcode = 6 && e.aura = 36 then Some (s.name, fst e.misc)
            else None)
          s.effects)
      known_records
  in
  let form_of_passive (s : Schema.spell) =
    List.find_map
      (fun (name, f) ->
        if
          (not (String.equal name s.name))
          && String.length s.name > String.length name
          && String.equal (String.sub s.name 0 (String.length name)) name
        then Some f
        else None)
      forms
  in
  (* Passives the character knows (racials, class passives), not the talents: those carry ranks. *)
  List.iter
    (fun (s : Schema.spell) ->
      if Catalog.Spell.is_passive s && not (is_talent_spell s.id) then
        match form_of_passive s with
        | Some f when not (match form with Some f' -> f = f' | None -> false) ->
            ()
        | _ -> add_spell_record a ~level ~form ~worn:g.worn s)
    known_records;
  List.iter
    (fun ((n : Catalog.Talent.node), r) -> add_talent a ~form ~worn:g.worn n r)
    taken;
  List.iter
    (fun ((n : Catalog.Talent.node), r) ->
      let scale = float_of_int r /. float_of_int (max 1 n.max_ranks) in
      List.iter
        (fun id -> add_spell a ~level ~form ~worn:g.worn ~scale id)
        (talent_grants n))
    taken;
  List.iter (fun id -> add_spell a ~level ~form id) g.spells;
  (match c.buffs with
  | [] -> ()
  | buffs ->
      let mods = Mechanics.Spell_mod.Table.of_list a.mods in
      List.iter
        (fun (id, stacks) -> add_spell a ~level ~form ~stacks ~mods id)
        buffs);
  (* Primary: ((base × base %) + flat) × total %, one floor at the end. *)
  let base =
    match Curated.Base_stats.attributes ~class_ ~race:c.race ~level with
    | Some b -> Array.map float_of_int b
    | None -> Array.make 5 0.
  in
  let primary =
    Array.init 5 (fun i ->
        Float.floor
          (((base.(i) *. a.base_pct.(i)) +. a.flat.(i)) *. a.total_pct.(i)))
  in
  let str = primary.(0)
  and agi = primary.(1)
  and sta = primary.(2)
  and int_ = primary.(3)
  and spi = primary.(4) in
  List.iter
    (fun (target, stat, pct) ->
      if stat >= 0 && stat <= 4 then
        let x = primary.(stat) *. pct /. 100. in
        match target with
        | Spell_damage mask ->
            school_bits mask (fun b ->
                if b > 0 then a.spell_power.(b) <- a.spell_power.(b) +. x)
        | Healing -> a.healing <- a.healing +. x
        | Melee_ap -> a.ap <- a.ap +. x
        | Ranged_ap -> a.rap <- a.rap +. x
        | Armor_of -> a.armor_flat <- a.armor_flat +. x)
    a.of_stat;
  let bs = Curated.Base_stats.get ~class_ ~race:c.race ~level in
  let health =
    Mechanics.Effect.round_even
      ((float_of_int bs.health +. A.health_from_stamina sta +. a.health)
      *. a.health_pct)
  in
  let mana =
    if A.uses_mana class_ then
      (* Rounded to nearest, halves to even: Forever profiles (1,715 mana sheets), where a floor
         misses every Gnome and Warlock percent and halves away from zero miss three. *)
      Mechanics.Effect.round_even
        ((float_of_int bs.mana +. A.mana_from_intellect ~class_ int_ +. a.mana)
        *. a.mana_pct)
    else 0.
  in
  (* Item armor with its percent (Toughness) rounds to nearest before agility joins: Forever
     profiles, 61 Paladins with Toughness (a floor misses 33 by one point). *)
  let armor =
    Float.floor
      ((Float.round
          ((g.item_armor *. a.armor_base_pct)
          +. (a.bonus_armor *. a.bonus_armor_pct))
       +. A.armor_from_agility agi +. a.armor_flat)
      *. a.armor_total_pct)
  in
  (* A form's attack power and health come from its passive spell above, so the rules are asked for
     the druid outside any form. *)
  let attack_power =
    Float.floor
      ((A.attack_power_from_level ~class_ ~level
       +. A.melee_attack_power ~class_ ~strength:str ~agility:agi ()
       +. a.ap)
      *. a.ap_pct)
  in
  let ranged_attack_power =
    Float.floor
      ((A.ranged_attack_power_from_level ~class_ ~level
       +. A.ranged_attack_power ~class_ ~agility:agi
       +. a.rap)
      *. a.rap_pct)
  in
  let defense = float_of_int (Character.skill c 95) +. a.defense in
  let defense_bonus =
    (defense -. float_of_int (5 * level)) *. A.defense_per_point
  in
  (* Weapon skill: the trained value of the weapon's skill line. The game's sheet takes 0.04% crit
     per point below the level's maximum and never shows less than none (Forever profiles: 2,186
     of 2,513 sheets differ from the maximum-skill crit by whole points, 0 to 300; casters who
     never swing a weapon show 0%). Forms fight with the level's maximum. *)
  let line slot =
    match Loadout.get c.gear slot with
    | Some p -> Option.bind (Catalog.Item.find p.item) Loadout.skill_of
    | None -> ( match slot with Loadout.Main_hand -> Some 162 | _ -> None)
  in
  let skill_at slot =
    match (c.form, line slot) with
    | Some _, _ -> float_of_int (Character.max_skill c)
    | None, Some l -> float_of_int (Character.skill c l)
    | None, None -> 0.
  in
  let weapon_skill = skill_at Loadout.Main_hand
  and ranged_skill = skill_at Loadout.Ranged in
  let deficit s =
    if s <= 0. then 0.
    else Float.max 0. (float_of_int (Character.max_skill c) -. s)
  in
  let melee_crit =
    Float.max 0.
      (A.base_melee_crit ~class_ ~level
      +. A.melee_crit_from_agility ~class_ ~level agi
      +. a.melee_crit
      -. (0.04 *. deficit weapon_skill))
  in
  let ranged_crit =
    Float.max 0.
      (A.base_melee_crit ~class_ ~level
      +. A.melee_crit_from_agility ~class_ ~level agi
      +. a.ranged_crit
      -. (0.04 *. deficit ranged_skill))
  in
  let spell_crit =
    let from_int =
      A.base_spell_crit ~class_ ~level
      +. Option.value ~default:0.
           (A.spell_crit_from_intellect ~class_ ~level int_)
    in
    Array.mapi (fun b x -> if b = 0 then 0. else from_int +. x) a.spell_crit
  in
  let knows s = List.exists (Id.Spell.equal s) known in
  let dodge =
    A.base_dodge ~class_ ~level
    +. A.dodge_from_agility ~class_ ~level agi
    +. defense_bonus +. a.dodge
  in
  (* Rogues train Parry at 12: Forever profiles show none of 32 Rogues at 10 and 11 parrying,
     nine of eleven at 12. *)
  let parry_trained = not (Id.Class.to_int class_ = 4 && level < 12) in
  let parry =
    if parry_trained && List.exists knows parry_spells then
      5. +. defense_bonus +. a.parry
    else 0.
  in
  (* Block chance as the game's sheet shows it: for every class that may use a shield, whether one
     is worn or not (Forever profiles: every Warrior, Paladin and Shaman, shield or not). Blocking
     itself needs the shield: [shield]. *)
  let block =
    if
      knows block_spell || Loadout.can_use_skill ~class_ ~race:c.race ~level 433
    then 5. +. defense_bonus +. a.block
    else 0.
  in
  let block_value =
    if g.shield then
      Float.floor
        ((A.block_value_from_strength str +. a.block_value) *. a.block_value_pct)
    else 0.
  in
  {
    character = c;
    health;
    mana;
    primary;
    armor;
    resistances = Array.mapi (fun i r -> if i = 0 then armor else r) a.resist;
    attack_power;
    ranged_attack_power;
    spell_power = Array.map Float.floor a.spell_power;
    healing_power = Float.floor a.healing;
    melee_crit = melee_crit /. 100.;
    ranged_crit = ranged_crit /. 100.;
    spell_crit = Array.map (fun x -> x /. 100.) spell_crit;
    melee_hit = (a.melee_hit +. a.melee_hit_only) /. 100.;
    melee_hit_off = (a.melee_hit +. a.melee_hit_only +. a.melee_hit_off) /. 100.;
    ranged_hit = (a.melee_hit +. a.ranged_hit_only) /. 100.;
    spell_hit = a.spell_hit /. 100.;
    melee_haste = a.melee_haste;
    spell_haste = a.spell_haste;
    defense;
    weapon_skill;
    ranged_skill;
    dodge = dodge /. 100.;
    parry = parry /. 100.;
    block = block /. 100.;
    shield = g.shield;
    block_value;
    mp5 = a.mp5;
    mana_regen_casting = a.casting_regen /. 100.;
    spirit_mana_per_second = Rules.Regen.spirit_mana_per_second ~spirit:spi;
    weapon_main = g.main;
    weapon_off = g.off;
    weapon_ranged = g.ranged;
    mods = Mechanics.Spell_mod.Table.of_list a.mods;
  }

let of_character (c : Character.t) =
  let g = gear_of c.gear in
  compute c
    {
      g with
      worn = c.worn @ g.worn;
      shield =
        g.shield
        || List.exists (fun (k, s) -> Int.equal k 4 && Int.equal s 6) c.worn;
    }

let with_extra (s : t) extra =
  of_character { s.character with extra = s.character.extra @ extra }

(* A crit's multiplier: Classic's 2 for melee and ranged and 1.5 for spells and heals, with the
   character's crit damage modifiers (Impale, Ice Shards, Lethality, Ruin) raising the bonus part
   for the spells they name: 1 + (base - 1) x (1 + percent / 100), the server's
   SPELLMOD_CRIT_DAMAGE_BONUS. *)
let crit_multiplier ?spell (s : t) kind =
  let base = match kind with `Melee -> 2.0 | `Spell | `Heal -> 1.5 in
  match spell with
  | None -> base
  | Some sp ->
      let bonus =
        Mechanics.Spell_mod.Table.apply s.mods sp
          Mechanics.Spell_mod.Crit_damage_bonus 100.
      in
      1. +. ((base -. 1.) *. (bonus /. 100.))

(* {1 Tooltips for this character} *)

let school_bits_of mask f =
  for b = 1 to 6 do
    if mask land (1 lsl b) <> 0 then f b
  done

let tooltip_context ?spell (s : t) =
  let c = s.character in
  let spell_power =
    let best = ref 0. in
    (match spell with
    | Some (sp : Schema.spell) ->
        school_bits_of sp.school (fun b ->
            best := Float.max !best s.spell_power.(b))
    | None -> ());
    if Float.equal !best 0. then Array.fold_left Float.max 0. s.spell_power
    else !best
  in
  let known = Character.known_spells c in
  (* The stance or form a character is in is an aura on it (Revenge reads
     Defensive Stance: [$?a71]). *)
  let stance =
    match c.form with
    | None -> []
    | Some f ->
        List.filter
          (fun id ->
            match Catalog.Spell.find id with
            | Some sp ->
                Array.exists
                  (fun (e : Schema.spell_effect) ->
                    e.opcode = 6 && e.aura = 36 && Int.equal (fst e.misc) f)
                  sp.effects
            | None -> false)
          known
  in
  {
    (Tooltip.Render.context ~level:c.level ()) with
    spell_power;
    healing_power = s.healing_power;
    attack_power = s.attack_power;
    ranged_attack_power = s.ranged_attack_power;
    spirit = s.primary.(4);
    base_mana =
      Some (Curated.Base_stats.base_mana ~class_:c.class_ ~level:c.level);
    known_spells = known;
    active_auras = List.map fst c.buffs @ stance;
    overrides =
      ("mcrit", s.melee_crit *. 100.)
      ::
      (match s.weapon_main with
      | Some (_, _, ms) -> [ ("mws", float_of_int ms /. 1000.) ]
      | None -> []);
    talents =
      List.map
        (fun ((n : Catalog.Talent.node), r) -> (n.id, r))
        (Talents.nodes c.talents);
  }

let tooltip ?text (s : t) (spell : Schema.spell) =
  Tooltip.Render.values ?text (tooltip_context ~spell s) spell
