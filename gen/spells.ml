(* Spells: the closure of everything a player can reach, joined across the spell tables into
   one Schema.spell literal per ID, sorted by ID so the catalog can binary-search it.

   Roots:
   - SkillLineAbility rows of class, pet, weapon, armor, racial, language and secondary lines.
     Recipe lines (professions, First Aid, Cooking, Fishing) are rooted only through
     curation/scope, so they are excluded here.
   - Talent ranks (Talent.SpellRank_N) and trait definitions (TraitDefinition.SpellID).
   Then the transitive closure over EffectTriggerSpell, SpellLearnSpell, aura-state spells
   and "$123x" references in tooltips. *)

open Printf
open Ctx

(* Skill-line categories rooted automatically. 11 (professions) and the recipe lines of 9 are
   scope-driven. *)
let rooted_categories = [ 6; 7; 8; 9; 10; 12 ]

(* SkillLine IDs of category 9 that are recipe lines, not abilities. *)
let recipe_lines = [ 129 (* First Aid *); 185 (* Cooking *); 356 (* Fishing *) ]

let rooted_line cat l =
  List.mem cat rooted_categories
  && (not (List.mem l recipe_lines))
  && not (List.mem l Roots.excluded_lines)

let diff0 t = Table.int t "DifficultyID"

(* Rows keyed by SpellID with DifficultyID 0, when the table has that column. *)
let by_spell ctx name =
  let t = table ctx name in
  let sid = Table.int t "SpellID" in
  let d = if Table.has t "DifficultyID" then diff0 t else fun _ -> 0 in
  let h = Hashtbl.create 4096 in
  Array.iter
    (fun r ->
      if d r = 0 then
        Hashtbl.replace h (sid r)
          (r :: Option.value ~default:[] (Hashtbl.find_opt h (sid r))))
    t.rows;
  Hashtbl.filter_map_inplace (fun _ l -> Some (List.rev l)) h;
  (t, h)

let one (_, h) id =
  match Hashtbl.find_opt h id with Some (r :: _) -> Some r | _ -> None

let all_rows (_, h) id = Option.value ~default:[] (Hashtbl.find_opt h id)

(* Spells a tooltip template reads: [$7922d], [$@spelldesc123], scaled
   [$/10;17057s1], and the spells of conditions ([$?s123|a456]), whose names
   formula tooltips print. *)
let referenced_spells text =
  let res =
    [
      Str.regexp "\\$@?[a-z]*\\([0-9][0-9]+\\)";
      Str.regexp "\\$[/*]-?[0-9.]+;\\([0-9][0-9]+\\)";
      Str.regexp "[?|&!]\\$?[sap]\\([0-9][0-9]+\\)";
    ]
  in
  List.concat_map
    (fun re ->
      let rec go pos acc =
        match Str.search_forward re text pos with
        | exception Not_found -> acc
        | _ ->
            let n = int_of_string (Str.matched_group 1 text) in
            go (Str.match_end ()) (n :: acc)
      in
      go 0 [])
    res

type tables = {
  names : (int, string array) Hashtbl.t;
  texts : (int, string array) Hashtbl.t;
  misc : Table.t * (int, string array list) Hashtbl.t;
  effects : Table.t * (int, string array list) Hashtbl.t;
  learn : Table.t * (int, string array list) Hashtbl.t;
  aura_restr : Table.t * (int, string array list) Hashtbl.t;
  dvars_x : Table.t * (int, string array list) Hashtbl.t;
}

let load ctx =
  let n = table ctx "SpellName" in
  let t = table ctx "Spell" in
  {
    names = Table.index n "ID";
    texts = Table.index t "ID";
    misc = by_spell ctx "SpellMisc";
    effects = by_spell ctx "SpellEffect";
    learn = by_spell ctx "SpellLearnSpell";
    aura_restr = by_spell ctx "SpellAuraRestrictions";
    dvars_x = by_spell ctx "SpellXDescriptionVariables";
  }

