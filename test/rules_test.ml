(* The game's formulas. Every expectation is a measured Forever reading, a client value,
   a test ported from anonyfox.com data/forever, or a documented Classic reference. *)

open Everforge
open Check

let close ?(eps = 1e-9) name a b =
  check
    (Printf.sprintf "%s: expected %g, got %g" name b a)
    (Float.abs (a -. b) <= eps)

let warrior = Class.warrior
and shaman = Class.shaman
and druid = Class.druid

let rogue = Class.rogue
and hunter = Class.hunter
and mage = Class.mage

(* Attributes: Forever beta character sheets (attributes.rs tests). *)
let () =
  let open Rules.Attributes in
  (* Level-13 Shaman: 35 Str -> 70 AP and 1 block; 29 Agi -> 58 armor, 3.8% crit and dodge;
     32 Int -> 200 mana. *)
  close "shaman ap"
    (melee_attack_power ~class_:shaman ~strength:35. ~agility:29. ())
    70.;
  close "shaman block" (block_value_from_strength 35.) 1.;
  close "shaman armor" (armor_from_agility 29.) 58.;
  eq_str "shaman crit 3.8"
    (Printf.sprintf "%.1f"
       (melee_crit_from_agility ~class_:shaman ~level:13 29.))
    "3.8";
  eq_str "shaman dodge 3.8"
    (Printf.sprintf "%.1f" (dodge_from_agility ~class_:shaman ~level:13 29.))
    "3.8";
  close "shaman mana" (mana_from_intellect ~class_:shaman 32.) 200.;
  (* Level-16 Druid: 48 Agility in Cat Form -> 48 AP, 96 armor; 45 Str -> 90 AP. *)
  close "cat ap"
    (melee_attack_power ~class_:druid ~form:Cat ~strength:0. ~agility:48. ())
    48.;
  close "bear no agi ap"
    (melee_attack_power ~class_:druid ~form:Bear ~strength:0. ~agility:48. ())
    0.;
  close "druid str ap"
    (melee_attack_power ~class_:druid ~strength:45. ~agility:0. ())
    90.;
  close "druid 44 int" (mana_from_intellect ~class_:druid 44.) 380.;
  (* Level-20 Warrior: 67 Str -> 134 AP, 3 block; 36 Agi -> 72 ranged AP and armor. *)
  close "warrior ap"
    (melee_attack_power ~class_:warrior ~strength:67. ~agility:36. ())
    134.;
  close "warrior block" (block_value_from_strength 67.) 3.;
  close "warrior ranged ap"
    (ranged_attack_power ~class_:warrior ~agility:36.)
    72.;
  close "defense 5 points" (5. *. defense_per_point) 0.20;
  (* Level 60 rates (curation/sheet-curves.tsv): the client's four-decimal values,
     which wowsims/forever's CritPerAgiMaxLevel also has. *)
  close "rogue 29 agi crit"
    (melee_crit_from_agility ~class_:rogue ~level:60 29.)
    (29. *. 0.0345);
  close "rogue 29 agi dodge, twice the crit"
    (dodge_from_agility ~class_:rogue ~level:60 29.)
    (29. *. 0.0690);
  close "hunter 53 agi crit"
    (melee_crit_from_agility ~class_:hunter ~level:60 53.)
    (53. *. 0.0189);
  close "hunter ranged ap"
    (ranged_attack_power ~class_:hunter ~agility:53.)
    106.;
  close "shaman 89 agi"
    (melee_crit_from_agility ~class_:shaman ~level:60 89.)
    (89. *. 0.0508);
  close "warrior 10 dodge"
    (dodge_from_agility ~class_:warrior ~level:10 26.)
    (26. *. 0.1923);
  close "shaman int 60"
    (Option.get (spell_crit_from_intellect ~class_:shaman ~level:60 100.))
    1.69;
  (* Humans' +1% crit (Ruthless) once passed for Intellect where most characters of a level were
     Human; the client's table (PlayerExpectedStat) and the other races' sheets agree on these. *)
  close "paladin 18, spell crit per intellect"
    (Option.get (spell_crit_from_intellect ~class_:Class.paladin ~level:18 1.))
    0.0441;
  close "warlock 45, spell crit per intellect"
    (Option.get (spell_crit_from_intellect ~class_:Class.warlock ~level:45 1.))
    0.0229;
  (* A point is never worth more at a higher level. *)
  List.iter
    (fun (c : Everforge_basics.Schema.class_) ->
      for level = 2 to 60 do
        List.iter
          (fun (what, rate) ->
            check
              (Printf.sprintf "class %d %s does not rise at level %d"
                 (Id.Class.to_int c.id) what level)
              (rate ~class_:c.id ~level <= rate ~class_:c.id ~level:(level - 1)))
          [
            ( "dodge per agility",
              fun ~class_ ~level -> dodge_from_agility ~class_ ~level 1. );
            ( "crit per agility",
              fun ~class_ ~level -> melee_crit_from_agility ~class_ ~level 1. );
            ( "spell crit per intellect",
              fun ~class_ ~level ->
                Option.value ~default:0.
                  (spell_crit_from_intellect ~class_ ~level 1.) );
          ]
      done)
    Class.all;
  (* Below level 10 the client's table is the only source; Classic's level 1 values were off by up to
     half (a Priest's 0.0922). *)
  close "priest 1, spell crit per intellect"
    (Option.get (spell_crit_from_intellect ~class_:Class.priest ~level:1 1.))
    0.1909;
  close "hunter 1, crit per agility"
    (melee_crit_from_agility ~class_:hunter ~level:1 1.)
    0.2174;
  close "hunter 1, dodge per agility"
    (dodge_from_agility ~class_:hunter ~level:1 1.)
    0.4348;
  List.iter
    (fun (level, kind) ->
      check
        (Printf.sprintf "dodge source at level %d" level)
        (String.equal
           (Everforge_basics.Provenance.kind (dodge_curve_source ~level))
           kind))
    [ (9, "assumption"); (10, "measured"); (60, "measured") ];
  close "mage base spell crit"
    (base_spell_crit ~class_:Class.mage ~level:60)
    0.2;
  close "priest base dodge" (base_dodge ~class_:Class.priest ~level:30) 3.0;
  close "mage 18+5 int"
    (mana_from_intellect ~class_:mage 23.
    -. mana_from_intellect ~class_:mage 18.)
    47.;
  close "warrior no mana" (mana_from_intellect ~class_:warrior 28.) 0.;
  check "warrior no spell crit from intellect"
    (Option.is_none (intellect_per_spell_crit ~class_:warrior ~level:60));
  (* 1 a point to 20, then 15 (Blizzard 2026-12-01; the Forever beta sheets read 10). *)
  close "stamina 18+5" (health_from_stamina 23. -. health_from_stamina 18.) 47.;
  close "stamina 40+5" (health_from_stamina 45. -. health_from_stamina 40.) 75.;
  close "stamina 300" (health_from_stamina 300.) (20. +. (280. *. 15.));
  close "warrior crit rage x2" (basic_attack_crit_rage_multiplier warrior) 2.;
  close "shaman crit rage x1" (basic_attack_crit_rage_multiplier shaman) 1.

(* Base stats: client game tables (basehp, basemp) and mangoszero attributes. *)
let () =
  let open Curated.Base_stats in
  eq_int "paladin base mana 60" (base_mana ~class_:Class.paladin ~level:60) 1512;
  eq_int "shaman base mana 13 (beta sheet)"
    (base_mana ~class_:shaman ~level:13)
    223;
  eq_int "warrior has no base mana" (base_mana ~class_:warrior ~level:60) 0;
  eq_int "warrior base health 60" (base_health ~class_:warrior ~level:60) 1689;
  let human_warrior =
    Option.get (attributes ~class_:warrior ~race:Race.human ~level:60)
  in
  eq_int "human warrior str 60" human_warrior.(0) 120;
  (* Before The Human Spirit: mangoszero's 47 had Classic's 5% in it. *)
  eq_int "human warrior spi 60" human_warrior.(4) 45;
  (* High Order Skyborne: Human's row plus -3, +4, -1, +4, -3 (EV-0093, confirmed by profiles). *)
  check "high order warrior 60"
    (attributes ~class_:warrior ~race:Race.high_order_skyborne ~level:60
    = Some [| 117; 84; 109; 34; 42 |]);
  (* Hunter Arcane Shot rank 1 costs 11% of base mana at level 6. *)
  eq_int "11% of hunter base mana at 6"
    (mana_cost ~class_:hunter ~level:6 ~percent:11.)
    (int_of_float (float_of_int (base_mana ~class_:hunter ~level:6) *. 0.11))

(* Armor: measured constant. *)
let () =
  let open Rules.Armor in
  eq_str "1208 armor at 20"
    (Printf.sprintf "%.2f" (100. *. reduction ~attacker_level:20 ~armor:1208.))
    "36.52";
  close "armor cap" (reduction ~attacker_level:20 ~armor:10_000.) 0.75;
  close "constant 60" (constant ~attacker_level:60) 5500.;
  close "constant 63 (boss)" (constant ~attacker_level:63) 5755.;
  close ~eps:1e-6 "armor_for inverts"
    (reduction ~attacker_level:60
       ~armor:(armor_for ~attacker_level:60 ~reduction:0.4))
    0.4

(* Attack tables: Classic references against a level-63 boss with 300 skill. *)
let () =
  let open Rules.Combat_table in
  let boss = creature 63 in
  close ~eps:1e-12 "boss miss 8%"
    (miss White_one_hand ~weapon_skill:300 ~hit_bonus:0. boss)
    0.08;
  close ~eps:1e-12 "boss miss with 8% hit is 0"
    (miss White_one_hand ~weapon_skill:300 ~hit_bonus:0.08 boss)
    0.;
  close ~eps:1e-12 "boss miss with 7% hit is 1%"
    (miss White_one_hand ~weapon_skill:300 ~hit_bonus:0.07 boss)
    0.01;
  close ~eps:1e-12 "dual wield boss miss 27%"
    (miss White_dual_wield ~weapon_skill:300 ~hit_bonus:0. boss)
    0.27;
  close ~eps:1e-12 "boss miss at 305 skill 6%"
    (miss White_one_hand ~weapon_skill:305 ~hit_bonus:0. boss)
    0.06;
  close ~eps:1e-12 "boss dodge 6.5%" (dodge ~weapon_skill:300 boss) 0.065;
  close ~eps:1e-12 "boss parry 14%" (parry ~weapon_skill:300 boss) 0.14;
  close ~eps:1e-12 "boss glancing 40%"
    (glancing White_one_hand ~attacker_level:60 ~weapon_skill:300 boss)
    0.40;
  close ~eps:1e-12 "glancing damage at 300: 65%"
    (glancing_damage ~attacker_level:60 ~weapon_skill:300 boss)
    0.65;
  close ~eps:1e-12 "glancing damage at 305: 85%"
    (glancing_damage ~attacker_level:60 ~weapon_skill:305 boss)
    0.85;
  close ~eps:1e-12 "glancing damage at 308: 95%"
    (glancing_damage ~attacker_level:60 ~weapon_skill:308 boss)
    0.95;
  close ~eps:1e-12 "boss crit suppression 3%"
    (crit_suppression ~weapon_skill:300 boss)
    0.03;
  (* Classic Era logs, wowsims/forever EV-0090: 1.94 +- 0.48 points lost against level 62, 4.26 +-
     0.35 against level 63 by hunters, whose gear and talents fill the aura part. *)
  List.iter
    (fun (level, skill_part, aura_part) ->
      let d = creature level in
      close ~eps:1e-12
        (Printf.sprintf "crit lost to level %d" level)
        (crit_suppression ~weapon_skill:300 d)
        skill_part;
      close ~eps:1e-12
        (Printf.sprintf "aura crit lost to level %d" level)
        (aura_crit_suppression ~attacker_level:60 ~aura_crit:0.2 d)
        aura_part;
      let crit ?aura_crit () =
        (melee Ranged ~attacker_level:60 ~weapon_skill:300 ~hit_bonus:1.
           ~crit_chance:0.3 ?aura_crit
           { d with block_chance = 0. })
          .crit
        /. (1. -. dodge ~weapon_skill:300 d)
      in
      close ~eps:1e-12
        (Printf.sprintf "ranged crit against level %d" level)
        (crit ~aura_crit:0.2 ())
        (0.3 -. skill_part -. aura_part);
      close ~eps:1e-12
        (Printf.sprintf "no aura crit given, level %d" level)
        (crit ()) (0.3 -. skill_part))
    [
      (58, 0., 0.);
      (60, 0., 0.);
      (61, 0.01, 0.);
      (62, 0.02, 0.);
      (63, 0.03, 0.018);
    ];
  close ~eps:1e-12 "aura part takes no more than there is"
    (aura_crit_suppression ~attacker_level:60 ~aura_crit:0.01 boss)
    0.01;
  let t =
    melee White_one_hand ~attacker_level:60 ~weapon_skill:300 ~hit_bonus:0.0
      ~crit_chance:0.30
      (creature ~from_behind:true 63)
  in
  close ~eps:1e-12 "table sums to 1"
    (t.miss +. t.dodge +. t.parry +. t.glancing +. t.block +. t.crit +. t.hit)
    1.;
  close ~eps:1e-12 "no parry from behind" t.parry 0.;
  close ~eps:1e-12 "crit after suppression" t.crit 0.27;
  let y =
    melee Yellow ~attacker_level:60 ~weapon_skill:300 ~hit_bonus:0.
      ~crit_chance:0.2 (creature 60)
  in
  close ~eps:1e-12 "yellow has no glancing" y.glancing 0.;
  close ~eps:1e-12 "spell hit +3 creature 83%"
    (spell_hit ~attacker_level:60 ~defender_level:63 ~defender_is_player:false
       ~hit_bonus:0.)
    0.83;
  close ~eps:1e-12 "spell hit same level 96%"
    (spell_hit ~attacker_level:60 ~defender_level:60 ~defender_is_player:false
       ~hit_bonus:0.)
    0.96;
  close ~eps:1e-12 "spell hit cap 99% on players"
    (spell_hit ~attacker_level:60 ~defender_level:60 ~defender_is_player:true
       ~hit_bonus:0.2)
    0.99;
  close ~eps:1e-12 "17% hit never misses a raid boss"
    (spell_hit ~attacker_level:60 ~defender_level:63 ~defender_is_player:false
       ~hit_bonus:0.17)
    1.;
  close ~eps:1e-12 "16% hit misses 1%"
    (spell_hit ~attacker_level:60 ~defender_level:63 ~defender_is_player:false
       ~hit_bonus:0.16)
    0.99;
  close ~eps:1e-12 "crit multiplier"
    (expected_crit_multiplier ~crit_chance:0.2 ~crit_multiplier:2.)
    1.2

(* Resistance (magic_resistance.rs tests). *)
let () =
  let open Rules.Resistance in
  close "zero resistance" (average ~resistance:0. ~caster_level:60) 0.;
  close "zero partial" (partial ~resistance:0. ~caster_level:60 ~percent:0) 1.;
  (* K = 8L + 19 (wowsims/forever EV-0091): 499 at level 60. *)
  close "constant 60" (constant ~caster_level:60) 499.;
  close "499 at 60 is half" (average ~resistance:499. ~caster_level:60) 0.5;
  close "binary hit" (binary_hit_chance ~resistance:499. ~caster_level:60) 0.5;
  (* The 75% step (EV-0142): a target resisting 90% on average loses at most 75% a hit. *)
  check "75% cap" (mean_resisted ~resistance:4491. ~caster_level:60 <= 0.75);
  close "mean below the cap equals the average"
    (mean_resisted ~resistance:100. ~caster_level:60)
    (average ~resistance:100. ~caster_level:60);
  List.iter
    (fun (p, c) ->
      close
        (Printf.sprintf "bracket %d" p)
        (partial ~resistance:(499. *. 0.2 /. 0.8) ~caster_level:60 ~percent:p)
        c)
    [ (0, 0.); (10, 0.25); (20, 0.5); (30, 0.25) ];
  List.iter
    (fun r ->
      let ps = partials ~resistance:r ~caster_level:60 in
      let total = Array.fold_left ( +. ) 0. ps in
      let mean =
        Array.fold_left ( +. ) 0.
          (Array.mapi (fun i p -> float_of_int i /. 10. *. p) ps)
      in
      close (Printf.sprintf "partials sum %g" r) total 1.;
      close
        (Printf.sprintf "partials mean %g" r)
        mean
        (average ~resistance:r ~caster_level:60))
    [ 0.; 10.; 30.; 45.; 60.; 150.; 300.; 3000. ]

(* Threat (threat.rs tests). *)
let () =
  let open Rules.Threat in
  List.iter
    (fun t ->
      close "melee pull" (pull_threshold Melee ~victim_threat:t) (t *. 1.1);
      close "ranged pull" (pull_threshold Ranged ~victim_threat:t) (t *. 1.3))
    [ 0.; 1.; 1000.; 25000. ];
  close "taunt equalizes" (taunt ~caster_threat:100. ~highest_threat:500.) 500.;
  close "taunt keeps higher"
    (taunt ~caster_threat:700. ~highest_threat:500.)
    700.;
  close "healing split"
    (of_healing ~amount:1000. ~enemies:4 ~multiplier:1.)
    125.;
  close "holy light 0.25"
    (healing_threat_per_point_of (Spell.get (Id.Spell.v 635)))
    0.25;
  close "healing wave 0.5"
    (healing_threat_per_point_of (Spell.get (Id.Spell.v 331)))
    0.5;
  close "bloodrage rage threat" (of_rage_gain ~amount:10. ~enemies:1 ()) 50.;
  (* EV-0035: Shifting Power's 40 energy made 20 threat. *)
  close "energy threat" (40. *. energy_gain_threat_per_point) 20.;
  close "white hit rage no threat"
    (of_rage_gain ~source:From_damage ~amount:10. ~enemies:1 ())
    0.

(* Regeneration: Forever measurements (wowsims/forever EV-0253, EV-0158, EV-0053, EV-0118). *)
let () =
  let open Rules.Regen in
  (* Below 60 the Classic rule: a level 20 Forever Warrior's sheet reads 86 HP5 at 46 Spirit. *)
  let w = spirit_health_per_five ~class_:warrior ~level:20 ~spirit:46. () in
  check "warrior 46 spirit near the beta sheet's 86 HP5"
    (Float.abs (w -. 86.) < 3.);
  (* Level 60: 1.517 x (5/8 per Spirit to 50, 1/2 above) a 2.02 s tick for a Warrior. *)
  close ~eps:1e-9 "warrior 60, 100 spirit tick x5/2.02"
    (spirit_health_per_five ~class_:warrior ~spirit:100. ())
    (1.517 *. ((0.625 *. 50.) +. (0.5 *. 50.)) *. 5000. /. 2020.);
  check "warrior has no spirit mana"
    (Option.is_none (spirit_mana_per_five ~class_:warrior ~spirit:46.));
  (* Spirit / 4 a second to 50, 6.25 + Spirit / 8 above; both 12.5 at 50. *)
  close "mana 40 spirit" (spirit_mana_per_second ~spirit:40.) 10.;
  close "mana 50 spirit" (spirit_mana_per_second ~spirit:50.) 12.5;
  close "mana 100 spirit" (spirit_mana_per_second ~spirit:100.) 18.75;
  close "shaman 205 spirit per five"
    (Option.get (spirit_mana_per_five ~class_:shaman ~spirit:205.))
    (5. *. (6.25 +. (205. /. 8.)));
  close "hp5 tick" (hp5_per_tick ~hp5:31.) (31. *. 0.404);
  (* White hits: 3.46 a swing second, two-hand 4.5, off hand half, crit double. *)
  close "1h 2.6 s"
    (rage_from_white_hit ~swing_ms:2600 ~hand:Main_hand ~two_hand:false
       ~crit:false)
    (3.46 *. 2.6);
  close "2h 3.6 s"
    (rage_from_white_hit ~swing_ms:3600 ~hand:Main_hand ~two_hand:true
       ~crit:false)
    (4.5 *. 3.6);
  close "2h 3.6 s crit"
    (rage_from_white_hit ~swing_ms:3600 ~hand:Main_hand ~two_hand:true
       ~crit:true)
    (9. *. 3.6);
  close "off hand 1.8 s"
    (rage_from_white_hit ~swing_ms:1800 ~hand:Off_hand ~two_hand:false
       ~crit:false)
    (1.73 *. 1.8);
  (* Taken: 2.5 x (1 - 0.218) = 1.955 x damage / c up to attacker level 38; spells twice. *)
  close "taken white at 32"
    (rage_from_damage_taken ~attacker_level:32 ~damage:100. ~kind:White_melee ())
    (1.955 *. 100. /. rage_conversion ~level:32);
  close "taken spell at 32"
    (rage_from_damage_taken ~attacker_level:32 ~damage:100.
       ~kind:Spell_or_periodic ())
    (3.91 *. 100. /. rage_conversion ~level:32);
  (* EV-0052: a mana user's swings read 1.058, its spells 2.06 to 2.10. *)
  close "taken white from a mana user at 32"
    (rage_from_damage_taken ~attacker_uses_rage:false ~attacker_level:32
       ~damage:100. ~kind:White_melee ())
    (0.9775 *. 100. /. rage_conversion ~level:32);
  close "assumed armor 40"
    (assumed_armor_reduction ~attacker_level:40)
    (0.218 +. (0.021 /. 2.))

(* Spell scaling: client ranges and the Forever downranking curve (spell_rank_scaling.rs). *)
let () =
  let open Rules.Spell_scaling in
  let lb = Spell.get (Id.Spell.v 403) in
  let lo, hi = effect_range lb lb.effects.(0) ~caster_level:1 in
  close "lightning bolt r1 low" lo 15.;
  close "lightning bolt r1 high" hi 17.;
  let hw = Spell.get (Id.Spell.v 331) in
  let lo, hi = effect_range hw hw.effects.(0) ~caster_level:1 in
  close "healing wave r1 low" lo 34.;
  close "healing wave r1 high" hi 44.;
  (* Heals: clamp((32 + MaxLevel - level) / 20, 0.1, 1) (EV-0243); Regrowth Rank 5 (MaxLevel 41)
     measures 0.651 at 60 (EV-0274). Damage keeps its coefficient (EV-0246). *)
  let regrowth5 = Spell.get (Id.Spell.v 8941) in
  close "regrowth r5 at 60"
    (effect_downrank_multiplier regrowth5 regrowth5.effects.(0) ~caster_level:60)
    0.65;
  close "rejuvenation r10 at 60 full"
    (let r = Spell.get (Id.Spell.v 9841) in
     effect_downrank_multiplier r r.effects.(0) ~caster_level:60)
    1.;
  close "heal floor 0.1"
    (downrank_multiplier ~healing:true ~max_level:9 ~caster_level:60)
    0.1;
  close "lightning bolt r1 at 60 keeps its coefficient"
    (effect_downrank_multiplier lb lb.effects.(0) ~caster_level:60)
    1.;
  (* Proc chances: anonyfox.com's estimated curve, full for 17 levels then -5% a level. *)
  List.iter
    (fun (level, expected) ->
      close
        (Printf.sprintf "proc downrank at %d" level)
        (proc_chance_multiplier ~learned_at:4 ~caster_level:level
           ~is_highest:false)
        expected)
    [ (21, 1.0); (22, 0.95); (30, 0.55); (40, 0.05); (41, 0.0); (60, 0.0) ];
  close "cast time rule 3.0s" (cast_time_rule ~cast_time_ms:3000) (3. /. 3.5);
  close "cast time rule clamps" (cast_time_rule ~cast_time_ms:500) (1.5 /. 3.5)

(* Item scaling against Forever tooltips (build 1.60.1.71346): Lionheart Helm (12640, the
   Classic values hold) and Thunderfury (19019): Forever's item-level-80 row reads 82 - 153
   damage, 61.8 DPS, not Classic's 44 - 84 (https://www.60.tools/items/19019). *)
let () =
  let open Rules.Item_scaling in
  let has stat value s =
    List.exists (fun (st, v) -> st = stat && v = value) s
  in
  let helm = Item.get (Id.Item.v 12640) in
  let s = stats helm in
  check "lionheart +18 strength" (has (Stat.Primary Stat.Strength) 18 s);
  check "lionheart 28 crit rating" (has Stat.Crit 28 s);
  check "lionheart 20 hit rating" (has Stat.Hit 20 s);
  eq_int "lionheart armor 565" (armor helm) 565;
  let tf = Item.get (Id.Item.v 19019) in
  let s = stats tf in
  check "thunderfury +5 agility" (has (Stat.Primary Stat.Agility) 5 s);
  check "thunderfury +8 stamina" (has (Stat.Primary Stat.Stamina) 8 s);
  check "thunderfury +8 fire resistance" (has (Stat.Resistance School.Fire) 8 s);
  check "thunderfury +9 nature resistance"
    (has (Stat.Resistance School.Nature) 9 s);
  match weapon_damage tf with
  | Some (lo, hi) ->
      close "thunderfury min 82" lo 82.;
      close "thunderfury max 153" hi 153.
  | None -> check "thunderfury has damage" false

let () =
  let open Rules.Item_scaling in
  close "crit rating per 1% at 60"
    (Option.get (rating_per_percent Stat.Crit ~level:60))
    14.;
  close "hit rating per 1% at 60"
    (Option.get (rating_per_percent Stat.Hit ~level:60))
    10.;
  close "28 crit rating at 60" (Option.get (percent Stat.Crit 28 ~level:60)) 2.

(* Movement: client speed auras and mount capabilities. *)
let () =
  let open Rules.Movement in
  close "cheetah 30%"
    (Option.get (speed_increase (Spell.get (Id.Spell.v 5118))))
    30.;
  close "ghost wolf 40%"
    (Option.get (speed_increase (Spell.get (Id.Spell.v 2645))))
    40.;
  let saber = Option.get (mount_of_spell (Id.Spell.v 10793)) in
  close "regular mount 60%" (Option.get (mount_speed saber)) 60.;
  let swift = Option.get (mount_of_spell (Id.Spell.v 23219)) in
  close "swift mount 100%" (Option.get (mount_speed swift)) 100.;
  check "swift needs 150 riding"
    (Option.is_none (mount_speed ~riding_skill:75 swift));
  close "strongest increase and snare"
    (speed ~base:7. ~increases:[ 30.; 40. ] ~snares:[ 50.; 30. ])
    (7. *. 1.4 *. 0.5)

(* Experience (client xp table) and travel (travel.rs tests). *)
let () =
  eq_int "xp level 1" (Curated.Base_stats.experience_to_next ~level:1) 400;
  eq_int "xp level 2" (Curated.Base_stats.experience_to_next ~level:2) 900;
  eq_int "xp at cap" (Curated.Base_stats.experience_to_next ~level:60) 0;
  eq_int "three boat routes" (List.length Curated.Travel.boats) 3;
  check "druid flights are free"
    (List.for_all
       (fun (f : Curated.Travel.druid_flight) -> f.cost_copper = 0)
       Curated.Travel.druid_flights)

(* Dwarf Shaman, a pair Forever added: level 60 measured (wowsims/forever EV-0181). *)
let () =
  match
    Curated.Base_stats.attributes ~class_:Class.shaman ~race:(Id.Race.v 3)
      ~level:60
  with
  | Some a -> check "dwarf shaman 60" (a = [| 90; 48; 98; 86; 99 |])
  | None -> check "dwarf shaman 60 present" false

(* Profile-measured rows (scripts/profiles): Hunter's new class row, Human Spirit
   before its racial, a Skyborne pair. *)
let () =
  let at c r l =
    Curated.Base_stats.attributes ~class_:(Id.Class.v c) ~race:(Id.Race.v r)
      ~level:l
  in
  check "night elf hunter 60" (at 3 4 60 = Some [| 52; 127; 91; 62; 70 |]);
  check "human paladin 60 spirit before The Human Spirit"
    (match at 2 1 60 with Some a -> a.(4) = 75 | None -> false);
  check "high order mage present" (Option.is_some (at 8 95 30));
  check "undead paladin present" (Option.is_some (at 2 5 45));
  check "no tauren mage" (Option.is_none (at 8 6 60));
  check "measured from 10"
    (match Curated.Base_stats.attributes_source ~level:10 with
    | Provenance.Measured _ -> true
    | _ -> false)

let () = finish ()
