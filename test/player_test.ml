(* The player layer: talents, loadouts, known spells, the sheet against real characters,
   presets. *)
open Everforge
open Check

let node_by_definition =
  let h = Hashtbl.create 512 in
  Array.iter
    (fun (n : Talent.node) -> Hashtbl.replace h n.definition n)
    (Talent.nodes ());
  Hashtbl.find_opt h

(* {1 6.1 Talent builds} The active builds of 2,000 real Forever characters
   (test/fixtures/profiles/talents.tsv, Blizzard's Profile API). *)
let () =
  let lines =
    In_channel.with_open_text "fixtures/profiles/talents.tsv"
      In_channel.input_lines
  in
  let n = ref 0
  and legal = ref 0
  and with_talented = ref 0
  and spent_ok = ref 0
  and codes = ref 0 in
  let failures = ref [] in
  List.iteri
    (fun i l ->
      if i > 0 then
        match String.split_on_char '\t' l with
        | [ c; _race; lvl; spent; talents ] -> (
            incr n;
            let class_ = Id.Class.v (int_of_string c)
            and level = int_of_string lvl in
            let pairs =
              if talents = "" then []
              else
                List.map
                  (fun x ->
                    match String.split_on_char ':' x with
                    | [ d; r ] -> (int_of_string d, int_of_string r)
                    | _ -> failwith x)
                  (String.split_on_char ';' talents)
            in
            (* Build by direct assignment, then check the whole: the API's order is not the order
               the points went in. *)
            let b =
              List.fold_left
                (fun acc (d, r) ->
                  match (acc, node_by_definition d) with
                  | Error e, _ -> Error e
                  | Ok _, None ->
                      Error (Printf.sprintf "unknown talent definition %d" d)
                  | Ok t, Some node -> Ok (Talents.assign t node.id r))
                (Ok (Talents.empty class_))
                pairs
            in
            match b with
            | Error e -> failures := e :: !failures
            | Ok t -> (
                (match Talents.check t ~level with
                | Ok () -> incr legal
                | Error es -> (
                    match Talents.check ~talented:5 t ~level with
                    | Ok () -> incr with_talented
                    | Error _ ->
                        failures :=
                          Printf.sprintf "class %s level %d: %s" c level
                            (String.concat "; "
                               (List.map Talents.error_to_string es))
                          :: !failures));
                let ours =
                  List.map
                    (fun (tab, _, _) -> Talents.spent_in_tab t tab)
                    (Talent.tree class_).tabs
                  |> List.filter (fun x -> x > 0)
                  |> List.sort Int.compare
                in
                let theirs =
                  (if spent = "" then []
                   else List.map int_of_string (String.split_on_char ',' spent))
                  |> List.filter (fun x -> x > 0)
                  |> List.sort Int.compare
                in
                if List.equal Int.equal ours theirs then incr spent_ok;
                match Talents.of_string (Talents.to_string t) with
                | Ok t'
                  when String.equal (Talents.to_string t') (Talents.to_string t)
                  ->
                    incr codes
                | _ -> ()))
        | _ -> ())
    lines;
  Printf.printf
    "talent builds: %d, legal at their level %d, legal with Talented 5 %d, \
     tree totals equal %d, codes read back %d\n"
    !n !legal !with_talented !spent_ok !codes;
  List.iteri
    (fun i f -> if i < 12 then Printf.printf "  %s\n" f)
    (List.rev !failures);
  eq_int "every real build is legal" (!legal + !with_talented) !n;
  eq_int "tree totals match the API" !spent_ok !n;
  eq_int "codes read back" !codes !n

(* {1 6.1 Rules on a hand-made build} *)
let () =
  let shaman = Class.shaman in
  let node slug = (Option.get (Talent.by_slug shaman slug)).id in
  let t = Talents.empty shaman in
  (match Talents.add t (node "mana-tide-totem") 1 with
  | Error (Talents.Row_locked _) -> ()
  | _ -> check "row-locked node refused" false);
  (match
     Talents.add t (Option.get (Talent.by_slug Class.warrior "deflection")).id 1
   with
  | Error (Talents.Wrong_class _) -> ()
  | _ -> check "other class's node refused" false);
  let t = Talents.add_exn t (node "tidal-focus") 5 in
  (match Talents.add t (node "tidal-focus") 1 with
  | Error (Talents.Over_max_rank { max = 5; _ }) -> ()
  | _ -> check "over max rank refused" false);
  eq_int "spent" (Talents.spent t) 5;
  check "level 14 has 5 points" (Result.is_ok (Talents.check t ~level:14));
  check "level 13 has 4" (Result.is_error (Talents.check t ~level:13));
  check "Talented 2 opens a point at 8"
    (Result.is_ok (Talents.check ~talented:2 t ~level:12));
  let code = Talents.to_string t in
  eq_str "code" code "7...05";
  check "code reads back"
    (match Talents.of_string code with
    | Ok t' -> Talents.ranks t' (node "tidal-focus") = 5
    | Error _ -> false);
  check "bad code" (Result.is_error (Talents.of_string "7.x"))

(* {1 6.2 Loadout} *)
let () =
  let item = Id.Item.v in
  let lo =
    Result.get_ok (Loadout.equip Loadout.empty Loadout.Main_hand (item 12784))
  in
  check "two-hander takes the main hand"
    (Option.is_some (Loadout.get lo Loadout.Main_hand));
  check "nothing fits the off hand beside a two-hander"
    (Result.is_error (Loadout.equip lo Loadout.Off_hand (item 19019)));
  check "a helm is not a ring"
    (Result.is_error (Loadout.equip Loadout.empty Loadout.Finger1 (item 12640)));
  let lo =
    Result.get_ok (Loadout.equip Loadout.empty Loadout.Main_hand (item 19019))
  in
  let lo = Result.get_ok (Loadout.equip lo Loadout.Off_hand (item 19019)) in
  let lo2 = Result.get_ok (Loadout.equip lo Loadout.Main_hand (item 12784)) in
  check "a two-hander clears the off hand"
    (Option.is_none (Loadout.get lo2 Loadout.Off_hand));
  let ok c r l lo =
    Result.is_ok (Loadout.check lo ~class_:c ~race:(Id.Race.v r) ~level:l)
  in
  check "warrior dual wields at 60" (ok Class.warrior 1 60 lo);
  check "warrior cannot dual wield at 19" (not (ok Class.warrior 1 19 lo));
  check "shaman dual wields from the start in Forever"
    (Loadout.can_use_skill ~class_:Class.shaman ~race:(Id.Race.v 3) ~level:1 118);
  let plate =
    Result.get_ok (Loadout.equip Loadout.empty Loadout.Head (item 12640))
  in
  check "plate needs level 40 for a paladin"
    (not
       (Loadout.can_use_skill ~class_:Class.paladin ~race:(Id.Race.v 1)
          ~level:39 293));
  check "paladin wears Lionheart at 60" (ok Class.paladin 1 60 plate);
  check "mage cannot wear plate" (not (ok Class.mage 1 60 plate));
  check "druid-only Wolfshead refused for a rogue"
    (not
       (ok Class.rogue 4 60
          (Result.get_ok (Loadout.equip Loadout.empty Loadout.Head (item 8345)))))

(* {1 6.3 Known spells} *)
let () =
  let knows c r l ?talents s =
    let ch =
      Character.make ~class_:c ~race:(Id.Race.v r) ~level:l ?talents ()
    in
    List.exists (fun x -> Id.Spell.to_int x = s) (Character.known_spells ch)
  in
  check "level 1 warrior knows Heroic Strike r1" (knows Class.warrior 1 1 78);
  check "level 1 warrior does not know r2 (level 8)"
    (not (knows Class.warrior 1 1 284));
  check "level 60 mage knows Frostbolt r10, not the AQ book's r11"
    (knows Class.mage 1 60 10181 && not (knows Class.mage 1 60 25304));
  check "Plate Mail at 40"
    (knows Class.warrior 1 40 750 && not (knows Class.warrior 1 39 750));
  check "Shaman Dual Wield at 1" (knows Class.shaman 2 1 674);
  check "a talent spell only with the talent"
    (let mtt = Option.get (Talent.by_slug Class.shaman "mana-tide-totem") in
     let sp = List.hd (Talent.grants mtt) in
     not (knows Class.shaman 2 60 (Id.Spell.to_int sp)))

(* {1 6.4 The sheet against real characters} 3,000 Forever characters' sheets from the Profile API
   (test/fixtures/profiles/sheets.tsv): talents and the server's own item stats in, the sheet the
   game reports out. Characters log out with whatever buffs they had, so a sheet whose attributes
   already differ is set aside; the rest must match. *)
let kv s =
  if s = "" then []
  else
    List.filter_map
      (fun x ->
        match String.split_on_char '=' x with
        | [ k; v ] -> Some (k, float_of_string v)
        | _ -> None)
      (String.split_on_char ';' s)

let gear_stat = function
  | "str" -> Some (Stat.Primary Strength)
  | "agi" -> Some (Stat.Primary Agility)
  | "sta" -> Some (Stat.Primary Stamina)
  | "int" -> Some (Stat.Primary Intellect)
  | "spi" -> Some (Stat.Primary Spirit)
  | "sp" -> Some Stat.Spell_power
  | "spdmg" -> Some Stat.Spell_damage
  | "heal" -> Some Stat.Spell_healing
  | "ap" -> Some Stat.Attack_power
  | "hit" -> Some Stat.Hit
  | "rap" -> Some Stat.Ranged_attack_power
  | "crit" -> Some Stat.Crit
  | "def" -> Some Stat.Defense_skill
  | "armor_bonus" -> Some Stat.Armor_bonus
  | "mp5" -> Some Stat.Mana_regeneration
  | "block_value" -> Some Stat.Block_value
  | "dodge" -> Some Stat.Dodge
  | "parry" -> Some Stat.Parry
  | "block" -> Some Stat.Block
  | "health" -> Some Stat.Health
  | "mana" -> Some Stat.Mana
  | "res_fire" -> Some (Stat.Resistance School.Fire)
  | "res_frost" -> Some (Stat.Resistance School.Frost)
  | "res_nature" -> Some (Stat.Resistance School.Nature)
  | "res_shadow" -> Some (Stat.Resistance School.Shadow)
  | "res_arcane" -> Some (Stat.Resistance School.Arcane)
  | "res_holy" -> Some (Stat.Resistance School.Holy)
  | _ -> None

let sheet_rows () =
  In_channel.with_open_text "fixtures/profiles/sheets.tsv"
    In_channel.input_lines
  |> List.tl
  |> List.filter_map (fun l ->
      match String.split_on_char '\t' l with
      | [
       c; r; lvl; certain; item_armor; shield; talents; gear; expect; worn; temp;
      ] ->
          let temp =
            if temp = "" then []
            else
              List.map
                (fun x -> Id.Enchant.v (int_of_string x))
                (String.split_on_char ';' temp)
          in
          let worn =
            if worn = "" then []
            else
              List.filter_map
                (fun x ->
                  match String.split_on_char '/' x with
                  | [ a; b ] -> Some (int_of_string a, int_of_string b)
                  | _ -> None)
                (String.split_on_char ';' worn)
          in
          Some
            ( int_of_string c,
              int_of_string r,
              int_of_string lvl,
              certain = "1",
              float_of_string item_armor,
              shield = "1",
              talents,
              kv gear,
              kv expect,
              worn,
              temp )
      | _ -> None)

let sheet_of_row ?(buffs = [])
    (c, r, level, _, item_armor, shield, talents, gear, expect, worn, temp) =
  let class_ = Id.Class.v c in
  let t =
    if talents = "" then Talents.empty class_
    else
      List.fold_left
        (fun t x ->
          match String.split_on_char ':' x with
          | [ d; k ] -> (
              match node_by_definition (int_of_string d) with
              | Some n -> Talents.assign t n.id (int_of_string k)
              | None -> t)
          | _ -> t)
        (Talents.empty class_)
        (String.split_on_char ';' talents)
  in
  let pct_stats =
    List.concat_map
      (fun (k, v) ->
        match k with
        (* "Improves your chance to get a critical strike by 1%": melee and ranged; spells say so. *)
        | "critpct" | "critpct_melee" ->
            [ (Stat.Crit_melee, v *. 14.); (Stat.Crit_ranged, v *. 14.) ]
        | "critpct_spell" -> [ (Stat.Crit_spell, v *. 14.) ]
        (* Aura 54, "chance to hit": melee and ranged, not spells (those say so, aura 55). *)
        | "hitpct" ->
            [ (Stat.Hit_melee, v *. 10.); (Stat.Hit_ranged, v *. 10.) ]
        | "hitpct_spell" -> [ (Stat.Hit_spell, v *. 10.) ]
        (* Bows' and scopes' "hit with ranged weapons": ranged attacks only. *)
        | "hitpct_ranged" -> [ (Stat.Hit_ranged, v *. 10.) ]
        | "critpct_ranged" -> [ (Stat.Crit_ranged, v *. 14.) ]
        (* Equip auras: 99 is melee attack power only, 124 ranged. *)
        | "ap_melee" ->
            [ (Stat.Attack_power, v); (Stat.Ranged_attack_power, -.v) ]
        | "dodgepct" ->
            [
              ( Stat.Dodge,
                v
                *. Option.value ~default:1.
                     (Rules.Item_scaling.rating_per_percent Stat.Dodge ~level)
              );
            ]
        | "parrypct" ->
            [
              ( Stat.Parry,
                v
                *. Option.value ~default:1.
                     (Rules.Item_scaling.rating_per_percent Stat.Parry ~level)
              );
            ]
        | "blockpct" ->
            [
              ( Stat.Block,
                v
                *. Option.value ~default:1.
                     (Rules.Item_scaling.rating_per_percent Stat.Block ~level)
              );
            ]
        | k when String.length k > 6 && String.sub k 0 6 = "spdmg_" -> []
        | _ -> [])
      gear
  in
  let stats =
    List.filter_map
      (fun (k, v) -> Option.map (fun s -> (s, v)) (gear_stat k))
      gear
    @ pct_stats
  in
  (* Defense is a trained skill: the profile's own (its base, before gear). *)
  let skills =
    match List.assoc_opt "defense_base" expect with
    | Some d -> [ (95, int_of_float d) ]
    | None -> []
  in
  let ch =
    Character.make ~class_ ~race:(Id.Race.v r) ~level ~talents:t ~skills ~buffs
      ()
  in
  (* Temporary weapon enchants (oils, stones) by ID, through the enchant catalog. *)
  let tstats, tspells =
    List.fold_left
      (fun (st, sp) e ->
        let a, b, _, _ = Sheet.enchant_parts (Some e) in
        (a @ st, b @ sp))
      ([], []) temp
  in
  Sheet.compute ch
    {
      Sheet.no_gear with
      stats = stats @ tstats;
      item_armor;
      shield;
      worn;
      spells = tspells;
    }

let () =
  let rows =
    List.filter
      (fun (_, _, _, certain, _, _, _, _, _, _, _) -> certain)
      (sheet_rows ())
  in
  let fields : (string * (Sheet.t -> float) * float) list =
    [
      ("str", (fun s -> s.primary.(0)), 0.);
      ("agi", (fun s -> s.primary.(1)), 0.);
      ("sta", (fun s -> s.primary.(2)), 0.);
      ("int", (fun s -> s.primary.(3)), 0.);
      ("spi", (fun s -> s.primary.(4)), 0.);
      ("health", (fun s -> s.health), 0.);
      ("armor", (fun s -> s.armor), 0.);
      ("ap", (fun s -> s.attack_power), 0.);
      ("rap", (fun s -> s.ranged_attack_power), 0.);
      ("melee_crit", (fun s -> 100. *. s.melee_crit), 0.011);
      ("spell_crit", (fun s -> 100. *. s.spell_crit.(2)), 0.011);
      ("dodge", (fun s -> 100. *. s.dodge), 0.011);
      ("parry", (fun s -> 100. *. s.parry), 0.011);
      ("block", (fun s -> 100. *. s.block), 0.011);
      ("defense", (fun s -> s.defense), 0.);
      ("mana", (fun s -> s.mana), 0.);
      ("spell_power", (fun s -> s.spell_power.(2)), 0.);
      ("healing", (fun s -> s.healing_power), 0.);
      ("melee_hit", (fun s -> 100. *. s.melee_hit), 0.011);
      ("spell_hit", (fun s -> 100. *. s.spell_hit), 0.011);
      ("res_fire", (fun s -> s.resistances.(2)), 0.);
      ("res_frost", (fun s -> s.resistances.(4)), 0.);
      ("res_nature", (fun s -> s.resistances.(3)), 0.);
      ("res_shadow", (fun s -> s.resistances.(5)), 0.);
      ("res_arcane", (fun s -> s.resistances.(6)), 0.);
    ]
  in
  let tally = Hashtbl.create 16 and samples = Hashtbl.create 16 in
  let clean = ref 0 in
  (* Every comparison, for analysis: _build/default/test/sheet_exam.tsv. *)
  let dump = open_out "sheet_exam.tsv" in
  List.iter
    (fun ((c, _, lvl, _, _, _, _, _, expect, _, _) as row) ->
      let sh = sheet_of_row row in
      let ok_attrs =
        List.for_all
          (fun (k, f, _) ->
            match List.assoc_opt k expect with
            | Some v -> Float.equal v (f sh)
            | None -> true)
          (List.filteri (fun i _ -> i < 5) fields)
      in
      if ok_attrs then begin
        incr clean;
        List.iter
          (fun (k, f, tol) ->
            match List.assoc_opt k expect with
            | None -> ()
            | Some v ->
                let ours = f sh in
                (* Weapon skill is trained too, and the profiles do not report it: the sheet is
                   computed at the maximum, and melee crit matches when a whole number of skill
                   points below it (0.04% each, never below 0%) explains the difference. *)
                let good =
                  if String.equal k "melee_crit" then
                    let rec any n =
                      n <= 5 * lvl
                      && (Float.abs
                            (v
                            -. Float.max 0. (ours -. (0.04 *. float_of_int n)))
                          <= tol
                         || any (n + 1))
                    in
                    any 0
                  else Float.abs (v -. ours) <= tol
                in
                Printf.fprintf dump "%d\t%d\t%s\t%g\t%g\t%s\n" c lvl k v ours
                  (String.concat ";"
                     (List.map
                        (fun (k, v) -> Printf.sprintf "%s=%g" k v)
                        expect));
                let n, m =
                  Option.value ~default:(0, 0) (Hashtbl.find_opt tally k)
                in
                Hashtbl.replace tally k (n + 1, if good then m + 1 else m);
                if not good then
                  Hashtbl.replace samples k
                    ((c, lvl, v, ours)
                    :: Option.value ~default:[] (Hashtbl.find_opt samples k)))
          (List.filteri (fun i _ -> i >= 5) fields)
      end)
    rows;
  close_out dump;
  (* Self-buffs the profiles do not list: a Hunter's aspect, a Shaman's Rockbiter Weapon (in
     Forever an attack power aura, Rockbiter Weapon (Passive), growing with level, raised by
     Elemental Weapons). A sheet whose attack power misses counts as explained when one rank the
     character can have, through the Character buffs path, makes attack power and ranged attack
     power match. *)
  let self_buffs = function
    | 3 -> [ 13163; 13165; 14318; 14319; 14320; 14321; 14322; 25296 ]
    | 7 -> [ 10400; 15567; 15568; 15569; 16311; 16312; 16313 ]
    | _ -> []
  in
  let missed = ref 0 and explained = ref 0 in
  List.iter
    (fun ((c, _, lvl, _, _, _, _, _, expect, _, _) as row) ->
      let sh = sheet_of_row row in
      let eq k f =
        match List.assoc_opt k expect with
        | Some v -> Float.equal v (f sh)
        | None -> true
      in
      let attrs_ok =
        List.for_all
          (fun (k, f, _) -> eq k f)
          (List.filteri (fun i _ -> i < 5) fields)
      in
      if
        attrs_ok
        && self_buffs c <> []
        && not (eq "ap" (fun s -> s.attack_power))
      then begin
        incr missed;
        let fits b =
          match Spell.find (Id.Spell.v b) with
          | Some (s : Everforge_basics.Schema.spell) when s.levels.base <= lvl
            ->
              let sh = sheet_of_row ~buffs:[ Id.Spell.v b ] row in
              let ok k f tol =
                match List.assoc_opt k expect with
                | Some v -> Float.abs (v -. f sh) <= tol
                | None -> true
              in
              ok "ap" (fun s -> s.attack_power) 0.
              && ok "rap" (fun s -> s.ranged_attack_power) 0.
              (* Aspect of the Monkey is dodge: it must match too. *)
              && (b <> 13163 || ok "dodge" (fun s -> 100. *. s.dodge) 0.011)
          | _ -> false
        in
        if List.exists fits (self_buffs c) then incr explained
        else if Sys.getenv_opt "EXAM_DEBUG" <> None then
          Printf.printf "unexplained c%d L%d api %s ours %g: %s\n" c lvl
            (match List.assoc_opt "ap" expect with
            | Some v -> Printf.sprintf "%g" v
            | None -> "-")
            sh.attack_power
            (String.concat " "
               (List.map
                  (fun b ->
                    Printf.sprintf "%d:%g" b
                      (sheet_of_row ~buffs:[ Id.Spell.v b ] row).attack_power)
                  (self_buffs c)))
      end)
    rows;
  check
    (Printf.sprintf "self-buffs explain %d of %d attack power misses" !explained
       !missed)
    (!explained >= 32);
  Printf.printf
    "self-buffs: %d of %d Hunter and Shaman attack power misses explained by \
     one aspect or Rockbiter rank\n"
    !explained !missed;
  (* What the sheet gets right on real characters, pinned as floors. What remains is the logout
     state the profiles cannot show: health below maximum, self-buffs (Hunters' aspects, Shamans'
     weapon imbues, Paladin auras; +100 armor on 29 Warriors and Paladins from level 41), and six Shamans whose Maelstrom Weapon spell hit was off at
     logout while 96 others show it. *)
  let at_least k n =
    match Hashtbl.find_opt tally k with
    | Some (_, m) ->
        check (Printf.sprintf "sheet %s: %d matches, at least %d" k m n) (m >= n)
    | None -> check ("sheet " ^ k ^ " compared") false
  in
  List.iter
    (fun (k, n) -> at_least k n)
    [
      ("health", 2104);
      ("armor", 2466);
      ("ap", 2479);
      ("rap", 2506);
      ("melee_crit", 2442);
      ("spell_crit", 2457);
      ("dodge", 2386);
      ("parry", 2454);
      ("block", 2511);
      ("defense", 2507);
      ("mana", 1976);
      ("spell_power", 2486);
      ("healing", 2487);
      ("melee_hit", 2506);
      ("spell_hit", 2501);
      ("res_fire", 2506);
      ("res_frost", 2506);
      ("res_nature", 2506);
      ("res_shadow", 2505);
      ("res_arcane", 2506);
    ];
  check "attributes of 2,513 sheets match" (!clean >= 2513);
  Printf.printf "sheets: %d certain, %d with matching attributes\n"
    (List.length rows) !clean;
  List.iter
    (fun (k, _, _) ->
      match Hashtbl.find_opt tally k with
      | Some (n, m) ->
          let ex =
            List.filteri
              (fun i _ -> i < 4)
              (List.rev (Option.value ~default:[] (Hashtbl.find_opt samples k)))
          in
          Printf.printf "  %-10s %4d/%4d  %s\n" k m n
            (String.concat " "
               (List.map
                  (fun (c, l, v, o) ->
                    Printf.sprintf "[c%d L%d api %g ours %g]" c l v o)
                  ex))
      | None -> ())
    fields

(* {1 6.5 Reference presets} *)
let () =
  let classes = [ 1; 2; 3; 4; 5; 7; 8; 9; 11 ] in
  let n = ref 0 and legal = ref 0 and talented = ref 0 in
  List.iter
    (fun c ->
      let ps = Reference.presets ~class_:(Id.Class.v c) in
      check (Printf.sprintf "class %d has presets" c) (List.length ps >= 6);
      List.iter
        (fun (p : Reference.preset) ->
          incr n;
          (match Talents.check p.character.talents ~level:p.level with
          | Ok () -> incr legal
          | Error _ -> (
              match
                Talents.check ~talented:5 p.character.talents ~level:p.level
              with
              | Ok () -> incr talented
              | Error es ->
                  check
                    (Printf.sprintf "preset class %d %s: %s" c p.name
                       (String.concat "; "
                          (List.map Talents.error_to_string es)))
                    false));
          let sh = Sheet.of_character p.character in
          check
            (Printf.sprintf "preset class %d %s has health" c p.name)
            (sh.health > 0.))
        ps)
    classes;
  Printf.printf "presets: %d, legal without Legacy %d\n" !n !legal;
  eq_int "every preset is legal without Legacy perks" !talented 0;
  check "a level 60 Fury-style warrior"
    (match
       Reference.find ~class_:Class.warrior ~role:Reference.Melee ~level:60
     with
    | Some p -> p.level = 60 && Talents.spent p.character.talents = 51
    | None -> false)

(* {1 Crit multipliers} Impale 2/2 raises a Warrior's crit bonus on Mortal Strike by 20%. *)
let () =
  let impale = Option.get (Talent.by_slug Class.warrior "impale") in
  let t = Talents.assign (Talents.empty Class.warrior) impale.id 2 in
  let sh =
    Sheet.of_character
      (Character.make ~class_:Class.warrior ~race:(Id.Race.v 1) ~level:60
         ~talents:t ())
  in
  let ms = Spell.get (Id.Spell.v 12294) in
  check
    (Printf.sprintf "Impale 2/2 on Mortal Strike: %g"
       (Sheet.crit_multiplier ~spell:ms sh `Melee))
    (Float.abs (Sheet.crit_multiplier ~spell:ms sh `Melee -. 2.2) < 1e-9);
  check "melee base" (Float.equal (Sheet.crit_multiplier sh `Melee) 2.)

(* {1 Druid forms} The level 60 values are what each form's tooltip says it adds: Cat Form 120
   attack power plus Agility, Bear Form 120 attack power and 560 health, Dire Bear Form 180 and
   1,240. *)
let () =
  let sheet form =
    Sheet.of_character
      (Character.make ~class_:Class.druid ~race:(Id.Race.v 4) ~level:60 ?form ())
  in
  let bare = sheet None in
  let close name a b =
    check (Printf.sprintf "%s: %g" name a) (Float.equal a b)
  in
  List.iter
    (fun (name, form, ap, health) ->
      let s = sheet (Some form) in
      close (name ^ " attack power") (s.attack_power -. bare.attack_power) ap;
      close (name ^ " health") (s.health -. bare.health) health)
    [
      ("Cat Form", 1, 120. +. bare.primary.(1), 0.);
      ("Bear Form", 5, 120., 560.);
      ("Dire Bear Form", 8, 180., 1240.);
      ("Travel Form", 3, 0., 0.);
    ]

let () = finish ()
