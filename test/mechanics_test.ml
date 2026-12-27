(* Mechanics. The opcode audit runs over every shipped spell; the spot checks pin each
   enum to a spell of this build, so a renumbered client shows up as a named failure. *)

open Everforge
open Check

let spell id = Spell.get (Id.Spell.v id)

(* 4.1 Opcode audit: no unexplained [Other] anywhere in the shipped data. *)
let () =
  let bad = Hashtbl.create 16 in
  let note what code (s : Schema.spell) =
    if not (Hashtbl.mem bad (what, code)) then
      Hashtbl.replace bad (what, code) (Id.Spell.to_int s.id, s.name)
  in
  Spell.iter (fun s ->
      Array.iter
        (fun (e : Schema.spell_effect) ->
          (match Effect.decode e with
          | Effect.Other n when not (List.mem_assoc n Effect.justified_other) ->
              note "effect" n s
          | _ -> ());
          (match Aura.decode e with
          | Aura.Other n
            when e.aura <> 0 && not (List.mem_assoc n Aura.justified_other) ->
              note "aura" n s
          | _ -> ());
          match Spell_mod.of_effect ~set:0 ~source:s.id e with
          | Some { op = Spell_mod.Other n; _ } -> note "spell mod op" n s
          | _ -> ())
        s.effects);
  Hashtbl.iter
    (fun (what, code) (id, name) ->
      check
        (Printf.sprintf "unnamed %s %d (e.g. %s, %d)" what code name id)
        false)
    bad;
  (* Round trip: every named code maps back to itself. *)
  Spell.iter (fun s ->
      Array.iter
        (fun (e : Schema.spell_effect) ->
          eq_int "effect code" (Effect.code (Effect.decode e)) e.opcode;
          if e.aura <> 0 then
            eq_int "aura code" (Aura.code (Aura.decode e)) e.aura)
        s.effects)

let eff id i = Effect.decode (Spell.get (Id.Spell.v id)).effects.(i)

let mod_op id i =
  match
    Spell_mod.of_effect ~set:0 ~source:(Id.Spell.v id) (spell id).effects.(i)
  with
  | Some m -> Some (m.op, m.kind, m.value)
  | None -> None

(* Spot checks: each against a spell of build 71346. *)
let () =
  check "Healing Wave heals" (eff 331 0 = Effect.Heal);
  check "Devotion Aura is party armor"
    (eff 465 0 = Effect.Apply_area_aura_party Aura.Mod_armor);
  check "Inner Fire is armor" (eff 588 0 = Effect.Apply_aura Aura.Mod_armor);
  check "Block Passive is Block" (eff 107 0 = Effect.Block);
  check "Defense is Defense" (eff 204 0 = Effect.Defense);
  check "Mana Burn burns power" (eff 8129 0 = Effect.Power_burn);
  check "Backstab normalised weapon damage"
    (eff 53 2 = Effect.Normalized_weapon_damage
    || eff 53 1 = Effect.Normalized_weapon_damage
    || eff 53 0 = Effect.Normalized_weapon_damage);
  check "Cruelty is weapon crit"
    (eff 12320 0 = Effect.Apply_aura Aura.Mod_weapon_crit_percent);
  check "Improved Healing Wave: cast time -100 ms"
    (mod_op 16182 0 = Some (Spell_mod.Cast_time, Spell_mod.Flat, -100.));
  check "Tidal Focus: cost -5%"
    (mod_op 16179 0 = Some (Spell_mod.Cost, Spell_mod.Percent, -5.));
  check "Booming Voice: radius +50%"
    (mod_op 12321 0 = Some (Spell_mod.Radius, Spell_mod.Percent, 50.));
  check "Critical Mass: crit +2"
    (mod_op 11115 0 = Some (Spell_mod.Crit_chance, Spell_mod.Flat, 2.))

