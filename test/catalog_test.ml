open Everforge
open Check

let () =
  eq_str "build" Build.product "wowf";
  eq_int "nine classes" (List.length Class.all) 9;
  eq_int "ten playable races" (List.length Race.all) 10;
  let paladin = Class.get Class.paladin in
  eq_str "paladin token" paladin.token "PALADIN";
  check "paladin uses mana"
    (Power.equal (Class.primary_power paladin) Power.Mana);
  eq_str "paladin icon" paladin.icon.name "classicon_paladin";
  check "class by slug" (Option.is_some (Class.by_slug "warlock"));
  let skyborne = Race.get Race.high_order_skyborne in
  check "skyborne alliance" (Id.Faction.equal skyborne.faction Faction.alliance);
  eq_int "horde races" (List.length (Race.of_faction Faction.horde)) 5;
  eq_str "blizzard icon url"
    (Option.get
       (Icon.url
          {
            file_data_id = Id.File_data.v 136043;
            name = "spell_nature_healingwavelesser";
          }))
    "https://render.worldofwarcraft.com/classic-us/icons/56/spell_nature_healingwavelesser.jpg";
  eq_str "self-hosted icon url"
    (Option.get
       (Icon.url ~cdn:(Icon.Self_hosted "/everforge/")
          (Class.get Class.druid).icon))
    "/everforge/icons/classicon_druid.webp";
  check "icon without name has no url"
    (Option.is_none (Icon.url { Icon.placeholder with name = "" }))

(* Spells: known client values of this build. *)
let () =
  check "player closure is large" (Spell.count () > 4000);
  let lb = Spell.get (Id.Spell.v 403) in
  eq_str "lightning bolt name" lb.name "Lightning Bolt";
  eq_str "lightning bolt rank" lb.rank_text "Rank 1";
  let e0 = Option.get (Spell.effect_at lb 0) in
  eq_int "lightning bolt opcode" e0.opcode 2;
  check "lightning bolt base 16" (Float.equal e0.base_points 16.);
  eq_int "healing wave cast" (Spell.get (Id.Spell.v 331)).cast_time_ms 1500;
  check "unknown spell" (Option.is_none (Spell.find (Id.Spell.v 1)));
  check "search" (List.length (Spell.search "healing wave") >= 10)

(* Abilities: rank families and paths. *)
let () =
  let hw = Option.get (Ability.by_path "shaman/restoration/healing-wave") in
  eq_int "healing wave ranks" (Array.length hw.family.ranks) 9;
  eq_int "healing wave rank 1" (Id.Spell.to_int hw.family.ranks.(0).spell) 331;
  eq_int "healing wave rank 9 level" hw.family.ranks.(8).learned_at 56;
  check "healing wave rank 2 replaces rank 1"
    (match hw.family.ranks.(1).replaces with
    | Some s -> Id.Spell.to_int s = 331
    | None -> false);
  let lb = Option.get (Ability.highest_rank hw ~level:20) in
  eq_int "highest healing wave at 20" lb.number 4;
  check "hunter pet path" (Option.is_some (Ability.by_path "hunter/pets/claw"));
  check "racial path" (Option.is_some (Ability.by_path "races/orc/blood-fury"));
  check "published slug kept"
    (Option.is_some (Ability.by_path "druid/feral-combat/bear-form"));
  check "of_spell" (Option.is_some (Ability.of_spell (Id.Spell.v 8004)));
  let paths =
    List.map (fun (a : Ability.t) -> a.family.path) (Ability.all ())
  in
  eq_int "paths unique"
    (List.length (List.sort_uniq String.compare paths))
    (List.length paths);
  check "shaman families" (List.length (Ability.of_class Class.shaman) > 40)

(* Talents: the live trait trees. *)
let () =
  eq_int "nine trees" (List.length (Talent.trees ())) 9;
  check "shaman nodes" (List.length (Talent.of_class Class.shaman) >= 48);
  let sb = Option.get (Talent.by_path "hunter/beast-mastery/spirit-bond") in
  eq_int "spirit bond ranks" sb.max_ranks 2;
  eq_int "spirit bond row" sb.row 4;
  eq_int "spirit bond column" sb.column 0;
  eq_int "points at 10" (Talent.points_at_level 10) 1;
  eq_int "points at 60" (Talent.points_at_level 60) 51;
  eq_int "points at 9" (Talent.points_at_level 9) 0;
  eq_int "talented 5 at 5" (Talent.points_at_level ~talented:5 5) 1;
  eq_int "row 6 opens at 40" (Talent.level_for_row 6) 40;
  (* Build 71346 replaced Lava Burst in the live Shaman tree with Lightning Mastery. *)
  check "lava burst not a live talent"
    (Option.is_none (Talent.of_spell (Id.Spell.v 408490)));
  check "paths unique"
    (let ps =
       Array.to_list
         (Array.map (fun (n : Talent.node) -> n.path) (Talent.nodes ()))
     in
     List.length (List.sort_uniq String.compare ps) = List.length ps)

