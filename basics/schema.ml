(** The record types of the catalog: the client's tables normalized into one
    value per game entity. Generated data modules (lib/data) construct these;
    the catalog modules re-export them with lookups and helpers. Nothing here is
    interpreted: opcodes and raw masks are kept exactly as the pinned build
    stores them, and [mechanics/] decodes them.

    Conventions:
    - IDs are the client's ([Id.*]).
    - Times are milliseconds ([_ms]), distances yards, percentages as the client
      stores them.
    - 32-bit masks are stored as signed 32-bit values, so [land]/[lor] give the
      same result natively and in JavaScript.
    - [string] fields are English ([enUS]); [""] means the client has no text.
*)

type rgb = { r : int; g : int; b : int }

(** {1 Icons} *)

type icon = {
  file_data_id : Id.File_data.t;
  name : string;
      (** Lower-case texture name without path or extension, e.g.
          ["spell_nature_healingwavelesser"]. [""] when the client has no file
          name for it. *)
}

(** {1 Identity} *)

type image = { path : string; width : int; height : int }
(** An image under [assets/] (lossless WebP), with its size in pixels: a
    portrait, an emblem, a talent background. Icons have their own type,
    {!type-icon}. *)

type faction = { id : Id.Faction.t; name : string; token : string }

type power_type = {
  power : Power.t;
  token : string;  (** [PowerType.NameGlobalStringTag], e.g. ["MANA"]. *)
  max_base : int;
  regen_peace : float;  (** Per second, client units. *)
  regen_combat : float;
  regen_interrupt_ms : int;
}

type class_ = {
  id : Id.Class.t;
  name : string;
  token : string;  (** [ChrClasses.Filename], e.g. ["PALADIN"]. *)
  slug : string;
  color : rgb;
  icon : icon;
  powers : Power.t list;  (** Primary first. *)
  spell_class_set : int;
      (** [ChrClasses.SpellClassSet]: the family whose [SpellClassMask] bits
          talents and auras use to select "this class's spells". *)
  armor_mask : int;
  roles_mask : int;
  attack_power_per_strength : int;
  attack_power_per_agility : int;
  ranged_attack_power_per_agility : int;
}

type race = {
  id : Id.Race.t;
  name : string;
  token : string;  (** [ChrRaces.ClientFileString], e.g. ["Scourge"]. *)
  slug : string;
  faction : Id.Faction.t;
  playable : bool;
  creature_type : int;
  flags : int;
  race_bit : int;
      (** [ChrRaces.PlayableRaceBit]: the race's bit in the client's two-word
          race masks (Skyborne 32 and 33). *)
}

(** {1 Skill lines} *)

type skill_line = {
  id : Id.Skill_line.t;
  name : string;
  category : int;
      (** [SkillLine.CategoryID]: 7 class, 11 profession, 7/racial etc. *)
  parent : Id.Skill_line.t option;
  icon : icon option;
}

(** How a skill-line row says a spell is acquired. A row alone never proves that
    a player can learn the spell in Forever: see [Curated.Availability]. *)
type acquire =
  | Trainer_or_quest
  | Learned_on_skill
  | Automatic
  | Other_acquire of int

type skill_line_ability = {
  row_id : int;  (** [SkillLineAbility.ID]. *)
  skill_line : Id.Skill_line.t;
  spell : Id.Spell.t;
  supersedes : Id.Spell.t option;  (** The previous rank this one replaces. *)
  acquire : acquire;
  class_mask : int;  (** Bit (ClassID - 1); 0 means all. *)
  race_mask : int;
  min_skill_rank : int;
}

(** {1 Spells} *)

type duration = { base_ms : int; per_level_ms : int; max_ms : int }
(** [SpellDuration]. A negative [base_ms] means "until cancelled". *)

type range = {
  min_yards : float;
  max_yards : float;
  friendly_min_yards : float;
  friendly_max_yards : float;
  flags : int;
}

type cost = {
  power : Power.t;
  flat : int;  (** [ManaCost] (client units; Rage in tenths). *)
  per_level : int;
  per_second : int;
  percent_of_base : float;  (** [PowerCostPct]: percent of base mana. *)
  max_percent : float;
  optional : int;
      (** Extra amount that may be spent, e.g. Ferocious Bite energy. *)
  required_aura : Id.Spell.t option;
}