(* 4.2 Effect values: in-game tooltip readings. *)
let () =
  let shown id i ~level ~cp =
    let s = spell id in
    Effect.shown (Effect.base_amount s s.effects.(i) ~level ~combo_points:cp)
  in
  let pair name (a, b) (x, y) =
    check
      (Printf.sprintf "%s: expected %d-%d, got %d-%d" name x y a b)
      (a = x && b = y)
  in
  pair "Lightning Bolt r1 at 1" (shown 403 0 ~level:1 ~cp:0) (15, 17);
  pair "Healing Wave r1 at 1" (shown 331 0 ~level:1 ~cp:0) (34, 44);
  (* Growth 0.7 per level, capped at level 5: +2.8. *)
  pair "Healing Wave r1 at 5" (shown 331 0 ~level:5 ~cp:0) (37, 47);
  pair "Healing Wave r1 at 60 = at 5" (shown 331 0 ~level:60 ~cp:0) (37, 47);
  pair "Eviscerate r1, 1 point" (shown 2098 0 ~level:1 ~cp:1) (7, 11);
  pair "Eviscerate r1, 5 points" (shown 2098 0 ~level:1 ~cp:5) (31, 35);
  (* Below the base level the base level counts: no negative growth. *)
  pair "Healing Touch r6 below its level"
    (shown 6778 0 ~level:20 ~cp:0)
    (shown 6778 0 ~level:32 ~cp:0);
  let crusader l =
    let s = spell 21082 in
    (Effect.base_amount s s.effects.(0) ~level:l ~combo_points:0).min
  in
  check "Seal of the Crusader capped at 12"
    (Float.equal (crusader 12) (crusader 60));
  check "Seal of the Crusader grows 0.7 per level"
    (Float.abs (crusader 12 -. (31. +. (0.7 *. 6.))) < 1e-5)

(* Proc masks this build changed after the Rust core's data (old mask in builds 70009-70338, new
   in 71346; Blood Craze changed in 70291, after the Rust file was written):
   - Water Shield also fires on harmful spells dealt (bit 16);
   - Shield Specialization also on harmful spells taken (bit 17);
   - Blood Craze no longer on bit 4 (melee abilities dealt);
   - Unbridled Wrath now also on melee abilities (bit 4). *)
let proc_mask_changes =
  [
    (408510, (156328, 221864));
    (20150, (680, 131752));
    (16487, (139960, 139944));
    (12322, (4, 20));
  ]

(* Proc chances that changed since: Enrage (15 December 2026) always triggers on critical strikes
   taken; its 30% on other hits is effect 1's value. *)
let proc_chance_changes = [ (12317, (30, 100)) ]

(* 4.3 Procs: the Rust core's 46 proc records (test/fixtures/rust/procs.jsonl) come back from the client data: the same trigger mask, charges
   and chance. Differences must be client changes listed here. *)
let () =
  let ic = open_in "fixtures/rust/procs.jsonl" in
  let lines =
    In_channel.input_all ic |> String.split_on_char '\n'
    |> List.filter (( <> ) "")
  in
  close_in ic;
  let int_field name l =
    let re = Str.regexp ("\"" ^ name ^ "\":\\(-?[0-9]+\\)") in
    match Str.search_forward re l 0 with
    | _ -> Some (int_of_string (Str.matched_group 1 l))
    | exception Not_found -> None
  in
  let str_field name l =
    let re = Str.regexp ("\"" ^ name ^ "\":\"\\([^\"]*\\)\"") in
    match Str.search_forward re l 0 with
    | _ -> Some (Str.matched_group 1 l)
    | exception Not_found -> None
  in
  let checked = ref 0 in
  List.iter
    (fun l ->
      let id = Option.get (int_field "spell" l) in
      let file = Option.value ~default:"?" (str_field "file" l) in
      let mask =
        ignore
          (Str.search_forward
             (Str.regexp "\"mask\":\\[\\([0-9]+\\),\\([0-9]+\\)\\]")
             l 0);
        [|
          int_of_string (Str.matched_group 1 l);
          int_of_string (Str.matched_group 2 l);
        |]
      in
      let charges = Option.get (int_field "charges" l) in
      let kind = str_field "chance" l and percent = int_field "percent" l in
      match Spell.find (Id.Spell.v id) with
      | None -> check (Printf.sprintf "proc %d (%s) not shipped" id file) false
      | Some s -> (
          incr checked;
          match Proc.of_spell s with
          | None -> check (Printf.sprintf "proc %d (%s): no proc" id file) false
          | Some p -> (
              let o = Option.get s.aura_options in
              let client = (o.proc_type_mask.(0), o.proc_type_mask.(1)) in
              let expected =
                match List.assoc_opt id proc_mask_changes with
                | Some (rust, now) ->
                    eq_int
                      (Printf.sprintf "proc %d: Rust has the old mask" id)
                      mask.(0) rust;
                    (now, 0)
                | None -> (mask.(0), mask.(1))
              in
              check
                (Printf.sprintf "proc %d (%s): mask %d,%d vs %d,%d" id file
                   (fst expected) (snd expected) (fst client) (snd client))
                (client = expected);
              eq_int
                (Printf.sprintf "proc %d (%s) charges" id file)
                (Option.value ~default:0 p.charges)
                charges;
              match (kind, percent, p.chance) with
              | Some ("FixedPercent" | "ServerGated"), Some pc, Proc.Percent x
                ->
                  let pc =
                    match List.assoc_opt id proc_chance_changes with
                    | Some (rust, now) ->
                        eq_int
                          (Printf.sprintf "proc %d: Rust has the old chance" id)
                          pc rust;
                        now
                    | None -> pc
                  in
                  check
                    (Printf.sprintf "proc %d (%s) chance %d vs %g" id file pc x)
                    (Float.equal x (Float.of_int pc))
              | ( Some ("FixedPercent" | "ServerGated"),
                  Some pc,
                  Proc.Per_minute x ) ->
                  check
                    (Printf.sprintf "proc %d (%s) chance %d%% vs %g ppm" id file
                       pc x)
                    false
              | _ -> ())))
    lines;
  eq_int "proc records checked" !checked 46;
  (* Decoding: Sweeping Strikes fires on melee swings and melee abilities (mask 20). *)
  check "mask 20"
    (Proc.triggers [| 20; 0 |]
    = [ Proc.Deal_melee_swing; Proc.Deal_melee_ability ]);
  check "bit round trip"
    (List.for_all
       (fun t -> Proc.triggers [| 1 lsl Proc.bit t; 0 |] = [ t ])
       (Array.to_list Proc.by_bit));
  check "ppm per hit"
    (Float.abs
       (Proc.chance_per_hit (Proc.Per_minute 6.) ~weapon_speed_ms:3000 -. 0.3)
    < 1e-12)

(* 4.4 Spell modifiers: the Rust core's 532 talent modifiers (test/fixtures/rust/
   talent-modifiers.jsonl) come back from the client: the effect row is shipped, a spell modifier's op fits Rust's stat, and every ability
   Rust lists is selected by the modifier's family mask (the spell itself, another rank of it, or
   a spell it triggers, which is where totems, traps and imbues do their work). Per-rank values
   are checked against Forever's tooltips below, not against Rust: Rust kept Classic values for
   many reworked talents (Rogue Deflection 1/2/3% where Forever has 2/4/6%). *)