let roots ctx =
  let sl = table ctx "SkillLine" in
  let sl_cat = Hashtbl.create 256 in
  Array.iter
    (fun r ->
      Hashtbl.replace sl_cat (Table.int sl "ID" r) (Table.int sl "CategoryID" r))
    sl.rows;
  let sla = table ctx "SkillLineAbility" in
  let line = Table.int sla "SkillLine" and spell = Table.int sla "Spell" in
  let acc = ref [] in
  Array.iter
    (fun r ->
      let l = line r in
      match Hashtbl.find_opt sl_cat l with
      | Some c when rooted_line c l -> acc := spell r :: !acc
      | _ -> ())
    sla.rows;
  let tal = table ctx "Talent" in
  Array.iter
    (fun r ->
      for i = 0 to 8 do
        let s = Table.int tal (sprintf "SpellRank_%d" i) r in
        if s > 0 then acc := s :: !acc
      done)
    tal.rows;
  (* Mount speed spells (MountCapability.ModSpellAuraID): mounts carry no speed themselves. *)
  let mc = table ctx "MountCapability" in
  Array.iter
    (fun r ->
      let s = Table.int mc "ModSpellAuraID" r in
      if s > 0 then acc := s :: !acc)
    mc.rows;
  let td = table ctx "TraitDefinition" in
  Array.iter
    (fun r ->
      List.iter
        (fun c ->
          let s = Table.int td c r in
          if s > 0 then acc := s :: !acc)
        [ "SpellID"; "VisibleSpellID" ])
    td.rows;
  !acc

(* Transitive closure. Only IDs that exist in SpellName are kept: tooltips reference a few
   spells the client no longer has. *)
let closure ctx tb extra_roots =
  let seen = Hashtbl.create 16384 in
  let eff = tb.effects and learn = tb.learn and ar = tb.aura_restr in
  let et, _ = eff and lt, _ = learn and at, _ = ar in
  let trig = Table.int et "EffectTriggerSpell"
  and learn_id = Table.int lt "LearnSpellID" in
  let ar_cols =
    List.map (Table.int at)
      [
        "CasterAuraSpell";
        "TargetAuraSpell";
        "ExcludeCasterAuraSpell";
        "ExcludeTargetAuraSpell";
      ]
  in
  let rec visit id =
    if id > 0 && (not (Hashtbl.mem seen id)) && Hashtbl.mem tb.names id then begin
      Hashtbl.replace seen id ();
      List.iter (fun r -> visit (trig r)) (all_rows eff id);
      List.iter (fun r -> visit (learn_id r)) (all_rows learn id);
      List.iter
        (fun r -> List.iter (fun c -> visit (c r)) ar_cols)
        (all_rows ar id);
      (match Hashtbl.find_opt tb.texts id with
      | Some r ->
          let t = table ctx "Spell" in
          List.iter
            (fun c -> List.iter visit (referenced_spells (Table.str t c r)))
            [ "Description_lang"; "AuraDescription_lang" ]
      | None -> ());
      (* Description variables ([$mult=$?s14165[...]]) read spells too. *)
      match all_rows tb.dvars_x id with
      | [] -> ()
      | xs ->
          let dv = table ctx "SpellDescriptionVariables" in
          let idx = Table.index dv "ID" in
          List.iter
            (fun r ->
              match
                Hashtbl.find_opt idx
                  (Table.int (fst tb.dvars_x) "SpellDescriptionVariablesID" r)
              with
              | Some d ->
                  List.iter visit
                    (referenced_spells (Table.str dv "Variables" d))
              | None -> ())
            xs
    end
  in
  List.iter visit (roots ctx);
  List.iter visit extra_roots;
  Hashtbl.fold (fun k () acc -> k :: acc) seen [] |> List.sort compare

(* --- emitting ------------------------------------------------------------------------- *)

(* Arguments of a positional call: negatives need parentheses. *)
let pi n = if n < 0 then sprintf "(%d)" n else string_of_int n
let pf f = if f < 0. then "(" ^ Emit.float f ^ ")" else Emit.float f
let sid n = sprintf "Id.Spell.Spell %d" n
let sid_opt n = if n > 0 then sprintf "Some (%s)" (sid n) else "None"
let ints xs = Emit.array string_of_int xs

