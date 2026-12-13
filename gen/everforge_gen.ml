(* everforge_gen <inputs-dir> <target.ml>...

   Writes each requested data module from the DB2 snapshot. Output depends only on the
   snapshot and the curated roots in this directory, so the build is deterministic.

   Implemented now: build_info, icons, factions, power_types, classes, races, skill_lines.
   It adds spells, abilities, talents, items, item sets and enchants. *)

open Printf
open Ctx

let build_info ctx b =
  let manifest =
    In_channel.with_open_bin
      (Filename.concat ctx.dir "manifest.json")
      In_channel.input_all
  in
  let field k =
    let re = Str.regexp (sprintf "\"%s\": \"\\([^\"]*\\)\"" k) in
    ignore (Str.search_forward re manifest 0);
    Str.matched_group 1 manifest
  in
  bprintf b "let product = %S\nlet version = %S\nlet locale = %S\n"
    (field "product") (field "version") (field "locale")

let factions ctx b =
  let t = table ctx "FactionGroup" in
  let id = Table.int t "ID"
  and name = Table.str t "Name_lang"
  and tok = Table.str t "InternalName" in
  bprintf b "let all : Schema.faction list = [\n";
  Array.iter
    (fun r ->
      if name r <> "" then
        bprintf b "  { id = Id.Faction.Faction %d; name = %S; token = %S };\n"
          (id r) (name r) (tok r))
    t.rows;
  bprintf b "]\n"

let power_types ctx b =
  let t = table ctx "PowerType" in
  let e = Table.int t "PowerTypeEnum"
  and tok = Table.str t "NameGlobalStringTag" in
  let mx = Table.int t "MaxBasePower" and rp = Table.float t "RegenPeace" in
  let rc = Table.float t "RegenCombat"
  and ri = Table.int t "RegenInterruptTimeMS" in
  bprintf b "let all : Schema.power_type list = [\n";
  Array.iter
    (fun r ->
      bprintf b
        "  { power = Power.of_client %d; token = %S; max_base = %d; \
         regen_peace = %s; regen_combat = %s; regen_interrupt_ms = %d };\n"
        (e r) (tok r) (mx r)
        (Emit.float (rp r))
        (Emit.float (rc r))
        (ri r))
    t.rows;
  bprintf b "]\n"

(* SkillRaceClassInfo rows of the equipment skills: which classes and races may use an armor
   type, a weapon type or Dual Wield, and from which level (Plate Mail at 40 for Warriors and
   Paladins; Dual Wield at 10 for Rogues, 20 for Warriors and Hunters, from the start for
   Shamans in Forever). *)
let equipment_skills =
  [
    43;
    44;
    45;
    46;
    54;
    55;
    118;
    136;
    160;
    172;
    173;
    176;
    226;
    228;
    229;
    293;
    413;
    414;
    415;
    433;
    473;
  ]

let skill_access ctx b =
  let t = table ctx "SkillRaceClassInfo" in
  let i = Table.int t in
  bprintf b
    "(* skill line, class mask, race masks (two words, -1 every race), \
     availability, min level *)\n\
     let rows : (int * int * int * int * int * int) array = [|\n";
  Array.iter
    (fun r ->
      let skill = i "SkillID" r in
      if List.mem skill equipment_skills then
        bprintf b "  (%d, %d, %d, %d, %d, %d);\n" skill (i "ClassMask" r)
          (i "RaceMasks_0" r) (i "RaceMasks_1" r) (i "Availability" r)
          (i "MinLevel" r))
    t.rows;
  bprintf b "|]\n"