let rust_ops = function
  | "DamageDonePercent" | "HealingDonePercent" ->
      [
        Spell_mod.Damage_and_healing;
        Spell_mod.Periodic_damage_and_healing;
        Spell_mod.All_effects;
        Spell_mod.Effect1;
        Spell_mod.Effect2;
        Spell_mod.Effect3;
      ]
  | "PeriodicDamageDonePercent" | "PeriodicHealingDonePercent" ->
      [ Spell_mod.Periodic_damage_and_healing ]
  | "Cost" | "CostBasisPoints" | "PetSummonManaCostPercent"
  | "TrapManaCostPercent" ->
      [ Spell_mod.Cost ]
  | "CooldownMs" | "CooldownPercent" -> [ Spell_mod.Cooldown ]
  | "CastTimeMs" | "PetSummonCastTimeMs" -> [ Spell_mod.Cast_time ]
  | "CriticalChancePercent" -> [ Spell_mod.Crit_chance ]
  | "CastPushbackResistancePercent" -> [ Spell_mod.Pushback_resistance ]
  | "CriticalDamageBonusPercent" | "SpellCriticalDamageBonusPercent"
  | "MeleeCriticalDamageBonusPercent" ->
      [ Spell_mod.Crit_damage_bonus ]
  | "ThreatGeneratedPercent" | "ThreatReductionPercent" -> [ Spell_mod.Threat ]
  | "RangePercent" | "RangeYards" -> [ Spell_mod.Range ]
  | "RadiusPercent" -> [ Spell_mod.Radius ]
  | "AuraDurationMs" | "AuraDurationPercent" | "ControlDurationMs"
  | "TrapEffectDurationPercent" ->
      [ Spell_mod.Duration ]
  | "SpellHitChancePercent" -> [ Spell_mod.Hit_chance ]
  | "ProcChancePercent" | "RangedAttackSpeedProcChancePercent" ->
      [ Spell_mod.Proc_chance ]
  | "GlobalCooldownPercent" -> [ Spell_mod.Global_cooldown ]
  | _ -> []

(* Rust effects this build no longer ships. Six are gone from SpellEffect (Holy Power, Improved Mind
   Flay twice, Instrument of Law twice, Surefooted); four belong to helper spells nothing in this
   build references any more (Gift of the Earthmother 414673, Malediction 1225177, Thousand Cuts
   1310721, Improved Shifting Power 1322670), so they are outside the closure. *)