(* Items, pets, demons, Legacy. *)
let () =
  check "curated items" (Item.count () >= 49);
  let mace = Option.get (Item.by_slug "giant-mace") in
  (match Rules.Item_scaling.weapon_damage mace with
  | Some (lo, hi) ->
      check "giant mace min 25" (Float.equal lo 25.);
      check "giant mace max 38" (Float.equal hi 38.)
  | None -> check "giant mace has damage" false);
  let reaper = Option.get (Item.by_slug "arcanite-reaper") in
  (match Rules.Item_scaling.weapon_damage reaper with
  | Some (lo, hi) ->
      check "arcanite reaper 153-256"
        (Float.equal lo 153. && Float.equal hi 256.)
  | None -> check "arcanite reaper has damage" false);
  let hs = Option.get (Item.by_slug "hearthstone") in
  eq_int "hearthstone cooldown from its spell"
    (Item.effect_cooldown_ms (List.hd hs.effects))
    3_600_000;
  check "justice armor set" (Option.is_some (Item.set_by_slug "justice-armor"));
  eq_int "pet families" (List.length Creature_family.hunter_pets) 19;
  let dg = Option.get (Creature_family.Demon.by_slug "doomguard") in
  check "doomguard summoned by ritual of doom"
    (List.exists
       (fun (s, c) -> Id.Spell.to_int s = 18540 && c = 11859)
       dg.summons);
  let talented = Option.get (Curated.Legacy.by_slug "talented") in
  eq_int "talented ranks" talented.max_ranks 5;
  check "enchants" (Array.length Enchant.all > 100);
  check "every item has an English name"
    (List.for_all (fun (i : Item.t) -> not (String.equal i.name "")) Item.all);
  check "every family has a name"
    (List.for_all
       (fun (a : Ability.t) -> not (String.equal a.family.name ""))
       (Ability.all ()))

