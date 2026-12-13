(** Positional constructors for generated data (lib/data). They keep the
    generated source and the JavaScript output small: a call carries values
    only, while a record literal repeats every field name. Shared sub-values
    (ranges, durations, texts, masks) are emitted once by the generator and
    referenced by name. Not part of the public API. *)

open Schema

let zeros2 = [| 0; 0 |]
let zeros4 = [| 0; 0; 0; 0 |]
let zeros17 = Array.make 17 0

let effect_row effect_id index opcode aura base_points real_points_per_level
    points_per_combo_point variance attributes aura_period_ms amplitude
    chain_targets chain_amplitude bonus_coefficient bonus_coefficient_from_ap
    pvp_multiplier misc0 misc1 radius0 radius1 trigger class_mask target0
    target1 mechanic item_type =
  {
    effect_id;
    index;
    opcode;
    aura;
    base_points;
    real_points_per_level;
    points_per_combo_point;
    variance;
    attributes;
    aura_period_ms;
    amplitude;
    chain_targets;
    chain_amplitude;
    bonus_coefficient;
    bonus_coefficient_from_ap;
    pvp_multiplier;
    misc = (misc0, misc1);
    radius_yards = (radius0, radius1);
    trigger_spell = (if trigger > 0 then Some (Id.Spell.v trigger) else None);
    class_mask;
    implicit_target = (target0, target1);
    mechanic;
    item_type;
  }

let spell id name rank_text description aura_description description_variables
    icon school attributes levels cast_time_ms duration range speed costs
    cooldowns categories class_options aura_options shapeshift_mask
    shapeshift_exclude aura_state learns equipped max_targets
    max_target_level target_creature_type interrupt_flags channel_interrupt_flags
    aura_interrupt_flags reagents labels effects =
  {
    id = Id.Spell.v id;
    name;
    rank_text;
    description;
    aura_description;
    description_variables;
    icon;
    school;
    attributes;
    levels;
    cast_time_ms;
    duration;
    range;
    speed;
    costs;
    cooldowns;
    categories;
    class_options;
    aura_options;
    shapeshift_mask;
    shapeshift_exclude;
    aura_state;
    learns;
    equipped;
    max_targets;
    max_target_level;
    target_creature_type;
    interrupt_flags;
    channel_interrupt_flags;
    aura_interrupt_flags;
    reagents;
    labels;
    effects;
  }
