(* The JavaScript API. Converts OCaml records and variants to plain, frozen-shape, camelCase
   objects with string enums and caches converted entities by ID (the only caches in everforge:
   the OCaml side has none). js/entry.mjs gives these functions their public names and argument
   shapes; js/everforge.d.ts is the hand-written contract, and js/test checks both agree. *)

open Everforge_js_engine.Everforge

let nullable = Js.Null.fromOption
let ints l = Array.of_list (List.map Id.Spell.to_int l)

(* {1 Shared pieces} *)

let image (i : Art.image) =
  [%mel.obj { path = i.path; width = i.width; height = i.height }]

let icon (i : Icon.t) =
  [%mel.obj
    {
      fileDataId = Id.File_data.to_int i.file_data_id;
      name = i.name;
      path = nullable (Icon.asset_path i);
      width = 64;
      height = 64;
    }]

let school_names mask =
  Array.of_list (List.map School.name (School.Mask.to_list mask))

let stats_obj (l : (Stat.item * float) list) =
  let d = Js.Dict.empty () in
  List.iter
    (fun (s, v) ->
      let k = Stat.key s in
      Js.Dict.set d k (v +. Option.value ~default:0. (Js.Dict.get d k)))
    l;
  d

(* {1 Classes and races} *)

let class_ (c : Class.t) =
  [%mel.obj
    {
      id = Id.Class.to_int c.id;
      name = c.name;
      token = c.token;
      slug = c.slug;
      color = [%mel.obj { r = c.color.r; g = c.color.g; b = c.color.b }];
      icon = icon c.icon;
      portrait = nullable (Option.map image (Art.class_portrait c.id));
      powers = Array.of_list (List.map Power.name c.powers);
    }]

let class_slug id = match Class.find id with Some c -> c.slug | None -> ""
let race_slug id = match Race.find id with Some r -> r.slug | None -> ""
let faction_name id = match Faction.find id with Some f -> f.name | None -> ""

let race (r : Race.t) =
  [%mel.obj
    {
      id = Id.Race.to_int r.id;
      name = r.name;
      token = r.token;
      slug = r.slug;
      faction = faction_name r.faction;
      classes = Array.of_list (List.map class_slug (Race.classes r));
      portraits =
        [%mel.obj
          {
            male = nullable (Option.map image (Art.race_portrait r.id));
            female =
              nullable (Option.map image (Art.race_portrait ~female:true r.id));
          }];
    }]

let classes_cache = lazy (Array.of_list (List.map class_ Class.all))
let races_cache = lazy (Array.of_list (List.map race Race.all))

let build =
  [%mel.obj
    { product = Build.product; version = Build.version; locale = Build.locale }]

let classes () = Lazy.force classes_cache
let races () = Lazy.force races_cache

let find_class key =
  List.find_opt
    (fun (c : Class.t) -> String.equal c.slug key || String.equal c.token key)
    Class.all

let find_race key =
  List.find_opt
    (fun (r : Race.t) -> String.equal r.slug key || String.equal r.token key)
    Race.all