(* Shared values: each distinct literal is emitted once as [let vN = ...] and referenced by
   name. This is what keeps the generated JavaScript small. *)
type pool = {
  lits : (string, string) Hashtbl.t;
  prelude : Buffer.t;
  mutable n : int;
}

let pool () =
  { lits = Hashtbl.create 8192; prelude = Buffer.create 1_000_000; n = 0 }

let share p ?(ty = "") lit =
  match Hashtbl.find_opt p.lits lit with
  | Some name -> name
  | None ->
      let name = sprintf "v%d" p.n in
      p.n <- p.n + 1;
      Hashtbl.replace p.lits lit name;
      bprintf p.prelude "let %s%s = %s\n" name ty lit;
      name

let share_str p s =
  if String.length s <= 6 then sprintf "%S" s else share p (sprintf "%S" s)

let int_array p xs =
  if List.for_all (( = ) 0) xs then
    match List.length xs with
    | 2 -> "Pack.zeros2"
    | 4 -> "Pack.zeros4"
    | 17 -> "Pack.zeros17"
    | _ -> share p (ints xs)
  else share p (ints xs)

let emit ctx ids tb =
  let p = pool () in
  let int_array = int_array p in
  let calls = ref [] in
  let misc_t, _ = tb.misc and eff_t, _ = tb.effects in
  let m = Table.int misc_t and mf = Table.float misc_t in
  let e = Table.int eff_t and ef = Table.float eff_t in
  let txt = table ctx "Spell" and nm = table ctx "SpellName" in
  let idx name = Table.index (table ctx name) "ID" in
  let durations = idx "SpellDuration"
  and ranges = idx "SpellRange"
  and casts = idx "SpellCastTimes"
  and radii = idx "SpellRadius"
  and ppm = idx "SpellProcsPerMinute"
  and dvars = idx "SpellDescriptionVariables" in
  let levels = by_spell ctx "SpellLevels"
  and power = by_spell ctx "SpellPower"
  and cds = by_spell ctx "SpellCooldowns"
  and cats = by_spell ctx "SpellCategories"
  and cls = by_spell ctx "SpellClassOptions"
  and auras = by_spell ctx "SpellAuraOptions"
  and shape = by_spell ctx "SpellShapeshift"
  and equip = by_spell ctx "SpellEquippedItems"
  and targ = by_spell ctx "SpellTargetRestrictions"
  and intr = by_spell ctx "SpellInterrupts"
  and reag = by_spell ctx "SpellReagents"
  and labels = by_spell ctx "SpellLabel" in
  let gi (t, _) c = Table.int t c and gf (t, _) c = Table.float t c in
  let radius i =
    if i = 0 then 0.
    else
      match Hashtbl.find_opt radii i with
      | Some r -> Table.float (table ctx "SpellRadius") "Radius" r
      | None -> 0.
  in
  List.iter
    (fun id ->
      let misc = one tb.misc id in
      let mi c = match misc with Some r -> m c r | None -> 0 in
      let mfl c = match misc with Some r -> mf c r | None -> 0. in
      let text c =
        match Hashtbl.find_opt tb.texts id with
        | Some r ->
            let s = Table.str txt c r in
            (* Not fatal: new hotfixes must build before anyone has their English text. *)
            if Ctx.text_is_stale txt id c s then
              eprintf
                "Spell %d %s: a hotfix changed what the text reads; add the \
                 English text to curation/text.tsv. Export: %S, hotfix: %S\n"
                id c s
                (Hashtbl.find txt.hotfix_text (id, c));
            s
        | None -> ""
      in
      let name =
        match Hashtbl.find_opt tb.names id with
        | Some r -> Table.str nm "Name_lang" r
        | None -> ""
      in
      let dvar =
        match one tb.dvars_x id with
        | Some r -> (
            let k = gi tb.dvars_x "SpellDescriptionVariablesID" r in
            match Hashtbl.find_opt dvars k with
            | Some d ->
                Table.str (table ctx "SpellDescriptionVariables") "Variables" d
            | None -> "")
        | None -> ""
      in
      let lv = one levels id in
      let li c = match lv with Some r -> gi levels c r | None -> 0 in
      let levels_lit =
        share p ~ty:" : Schema.levels"
          (sprintf "{ base = %d; spell = %d; max = %d; max_passive_aura = %d }"
             (li "BaseLevel") (li "SpellLevel") (li "MaxLevel")
             (li "MaxPassiveAuraLevel"))
      in
      let duration =
        match Hashtbl.find_opt durations (mi "DurationIndex") with
        | Some r when mi "DurationIndex" > 0 ->
            let t = table ctx "SpellDuration" in
            share p ~ty:" : Schema.duration option"
              (sprintf "Some { base_ms = %d; per_level_ms = %d; max_ms = %d }"
                 (Table.int t "Duration" r)
                 (Table.int t "DurationPerLevel" r)
                 (Table.int t "MaxDuration" r))
        | _ -> "None"
      in
      let range =
        let lit =
          match Hashtbl.find_opt ranges (mi "RangeIndex") with
          | Some r ->
              let t = table ctx "SpellRange" in
              let f = Table.float t in
              sprintf
                "{ min_yards = %s; max_yards = %s; friendly_min_yards = %s; \
                 friendly_max_yards = %s; flags = %d }"
                (Emit.float (f "RangeMin_0" r))
                (Emit.float (f "RangeMax_0" r))
                (Emit.float (f "RangeMin_1" r))
                (Emit.float (f "RangeMax_1" r))
                (Table.int t "Flags" r)
          | None ->
              "{ min_yards = 0.0; max_yards = 0.0; friendly_min_yards = 0.0; \
               friendly_max_yards = 0.0; flags = 0 }"
        in
        share p ~ty:" : Schema.range" lit
      in
      let cast_ms =
        match Hashtbl.find_opt casts (mi "CastingTimeIndex") with
        | Some r ->
            (* -1000000 marks shots and stings, instant casts that leave with the ranged
               weapon; attribute 0 bit 1 says so too ([Spell.is_ranged_weapon_attack]). *)
            max 0 (Table.int (table ctx "SpellCastTimes") "Base" r)
        | None -> 0
      in
      let costs =
        match
          all_rows power id
          |> List.sort (fun a c ->
              compare (gi power "OrderIndex" a) (gi power "OrderIndex" c))
        with
        | [] -> "[]"
        | rows ->
            share p ~ty:" : Schema.cost list"
              (Emit.list
                 (fun r ->
                   let g = gi power and f = gf power in
                   sprintf
                     "{ power = Power.of_client (%d); flat = %d; per_level = \
                      %d; per_second = %d; percent_of_base = %s; max_percent = \
                      %s; optional = %d; required_aura = %s }"
                     (g "PowerType" r) (g "ManaCost" r) (g "ManaCostPerLevel" r)
                     (g "ManaPerSecond" r)
                     (Emit.float (f "PowerCostPct" r))
                     (Emit.float (f "PowerCostMaxPct" r))
                     (g "OptionalCost" r)
                     (sid_opt (g "RequiredAuraSpellID" r)))
                 rows)
      in
      let cd = one cds id and cat = one cats id in
      let ci c = match cd with Some r -> gi cds c r | None -> 0 in
      let ki c = match cat with Some r -> gi cats c r | None -> 0 in
      let cooldowns =
        share p ~ty:" : Schema.cooldowns"
          (sprintf
             "{ recovery_ms = %d; category_recovery_ms = %d; gcd_ms = %d; \
              gcd_category = %d; category = %d; charge_category = %d }"
             (ci "RecoveryTime")
             (ci "CategoryRecoveryTime")
             (ci "StartRecoveryTime")
             (ki "StartRecoveryCategory")
             (ki "Category") (ki "ChargeCategory"))
      in
      let categories =
        share p ~ty:" : Schema.categories"
          (sprintf
             "{ dispel = %d; mechanic = %d; defense = %d; prevention = %d; \
              diminish = %d }"
             (ki "DispelType") (ki "Mechanic") (ki "DefenseType")
             (ki "PreventionType") (ki "DiminishType"))
      in
      let class_options =
        match one cls id with
        | Some r ->
            let g = gi cls in
            share p ~ty:" : Schema.class_options option"
              (sprintf "Some { set = %d; mask = %s }" (g "SpellClassSet" r)
                 (int_array
                    (List.map
                       (fun i -> i32 (g (sprintf "SpellClassMask_%d" i) r))
                       [ 0; 1; 2; 3 ])))
        | None -> "None"
      in
      let aura_options =
        match one auras id with
        | Some r ->
            let g = gi auras in
            let ppm_lit =
              match Hashtbl.find_opt ppm (g "SpellProcsPerMinuteID" r) with
              | Some pr when g "SpellProcsPerMinuteID" r > 0 ->
                  sprintf "Some %s"
                    (Emit.float
                       (Table.float
                          (table ctx "SpellProcsPerMinute")
                          "BaseProcRate" pr))
              | _ -> "None"
            in
            share p ~ty:" : Schema.aura_options option"
              (sprintf
                 "Some { max_stacks = %d; proc_chance = %d; proc_charges = %d; \
                  proc_type_mask = %s; proc_cooldown_ms = %d; procs_per_minute \
                  = %s }"
                 (g "CumulativeAura" r) (g "ProcChance" r) (g "ProcCharges" r)
                 (int_array
                    [ i32 (g "ProcTypeMask_0" r); i32 (g "ProcTypeMask_1" r) ])
                 (g "ProcCategoryRecovery" r)
                 ppm_lit)
        | None -> "None"
      in
      let shp = one shape id in
      let sh c =
        match shp with
        | Some r ->
            int_array
              [ i32 (gi shape (c ^ "_0") r); i32 (gi shape (c ^ "_1") r) ]
        | None -> "Pack.zeros2"
      in
      let aura_state =
        match one tb.aura_restr id with
        | Some r ->
            let g = gi tb.aura_restr in
            share p ~ty:" : Schema.aura_state option"
              (sprintf
                 "Some { caster_state = %d; target_state = %d; \
                  exclude_caster_state = %d; exclude_target_state = %d; \
                  caster_spell = %s; target_spell = %s; exclude_caster_spell = \
                  %s; exclude_target_spell = %s }"
                 (g "CasterAuraState" r) (g "TargetAuraState" r)
                 (g "ExcludeCasterAuraState" r)
                 (g "ExcludeTargetAuraState" r)
                 (sid_opt (g "CasterAuraSpell" r))
                 (sid_opt (g "TargetAuraSpell" r))
                 (sid_opt (g "ExcludeCasterAuraSpell" r))
                 (sid_opt (g "ExcludeTargetAuraSpell" r)))
        | None -> "None"
      in
      let learns =
        match
          all_rows tb.learn id
          |> List.map (fun r -> gi tb.learn "LearnSpellID" r)
          |> List.filter (fun n -> n > 0)
        with
        | [] -> "[]"
        | l -> "(" ^ Emit.list sid l ^ ")"
      in
      let equipped =
        match one equip id with
        | Some r when gi equip "EquippedItemClass" r >= 0 ->
            share p ~ty:" : (int * int * int) option"
              (sprintf "Some (%d, %d, %d)"
                 (gi equip "EquippedItemClass" r)
                 (i32 (gi equip "EquippedItemSubclass" r))
                 (i32 (gi equip "EquippedItemInvTypes" r)))
        | _ -> "None"
      in
      let tg = one targ id in
      let ti c = match tg with Some r -> gi targ c r | None -> 0 in
      let it = one intr id in
      let ii c = match it with Some r -> i32 (gi intr c r) | None -> 0 in
      let reagents =
        match one reag id with
        | Some r -> (
            match
              List.init 8 (fun i ->
                  ( gi reag (sprintf "Reagent_%d" i) r,
                    gi reag (sprintf "ReagentCount_%d" i) r ))
              |> List.filter (fun (it, n) -> it > 0 && n > 0)
            with
            | [] -> "[]"
            | l ->
                share p ~ty:" : (Id.Item.t * int) list"
                  (Emit.list
                     (fun (it, n) -> sprintf "(Id.Item.Item %d, %d)" it n)
                     l))
        | None -> "[]"
      in
      let labels =
        match
          all_rows labels id
          |> List.map (gi labels "LabelID")
          |> List.sort_uniq compare
        with
        | [] -> "[]"
        | l -> share p (Emit.list string_of_int l)
      in
      let effects =
        all_rows tb.effects id
        |> List.sort (fun a c ->
            compare (e "EffectIndex" a) (e "EffectIndex" c))
        |> List.map (fun r ->
            if e "ScalingClass" r <> 0 then
              failwith
                (sprintf "spell %d: effect uses ScalingClass %d (not modelled)"
                   id (e "ScalingClass" r));
            let trig = e "EffectTriggerSpell" r in
            String.concat " "
              [
                "Pack.effect_row";
                pi (e "ID" r);
                pi (e "EffectIndex" r);
                pi (e "Effect" r);
                pi (e "EffectAura" r);
                pf (ef "EffectBasePointsF" r);
                pf (ef "EffectRealPointsPerLevel" r);
                pf (ef "EffectPointsPerResource" r);
                pf (ef "Variance" r);
                pi (i32 (e "EffectAttributes" r));
                pi (e "EffectAuraPeriod" r);
                pf (ef "EffectAmplitude" r);
                pi (e "EffectChainTargets" r);
                pf (ef "EffectChainAmplitude" r);
                pf (ef "EffectBonusCoefficient" r);
                pf (ef "BonusCoefficientFromAP" r);
                pf (ef "PvpMultiplier" r);
                pi (e "EffectMiscValue_0" r);
                pi (e "EffectMiscValue_1" r);
                pf (radius (e "EffectRadiusIndex_0" r));
                pf (radius (e "EffectRadiusIndex_1" r));
                pi (if trig > 0 && Hashtbl.mem tb.names trig then trig else 0);
                int_array
                  (List.map
                     (fun i -> i32 (e (sprintf "EffectSpellClassMask_%d" i) r))
                     [ 0; 1; 2; 3 ]);
                pi (e "ImplicitTarget_0" r);
                pi (e "ImplicitTarget_1" r);
                pi (e "EffectMechanic" r);
                pi (e "EffectItemType" r);
              ])
      in
      let call =
        sprintf "Pack.spell %s"
          (String.concat " "
             [
               string_of_int id;
               share_str p name;
               share_str p (text "NameSubtext_lang");
               share_str p (text "Description_lang");
               share_str p (text "AuraDescription_lang");
               share_str p dvar;
               share p ~ty:" : Schema.icon"
                 (icon ctx (mi "SpellIconFileDataID"));
               pi (mi "SchoolMask");
               int_array
                 (List.init 17 (fun i -> i32 (mi (sprintf "Attributes_%d" i))));
               levels_lit;
               pi cast_ms;
               duration;
               range;
               pf (mfl "Speed");
               costs;
               cooldowns;
               categories;
               class_options;
               aura_options;
               sh "ShapeshiftMask";
               sh "ShapeshiftExclude";
               aura_state;
               learns;
               equipped;
               pi (ti "MaxTargets");
               pi (ti "MaxTargetLevel");
               pi (ti "TargetCreatureType");
               pi (ii "InterruptFlags");
               int_array
                 [ ii "ChannelInterruptFlags_0"; ii "ChannelInterruptFlags_1" ];
               int_array
                 [ ii "AuraInterruptFlags_0"; ii "AuraInterruptFlags_1" ];
               reagents;
               labels;
               "[|"
               ^ String.concat "; " (List.map (fun s -> "(" ^ s ^ ")") effects)
               ^ "|]";
             ])
      in
      calls := call :: !calls)
    ids;
  (Buffer.contents p.prelude, Array.of_list (List.rev !calls))