type cooldowns = {
  recovery_ms : int;  (** The spell's own cooldown. *)
  category_recovery_ms : int;
  gcd_ms : int;  (** [StartRecoveryTime]. *)
  gcd_category : int;
  category : int;  (** Shared cooldown category, 0 for none. *)
  charge_category : int;
}

type levels = { base : int; spell : int; max : int; max_passive_aura : int }

type class_options = {
  set : int;  (** [SpellClassSet], matches [class_.spell_class_set]. *)
  mask : int array;  (** [SpellClassMask_0..3]. *)
}

type aura_options = {
  max_stacks : int;
  proc_chance : int;  (** Percent; 101 is "always". *)
  proc_charges : int;  (** 0 is unlimited. *)
  proc_type_mask : int array;
  proc_cooldown_ms : int;
  procs_per_minute : float option;
}

type aura_state = {
  caster_state : int;
  target_state : int;
  exclude_caster_state : int;
  exclude_target_state : int;
  caster_spell : Id.Spell.t option;
  target_spell : Id.Spell.t option;
  exclude_caster_spell : Id.Spell.t option;
  exclude_target_spell : Id.Spell.t option;
}

type categories = {
  dispel : int;
  mechanic : int;
  defense : int;  (** 0 none, 1 magic, 2 melee, 3 ranged. *)
  prevention : int;
  diminish : int;
}

type spell_effect = {
  effect_id : int;  (** [SpellEffect.ID]. *)
  index : int;
  opcode : int;  (** [SpellEffect.Effect]: SPELL_EFFECT_* *)
  aura : int;
      (** [EffectAura]: SPELL_AURA_* when [opcode] applies an aura, else 0. *)
  base_points : float;
      (** [EffectBasePointsF]: the midpoint at the spell's base level. *)
  real_points_per_level : float;
      (** Growth per caster level above [levels.spell], capped at [levels.max].
      *)
  points_per_combo_point : float;  (** [EffectPointsPerResource]. *)
  variance : float;
      (** Total spread as a fraction of the value: the roll is uniform over
          [value * (1 -. variance /. 2.)] to [value * (1 +. variance /. 2.)].
          Lightning Bolt rank 1: 16 with 0.142857 shows as 15 to 17. *)
  attributes : int;  (** [EffectAttributes]. *)
  aura_period_ms : int;
  amplitude : float;
  chain_targets : int;
  chain_amplitude : float;
  bonus_coefficient : float;  (** Spell power coefficient. *)
  bonus_coefficient_from_ap : float;  (** Attack power coefficient. *)
  pvp_multiplier : float;
  misc : int * int;
  radius_yards : float * float;
  trigger_spell : Id.Spell.t option;
  class_mask : int array;
      (** Which spells of the family a modifier aura affects. *)
  implicit_target : int * int;
  mechanic : int;
  item_type : int;
}

type spell = {
  id : Id.Spell.t;
  name : string;
  rank_text : string;  (** [NameSubtext], e.g. ["Rank 3"]. *)
  description : string;  (** Tooltip template with [$] tokens; see [Tooltip]. *)
  aura_description : string;
  description_variables : string;  (** [SpellDescriptionVariables.Variables]. *)
  icon : icon;
  school : School.Mask.t;
  attributes : int array;  (** [SpellMisc.Attributes_0..16]. *)
  levels : levels;
  cast_time_ms : int;
  duration : duration option;
  range : range;
  speed : float;  (** Missile speed, yards per second; 0 for instant arrival. *)
  costs : cost list;
  cooldowns : cooldowns;
  categories : categories;
  class_options : class_options option;
  aura_options : aura_options option;
  shapeshift_mask : int array;
      (** Required forms, two 32-bit words by form ID; all zero for none. *)
  shapeshift_exclude : int array;
  aura_state : aura_state option;
      (** [SpellAuraRestrictions]: states and auras the caster or target must
          (not) have, e.g. Execute's "target below 20%". *)
  learns : Id.Spell.t list;
      (** [SpellLearnSpell]: spells taught when this one is learned. *)
  equipped : (int * int * int) option;
      (** Item class, subclass mask, inventory type mask. *)
  max_targets : int;
  max_target_level : int;
      (** [SpellTargetRestrictions.MaxTargetLevel]: highest target level
          affected, 0 for any ([$v] in tooltips: Mind Soothe's 40). *)
  target_creature_type : int;
  interrupt_flags : int;
  channel_interrupt_flags : int array;
  aura_interrupt_flags : int array;
  reagents : (Id.Item.t * int) list;
  effects : spell_effect array;  (** By [index]. *)
  labels : int list;
}

(** {1 Abilities} *)

(** Who learns an ability. Decided from the skill line, its class and race
    masks, and curated roots (gen/roots.ml) where the client does not say. *)
type ability_owner =
  | Class_tab of {
      class_ : Id.Class.t;
      skill_line : Id.Skill_line.t;
      tab : int;  (** [TalentTab.ID]. *)
    }  (** A spell of one of the class's three talent tabs. *)
  | Class_utility of { class_ : Id.Class.t; skill_line : Id.Skill_line.t }
      (** Class spells outside a tab: Beast Training, Poisons, Runes, ... *)
  | Racial of { skill_line : Id.Skill_line.t }
      (** Racial traits; [ability.races] says whose. *)
  | Hunter_pet of Id.Creature_family.t list
      (** Taught to these Hunter pet families; empty for every family. *)
  | Demon of Id.Skill_line.t  (** The demon's "Pet - " line; see [Demon]. *)
  | General of Id.Skill_line.t
      (** Weapon, armor, language, riding and other shared lines. *)

type ability_rank = {
  number : int;  (** 1-based; single-rank spells are rank 1. *)
  spell : Id.Spell.t;
  learned_at : int;
      (** Earliest level: trainer level ([SpellLevels.BaseLevel]), or the
          talent's tier level for a rank 1 granted by a talent. *)
  replaces : Id.Spell.t option;  (** The previous rank. *)
  skill_line_ability : int;  (** [SkillLineAbility.ID]. *)
}

type ability = {
  path : string;
      (** Stable, unique address: scope and slug, e.g.
          ["shaman/restoration/healing-wave"], ["hunter/pets/claw"],
          ["races/orc/blood-fury"], ["priest/racials/dwarf/desperate-prayer"].
          The same paths anonyfox.com uses. *)
  slug : string;  (** Kebab-case name, unique within its scope. *)
  name : string;
  icon : icon;
  owner : ability_owner;
  classes : Id.Class.t list;  (** Who may learn it; empty for every class. *)
  races : Id.Race.t list;  (** Who may learn it; empty for every race. *)
  talent : Id.Talent_node.t option;
      (** The talent node that grants it; its row gates the first rank. *)
  ranks : ability_rank array;  (** In rank order. *)
}

(** {1 Talents} *)

(** A prerequisite: another node of the same tree, and the rank it needs. *)
type talent_edge =
  | Requires of {
      node : Id.Talent_node.t;
      ranks : int;
          (** From the matching legacy [Talent.PrereqRank]; the parent's maximum
              when no legacy row says. *)
      edge : int;  (** [TraitEdge.ID]. *)
      kind : int;  (** [TraitEdge.Type]. *)
    }

type talent_points = {
  effect_index : int;
  multiply : bool;
      (** [false]: the rank's value replaces the effect's base points (the
          client's [Set]); [true]: it multiplies them. *)
  by_rank : float array;  (** Index 0 is rank 1. *)
}
(** [TraitDefinitionEffectPoints]: a talent effect's value per rank, from its
    curve. Effects without one keep the spell's base points at every rank. *)

type talent_node = {
  id : Id.Talent_node.t;  (** [TraitNode.ID]. *)
  tree : Id.Talent_tree.t;
  class_ : Id.Class.t;
  tab : int;  (** [TalentTab.ID]. *)
  skill_line : Id.Skill_line.t;
      (** The tab's spell school, e.g. Restoration. *)
  path : string;
      (** ["shaman/restoration/improved-healing-wave"]: the class, the tab's
          skill line and the slug, as anonyfox.com addresses talents. *)
  slug : string;
  name : string;
  icon : icon;
  row : int;  (** 0-based; a row needs five points per preceding row. *)
  column : int;  (** 0-based within the tab. *)
  x : int;  (** [TraitNode.PosX], for exact client layout. *)
  y : int;
  max_ranks : int;
  entry : int;  (** [TraitNodeEntry.ID]. *)
  definition : int;  (** [TraitDefinition.ID]. *)
  spell : Id.Spell.t;  (** [TraitDefinition.SpellID]: the node's spell. *)
  rank_spells : Id.Spell.t array;
      (** Legacy [Talent.SpellRank_N], one spell per rank, when the client keeps
          a legacy row for the node; empty otherwise. Stale: most of these IDs
          are gone or now name other spells; the node's [spell] carries every
          rank. *)
  rank_points : talent_points list;
      (** Per-rank values of the node spell's effects (see [talent_points]). *)
  edges : talent_edge list;
}
(** One talent: a [TraitNode] of a class's live tree. In Forever each class has
    one trait tree holding its three tabs side by side. *)

type talent_tree = {
  id : Id.Talent_tree.t;  (** [TraitTree.ID]. *)
  class_ : Id.Class.t;
  tabs : (int * Id.Skill_line.t * string) list;
      (** [TalentTab.ID], its skill line, its name; in client order. *)
}

(** {1 Mounts} *)

type mount_capability = {
  riding_skill : int;
  requires_spell : Id.Spell.t option;
  speed_spell : Id.Spell.t option;
  flags : int;
}
(** A mount and what it can do: each capability names the riding skill and known
    spell it needs and the spell whose aura sets the speed. *)

type mount = {
  spell : Id.Spell.t;
  name : string;
  capabilities : mount_capability list;
}

(** {1 Legacy perks} *)

type legacy_perk = {
  node : Id.Talent_node.t;  (** [TraitNode.ID]. *)
  tree : Id.Talent_tree.t;
  slug : string;
  name : string;
  spell : Id.Spell.t;
  icon : icon;
  max_ranks : int;
      (** The entry's maximum, or the number of entries when each rank is its
          own entry (Talented: five definitions, one rank each). *)
  definitions : int list;  (** [TraitDefinition.ID]s, in entry order. *)
  requires : Id.Talent_node.t list;  (** Incoming [TraitEdge] parents. *)
  x : int;
  y : int;
}
(** A Forever Legacy perk: a node of the account-wide Legacy trait trees
    (TraitSystem 45: professions, adventure, utility). *)

(** {1 Items} *)

type item_effect = {
  trigger : int;
      (** 0 use, 1 equip, 2 chance on hit, 4 soulstone, 5 use without delay, 6
          learn spell. *)
  spell : Id.Spell.t;
  charges : int;
  cooldown_ms : int;
  category_cooldown_ms : int;
  category : int;
}

type item = {
  id : Id.Item.t;
  slug : string;  (** From [curation/scope/items.tsv]; stable once published. *)
  group : string;
      (** The scope's listing group: [weapon], [armor], [relic], [potion],
          [elixir], [reagent], ... *)
  name : string;
  description : string;
  icon : icon;
  quality : int;
  item_level : int;
  required_level : int;
  class_id : int;  (** [ItemClass]: 2 weapon, 4 armor, 0 consumable, ... *)
  subclass_id : int;
  inventory_type : int;
  material : int;
  bonding : int;
  allowable_class : int;  (** Class bit mask; -1 or 0 for every class. *)
  allowable_races : Id.Race.t list;  (** Empty for every race. *)
  stat_alloc : (Stat.item * int) list;
      (** [StatModifier_bonusStat_N] with [StatPercentEditor_N]: budget shares,
          not values. [Rules.Item_scaling] turns them into stat values. *)
  damage_variance : float;
  quality_modifier : float;
  delay_ms : int;  (** Weapon speed. *)
  damage_school : int;
  item_set : Id.Item_set.t option;
  effects : item_effect list;
  required_skill : int * int;
  max_stack : int;
  sell_price : int;
  flags : int array;
  pet_food : int;
      (** [Item.ItemPetFoodID]: which pet diets accept it, 0 none. *)
}

type item_set = {
  id : Id.Item_set.t;
  slug : string;
  name : string;
  items : Id.Item.t list;
  bonuses : (int * Id.Spell.t) list;  (** Pieces required, granted spell. *)
}

type enchant_effect = { kind : int; points : int; arg : int }
(** One effect of an enchantment: [kind] is [SpellItemEnchantment.Effect_N] (1
    proc spell, 2 damage, 3 equip spell, 4 resistance, 5 stat, 6 totem, 7 use
    spell, 8 prismatic socket); [arg] is the spell, school or stat code. *)

type enchant = {
  id : Id.Enchant.t;
  name : string;
  effects : enchant_effect list;
  charges : int;
  duration_s : int;
  min_level : int;
  required_skill : int * int;
  icon : icon option;
}

(** {1 Pets} *)

type creature_family = {
  id : Id.Creature_family.t;
  slug : string;
  name : string;
  icon : icon;
  skill_lines : Id.Skill_line.t list;
      (** The family's own line, then shared ones. *)
  diet_mask : int;
      (** [CreatureFamily.PetFoodMask]: bit (food - 1) for 1 meat, 2 fish, 3
          cheese, 4 bread, 5 fungus, 6 fruit, 7 raw meat, 8 raw fish. *)
  pet_talent_type : int;
  demon : bool;  (** A Warlock demon family (curated in gen/roots.ml). *)
}
(** A creature family: Hunter pets and Warlock demons. *)

type demon = {
  slug : string;
  name : string;
  skill_line : Id.Skill_line.t;
  family : Id.Creature_family.t option;
  summons : (Id.Spell.t * int) list;
      (** Summon spells and the creature each creates ([SPELL_EFFECT_SUMMON]
          misc value). *)
}
(** A Warlock demon: what the Warlock summons, with the skill line its abilities
    come from. Not a creature family: the Infernal has none and the Sayaad line
    serves the Succubus and the Incubus. *)