let classes ctx b =
  let t = table ctx "ChrClasses" in
  let g = Table.int t and s = Table.str t in
  let xp = table ctx "ChrClassesXPowerTypes" in
  let xp_class = Table.int xp "ClassID"
  and xp_power = Table.int xp "PowerType" in
  let pt = table ctx "PowerType" in
  let pt_enum = Table.int pt "PowerTypeEnum" in
  (* ChrClassesXPowerTypes.PowerType is the PowerTypeEnum; DisplayPower is the primary. *)
  ignore pt_enum;
  let rows =
    Array.to_list t.rows |> List.sort (fun a c -> compare (g "ID" a) (g "ID" c))
  in
  let names = ref [] in
  bprintf b "let all : Schema.class_ list = [\n";
  List.iter
    (fun r ->
      let id = g "ID" r in
      let primary = g "DisplayPower" r in
      let others =
        Array.to_list xp.rows
        |> List.filter (fun x -> xp_class x = id && xp_power x <> primary)
        |> List.map xp_power |> List.sort_uniq compare
      in
      let powers = primary :: others in
      let slug = slugify (s "Name_lang" r) in
      names := (slug, id) :: !names;
      bprintf b
        "  { id = Id.Class.Class %d; name = %S; token = %S; slug = %S;\n\
        \    color = { r = %d; g = %d; b = %d }; icon = %s;\n\
        \    powers = [%s]; spell_class_set = %d; armor_mask = %d; roles_mask \
         = %d;\n\
        \    attack_power_per_strength = %d; attack_power_per_agility = %d;\n\
        \    ranged_attack_power_per_agility = %d };\n"
        id (s "Name_lang" r) (s "Filename" r) slug (g "ClassColorR" r)
        (g "ClassColorG" r) (g "ClassColorB" r)
        (icon ctx (g "IconFileDataID" r))
        (String.concat "; " (List.map (sprintf "Power.of_client %d") powers))
        (g "SpellClassSet" r) (g "ArmorTypeMask" r) (g "RolesMask" r)
        (g "AttackPowerPerStrength" r)
        (g "AttackPowerPerAgility" r)
        (g "RangedAttackPowerPerAgility" r))
    rows;
  bprintf b "]\n\n(* Named IDs, so callers can write [Class.paladin]. *)\n";
  List.iter
    (fun (slug, id) ->
      bprintf b "let %s = Id.Class.Class %d\n"
        (String.map (function '-' -> '_' | c -> c) slug)
        id)
    (List.rev !names)

let races ctx b =
  let t = table ctx "ChrRaces" in
  let g = Table.int t and s = Table.str t in
  let names = ref [] in
  bprintf b "let all : Schema.race list = [\n";
  Array.iter
    (fun r ->
      let id = g "ID" r in
      if List.mem id Roots.playable_races then begin
        let slug =
          match Roots.race_slug id with
          | "" -> slugify (s "Name_lang" r)
          | x -> x
        in
        names := (slug, id) :: !names;
        (* ChrRaces.Alliance: 0 Alliance, 1 Horde; FactionGroup: 2 Alliance, 3 Horde. *)
        let faction =
          match g "Alliance" r with
          | 0 -> 2
          | 1 -> 3
          | n -> failwith (sprintf "race %d: side %d" id n)
        in
        bprintf b
          "  { id = Id.Race.Race %d; name = %S; token = %S; slug = %S; faction \
           = Id.Faction.Faction %d;\n\
          \    playable = true; creature_type = %d; flags = %d; race_bit = %d };\n"
          id (s "Name_lang" r) (s "ClientFileString" r) slug faction
          (g "CreatureType" r)
          (i32 (g "Flags" r))
          (g "PlayableRaceBit" r)
      end)
    t.rows;
  bprintf b "]\n\n(* Named IDs, so callers can write [Race.night_elf]. *)\n";
  List.iter
    (fun (slug, id) ->
      bprintf b "let %s = Id.Race.Race %d\n"
        (String.map (function '-' -> '_' | c -> c) slug)
        id)
    (List.rev !names)

let skill_lines ctx b =
  let t = table ctx "SkillLine" in
  let g = Table.int t and s = Table.str t in
  bprintf b "let all : Schema.skill_line list = [\n";
  Array.iter
    (fun r ->
      let parent = g "ParentSkillLineID" r and ic = g "SpellIconFileID" r in
      bprintf b
        "  { id = Id.Skill_line.Skill_line %d; name = %S; category = %d; \
         parent = %s; icon = %s };\n"
        (g "ID" r) (s "DisplayName_lang" r) (g "CategoryID" r)
        (if parent = 0 then "None"
         else sprintf "Some (Id.Skill_line.Skill_line %d)" parent)
        (if ic = 0 then "None" else sprintf "Some %s" (icon ctx ic)))
    t.rows;
  bprintf b "]\n"

