(* Items, item sets, enchantments (PLAN rung 2.7) and creature families (rung 2.8).

   Items and sets ship only from curation/scope (D10); a scoped set brings its items, which take
   the set's slug with their own name when the scope does not list them. Enchantments are every
   one the spell closure applies plus the scoped ones. Item stat values, armor and weapon damage
   are not stored by this client: [stat_alloc], [quality_modifier], [damage_variance] and
   [delay_ms] are the inputs Rules.Item_scaling turns into numbers. *)

open Printf
open Ctx

let sid n = sprintf "Id.Spell.Spell %d" n

let rec items ctx b =
  items_with ctx b
    ~scoped:
      (let s, _, _, _ = Scope.load ctx in
       s)
    ~with_sets:true

(* The reference sample of the rules exam (curation/scope/test-items.tsv), test-only. *)
and test_items ctx b =
  items_with ctx b
    ~scoped:(Scope.items_of_file ctx "scope/test-items.tsv")
    ~with_sets:false

and items_with ctx b ~scoped ~with_sets =
  let _, sets, _, _ = Scope.load ctx in
  let sets = if with_sets then sets else [] in
  let it = table ctx "Item" and sp = table ctx "ItemSparse" in
  let it_idx = Table.index it "ID" and sp_idx = Table.index sp "ID" in
  let name id = Table.str sp "Display_lang" (Hashtbl.find sp_idx id) in
  (* Scoped items first, then set members the scope does not list. *)
  let listed = Hashtbl.create 64 in
  List.iter (fun (i : Scope.item) -> Hashtbl.replace listed i.id ()) scoped;
  let from_sets =
    List.concat_map
      (fun (s : Scope.set) ->
        Scope.set_items ctx s
        |> List.filter (fun id -> not (Hashtbl.mem listed id))
        |> List.map (fun id ->
            { Scope.id; slug = rust_slug (name id); group = "set-piece" }))
      sets
  in
  let all =
    List.sort (fun (a : Scope.item) c -> compare a.id c.id) (scoped @ from_sets)
  in
  let xe = table ctx "ItemXItemEffect" in
  let by_item = Table.group xe "ItemID" in
  let et = table ctx "ItemEffect" in
  let effects = Table.index et "ID" in
  let races = table ctx "ChrRaces" in
  let race_bits =
    Array.to_list races.rows
    |> List.filter_map (fun r ->
        let id = Table.int races "ID" r in
        if List.mem id Roots.playable_races then
          Some (Table.int races "PlayableRaceBit" r, id)
        else None)
  in
  let races_of lo hi =
    if (lo = 0 && hi = 0) || (lo = -1 && hi = -1) then []
    else
      List.filter_map
        (fun (bit, id) ->
          let w = if bit < 32 then lo else hi in
          if w land (1 lsl (bit mod 32)) <> 0 then Some id else None)
        race_bits
      |> List.sort compare
  in
  (* Icon: Item.IconFileDataID when set, else the default icon of the item's first appearance
     (ItemModifiedAppearance by OrderIndex -> ItemAppearance). *)
  let ima = table ctx "ItemModifiedAppearance"
  and ia = table ctx "ItemAppearance" in
  let ia_idx = Table.index ia "ID" in
  let appearances = Table.group ima "ItemID" in
  let appearance_icon id =
    match
      Option.value ~default:[] (Hashtbl.find_opt appearances id)
      |> List.sort (fun a c ->
          compare (Table.int ima "OrderIndex" a) (Table.int ima "OrderIndex" c))
    with
    | r :: _ -> (
        match Hashtbl.find_opt ia_idx (Table.int ima "ItemAppearanceID" r) with
        | Some a -> Table.int ia "DefaultIconFileDataID" a
        | None -> 0)
    | [] -> 0
  in
  let item_icon id ir =
    match Table.int it "IconFileDataID" ir with
    | 0 -> appearance_icon id
    | n -> n
  in
  let set_of = Hashtbl.create 64 in
  List.iter
    (fun (s : Scope.set) ->
      List.iter
        (fun i -> Hashtbl.replace set_of i s.set_id)
        (Scope.set_items ctx s))
    sets;
  bprintf b "let items : Schema.item array = [|\n";
  List.iter
    (fun (i : Scope.item) ->
      let r = Hashtbl.find sp_idx i.id and ir = Hashtbl.find it_idx i.id in
      let g = Table.int sp and f = Table.float sp in
      let stats =
        List.init 10 (fun k ->
            ( g (sprintf "StatModifier_bonusStat_%d" k) r,
              g (sprintf "StatPercentEditor_%d" k) r ))
        |> List.filter (fun (code, alloc) -> code >= 0 && alloc <> 0)
      in
      let effs =
        Option.value ~default:[] (Hashtbl.find_opt by_item i.id)
        |> List.filter_map (fun x ->
            Hashtbl.find_opt effects (Table.int xe "ItemEffectID" x))
        |> List.sort (fun a c ->
            compare
              (Table.int et "LegacySlotIndex" a)
              (Table.int et "LegacySlotIndex" c))
        |> List.map (fun e ->
            let ge = Table.int et in
            sprintf
              "{ trigger = %d; spell = %s; charges = %d; cooldown_ms = %d; \
               category_cooldown_ms = %d; category = %d }"
              (ge "TriggerType" e)
              (sid (ge "SpellID" e))
              (ge "Charges" e) (ge "CoolDownMSec" e)
              (ge "CategoryCoolDownMSec" e)
              (ge "SpellCategoryID" e))
      in
      bprintf b
        "  { id = Id.Item.Item %d; slug = %S; group = %S; name = %S; \
         description = %S;\n\
        \    icon = %s; quality = %d; item_level = %d; required_level = %d;\n\
        \    class_id = %d; subclass_id = %d; inventory_type = %d; material = \
         %d; bonding = %d;\n\
        \    allowable_class = %d; allowable_races = %s;\n\
        \    stat_alloc = %s;\n\
        \    damage_variance = %s; quality_modifier = %s; delay_ms = %d; \
         damage_school = %d;\n\
        \    item_set = %s; effects = %s;\n\
        \    required_skill = (%d, %d); max_stack = %d; sell_price = %d; flags \
         = %s; pet_food = %d };\n"
        i.id i.slug i.group (name i.id)
        (Table.str sp "Description_lang" r)
        (icon ctx (item_icon i.id ir))
        (g "OverallQualityID" r) (g "ItemLevel" r) (g "RequiredLevel" r)
        (Table.int it "ClassID" ir)
        (Table.int it "SubclassID" ir)
        (g "InventoryType" r) (g "Material" r) (g "Bonding" r)
        (i32 (g "AllowableClass" r))
        (Emit.list
           (sprintf "Id.Race.Race %d")
           (races_of
              (i32 (g "AllowableRace_0" r))
              (i32 (g "AllowableRace_1" r))))
        (Emit.list
           (fun (c, a) -> sprintf "(Stat.item_of_client %d, %d)" c a)
           stats)
        (Emit.float (f "DmgVariance" r))
        (Emit.float (f "QualityModifier" r))
        (g "ItemDelay" r) (g "DamageType" r)
        (match Hashtbl.find_opt set_of i.id with
        | Some s -> sprintf "Some (Id.Item_set.Item_set %d)" s
        | None -> "None")
        (Emit.list Fun.id effs) (g "RequiredSkill" r) (g "RequiredSkillRank" r)
        (g "Stackable" r) (g "SellPrice" r)
        (Emit.array string_of_int
           (List.init 5 (fun k -> i32 (g (sprintf "Flags_%d" k) r))))
        (Table.int it "ItemPetFoodID" ir))
    all;
  bprintf b "|]\n\nlet sets : Schema.item_set array = [|\n";
  let st = table ctx "ItemSet" and iss = table ctx "ItemSetSpell" in
  let st_idx = Table.index st "ID" in
  List.iter
    (fun (s : Scope.set) ->
      let r = Hashtbl.find st_idx s.set_id in
      let bonuses =
        Array.to_list iss.rows
        |> List.filter (fun x -> Table.int iss "ItemSetID" x = s.set_id)
        |> List.map (fun x ->
            (Table.int iss "Threshold" x, Table.int iss "SpellID" x))
        |> List.sort compare
      in
      bprintf b
        "  { id = Id.Item_set.Item_set %d; slug = %S; name = %S; items = %s; \
         bonuses = %s };\n"
        s.set_id s.set_slug
        (Table.str st "Name_lang" r)
        (Emit.list (sprintf "Id.Item.Item %d") (Scope.set_items ctx s))
        (Emit.list (fun (n, sp) -> sprintf "(%d, %s)" n (sid sp)) bonuses))
    sets;
  bprintf b "|]\n";
  eprintf "items: %d items (%d from sets), %d sets\n%!" (List.length all)
    (List.length from_sets) (List.length sets)