(* The spell data is split into [chunks] modules: ocamlopt is superlinear on one module with
   thousands of constructor calls. Each chunk carries the shared values it uses. *)
let chunks = 16
let rendered = ref None
let closure_memo = ref None

(* The spell closure, computed once per generator run. *)
(* Enchantments the closure's spells apply (SPELL_EFFECT_ENCHANT_ITEM 53, _TEMPORARY 54,
   _PRISMATIC 156, and 360, which this client uses for Shaman imbues and Rogue poisons; the misc
   value is the enchantment) plus the scoped ones. *)
let enchants_of ctx ids =
  let tb = load ctx in
  let et, _ = tb.effects in
  let found = Hashtbl.create 256 in
  List.iter
    (fun id ->
      List.iter
        (fun r ->
          if List.mem (Table.int et "Effect" r) [ 53; 54; 156; 360 ] then
            let e = Table.int et "EffectMiscValue_0" r in
            if e > 0 then Hashtbl.replace found e ())
        (all_rows tb.effects id))
    ids;
  let _, _, scoped, _ = Scope.load ctx in
  List.iter (fun e -> Hashtbl.replace found e ()) scoped;
  Hashtbl.fold (fun k () acc -> k :: acc) found [] |> List.sort compare

(* Spells an enchantment casts: proc (1), equip (3) and use (7) effects name a spell. *)
let enchant_spells ctx enchants =
  let t = table ctx "SpellItemEnchantment" in
  let idx = Table.index t "ID" in
  List.concat_map
    (fun e ->
      match Hashtbl.find_opt idx e with
      | None -> []
      | Some r ->
          List.filter_map
            (fun i ->
              let kind = Table.int t (sprintf "Effect_%d" i) r in
              let arg = Table.int t (sprintf "EffectArg_%d" i) r in
              if List.mem kind [ 1; 3; 7 ] && arg > 0 then Some arg else None)
            [ 0; 1; 2 ])
    enchants

