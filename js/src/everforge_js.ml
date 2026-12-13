(* The JavaScript API. Converts OCaml records and variants to plain, frozen, camelCase objects
   with string enums, caches each converted entity by ID, and exports the functions JS users
   call. The .d.ts beside it (everforge.d.ts) is the hand-written contract; js/test checks that
   both agree. Names map 1:1 to the OCaml facade (Class.all -> classes(), Class.find -> klass(),
   Ability.by_slug -> ability(slug)). *)

open Everforge

let icon (i : Icon.t) =
  [%mel.obj
    {
      fileDataId = Id.File_data.to_int i.file_data_id;
      name = i.name;
      url = Js.Null.fromOption (Icon.url i);
      wowheadUrl = Js.Null.fromOption (Icon.url ~cdn:Icon.Wowhead i);
      asset = Js.Null.fromOption (Icon.asset_path i);
    }]

let power p = Power.name p

let class_ (c : Class.t) =
  [%mel.obj
    {
      id = Id.Class.to_int c.id;
      name = c.name;
      token = c.token;
      slug = c.slug;
      color = [%mel.obj { r = c.color.r; g = c.color.g; b = c.color.b }];
      icon = icon c.icon;
      powers = Array.of_list (List.map power c.powers);
      spellClassSet = c.spell_class_set;
    }]

let faction_name id = match Faction.find id with Some f -> f.name | None -> ""

let race (r : Race.t) =
  [%mel.obj
    {
      id = Id.Race.to_int r.id;
      name = r.name;
      token = r.token;
      slug = r.slug;
      faction = faction_name r.faction;
    }]

let classes_cache = lazy (Array.of_list (List.map class_ Class.all))
let races_cache = lazy (Array.of_list (List.map race Race.all))

let build =
  [%mel.obj
    { product = Build.product; version = Build.version; locale = Build.locale }]

let classes () = Lazy.force classes_cache
let races () = Lazy.force races_cache
let find_by pred arr = Js.Null.fromOption (Array.find_opt pred arr)

let klass key =
  let all = classes () in
  find_by (fun c -> c##slug = key || c##token = key) all

let klass_by_id id = find_by (fun c -> c##id = id) (classes ())
let race_by key = find_by (fun r -> r##slug = key) (races ())
let race_by_id id = find_by (fun r -> r##id = id) (races ())

(* Spells: converted on first request and cached per ID (the only cache in the library; the
   OCaml side has none). *)
let spell_id_opt = function
  | Some id -> Js.Null.return (Id.Spell.to_int id)
  | None -> Js.Null.empty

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
      triggerSpell = spell_id_opt e.trigger_spell;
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
      schoolMask = s.school;
      level = s.levels.spell;
      baseLevel = s.levels.base;
      maxLevel = s.levels.max;
      castTimeMs = s.cast_time_ms;
      cooldownMs = s.cooldowns.recovery_ms;
      gcdMs = s.cooldowns.gcd_ms;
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

let icon_url file_data_id name size cdn base =
  let size =
    match size with
    | "small" -> Icon.Small
    | "medium" -> Icon.Medium
    | _ -> Icon.Large
  in
  let cdn =
    match (Js.Nullable.toOption base, cdn) with
    | Some base, _ -> Icon.Self_hosted base
    | None, "wowhead" -> Icon.Wowhead
    | None, _ -> Icon.Blizzard
  in
  Js.Null.fromOption
    (Icon.url ~size ~cdn { file_data_id = Id.File_data.v file_data_id; name })

(* The formula self-test vector, for the native/JS parity test. *)
let rules_vector () = Selftest.rules_vector ()

(* The tooltip self-test vector, for the native/JS parity test. *)
let tooltip_vector () = Selftest.tooltip_vector ()

(* The reference presets' sheets, for the native/JS parity test. *)
let sheet_vector () = Selftest.sheet_vector ()

(* Seeded RNG, identical to the native stream (see test/fixtures/rng.json). *)
let rng_words seed n =
  let r = Rng.make seed in
  Array.init n (fun _ -> Rng.bits32 r)

let rng_floats seed n =
  let r = Rng.make seed in
  Array.init n (fun _ -> Rng.float r)