let enchants ctx b =
  let ids = Spells.enchants_of ctx (Spells.closure_ids ctx) in
  let t = table ctx "SpellItemEnchantment" in
  let idx = Table.index t "ID" in
  let g = Table.int t in
  bprintf b "let all : Schema.enchant array = [|\n";
  let n = ref 0 in
  List.iter
    (fun id ->
      match Hashtbl.find_opt idx id with
      | None ->
          eprintf
            "enchants: %d is applied by a spell but missing from \
             SpellItemEnchantment\n"
            id
      | Some r ->
          incr n;
          let effects =
            List.init 3 (fun i ->
                ( g (sprintf "Effect_%d" i) r,
                  g (sprintf "EffectPointsMin_%d" i) r,
                  g (sprintf "EffectArg_%d" i) r ))
            |> List.filter (fun (k, _, _) -> k > 0)
          in
          let ic = g "IconFileDataID" r in
          bprintf b
            "  { id = Id.Enchant.Enchant %d; name = %S; effects = %s; charges \
             = %d; duration_s = %d; min_level = %d; required_skill = (%d, %d); \
             icon = %s };\n"
            id
            (Table.str t "Name_lang" r)
            (Emit.list
               (fun (k, p, a) ->
                 sprintf "{ kind = %d; points = %d; arg = %d }" k p a)
               effects)
            (g "Charges" r) (g "Duration" r) (g "MinLevel" r)
            (g "RequiredSkillID" r) (g "RequiredSkillRank" r)
            (if ic > 0 then sprintf "Some %s" (icon ctx ic) else "None"))
    ids;
  bprintf b "|]\n";
  eprintf "enchants: %d\n%!" !n