(* The closure: player roots plus the scope's spells, then the spells of every enchantment the
   closure applies, until nothing new appears. *)
let closure_ids ctx =
  match !closure_memo with
  | Some ids -> ids
  | None ->
      let tb = load ctx in
      let rec fix extra =
        let ids = closure ctx tb extra in
        let more = enchant_spells ctx (enchants_of ctx ids) in
        let extra' = List.sort_uniq compare (extra @ more) in
        if List.length extra' = List.length extra then ids else fix extra'
      in
      let ids = fix (List.sort_uniq compare (Scope.spell_roots ctx)) in
      closure_memo := Some ids;
      ids

let render ctx =
  match !rendered with
  | Some r -> r
  | None ->
      let tb = load ctx in
      let ids = closure_ids ctx in
      eprintf "spells: %d in the closure\n%!" (List.length ids);
      let r = emit ctx ids tb in
      rendered := Some r;
      r

(* The shared values as definitions in order: name, the [let] line, and the names it uses. *)
let pool_defs prelude =
  let refs line =
    let r = Str.regexp "\\bv\\([0-9]+\\)\\b" in
    let rec go i acc =
      match Str.search_forward r line i with
      | exception Not_found -> acc
      | j ->
          go (Str.match_end ()) (int_of_string (Str.matched_group 1 line) :: acc)
    in
    go 0 []
  in
  String.split_on_char '\n' prelude
  |> List.filter (fun l -> l <> "")
  |> List.map (fun l ->
      let sp = String.index l ' ' in
      let name_end = String.index_from l (sp + 1) ' ' in
      let name = String.sub l (sp + 1) (name_end - sp - 1) in
      let eq = String.index l '=' in
      let body = String.sub l (eq + 1) (String.length l - eq - 1) in
      (name, l, refs body))
  |> Array.of_list

