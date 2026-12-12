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
    (Option.is_none (Icon.url { Icon.placeholder with name = "" }));
  finish ()