(* Creature families with a pet skill line: Hunter pets and the Warlock demon families. *)
let creature_families ctx b =
  let cf = table ctx "CreatureFamily" in
  bprintf b "let all : Schema.creature_family array = [|\n";
  let n = ref 0 in
  Array.iter
    (fun r ->
      let id = Table.int cf "ID" r in
      let l0 = Table.int cf "SkillLine_0" r
      and l1 = Table.int cf "SkillLine_1" r in
      let fam_name = Table.str cf "Name_lang" r in
      if l0 > 0 && id <> 28 (* Remote Control *) then begin
        incr n;
        bprintf b
          "  { id = Id.Creature_family.Creature_family %d; slug = %S; name = \
           %S; icon = %s;\n\
          \    skill_lines = %s; diet_mask = %d; pet_talent_type = %d; demon = \
           %b };\n"
          id (rust_slug fam_name) fam_name
          (icon ctx (Table.int cf "IconFileID" r))
          (Emit.list
             (sprintf "Id.Skill_line.Skill_line %d")
             (List.filter (fun l -> l > 0) [ l0; l1 ]))
          (Table.int cf "PetFoodMask" r)
          (Table.int cf "PetTalentType" r)
          (List.mem id Roots.demon_families)
      end)
    cf.rows;
  bprintf b "|]\n";
  eprintf "creature families: %d\n%!" !n

(* Warlock demons (gen/roots.ml), with the creature each summon spell creates:
   SPELL_EFFECT_SUMMON (28) and SUMMON_PET (56) name it in their misc value. *)