(* A chunk is one [lazy] value holding its spells and the shared values they use (copied per
   chunk), so the JavaScript bundle builds no spell until the catalog first asks: Melange compiles
   a lazy body to a function V8 only pre-parses at import. *)
let chunk i ctx b =
  let prelude, calls = render ctx in
  let defs = pool_defs prelude in
  let n = Array.length calls in
  let lo = i * n / chunks and hi = (i + 1) * n / chunks in
  let need = Array.make (Array.length defs) false in
  let rec mark k =
    if k < Array.length defs && not need.(k) then begin
      need.(k) <- true;
      let _, _, rs = defs.(k) in
      List.iter mark rs
    end
  in
  let r = Str.regexp "\\bv\\([0-9]+\\)\\b" in
  for k = lo to hi - 1 do
    let c = calls.(k) in
    let rec go i =
      match Str.search_forward r c i with
      | exception Not_found -> ()
      | j ->
          mark (int_of_string (Str.matched_group 1 c));
          go (Str.match_end ())
    in
    go 0
  done;
  bprintf b "let part : Schema.spell array Lazy.t = lazy (\n";
  Array.iteri
    (fun k (_, line, _) -> if need.(k) then bprintf b "  %s in\n" line)
    defs;
  bprintf b "  [|\n";
  for k = lo to hi - 1 do
    bprintf b "  %s;\n" calls.(k)
  done;
  bprintf b "  |])\n"

