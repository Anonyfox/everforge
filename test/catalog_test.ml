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
       (Icon.url ~cdn:(Icon.Self_hosted "/icons/") (Class.get Class.druid).icon))
    "/icons/classicon_druid.webp";
  check "icon without name has no url"
    (Option.is_none (Icon.url { Icon.placeholder with name = "" }))

(* Spells (rung 2.3): known client values of this build. *)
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

(* Abilities (rung 2.4): rank families and paths. *)
let () =
  let hw = Option.get (Ability.by_path "shaman/restoration/healing-wave") in
  eq_int "healing wave ranks" (Array.length hw.family.ranks) 10;
  eq_int "healing wave rank 1" (Id.Spell.to_int hw.family.ranks.(0).spell) 331;
  eq_int "healing wave rank 10 level" hw.family.ranks.(9).learned_at 60;
  check "healing wave rank 2 replaces rank 1"
    (match hw.family.ranks.(1).replaces with
    | Some s -> Id.Spell.to_int s = 331
    | None -> false);
  let lb = Option.get (Ability.highest_rank hw ~level:20) in
  eq_int "highest healing wave at 20" lb.number 4;
  check "hunter pet path" (Option.is_some (Ability.by_path "hunter/pets/claw"));
  check "racial path" (Option.is_some (Ability.by_path "races/orc/blood-fury"));
  check "published slug kept" (Option.is_some (Ability.by_path "druid/feral-combat/bear-form"));
  check "of_spell" (Option.is_some (Ability.of_spell (Id.Spell.v 8004)));
  let paths = List.map (fun (a : Ability.t) -> a.family.path) Ability.all in
  eq_int "paths unique" (List.length (List.sort_uniq String.compare paths)) (List.length paths);
  check "shaman families" (List.length (Ability.of_class Class.shaman) > 40)

let () = finish ()