let generators =
  [
    ("build_info", build_info);
    ("factions_data", factions);
    ("power_types_data", power_types);
    ("skill_access_data", skill_access);
    ("classes_data", classes);
    ("races_data", races);
    ("skill_lines_data", skill_lines);
    ("skill_line_abilities_data", Spells.skill_line_abilities);
    ("abilities_data", Abilities.generate);
    ("talents_data", Talents.generate);
    ("availability_data", Curation.availability_module);
    ("items_data", Items.items);
    ("enchants_data", Items.enchants);
    ("creature_families_data", Items.creature_families);
    ("item_tables_data", Items.item_tables);
    ("demons_data", Items.demons);
    ("legacy_data", Talents.legacy);
    ("game_tables_data", Items.game_tables);
    ("base_attributes_data", Curation.base_attributes);
    ("sheet_curves_data", Curation.sheet_curves);
    ("presets_data", Curation.presets);
    ("corrections_data", Curation.corrections);
    ("mounts_data", Items.mounts);
    ("art_data", Art.generate);
    ("test_items_data", Items.test_items);
  ]
  @ Spells.generators

(* Tables the JavaScript bundle should not build at import: every top-level [let] of these
   modules becomes a [lazy] value, which Melange compiles to a function body that V8 only
   pre-parses until first use (the cold-import budget). The spell chunks do the same in
   Spells. Small tables stay plain values. *)
let deferred =
  [
    "abilities_data";
    "skill_line_abilities_data";
    "skill_lines_data";
    "talents_data";
    "corrections_data";
  ]

(* [let name : ty = expr] -> [let name : ty Lazy.t = lazy (expr)], for every top-level let. *)
let defer text =
  let lines = String.split_on_char '\n' text in
  let b = Buffer.create (String.length text + 1024) in
  let open_ = ref false in
  let close () =
    if !open_ then (
      Buffer.add_string b ")\n";
      open_ := false)
  in
  List.iter
    (fun l ->
      if String.length l > 4 && String.sub l 0 4 = "let " then begin
        close ();
        let eq = String.index l '=' in
        let head = String.trim (String.sub l 0 eq) in
        let rest = String.sub l (eq + 1) (String.length l - eq - 1) in
        let head =
          match String.index_opt head ':' with
          | Some c ->
              String.sub head 0 c ^ ": ("
              ^ String.trim
                  (String.sub head (c + 1) (String.length head - c - 1))
              ^ ") Lazy.t"
          | None -> head
        in
        Buffer.add_string b (head ^ " = lazy (" ^ rest ^ "\n");
        open_ := true
      end
      else (
        Buffer.add_string b l;
        Buffer.add_char b '\n'))
    lines;
  close ();
  Buffer.contents b

let () =
  match Array.to_list Sys.argv with
  | _ :: dir :: targets ->
      let ctx = { dir; tables = Hashtbl.create 64 } in
      List.iter
        (fun target ->
          let name = Filename.(chop_extension (basename target)) in
          let gen =
            match List.assoc_opt name generators with
            | Some g -> g
            | None -> failwith ("no generator for " ^ name)
          in
          let b = Buffer.create 65536 in
          Emit.header b ~what:(Filename.basename dir);
          bprintf b "[@@@ocaml.warning \"-32-33\"]\nopen Everforge_basics\n\n";
          gen ctx b;
          let text = Buffer.contents b in
          let text = if List.mem name deferred then defer text else text in
          Out_channel.with_open_bin target (fun oc -> output_string oc text))
        targets
  | _ ->
      prerr_endline "usage: everforge_gen <inputs-dir> <target.ml>...";
      exit 2