let demons ctx b =
  let tb = Spells.load ctx in
  let et, _ = tb.effects in
  (* The summon may sit behind triggered spells (Ritual of Doom, Curse of Doom's death trigger):
     follow EffectTriggerSpell up to three steps. *)
  let rec creature depth s =
    let rows = Spells.all_rows tb.effects s in
    match
      List.find_map
        (fun r ->
          if List.mem (Table.int et "Effect" r) [ 28; 56 ] then
            Some (Table.int et "EffectMiscValue_0" r)
          else None)
        rows
    with
    | Some c -> Some c
    | None when depth < 3 ->
        List.find_map
          (fun r ->
            let t = Table.int et "EffectTriggerSpell" r in
            if t > 0 && t <> s then creature (depth + 1) t else None)
          rows
    | None -> None
  in
  let creature = creature 0 in
  bprintf b "let all : Schema.demon array = [|\n";
  List.iter
    (fun (slug, name, line, family, spells) ->
      let summons =
        List.map
          (fun (s, via) ->
            match creature via with
            | Some c -> (s, c)
            | None ->
                failwith
                  (sprintf "demons: spell %d summons nothing in this build" via))
          spells
      in
      bprintf b
        "  { slug = %S; name = %S; skill_line = Id.Skill_line.Skill_line %d; \
         family = %s; summons = %s };\n"
        slug name line
        (match family with
        | Some f -> sprintf "Some (Id.Creature_family.Creature_family %d)" f
        | None -> "None")
        (Emit.list (fun (s, c) -> sprintf "(%s, %d)" (sid s) c) summons))
    Roots.demons;
  bprintf b "|]\n"

(* Item-level tables Rules.Item_scaling derives numbers from: one row per item level with one
   value per quality (0 poor .. 6 heirloom), or per armor type, or per slot. *)
let item_tables ctx b =
  let by_level name cols =
    let t = table ctx name in
    Array.to_list t.rows
    |> List.map (fun r ->
        (Table.int t "ItemLevel" r, List.map (fun c -> Table.float t c r) cols))
    |> List.sort compare
  in
  let quality = List.init 7 (sprintf "Quality_%d") in
  let emit name rows =
    bprintf b "let %s : (int * float array) array = [|\n" name;
    List.iter
      (fun (k, vs) -> bprintf b "  (%d, %s);\n" k (Emit.array Emit.float vs))
      rows;
    bprintf b "|]\n\n"
  in
  List.iter
    (fun (n, t) -> emit n (by_level t quality))
    [
      ("one_hand", "ItemDamageOneHand");
      ("one_hand_caster", "ItemDamageOneHandCaster");
      ("two_hand", "ItemDamageTwoHand");
      ("two_hand_caster", "ItemDamageTwoHandCaster");
      ("ranged", "ItemDamageRanged");
      ("thrown", "ItemDamageThrown");
      ("wand", "ItemDamageWand");
      ("ammo", "ItemDamageAmmo");
      ("armor_shield", "ItemArmorShield");
    ];
  emit "armor_total"
    (by_level "ItemArmorTotal" [ "Cloth"; "Leather"; "Mail"; "Plate" ]);
  let keyed name cols =
    let t = table ctx name in
    Array.to_list t.rows
    |> List.map (fun r ->
        (Table.int t "ID" r, List.map (fun c -> Table.float t c r) cols))
    |> List.sort compare
  in
  emit "armor_quality"
    (keyed "ItemArmorQuality" (List.init 7 (sprintf "Qualitymod_%d")));
  emit "armor_location"
    (keyed "ArmorLocation"
       [
         "Clothmodifier";
         "Leathermodifier";
         "Chainmodifier";
         "Platemodifier";
         "Modifier";
       ]);
  emit "rand_prop_points"
    (keyed "RandPropPoints"
       (List.init 5 (sprintf "EpicF_%d")
       @ List.init 5 (sprintf "SuperiorF_%d")
       @ List.init 5 (sprintf "GoodF_%d")))

(* Game tables from the client's CASC (ingest/gametables.mjs). Only tables validated against
   in-game measurements are shipped: base health and mana per class and level, health per
   Stamina, combat ratings, experience. armormitigationbylvl is a retail leftover Forever does
   not use (it is a fifth of the armor constant measured in game). *)
let game_tables ctx b =
  let dir = Filename.concat ctx.dir "gametables" in
  let read name =
    let ic =
      Unix.open_process_args_in "gzip"
        [| "gzip"; "-dc"; Filename.concat dir (name ^ ".txt.gz") |]
    in
    let s = In_channel.input_all ic in
    ignore (Unix.close_process_in ic);
    match String.split_on_char '\n' (String.trim s) with
    | h :: rows ->
        ( Array.of_list (String.split_on_char '\t' h),
          List.map (fun r -> Array.of_list (String.split_on_char '\t' r)) rows
        )
    | [] -> failwith ("empty game table " ^ name)
  in
  let cls = table ctx "ChrClasses" in
  let classes =
    Array.to_list cls.rows
    |> List.map (fun r -> (Table.int cls "ID" r, Table.str cls "Name_lang" r))
    |> List.sort compare
  in
  let by_class name =
    let h, rows = read name in
    let rows = List.filter (fun r -> int_of_string r.(0) <= 60) rows in
    bprintf b
      "(* %s: [class ID][level 1-60], index 0 unused. *)\n\
       let %s : int array array = [|\n"
      name name;
    let max_id = List.fold_left (fun m (id, _) -> max m id) 0 classes in
    for id = 0 to max_id do
      match List.assoc_opt id classes with
      | None -> bprintf b "  [||];\n"
      | Some n -> (
          match Array.find_index (String.equal n) h with
          | None -> failwith (sprintf "game table %s has no column %s" name n)
          | Some c ->
              bprintf b "  [|0; %s|]; (* %s *)\n"
                (String.concat "; "
                   (List.map
                      (fun r ->
                        string_of_int (int_of_float (float_of_string r.(c))))
                      rows))
                n)
    done;
    bprintf b "|]\n\n"
  in
  by_class "basemp";
  by_class "basehp";
  let per_level name col =
    let h, rows = read name in
    let c = Option.get (Array.find_index (String.equal col) h) in
    let rows = List.filter (fun r -> int_of_string r.(0) <= 60) rows in
    bprintf b "let %s : float array = [|0.0; %s|]\n\n"
      (String.lowercase_ascii
         (String.map (function ' ' | '-' -> '_' | x -> x) (name ^ "_" ^ col)))
      (String.concat "; "
         (List.map (fun r -> Emit.float (float_of_string r.(c))) rows))
  in
  per_level "hppersta" "Health";
  per_level "xp" "Total";
  let h, rows = read "combatratings" in
  let rows = List.filter (fun r -> int_of_string r.(0) <= 60) rows in
  bprintf b
    "(* combatratings: rating points per 1%% ([level 1-60]) for each rating \
     column. *)\n";
  bprintf b "let combat_rating_names : string array = %s\n\n"
    (Emit.array (sprintf "%S") (List.tl (Array.to_list h)));
  bprintf b "let combat_ratings : float array array = [|\n  [||];\n";
  List.iter
    (fun r ->
      bprintf b "  %s;\n"
        (Emit.array
           (fun x -> Emit.float (float_of_string x))
           (List.tl (Array.to_list r))))
    rows;
  bprintf b "|]\n"

(* Mounts whose summon spell ships, with their capabilities (Mount -> MountTypeXCapability ->
   MountCapability, by OrderIndex). *)
let mounts ctx b =
  let closure = Spells.closure_ids ctx in
  let shipped = Hashtbl.create 8192 in
  List.iter (fun s -> Hashtbl.replace shipped s ()) closure;
  let m = table ctx "Mount"
  and x = table ctx "MountTypeXCapability"
  and c = table ctx "MountCapability" in
  let caps = Table.index c "ID" in
  let by_type = Table.group x "MountTypeID" in
  let opt n = if n > 0 then sprintf "Some (%s)" (sid n) else "None" in
  bprintf b "let all : Schema.mount array = [|\n";
  let n = ref 0 in
  Array.to_list m.rows
  |> List.sort (fun a c ->
      compare (Table.int m "SourceSpellID" a) (Table.int m "SourceSpellID" c))
  |> List.iter (fun r ->
      let spell = Table.int m "SourceSpellID" r in
      if Hashtbl.mem shipped spell then begin
        incr n;
        let cs =
          Option.value ~default:[]
            (Hashtbl.find_opt by_type (Table.int m "MountTypeID" r))
          |> List.sort (fun a d ->
              compare (Table.int x "OrderIndex" a) (Table.int x "OrderIndex" d))
          |> List.filter_map (fun xr ->
              Hashtbl.find_opt caps (Table.int x "MountCapabilityID" xr))
          |> List.map (fun cr ->
              sprintf
                "{ riding_skill = %d; requires_spell = %s; speed_spell = %s; \
                 flags = %d }"
                (Table.int c "ReqRidingSkill" cr)
                (opt (Table.int c "ReqSpellKnownID" cr))
                (opt (Table.int c "ModSpellAuraID" cr))
                (Table.int c "Flags" cr))
        in
        bprintf b "  { spell = %s; name = %S; capabilities = %s };\n"
          (sid spell)
          (Table.str m "Name_lang" r)
          (Emit.list Fun.id cs)
      end);
  bprintf b "|]\n";
  eprintf "mounts: %d\n%!" !n