let klass key =
  match find_class key with
  | Some c ->
      nullable
        (Array.find_opt (fun o -> o##id = Id.Class.to_int c.id) (classes ()))
  | None -> Js.Null.empty

let klass_by_id id =
  nullable (Array.find_opt (fun c -> c##id = id) (classes ()))

let race_by key =
  match find_race key with
  | Some r ->
      nullable
        (Array.find_opt (fun o -> o##id = Id.Race.to_int r.id) (races ()))
  | None -> Js.Null.empty

let race_by_id id = nullable (Array.find_opt (fun r -> r##id = id) (races ()))

(* {1 Factions, roles, schools} *)

let factions_cache =
  lazy
    (Faction.all
    |> List.filter_map (fun (f : Faction.t) ->
        Option.map
          (fun e ->
            [%mel.obj
              {
                id = Id.Faction.to_int f.id;
                name = f.name;
                slug = String.lowercase_ascii f.name;
                emblem = image e;
              }])
          (Art.faction_emblem f.id))
    |> Array.of_list)

let factions () = Lazy.force factions_cache

let roles_cache =
  lazy
    (Array.of_list
       (List.map
          (fun r ->
            [%mel.obj
              {
                slug = Art.role_slug r;
                name = Art.role_name r;
                image = image (Art.role r);
              }])
          [ Art.Tank; Healer; Damage ]))

let roles () = Lazy.force roles_cache

let schools_cache =
  lazy
    (School.all
    |> List.filter_map (fun sc ->
        Option.map
          (fun i ->
            [%mel.obj
              {
                name = School.name sc;
                image = image i;
                resistance = nullable (Option.map image (Art.resistance sc));
              }])
          (Art.school sc))
    |> Array.of_list)

let schools () = Lazy.force schools_cache

(* {1 Spells} *)

let effect_obj (e : Spell.effect_row) =
  [%mel.obj
    {
      index = e.index;
      opcode = e.opcode;
      aura = e.aura;
      basePoints = e.base_points;
      pointsPerLevel = e.real_points_per_level;
      pointsPerComboPoint = e.points_per_combo_point;
      variance = e.variance;
      periodMs = e.aura_period_ms;
      spellPowerCoefficient = e.bonus_coefficient;
      attackPowerCoefficient = e.bonus_coefficient_from_ap;
      chainTargets = e.chain_targets;
      radiusYards = fst e.radius_yards;
      triggerSpell = nullable (Option.map Id.Spell.to_int e.trigger_spell);
      misc = fst e.misc;
    }]

let cost_obj (c : Schema.cost) =
  [%mel.obj
    {
      power = Power.name c.power;
      amount = c.flat;
      perLevel = c.per_level;
      perSecond = c.per_second;
      percentOfBase = c.percent_of_base;
    }]

let spell_obj (s : Spell.t) =
  [%mel.obj
    {
      id = Id.Spell.to_int s.id;
      name = s.name;
      rank = s.rank_text;
      description = s.description;
      auraDescription = s.aura_description;
      icon = icon s.icon;
      schools = school_names s.school;
      level = s.levels.spell;
      baseLevel = s.levels.base;
      maxLevel = s.levels.max;
      castTimeMs = s.cast_time_ms;
      cooldownMs = Spell.cooldown_ms s;
      gcdMs = s.cooldowns.gcd_ms;
      durationMs = nullable (Spell.duration_ms s ~level:s.levels.spell);
      rangeYards = s.range.max_yards;
      costs = Array.of_list (List.map cost_obj s.costs);
      passive = Spell.is_passive s;
      channeled = Spell.is_channeled s;
      effects = Array.map effect_obj s.effects;
    }]

let spell_cache = Js.Dict.empty ()

let spell id =
  let key = Js.Int.toString id in
  match Js.Dict.get spell_cache key with
  | Some o -> Js.Null.return o
  | None -> (
      match Spell.find (Id.Spell.v id) with
      | Some s ->
          let o = spell_obj s in
          Js.Dict.set spell_cache key o;
          Js.Null.return o
      | None -> Js.Null.empty)

let spell_count () = Spell.count ()

let search_spells q =
  Array.of_list
    (List.filter_map
       (fun (s : Spell.t) -> Js.Null.toOption (spell (Id.Spell.to_int s.id)))
       (Spell.search q))

(* {1 Server facts} *)

let provenance_obj source =
  [%mel.obj
    {
      kind = Provenance.kind source;
      url = nullable (Provenance.url source);
      date = nullable (Provenance.date source);
      detail = Provenance.detail source;
    }]

(* One fact with its evidence; [params] stays JSON text, parsed in entry.mjs. *)
let correction_obj (c : Correction.t) =
  let rule, effect_index =
    match c.field with
    | Proc_chance -> ("proc_chance", None)
    | Cooldown_ms -> ("cooldown_ms", None)
    | Effect_value i -> ("effect_value", Some i)
    | Coefficient i -> ("coefficient", Some i)
    | Rule r -> (r, None)
  in
  [%mel.obj
    {
      spell = Id.Spell.to_int c.spell;
      rule;
      effectIndex = nullable effect_index;
      values = c.values;
      params = c.params;
      provenance = provenance_obj c.source;
      note = c.note;
    }]

let corrections id =
  Array.of_list (List.map correction_obj (Correction.of_spell (Id.Spell.v id)))

(* {1 Abilities} *)

let availability (a : Ability.t) =
  match a.availability with
  | Curated.Availability.Verified _ -> "verified"
  | Unverified -> "unverified"
  | Quarantined _ -> "quarantined"
  | Removed _ -> "removed"

let tab_name class_ tab =
  match
    List.find_opt (fun (t, _, _) -> Int.equal t tab) (Talent.tree class_).tabs
  with
  | Some (_, _, n) -> Js.Null.return n
  | None -> Js.Null.empty

let owner_kind (o : Ability.owner) =
  match o with
  | Class_tab _ | Class_utility _ -> "class"
  | Racial _ -> "racial"
  | Hunter_pet _ -> "pet"
  | Demon _ -> "demon"
  | General _ -> "general"

let ability_obj (a : Ability.t) =
  let f = a.family in
  [%mel.obj
    {
      path = f.path;
      slug = f.slug;
      name = f.name;
      icon = icon f.icon;
      kind = owner_kind f.owner;
      tab =
        (match f.owner with
        | Class_tab { class_; tab; _ } -> tab_name class_ tab
        | _ -> Js.Null.empty);
      classes = Array.of_list (List.map class_slug f.classes);
      races = Array.of_list (List.map race_slug f.races);
      talent = nullable (Option.map Id.Talent_node.to_int f.talent);
      availability = availability a;
      ranks =
        Array.map
          (fun (r : Ability.rank) ->
            [%mel.obj
              {
                rank = r.number;
                spell = Id.Spell.to_int r.spell;
                learnedAt = r.learned_at;
              }])
          f.ranks;
    }]

let ability_cache = Js.Dict.empty ()

let ability_js (a : Ability.t) =
  match Js.Dict.get ability_cache a.family.path with
  | Some o -> o
  | None ->
      let o = ability_obj a in
      Js.Dict.set ability_cache a.family.path o;
      o

let ability key class_key =
  let class_ =
    Option.map
      (fun (c : Class.t) -> c.id)
      (Option.bind (Js.Nullable.toOption class_key) find_class)
  in
  let found =
    match Ability.by_path key with
    | Some a -> Some a
    | None -> Ability.by_slug ?class_ key
  in
  nullable (Option.map ability_js found)

let ability_of_spell id =
  nullable
    (Option.map (fun (a, _) -> ability_js a) (Ability.of_spell (Id.Spell.v id)))

let abilities class_key race_key =
  let l =
    match (Js.Nullable.toOption class_key, Js.Nullable.toOption race_key) with
    | Some c, _ -> (
        match find_class c with Some c -> Ability.of_class c.id | None -> [])
    | None, Some r -> (
        match find_race r with Some r -> Ability.of_race r.id | None -> [])
    | None, None -> Ability.all ()
  in
  Array.of_list (List.map ability_js l)

(* {1 Talents} *)

let node_obj (n : Talent.node) =
  [%mel.obj
    {
      id = Id.Talent_node.to_int n.id;
      path = n.path;
      slug = n.slug;
      name = n.name;
      icon = icon n.icon;
      tab = n.tab;
      row = n.row;
      column = n.column;
      maxRanks = n.max_ranks;
      spell = Id.Spell.to_int n.spell;
      requires =
        Array.of_list
          (List.map
             (fun (Schema.Requires { node; ranks; _ }) ->
               [%mel.obj { node = Id.Talent_node.to_int node; ranks }])
             n.edges);
    }]

let talents_cache = Js.Dict.empty ()

let talent_tree key =
  match find_class key with
  | None -> Js.Null.empty
  | Some c -> (
      match Js.Dict.get talents_cache c.slug with
      | Some o -> Js.Null.return o
      | None ->
          let t = Talent.tree c.id in
          let o =
            [%mel.obj
              {
                _class = c.slug;
                tabs =
                  Array.of_list
                    (List.map
                       (fun (id, _, name) ->
                         [%mel.obj
                           {
                             id;
                             name;
                             icon =
                               nullable
                                 (Option.map icon (Art.talent_tab_icon ~tab:id));
                             background =
                               nullable
                                 (Option.map image
                                    (Art.talent_background ~tab:id));
                             nodes =
                               Array.of_list
                                 (List.map node_obj (Talent.of_tab id));
                           }])
                       t.tabs);
              }]
          in
          Js.Dict.set talents_cache c.slug o;
          Js.Null.return o)

let build_obj (t : Talents.t) errors =
  let tabs = (Talent.tree (Talents.class_ t)).tabs in
  [%mel.obj
    {
      _class = class_slug (Talents.class_ t);
      code = Talents.to_string t;
      spent = Talents.spent t;
      perTab =
        Array.of_list
          (List.map (fun (id, _, _) -> Talents.spent_in_tab t id) tabs);
      ranks =
        Array.of_list
          (List.map
             (fun ((n : Talent.node), r) ->
               [%mel.obj { node = Id.Talent_node.to_int n.id; rank = r }])
             (Talents.nodes t));
      errors = Array.of_list errors;
    }]

let talent_build code level talented =
  match Talents.of_string code with
  | Error e -> Js.Exn.raiseError (Talents.error_to_string e)
  | Ok t ->
      let errors =
        match Talents.check ~talented t ~level with
        | Ok () -> []
        | Error es -> List.map Talents.error_to_string es
      in
      build_obj t errors

(* {1 Items, sets, enchants} *)

let quality = function
  | 0 -> "poor"
  | 1 -> "common"
  | 2 -> "uncommon"
  | 3 -> "rare"
  | 4 -> "epic"
  | 5 -> "legendary"
  | 6 -> "artifact"
  | _ -> "heirloom"

let slot_name (s : Item.slot) =
  match s with
  | Head -> "head"
  | Neck -> "neck"
  | Shoulder -> "shoulder"
  | Back -> "back"
  | Chest -> "chest"
  | Shirt -> "shirt"
  | Tabard -> "tabard"
  | Wrist -> "wrist"
  | Hands -> "hands"
  | Waist -> "waist"
  | Legs -> "legs"
  | Feet -> "feet"
  | Finger -> "finger"
  | Trinket -> "trinket"
  | Main_hand -> "mainHand"
  | Off_hand -> "offHand"
  | Two_hand -> "twoHand"
  | One_hand -> "oneHand"
  | Ranged -> "ranged"
  | Relic -> "relic"
  | Ammo -> "ammo"
  | Bag -> "bag"
  | Not_equippable -> "none"

let item_stats (i : Item.t) =
  let caster =
    match Rules.Item_scaling.caster_spell_power i with
    | Some (d, h) -> [ (Stat.Spell_damage, d); (Stat.Spell_healing, h) ]
    | None -> []
  in
  stats_obj
    (List.map (fun (s, v) -> (s, float_of_int v)) (Rules.Item_scaling.stats i)
    @ caster)

let item_obj (i : Item.t) =
  [%mel.obj
    {
      id = Id.Item.to_int i.id;
      slug = i.slug;
      group = i.group;
      name = i.name;
      description = i.description;
      icon = icon i.icon;
      quality = quality i.quality;
      itemLevel = i.item_level;
      requiredLevel = i.required_level;
      slot = slot_name (Item.slot i);
      armor = Rules.Item_scaling.armor i;
      stats = item_stats i;
      weapon =
        nullable
          (Option.map
             (fun (lo, hi) ->
               [%mel.obj
                 {
                   min = lo;
                   max = hi;
                   speedMs = i.delay_ms;
                   dps =
                     Option.value ~default:0. (Rules.Item_scaling.weapon_dps i);
                   schools = school_names (1 lsl i.damage_school);
                 }])
             (Rules.Item_scaling.weapon_damage i));
      set = nullable (Option.map Id.Item_set.to_int i.item_set);
      equipSpells = ints (Item.equip_spells i);
      useSpells = ints (Item.use_spells i);
      chanceOnHitSpells = ints (Item.chance_on_hit_spells i);
    }]

let item_cache = Js.Dict.empty ()

let item_js (i : Item.t) =
  let key = Js.Int.toString (Id.Item.to_int i.id) in
  match Js.Dict.get item_cache key with
  | Some o -> o
  | None ->
      let o = item_obj i in
      Js.Dict.set item_cache key o;
      o

let item_by_id id = nullable (Option.map item_js (Item.find (Id.Item.v id)))
let item_by_slug s = nullable (Option.map item_js (Item.by_slug s))

let items group =
  let l =
    match Js.Nullable.toOption group with
    | Some g -> Item.of_group g
    | None -> Item.all
  in
  Array.of_list (List.map item_js l)

let search_items q = Array.of_list (List.map item_js (Item.search q))

let set_obj (s : Schema.item_set) =
  [%mel.obj
    {
      id = Id.Item_set.to_int s.id;
      slug = s.slug;
      name = s.name;
      items = Array.of_list (List.map Id.Item.to_int s.items);
      bonuses =
        Array.of_list
          (List.map
             (fun (n, sp) ->
               [%mel.obj { pieces = n; spell = Id.Spell.to_int sp }])
             s.bonuses);
    }]

let item_set_by_slug s = nullable (Option.map set_obj (Item.set_by_slug s))

let item_set_by_id id =
  nullable
    (Option.map set_obj
       (Array.find_opt
          (fun (s : Schema.item_set) -> Id.Item_set.to_int s.id = id)
          Item.sets))

let enchant id =
  nullable
    (Option.map
       (fun (e : Schema.enchant) ->
         [%mel.obj
           {
             id = Id.Enchant.to_int e.id;
             name = e.name;
             icon = nullable (Option.map icon e.icon);
             spells = ints (Enchant.spells e);
             charges = e.charges;
             durationS = e.duration_s;
             minLevel = e.min_level;
           }])
       (Enchant.find (Id.Enchant.v id)))

(* {1 Characters} *)

let slot_of_key = function
  | "head" -> Some Loadout.Head
  | "neck" -> Some Neck
  | "shoulder" -> Some Shoulder
  | "back" -> Some Back
  | "chest" -> Some Chest
  | "wrist" -> Some Wrist
  | "hands" -> Some Hands
  | "waist" -> Some Waist
  | "legs" -> Some Legs
  | "feet" -> Some Feet
  | "finger1" -> Some Finger1
  | "finger2" -> Some Finger2
  | "trinket1" -> Some Trinket1
  | "trinket2" -> Some Trinket2
  | "mainHand" -> Some Main_hand
  | "offHand" -> Some Off_hand
  | "ranged" -> Some Ranged
  | "relic" -> Some Relic
  | _ -> None

let fail m = Js.Exn.raiseError ("everforge: " ^ m)
let or_fail = function Ok x -> x | Error m -> fail m

(* The spec arrives flattened by entry.mjs: gear as [slot, item, enchant, temporary] rows (0 for
   none), skills and Legacy perks as pairs, extra stats as [key, value]. *)
let character class_key race_key level talents gear buffs form skills legacy
    extra worn =
  let c =
    match find_class class_key with
    | Some c -> c
    | None -> fail ("unknown class " ^ class_key)
  in
  let r =
    match find_race race_key with
    | Some r -> r
    | None -> fail ("unknown race " ^ race_key)
  in
  let talents =
    match Js.Nullable.toOption talents with
    | None -> Talents.empty c.id
    | Some code -> (
        match Talents.of_string code with
        | Ok t when Id.Class.equal (Talents.class_ t) c.id -> t
        | Ok _ -> fail ("talent code " ^ code ^ " is for another class")
        | Error e -> fail (Talents.error_to_string e))
  in
  let loadout =
    Array.fold_left
      (fun lo (slot, item, ench, temp) ->
        let s =
          match slot_of_key slot with
          | Some s -> s
          | None -> fail ("unknown slot " ^ slot)
        in
        let enchant = if ench = 0 then None else Some (Id.Enchant.v ench) in
        let lo = or_fail (Loadout.equip lo s ?enchant (Id.Item.v item)) in
        if temp = 0 then lo
        else or_fail (Loadout.imbue lo s (Id.Enchant.v temp)))
      Loadout.empty gear
  in
  let legacy =
    Array.to_list legacy
    |> List.map (fun (slug, rank) ->
        match Curated.Legacy.by_slug slug with
        | Some p -> (p, rank)
        | None -> fail ("unknown Legacy perk " ^ slug))
  in
  let extra =
    Array.to_list extra
    |> List.map (fun (k, v) ->
        match Stat.of_key k with
        | Some s -> (s, v)
        | None -> fail ("unknown stat " ^ k))
  in
  Character.make ~class_:c.id ~race:r.id ~level ~talents ~gear:loadout
    ~buffs:(List.map Id.Spell.v (Array.to_list buffs))
    ~legacy
    ?form:(Js.Nullable.toOption form)
    ~skills:(Array.to_list skills) ~extra
    ~worn:
      (List.map
         (fun k ->
           match Character.kind_of_key k with
           | Some w -> w
           | None -> fail ("unknown weapon kind " ^ k))
         (Array.to_list worn))
    ()

let by_school (a : float array) =
  [%mel.obj
    {
      holy = a.(1);
      fire = a.(2);
      nature = a.(3);
      frost = a.(4);
      shadow = a.(5);
      arcane = a.(6);
    }]

let weapon_obj = function
  | Some (lo, hi, ms) ->
      Js.Null.return [%mel.obj { min = lo; max = hi; speedMs = ms }]
  | None -> Js.Null.empty

let sheet_obj (s : Sheet.t) =
  [%mel.obj
    {
      health = s.health;
      mana = s.mana;
      strength = s.primary.(0);
      agility = s.primary.(1);
      stamina = s.primary.(2);
      intellect = s.primary.(3);
      spirit = s.primary.(4);
      armor = s.armor;
      resistances = by_school s.resistances;
      attackPower = s.attack_power;
      rangedAttackPower = s.ranged_attack_power;
      spellPower = by_school s.spell_power;
      healing = s.healing_power;
      meleeCrit = s.melee_crit;
      rangedCrit = s.ranged_crit;
      spellCrit = by_school s.spell_crit;
      meleeHit = s.melee_hit;
      offHandHit = s.melee_hit_off;
      rangedHit = s.ranged_hit;
      spellHit = s.spell_hit;
      meleeHaste = s.melee_haste;
      spellHaste = s.spell_haste;
      defense = s.defense;
      weaponSkill = s.weapon_skill;
      rangedSkill = s.ranged_skill;
      dodge = s.dodge;
      parry = s.parry;
      block = s.block;
      blockValue = s.block_value;
      shield = s.shield;
      mp5 = s.mp5;
      manaRegenWhileCasting = s.mana_regen_casting;
      spiritManaPerSecond = s.spirit_mana_per_second;
      mainHand = weapon_obj s.weapon_main;
      offHand = weapon_obj s.weapon_off;
      rangedWeapon = weapon_obj s.weapon_ranged;
    }]

let sheet ch = sheet_obj (Sheet.of_character ch)

let validate (ch : Character.t) =
  let talented = Curated.Legacy.rank ch.legacy "talented" in
  let t =
    match Talents.check ~talented ch.talents ~level:ch.level with
    | Ok () -> []
    | Error es -> List.map Talents.error_to_string es
  in
  let g =
    match
      Loadout.check ch.gear ~class_:ch.class_ ~race:ch.race ~level:ch.level
    with
    | Ok () -> []
    | Error es -> es
  in
  Array.of_list (t @ g)

let presets class_key =
  match find_class class_key with
  | None -> [||]
  | Some c ->
      Array.of_list
        (List.map
           (fun (p : Reference.preset) ->
             let ch = p.character in
             [%mel.obj
               {
                 name = p.name;
                 role = Reference.role_name p.role;
                 level = p.level;
                 character =
                   [%mel.obj
                     {
                       _class = c.slug;
                       race = race_slug ch.race;
                       level = ch.level;
                       talents = Talents.to_string ch.talents;
                       extra = stats_obj ch.extra;
                       worn =
                         Array.of_list
                           (List.filter_map Character.kind_key ch.worn);
                     }];
               }])
           (Reference.presets ~class_:c.id))

(* {1 Tooltips} *)

let tooltip_result = function
  | Ok text ->
      [%mel.obj { ok = true; text = Js.Null.return text; missing = [||] }]
  | Error (m : Tooltip.Render.missing list) ->
      [%mel.obj
        {
          ok = false;
          text = Js.Null.empty;
          missing =
            Array.of_list
              (List.map
                 (fun (x : Tooltip.Render.missing) ->
                   [%mel.obj { name = x.var; why = x.why }])
                 m);
        }]

let text_of aura =
  if aura then Tooltip.Render.Aura_description else Tooltip.Render.Description

let tooltip id aura level spell_power healing ap rap spirit combo stacks female
    base_mana home overrides =
  match Spell.find (Id.Spell.v id) with
  | None -> Js.Null.empty
  | Some s ->
      let ctx =
        {
          (Tooltip.Render.context ~level ()) with
          spell_power;
          healing_power = healing;
          attack_power = ap;
          ranged_attack_power = rap;
          spirit;
          base_mana = Js.Null.toOption base_mana;
          home = Js.Null.toOption home;
          combo_points = combo;
          stacks;
          female;
          overrides = Array.to_list overrides;
        }
      in
      Js.Null.return
        (tooltip_result (Tooltip.Render.values ~text:(text_of aura) ctx s))

let character_tooltip id aura ch home overrides =
  match Spell.find (Id.Spell.v id) with
  | None -> Js.Null.empty
  | Some s ->
      let ctx = Sheet.tooltip_context ~spell:s (Sheet.of_character ch) in
      let ctx =
        {
          ctx with
          home = Js.Null.toOption home;
          (* The caller's values first: they win over the sheet's. *)
          overrides = Array.to_list overrides @ ctx.overrides;
        }
      in
      Js.Null.return
        (tooltip_result (Tooltip.Render.values ~text:(text_of aura) ctx s))

let formula id aura =
  nullable
    (Option.map
       (Tooltip.Render.formula ~text:(text_of aura))
       (Spell.find (Id.Spell.v id)))

(* {1 Rules} *)

let armor_reduction armor attacker_level =
  Rules.Armor.reduction ~attacker_level ~armor

let armor_for reduction attacker_level =
  Rules.Armor.armor_for ~attacker_level ~reduction

let resistance resistance caster_level =
  [%mel.obj
    {
      average = Rules.Resistance.average ~resistance ~caster_level;
      partials = Rules.Resistance.partials ~resistance ~caster_level;
      lost = Rules.Resistance.mean_resisted ~resistance ~caster_level;
      binaryHit = Rules.Resistance.binary_hit_chance ~resistance ~caster_level;
    }]

let class_exn key =
  match find_class key with
  | Some c -> c.id
  | None -> invalid_arg ("unknown class " ^ key)

let spirit_mana spirit = Rules.Regen.spirit_mana_per_second ~spirit *. 5.

let spirit_health class_key spirit level =
  Rules.Regen.spirit_health_per_five ~class_:(class_exn class_key) ~level
    ~spirit ()

let rage_from_hit seconds off_hand two_hand crit =
  Rules.Regen.rage_from_white_hit
    ~swing_ms:(int_of_float (Float.round (seconds *. 1000.)))
    ~hand:(if off_hand then Off_hand else Main_hand)
    ~two_hand ~crit

let rage_from_damage damage attacker_level kind attacker_uses_rage =
  Rules.Regen.rage_from_damage_taken ~attacker_uses_rage ~attacker_level ~damage
    ~kind:
      (match kind with
      | "white" -> White_melee
      | "physical" -> Physical_other
      | "spell" -> Spell_or_periodic
      | k -> invalid_arg ("unknown damage kind " ^ k))
    ()

let downrank healing max_level caster_level =
  Rules.Spell_scaling.downrank_multiplier ~healing ~max_level ~caster_level

let melee_table attack attacker_level weapon_skill defender_level from_behind
    blocks hit_bonus crit_chance aura_crit =
  let d = Rules.Combat_table.creature ~from_behind ~blocks defender_level in
  let kind : Rules.Combat_table.attack_kind =
    match attack with
    | "white" -> White_one_hand
    | "dualWield" -> White_dual_wield
    | "special" -> Yellow
    | "ranged" -> Ranged
    | k -> invalid_arg ("unknown attack " ^ k)
  in
  let m =
    Rules.Combat_table.melee kind ~attacker_level ~weapon_skill ~hit_bonus
      ~crit_chance ~aura_crit d
  in
  [%mel.obj
    {
      miss = m.miss;
      dodge = m.dodge;
      parry = m.parry;
      glancing = m.glancing;
      block = m.block;
      crit = m.crit;
      hit = m.hit;
      glancingDamage =
        Rules.Combat_table.glancing_damage ~attacker_level ~weapon_skill d;
    }]

let spell_hit attacker_level defender_level defender_is_player hit_bonus =
  Rules.Combat_table.spell_hit ~attacker_level ~defender_level
    ~defender_is_player ~hit_bonus

let attribute_worth class_key level =
  let class_ = class_exn class_key in
  [%mel.obj
    {
      agilityPerCrit = Rules.Attributes.agility_per_melee_crit ~class_ ~level;
      agilityPerDodge = Rules.Attributes.agility_per_dodge ~class_ ~level;
      intellectPerSpellCrit =
        nullable (Rules.Attributes.intellect_per_spell_crit ~class_ ~level);
      attackPowerPerStrength =
        Rules.Attributes.melee_attack_power ~class_ ~strength:1. ~agility:0. ();
      attackPowerPerAgility =
        Rules.Attributes.melee_attack_power ~class_ ~strength:0. ~agility:1. ();
      healthPerStamina = Rules.Attributes.health_per_stamina;
      manaPerIntellect =
        (if Rules.Attributes.uses_mana class_ then
           Rules.Attributes.mana_per_intellect
         else 0.);
      armorPerAgility = Rules.Attributes.armor_per_agility;
    }]

let rule_sources =
  [%mel.obj
    {
      armor = provenance_obj Rules.Armor.measured_source;
      resistance = provenance_obj Rules.Resistance.source;
      spiritMana = provenance_obj Rules.Regen.spirit_source;
      spiritHealth = provenance_obj (Rules.Regen.spirit_health_source ~level:60);
      rage = provenance_obj Rules.Regen.rage_source;
      downrank = provenance_obj Rules.Spell_scaling.downrank_source;
      attackTable = provenance_obj Rules.Combat_table.source;
      threat = provenance_obj Rules.Threat.source;
      healingAndRageThreat = provenance_obj Rules.Threat.measured_source;
      attributes = provenance_obj Rules.Attributes.sheet_source;
      critCurves = provenance_obj Rules.Attributes.crit_curve_source;
      dodgeCurve =
        provenance_obj (Rules.Attributes.dodge_curve_source ~level:60);
      dodgeCurveBelow10 =
        provenance_obj (Rules.Attributes.dodge_curve_source ~level:1);
      stamina = provenance_obj Rules.Attributes.stamina_source;
    }]

let threat_values =
  [%mel.obj
    {
      pullMelee = Rules.Threat.pull_multiplier Melee;
      pullRanged = Rules.Threat.pull_multiplier Ranged;
      perHealing = Rules.Threat.healing_threat_per_point;
      perMana = Rules.Threat.mana_gain_threat_per_point;
      perRage = Rules.Threat.rage_gain_threat_per_point;
      perEnergy = Rules.Threat.energy_gain_threat_per_point;
    }]

(* {1 Random numbers} *)

let rng seed =
  let r = Rng.make seed in
  [%mel.obj
    {
      float = (fun () -> Rng.float r);
      bits32 = (fun () -> Rng.bits32 r land 0xFFFFFFFF);
      chance = (fun p -> Rng.chance r p);
      range = (fun lo hi -> Rng.range r lo hi);
    }]

(* {1 Parity vectors (tests only)} *)

let rules_vector () = Selftest.rules_vector ()
let tooltip_vector () = Selftest.tooltip_vector ()
let sheet_vector () = Selftest.sheet_vector ()