let rust_effects_gone =
  [
    (1340809, "Holy Power: effect removed");
    (1214147, "Improved Mind Flay: effect removed");
    (1239748, "Improved Mind Flay: effect removed");
    (1341131, "Instrument of Law: effect removed");
    (1341132, "Instrument of Law: effect removed");
    (1349371, "Surefooted: effect removed");
    (1083991, "Gift of the Earthmother: helper spell 414673 unreferenced");
    (1214195, "Malediction: helper spell 1225177 unreferenced");
    (1340456, "Thousand Cuts: helper spell 1310721 unreferenced");
    (1358554, "Improved Shifting Power: helper spell 1322670 unreferenced");
  ]

(* Rust tied a stat to the wrong effect row: Arcane Instability's crit is effect 3 (aura 290,
   Mod_crit_pct); effect 2, which Rust named, is the periodic-damage modifier. The tooltip's $m2
   shows effect 2, whose value happens to equal the crit bonus. *)
let rust_op_mislabels = [ (692456, "Arcane Instability") ]

(* Spells Rust lists that this build no longer has. *)
let rust_spells_gone = [ (1310707, "removed before 71346") ]

(* Where Rust lists a spell the modifier does not select, and why. Each reason is asserted:
   - [Works_through s]: Rust named the spell the player casts; the modifier selects the spell
     that does the work, which a totem, a trap, an imbue's enchantment or an aura casts and the
     spell data does not link (the test checks that the modifier selects [s]);
   - [Classic_target]: Rust kept a Classic target this build's mask leaves out (checked not
     selected);
   - [Empty_mask]: the client effect has no family mask, so it selects nothing by data; what it
     does is server behaviour, a curated correction. *)
type scope_reason = Works_through of int | Classic_target | Empty_mask