(* Talent-granted abilities open with their talent row, not the client's SpellLevel. *)
let () =
  let first path =
    let a = Option.get (Ability.by_path path) in
    Ability.unlock_level a (Option.get (Ability.rank a 1))
  in
  eq_int "Counterattack on row 4" (first "hunter/survival/counterattack") 25;
  eq_int "Blade Flurry on row 5" (first "rogue/combat/blade-flurry") 30;
  eq_int "Premeditation on row 3" (first "rogue/subtlety/premeditation") 20;
  let ca = Option.get (Ability.by_path "hunter/survival/counterattack") in
  eq_int "Counterattack rank 2 from the trainer"
    (Ability.unlock_level ca (Option.get (Ability.rank ca 2)))
    30;
  (* [learned_at] says the same for every family, and no later rank comes before it. *)
  List.iter
    (fun (a : Ability.t) ->
      let r = a.family.ranks in
      if Option.is_some a.family.talent then (
        eq_int
          (a.family.path ^ " learned_at")
          r.(0).learned_at
          (Ability.unlock_level a r.(0));
        Array.iter
          (fun (x : Ability.rank) ->
            check
              (a.family.path ^ " ranks after the talent")
              (x.learned_at >= r.(0).learned_at))
          r))
    (Ability.all ());
  eq_int "Stormstrike on row 3" (first "shaman/enhancement/stormstrike") 25;
  (* A quest reward opens with its quest (curation/learn-levels.tsv). *)
  eq_int "Study from a level 20 quest" (first "mage/comprehension/study") 20

(* Ranks no player can learn stay out of their family; ranks seen in live logs stay in. *)
let () =
  let ranks path =
    Array.length (Option.get (Ability.by_path path)).family.ranks
  in
  eq_int "Holy Shock's four ranks" (ranks "paladin/holy/holy-shock") 4;
  eq_int "Frostbolt without the AQ book" (ranks "mage/frost/frostbolt") 10;
  eq_int "Conjure Water without the lost book"
    (ranks "mage/arcane/conjure-water")
    7

(* Shots and stings leave with the ranged weapon: the client's -1000000 is an instant cast. *)
let () =
  List.iter
    (fun id ->
      let s = Spell.get (Id.Spell.v id) in
      eq_int (s.name ^ " is instant") s.cast_time_ms 0;
      check
        (s.name ^ " uses the ranged weapon")
        (Spell.is_ranged_weapon_attack s))
    [ 1978; 3044; 5116; 3043 ];
  Spell.iter (fun s ->
      if s.cast_time_ms < 0 then check (s.name ^ " has no negative cast") false)

(* The client's 32-bit floats read as the decimals Blizzard typed. *)
let () =
  let percent id =
    (List.hd (Spell.get (Id.Spell.v id)).costs).percent_of_base
  in
  check "13.9% of base mana" (Float.equal (percent 2643) 13.9);
  check "5.81% of base mana" (Float.equal (percent 1317257) 5.81)

(* The two quest relics raiders were measured with, and the Bear one beside them. *)
let () =
  List.iter
    (fun (slug, id) ->
      match Item.by_slug slug with
      | Some i -> eq_int slug (Id.Item.to_int i.id) id
      | None -> check slug false)
    [ ("totem-of-charged-flames", 263412); ("mark-of-ursendris", 263435) ]

(* Chunked lookup: every spell is found through its chunk's bounds; IDs between chunks and
   outside them are not. *)
let () =
  let missed = ref 0 and n = ref 0 in
  Spell.iter (fun s ->
      incr n;
      match Spell.find s.id with
      | Some s' when Id.Spell.equal s'.id s.id -> ()
      | _ -> incr missed);
  eq_int "every spell found by ID" !missed 0;
  eq_int "spell count" !n (Spell.count ());
  check "before the first chunk" (Option.is_none (Spell.find (Id.Spell.v 1)));
  check "after the last chunk"
    (Option.is_none (Spell.find (Id.Spell.v 99_999_999)))

(* Art: every image of the data has its file in assets/, and the lookups answer for every
   playable class, race, faction, talent tab, role and magic school. *)
let () =
  let root = "../assets/" in
  let exists (i : Art.image) = Sys.file_exists (root ^ i.path) in
  let all = Art.all () in
  check "art: every image has its file" (List.for_all exists all);
  check "art: class portraits"
    (List.for_all
       (fun (c : Class.t) -> Option.is_some (Art.class_portrait c.id))
       Class.all);
  check "art: race portraits, both sexes"
    (List.for_all
       (fun (r : Race.t) ->
         Option.is_some (Art.race_portrait r.id)
         && Option.is_some (Art.race_portrait ~female:true r.id))
       Race.all);
  check "art: faction emblems"
    (Option.is_some (Art.faction_emblem Faction.alliance)
    && Option.is_some (Art.faction_emblem Faction.horde));
  check "art: every talent tab has a background and an icon"
    (List.for_all
       (fun (c : Class.t) ->
         List.for_all
           (fun (tab, _, _) ->
             Option.is_some (Art.talent_background ~tab)
             && Option.is_some (Art.talent_tab_icon ~tab))
           (Talent.tree c.id).tabs)
       Class.all);
  check "art: roles"
    (List.for_all (fun r -> exists (Art.role r)) [ Art.Tank; Healer; Damage ]);
  (* Every magic school has an icon, every one but Holy a resistance icon. *)
  check "art: schools"
    (List.length (List.filter_map Art.school School.all) = 6
    && List.length (List.filter_map Art.resistance School.all) = 5);
  Printf.printf "art: %d images, all present\n" (List.length all)

(* Cooldowns: the longer of the spell's own and its category's (SpellCooldowns). *)
let () =
  let ms id = Spell.cooldown_ms (Spell.get (Id.Spell.v id)) in
  eq_int "Vanish: category only" (ms 1856) 300_000;
  eq_int "Earth Shock: category only" (ms 8042) 6_000;
  eq_int "Freezing Trap: category only" (ms 1499) 30_000;
  eq_int "Shield Wall: its own" (ms 871) 900_000;
  eq_int "Recklessness: its own" (ms 1719) 1_800_000;
  eq_int "Retaliation: its own" (ms 20230) 900_000;
  eq_int "Riposte: 6 s of its own, 1 s on its category" (ms 14251) 6_000;
  eq_int "Fireball" (ms 133) 0

(* Provenance: every source's address and date, whatever its kind. *)
let () =
  let url s = Option.value ~default:"" (Provenance.url s) in
  eq_str "an official note's address"
    (url (Official_notes { url = "https://a.b/c"; date = "2026-10-01" }))
    "https://a.b/c";
  eq_str "an address inside a note"
    (url
       (Measured
          { date = "2026-10-01"; note = "see (https://a.b/c.md): 3 of 3" }))
    "https://a.b/c.md";
  check "no address" (Option.is_none (Provenance.url (Assumption "guess")));
  List.iter
    (fun (c : Correction.t) ->
      match c.source with
      | Official_notes _ ->
          check
            ("official fact with its address: " ^ c.origin)
            (Option.is_some (Provenance.url c.source)
            && Option.is_some (Provenance.date c.source))
      | _ -> ())
    (Correction.all ())

let () = finish ()
