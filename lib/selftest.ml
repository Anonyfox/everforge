(* A fixed vector of formula results, computed identically natively and in JavaScript. The
   native test writes it to test/fixtures/rules.json; js/test/rules.test.mjs checks the bundle
   reproduces it exactly (PLAN D6: same results natively and in JS). *)

open Basics

let rules_vector () =
  let out = ref [] in
  let add x = out := x :: !out in
  let classes = List.map (fun (c : Schema.class_) -> c.id) Catalog.Class.all in
  List.iter
    (fun c ->
      List.iter
        (fun level ->
          add (Rules.Attributes.melee_crit_from_agility ~class_:c ~level 100.);
          add (Rules.Attributes.dodge_from_agility ~class_:c ~level 100.);
          add
            (Option.value ~default:(-1.)
               (Rules.Attributes.spell_crit_from_intellect ~class_:c ~level 100.));
          add
            (Rules.Attributes.melee_attack_power ~class_:c ~strength:123.
               ~agility:77. ());
          add (Rules.Attributes.mana_from_intellect ~class_:c 87.);
          add
            (Rules.Regen.spirit_health_per_five ~class_:c ~level ~spirit:150. ());
          add
            (Option.value ~default:(-1.)
               (Rules.Regen.spirit_mana_per_five ~class_:c ~spirit:150.));
          add (float_of_int (Curated.Base_stats.base_mana ~class_:c ~level));
          add (float_of_int (Curated.Base_stats.base_health ~class_:c ~level)))
        [ 1; 10; 20; 33; 47; 60 ])
    classes;
  List.iter
    (fun lvl ->
      add (Rules.Armor.reduction ~attacker_level:lvl ~armor:3456.);
      add
        (Rules.Regen.rage_from_damage_taken ~attacker_level:lvl ~damage:500.
           ~kind:White_melee);
      add (Rules.Regen.assumed_armor_reduction ~attacker_level:lvl);
      List.iter
        (fun skill ->
          let d = Rules.Combat_table.creature lvl in
          let t =
            Rules.Combat_table.melee White_dual_wield ~attacker_level:60
              ~weapon_skill:skill ~hit_bonus:0.03 ~crit_chance:0.25 d
          in
          List.iter add [ t.miss; t.dodge; t.parry; t.glancing; t.crit; t.hit ];
          add
            (Rules.Combat_table.glancing_damage ~attacker_level:60
               ~weapon_skill:skill d))
        [ 290; 300; 305; 310 ];
      add
        (Rules.Combat_table.spell_hit ~attacker_level:60 ~defender_level:lvl
           ~defender_is_player:false ~hit_bonus:0.02);
      add (Rules.Resistance.average ~resistance:75. ~caster_level:lvl);
      Array.iter add
        (Rules.Resistance.partials ~resistance:75. ~caster_level:lvl))
    [ 1; 20; 40; 60; 61; 62; 63 ];
  List.iter
    (fun id ->
      match Catalog.Spell.find (Id.Spell.v id) with
      | Some s when Array.length s.effects > 0 ->
          List.iter
            (fun level ->
              let lo, hi =
                Rules.Spell_scaling.effect_range s s.effects.(0)
                  ~caster_level:level
              in
              add lo;
              add hi)
            [ 1; 30; 60 ]
      | _ -> ())
    [ 403; 331; 8004; 133; 116; 689; 755; 11695 ];
  Catalog.Item.iter (fun i ->
      List.iter
        (fun (_, v) -> add (float_of_int v))
        (Rules.Item_scaling.stats i);
      add (float_of_int (Rules.Item_scaling.armor i));
      match Rules.Item_scaling.weapon_damage i with
      | Some (lo, hi) ->
          add lo;
          add hi
      | None -> ());
  Array.of_list (List.rev !out)