let scope_explained =
  [
    ( (697480, 75),
      Works_through 13165 (* Deadly Aspects: Aspect of the Hawk's proc *) );
    ((696697, 2643), Empty_mask (* Barrage *));
    ((696697, 19434), Empty_mask);
    ((696697, 1510), Empty_mask);
    ((695953, 1499), Works_through 3355 (* Clever Traps: Freezing Trap effect *));
    ((695953, 13809), Works_through 13810 (* Frost Trap aura *));
    ((695954, 13795), Works_through 13797 (* Immolation Trap effect *));
    ((695954, 13813), Works_through 13812 (* Explosive Trap effect *));
    ((695689, 1499), Works_through 3355 (* Survival Tactics *));
    ((695689, 13795), Works_through 13797);
    ((695689, 13809), Works_through 13810);
    ((695689, 13813), Works_through 13812);
    ( (695769, 53),
      Classic_target (* Aggression: Sinister Strike and Eviscerate only *) );
    ( (691061, 703),
      Classic_target (* Opportunity: Ambush and Backstab, not Garrote *) );
    ( (692507, 3599),
      Works_through 3606 (* Call of Flame: the Searing Totem's Attack *) );
    ((692507, 8190), Works_through 8187 (* Magma Totem's pulse *));
    ((692507, 408341), Works_through 408423 (* Fire Nova's damage *));
    ((693747, 8033), Works_through 8034 (* Elemental Fury: Frostbrand Attack *));
    ((693747, 8024), Works_through 8026 (* Flametongue Weapon Proc *));
    ((693747, 3599), Works_through 3606);
    ((693747, 8190), Works_through 8187);
    ((693747, 408341), Works_through 408423);
    ((693304, 2484), Works_through 3600 (* Earth's Grasp: Earthbind *));
    ( (694542, 8017),
      Works_through 10400 (* Elemental Weapons: Rockbiter passive *) );
    ((694543, 8024), Works_through 8026);
    ((694543, 8033), Works_through 8034);
    ((694544, 8232), Works_through 8233 (* Windfury Weapon's attack *));
    ((693591, 8071), Works_through 8072 (* Guardian Totems: Stoneskin *));
    ((693591, 15107), Works_through 15108 (* Windwall *));
    ((693527, 5675), Works_through 5677 (* Restorative Totems: Mana Spring *));
    ((1230113, 5394), Works_through 5672 (* Healing Stream *));
    ( (1050496, 1316697),
      Classic_target (* Improved Drains: Drain Life, not Wrack *) );
    ( (696623, 3110),
      Classic_target (* Improved Imp: this effect is Fire Shield's *) );
  ]

(* A spell, the other ranks of its ability, and what each triggers (four levels deep). *)
let reach (t : Schema.spell) =
  let ranks =
    match Ability.of_spell t.id with
    | Some ((a : Ability.t), _) ->
        List.map Ability.spell (Array.to_list a.family.ranks)
    | None -> [ t ]
  in
  let seen = Hashtbl.create 16 in
  let rec go depth (s : Schema.spell) =
    if not (Hashtbl.mem seen s.id) then begin
      Hashtbl.replace seen s.id s;
      if depth > 0 then
        List.iter
          (fun id -> Option.iter (go (depth - 1)) (Spell.find id))
          (Spell.triggered s)
    end
  in
  List.iter (go 4) (t :: ranks);
  Hashtbl.fold (fun _ s acc -> s :: acc) seen []

let () =
  let ic = open_in "fixtures/rust/talent-modifiers.jsonl" in
  let lines =
    In_channel.input_all ic |> String.split_on_char '\n'
    |> List.filter (( <> ) "")
  in
  close_in ic;
  let field re l =
    match Str.search_forward (Str.regexp re) l 0 with
    | _ -> Some (Str.matched_group 1 l)
    | exception Not_found -> None
  in
  let ints s =
    String.split_on_char ',' s |> List.map String.trim
    |> List.filter (( <> ) "")
    |> List.map int_of_string
  in
  let by_effect = Hashtbl.create 20000 in
  Spell.iter (fun s ->
      Array.iter
        (fun (e : Schema.spell_effect) ->
          Hashtbl.replace by_effect e.effect_id (s, e))
        s.effects);
  List.iter
    (fun l ->
      let eff =
        int_of_string (Option.get (field "\"effect\":\\([0-9]+\\)" l))
      in
      let file = Option.get (field "\"file\":\"\\([^\"]*\\)\"" l) in
      let file = Filename.basename file in
      let stat = Option.get (field "\"stat\":\"\\([^\"]*\\)\"" l) in
      let scope_spells =
        ints
          (Option.value ~default:""
             (field "\"scope_spells\":\\[\\([0-9,]*\\)\\]" l))
      in
      let scope =
        Option.value ~default:"" (field "\"scope\":\"\\([^\"]*\\)\"" l)
      in
      match Hashtbl.find_opt by_effect eff with
      | None ->
          check
            (Printf.sprintf "Rust effect %d (%s) is not shipped" eff file)
            (List.mem_assoc eff rust_effects_gone)
      | Some (s, e) -> (
          match
            Spell_mod.of_effect ~set:(Spell_mod.family_set s) ~source:s.id e
          with
          | None -> ()
          | Some m ->
              (match rust_ops stat with
              | [] -> ()
              | ops ->
                  check
                    (Printf.sprintf "%s effect %d: op %d for Rust %s" file eff
                       (Spell_mod.op_code m.op) stat)
                    (List.exists (Spell_mod.op_equal m.op) ops
                    || List.mem_assoc eff rust_op_mislabels));
              if scope = "Ability" || scope = "ListedAbilities" then
                List.iter
                  (fun sid ->
                    match Spell.find (Id.Spell.v sid) with
                    | None ->
                        check
                          (Printf.sprintf "%s: Rust's spell %d is not shipped"
                             file sid)
                          (List.mem_assoc sid rust_spells_gone)
                    | Some t -> (
                        if not (List.exists (Spell_mod.applies m) (reach t))
                        then
                          match List.assoc_opt (eff, sid) scope_explained with
                          | Some (Works_through w) ->
                              check
                                (Printf.sprintf "%s eff %d selects %d" file eff
                                   w)
                                (Spell_mod.applies m (spell w))
                          | Some Classic_target -> ()
                          | Some Empty_mask ->
                              check
                                (Printf.sprintf "%s eff %d has no mask" file eff)
                                (Array.for_all (Int.equal 0) m.mask)
                          | None ->
                              check
                                (Printf.sprintf
                                   "%s eff %d does not select %d %s" file eff
                                   sid t.name)
                                false))
                  scope_spells))
    lines

(* Curve values a tooltip does not print: the text shows another effect (or a triggered spell's
   value), checked to be the case for each (the other effects of these talents pass). *)
let tooltip_hidden =
  [
    ("warrior", "Last Stand", 0);
    ("paladin", "Illumination", 1);
    ("paladin", "Vindication", 0) (* text shows the debuff's -2 per rank *);
    ("hunter", "Improved Aspect of the Monkey", 1);
    ("shaman", "Elemental Reach", 1);
    ("shaman", "Elemental Reach", 2);
    ("shaman", "Maelstrom Weapon", 1);
    ("mage", "Ice Block", 0);
    ("warlock", "Improved Imp", 2);
    ("warlock", "Fire and Brimstone", 0);
    ("druid", "Improved Starfire", 0);
    ("druid", "Eclipse", 0);
  ]

(* Curves the client defines for an effect index the talent's spell does not have; harmless,
   the server finds no effect to set. *)
let curves_without_effect =
  [
    ("hunter", "Endurance Training", 1);
    ("hunter", "Improved Tracking", 1);
    ("hunter", "Resourcefulness", 2);
    ("paladin", "Redoubt", 1);
    ("priest", "Twin Disciplines", 2);
    ("shaman", "Mental Quickness", 2);
    ("warlock", "Destructive Reach", 1);
    ("warrior", "Dual Wield Specialization", 2);
  ]

(* Talents changed after the 60.tools snapshot (build 71346): what Blizzard's hotfix notes of 15
   December 2026 say, in their numbers
   (https://us.forums.blizzard.com/en/wow/t/2403040). One text per rank. *)
let changed_in_71619 =
  let ranks n f = Array.init n (fun i -> f (i + 1)) in
  [
    ( ("warrior", "Enrage"),
      ranks 5 (fun r ->
          Printf.sprintf
            "30%% chance for %d%% after any damaging attack, 100%% chance for \
             %d%% after a critical strike"
            (2 * r) (5 * r)) );
    ( ("warrior", "Iron Will"),
      ranks 3 (fun r ->
          Printf.sprintf "Fear and Stun duration reduced by %d%%" (5 * r)) );
    ( ("paladin", "Illumination"),
      ranks 5 (fun r ->
          Printf.sprintf "%d%% chance to refund 70%% of the base mana cost"
            (20 * r)) );
    ( ("shaman", "Tidal Focus"),
      ranks 5 (fun r ->
          Printf.sprintf "healing spells cost %d%% less, hit chance %d%%"
            (2 * r) r) );
    ( ("shaman", "Purification"),
      ranks 5 (fun r ->
          Printf.sprintf
            "healing %d%%, Healing Wave and Chain Heal cast time 0.%d sec less"
            (2 * r) r) );
  ]

(* 4.4 Per-rank talent values against Forever's own tooltips (test/fixtures/tooltips/talents.jsonl,
   fetched from 60.tools by scripts/fetch-talent-tooltips.mjs): every talent maps to a node of the
   same class, row, column and rank count, and every curve value of a rank appears in that rank's
   text (as itself, or in tenths of Rage, seconds or percent of a basis-point value). A
   multi-rank talent whose text changes between ranks must have a curve. *)
let () =
  let ic = open_in "fixtures/tooltips/talents.jsonl" in
  let lines =
    In_channel.input_all ic |> String.split_on_char '\n'
    |> List.filter (( <> ) "")
  in
  close_in ic;
  let str re l =
    match Str.search_forward (Str.regexp re) l 0 with
    | _ -> Str.matched_group 1 l
    | exception Not_found -> failwith ("fixture: " ^ re)
  in
  let descriptions l =
    let i = Str.search_forward (Str.regexp_string "\"descriptions\":[") l 0 in
    let body = String.sub l (i + 16) (String.length l - i - 16) in
    let re = Str.regexp "\"\\(\\([^\"\\\\]\\|\\\\.\\)*\\)\"" in
    let rec go pos acc =
      match Str.search_forward re body pos with
      | exception Not_found -> List.rev acc
      | _ -> go (Str.match_end ()) (Str.matched_group 1 body :: acc)
    in
    go 0 []
  in
  let numbers text =
    let re = Str.regexp "[0-9]+\\(\\.[0-9]+\\)?" in
    let rec go pos acc =
      match Str.search_forward re text pos with
      | exception Not_found -> acc
      | _ ->
          go (Str.match_end ())
            (float_of_string (Str.matched_string text) :: acc)
    in
    go 0 []
  in
  let shown v ns =
    let v = Float.abs v in
    List.exists
      (fun n ->
        List.exists
          (fun u -> Float.abs ((v /. u) -. n) < 0.051)
          [ 1.; 5.; 10.; 100.; 1000.; 60000. ])
      ns
  in
  let mapped = ref 0 and values = ref 0 and missing = ref [] in
  List.iter
    (fun l ->
      let cls = str "\"class\":\"\\([a-z]+\\)\"" l in
      let name = str "\"name\":\"\\([^\"]*\\)\"" l in
      let row = int_of_string (str "\"row\":\\([0-9]+\\)" l) in
      let col = int_of_string (str "\"column\":\\([0-9]+\\)" l) in
      let ranks = int_of_string (str "\"max_ranks\":\\([0-9]+\\)" l) in
      let ranks, texts =
        match List.assoc_opt (cls, name) changed_in_71619 with
        | Some texts -> (Array.length texts, texts)
        | None -> (ranks, Array.of_list (descriptions l))
      in
      let c =
        match Class.by_slug cls with
        | Some c -> c
        | None -> failwith ("no class " ^ cls)
      in
      match
        List.find_opt
          (fun (n : Talent.node) ->
            n.row = row && n.column = col && String.equal n.name name)
          (Talent.of_class c.id)
      with
      | None ->
          missing := Printf.sprintf "%s %s (%d,%d)" cls name row col :: !missing
      | Some n ->
          incr mapped;
          eq_int (Printf.sprintf "%s %s ranks" cls name) n.max_ranks ranks;
          eq_int
            (Printf.sprintf "%s %s texts" cls name)
            (Array.length texts) ranks;
          List.iter
            (fun (p : Schema.talent_points) ->
              Array.iteri
                (fun r _ ->
                  if r < Array.length texts then begin
                    incr values;
                    match
                      Talent.effect_value n ~effect_index:p.effect_index
                        ~rank:(r + 1)
                    with
                    | None ->
                        check
                          (Printf.sprintf "%s %s: curve for missing effect %d"
                             cls name p.effect_index)
                          (List.mem
                             (cls, name, p.effect_index)
                             curves_without_effect)
                    | Some v ->
                        check
                          (Printf.sprintf
                             "%s %s rank %d effect %d: %g not in %S" cls name
                             (r + 1) p.effect_index v texts.(r))
                          (shown v (numbers texts.(r))
                          || List.mem (cls, name, p.effect_index) tooltip_hidden
                          )
                  end)
                p.by_rank)
            n.rank_points;
          if ranks > 1 && List.is_empty n.rank_points then
            if Array.exists (fun t -> not (String.equal t texts.(0))) texts then
              check
                (Printf.sprintf "%s %s: text changes by rank without a curve"
                   cls name)
                false)
    lines;
  Printf.printf "talent exam: %d talents mapped, %d curve values checked\n"
    !mapped !values;
  List.iter (fun m -> check ("talent not mapped: " ^ m) false) !missing;
  eq_int "talents mapped" !mapped 467

(* 4.4 The modifier table: the index gives the naive scan's answer for every talent at its top
   rank, every spell and every op it carries; and the classic cases come out right. *)
let () =
  let mods =
    Array.to_list (Talent.nodes ())
    |> List.concat_map (fun (n : Talent.node) ->
        Spell_mod.of_talent n ~rank:n.max_ranks)
  in
  let table = Spell_mod.Table.of_list mods in
  let ops =
    List.sort_uniq compare
      (List.map (fun (m : Spell_mod.t) -> Spell_mod.op_code m.op) mods)
  in
  let compared = ref 0 in
  Spell.iter (fun s ->
      List.iter
        (fun code ->
          let op = Spell_mod.op_of_client code in
          let naive =
            List.filter
              (fun (m : Spell_mod.t) ->
                Spell_mod.op_equal m.op op && Spell_mod.applies m s)
              mods
          in
          let indexed = Spell_mod.Table.matching table s op in
          incr compared;
          if
            not
              (List.length naive = List.length indexed
              && List.for_all (fun m -> List.memq m indexed) naive)
          then
            check
              (Printf.sprintf "table vs scan: %s op %d (%d vs %d)" s.name code
                 (List.length indexed) (List.length naive))
              false)
        ops);
  check "table compared many" (!compared > 100_000);
  let node path = Option.get (Talent.by_path path) in
  let ihw = node "shaman/restoration/improved-healing-wave" in
  let t5 = Spell_mod.Table.of_list (Spell_mod.of_talent ihw ~rank:5) in
  let hw = spell 10396 in
  check "Improved Healing Wave 5/5: Healing Wave 3.0 s -> 2.5 s"
    (Float.equal (Spell_mod.Table.apply t5 hw Spell_mod.Cast_time 3000.) 2500.);
  let t1 = Spell_mod.Table.of_list (Spell_mod.of_talent ihw ~rank:1) in
  check "Improved Healing Wave 1/5: 2.9 s"
    (Float.equal (Spell_mod.Table.apply t1 hw Spell_mod.Cast_time 3000.) 2900.);
  check "Improved Healing Wave leaves Lightning Bolt alone"
    (Float.equal
       (Spell_mod.Table.apply t5 (spell 403) Spell_mod.Cast_time 1500.)
       1500.);
  let pom = Spell_mod.Table.of_list (Spell_mod.of_spell (spell 12043)) in
  check "Presence of Mind: Pyroblast instant"
    (Float.equal
       (Spell_mod.Table.apply pom (spell 11366) Spell_mod.Cast_time 6000.)
       0.);
  check "Presence of Mind skips casts of 10 s or more"
    (Float.equal
       (Spell_mod.Table.apply pom (spell 11366) Spell_mod.Cast_time 10000.)
       10000.)

(* 4.5 Corrections: the facts ported from the Rust core after review (curation/corrections.tsv,
   built by scripts/port-corrections.mjs from curation/review/corrections/). *)
let () =
  let all = Correction.all () in
  eq_int "corrections" (List.length all) 243;
  (* Blizzard, 2026-10-15: Grace of Air stacks with Windfury and Flametongue Totem again; those
     two still exclude each other. *)
  let excludes id =
    Correction.of_spell (Id.Spell.v id)
    |> List.filter_map (fun (c : Correction.t) ->
        match c.field with
        | Correction.Rule "non_stacking_with" -> Some c.params
        | _ -> None)
  in
  check "Windfury Totem excludes Flametongue only"
    (List.equal String.equal (excludes 8512) [ {|{"spells":[8227]}|} ]);
  check "Grace of Air excludes nothing" (List.is_empty (excludes 8835));
  List.iter
    (fun (c : Correction.t) ->
      let name =
        Printf.sprintf "correction %d (%s)" (Id.Spell.to_int c.spell) c.origin
      in
      check (name ^ ": has an origin") (c.origin <> "");
      (* Client provenance only for server behaviour a named client flag or row decides. *)
      check
        (name ^ ": client evidence is named")
        (match c.source with
        | Provenance.Client { build } -> String.length build > 13
        | _ -> true);
      match c.field with
      | Correction.Rule r ->
          check (name ^ ": rule has parameters") (r <> "" && c.params <> "")
      | _ -> check (name ^ ": values") (Array.length c.values > 0))
    all;
  (* Threat estimates are per rank spell: Hamstring ranks 1-3 add 61, 101, 141. *)
  let threat id =
    match Correction.find (Id.Spell.v id) (Correction.Rule "threat_bonus") with
    | Some c -> c.params
    | None -> ""
  in
  (* Measured on Forever (wowsims/forever EV-0174): Heroic Strike Rank 6 adds 100. *)
  eq_str "Heroic Strike r6 threat" (threat 11565)
    {|{"damage_percent":100,"distribution":"hit_target","flat":100}|};
  check "Sweeping Strikes rule"
    (Option.is_some
       (Correction.find (Id.Spell.v 12292)
          (Correction.Rule "sweeping_strikes_secondary_damage")));
  check "Voidwalker Sacrifice cites Blizzard"
    (match
       Correction.find (Id.Spell.v 7812)
         (Correction.Rule "voidwalker_sacrifice_healing_coefficient")
     with
    | Some { source = Provenance.Official_notes _; _ } -> true
    | _ -> false);
  (* Vindication: rank/3 of helper 440667's effect at the caster level, growing from its
     BaseLevel 0 (wowsims/forever EV-0257): 204 at level 60 at full rank. *)
  let helper l =
    let s = spell 440667 in
    (Effect.base_amount s s.effects.(0) ~level:l ~combo_points:0).min
  in
  check "Vindication helper at 1 is 2.5" (Float.equal (helper 1) 2.5);
  check "Vindication helper at 60 is -204" (Float.equal (helper 60) (-204.));
  check "Vindication helper stops at 60" (Float.equal (helper 65) (-204.));
  let contains s sub =
    let n = String.length sub in
    let rec go i =
      i + n <= String.length s && (String.sub s i n = sub || go (i + 1))
    in
    go 0
  in
  check "Vindication correction matches the client"
    (match
       Correction.find (Id.Spell.v 9452)
         (Correction.Rule "vindication_attack_power_reduction")
     with
    | Some c -> contains c.params "[68,136,204]"
    | None -> false)

(* The rules' level growth and the tooltips' are the same numbers, for every ability rank. *)
let () =
  List.iter
    (fun (a : Ability.t) ->
      Array.iter
        (fun (r : Ability.rank) ->
          let s = Spell.get r.spell in
          Array.iter
            (fun (e : Schema.spell_effect) ->
              List.iter
                (fun level ->
                  let m = Effect.base_amount s e ~level ~combo_points:0 in
                  let v =
                    Rules.Spell_scaling.effect_value s e ~caster_level:level
                  in
                  check
                    (Printf.sprintf "growth of spell %d effect %d at %d"
                       (Id.Spell.to_int r.spell) e.index level)
                    (Float.abs (v -. ((m.min +. m.max) /. 2.)) < 1e-6))
                [ 1; 10; 33; 60 ])
            s.effects)
        a.family.ranks)
    (Ability.all ())

let () = finish ()