let chunk_name i = sprintf "spells_data_%02d" i

let all_module ctx b =
  let _, calls = render ctx in
  let n = Array.length calls in
  let id_of call = Scanf.sscanf call "Pack.spell %d" Fun.id in
  bprintf b
    "(* The chunks in ID order, each built on first use; [bounds] holds each \
     chunk's first and\n\
    \   last spell ID, so a lookup builds only the chunk it needs. *)\n\
     let bounds : (int * int) array = [|\n";
  for i = 0 to chunks - 1 do
    let lo = i * n / chunks and hi = (i + 1) * n / chunks in
    bprintf b "  (%d, %d);\n" (id_of calls.(lo)) (id_of calls.(hi - 1))
  done;
  bprintf b "|]\n\nlet chunks : Schema.spell array Lazy.t array = [|\n";
  for i = 0 to chunks - 1 do
    bprintf b "  %s.part;\n" (String.capitalize_ascii (chunk_name i))
  done;
  bprintf b
    "|]\n\n\
     let all : Schema.spell array Lazy.t =\n\
    \  lazy (Array.concat (Array.to_list (Array.map Lazy.force chunks)))\n"

let generators =
  ("spells_data", all_module)
  :: List.init chunks (fun i -> (chunk_name i, chunk i))

(* SkillLineAbility rows for the rooted lines, in row order. *)
let skill_line_abilities ctx b =
  let sl = table ctx "SkillLine" in
  let cat = Hashtbl.create 256 in
  Array.iter
    (fun r ->
      Hashtbl.replace cat (Table.int sl "ID" r) (Table.int sl "CategoryID" r))
    sl.rows;
  let t = table ctx "SkillLineAbility" in
  let g = Table.int t in
  bprintf b "let all : Schema.skill_line_ability array = [|\n";
  Array.iter
    (fun r ->
      let l = g "SkillLine" r in
      match Hashtbl.find_opt cat l with
      | Some c when rooted_line c l ->
          let acquire =
            match g "AcquireMethod" r with
            | 0 -> "Trainer_or_quest"
            | 1 -> "Learned_on_skill"
            | 2 -> "Automatic"
            | n -> sprintf "Other_acquire %d" n
          in
          bprintf b
            "  { row_id = %d; skill_line = Id.Skill_line.Skill_line %d; spell \
             = %s; supersedes = %s; acquire = %s; class_mask = %d; race_mask = \
             %d; min_skill_rank = %d };\n"
            (g "ID" r) l
            (sid (g "Spell" r))
            (sid_opt (g "SupercedesSpell" r))
            acquire
            (i32 (g "ClassMask" r))
            (i32 (g "RaceMasks_0" r))
            (g "MinSkillLineRank" r)
      | _ -> ())
    t.rows;
  bprintf b "|]\n"
