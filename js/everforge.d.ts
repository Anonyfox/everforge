// everforge: World of Warcraft: Forever as a library (client build wowf 1.60.1.71619, English).
// The hand-written contract of dist/everforge.{js,cjs,global.js}. js/test checks every export.
//
// Conventions: every entity is a plain object under Blizzard's own IDs; lookups return null when
// nothing matches; chances (crit, hit, dodge, ...) are fractions from 0 to 1; times are in
// milliseconds unless the name says otherwise. Invalid character input throws an Error whose
// message starts with "everforge:". Images and icons are paths into the package's assets/
// folder; assetUrl() turns them into URLs. Node helpers for the files: everforge/node.

// {1 Build, classes, races, icons}

export interface Build {
  /** Client product, "wowf". */
  readonly product: string;
  /** Client build the data comes from, e.g. "1.60.1.71619". */
  readonly version: string;
  readonly locale: string;
}

/**
 * An image in the package's `assets/` folder (lossless WebP, extracted from the game client):
 * a portrait, an emblem, a talent background. Get a URL with `assetUrl(image)`.
 */
export interface Image {
  /** Relative to `assets/`, e.g. "talents/shaman/restoration.webp". */
  readonly path: string;
  readonly width: number;
  readonly height: number;
}

/** A spell, item or talent icon: an image named by the client texture, 64 x 64. */
export interface Icon {
  /** Client FileDataID. */
  readonly fileDataId: number;
  /** Lower-case texture name, e.g. "spell_nature_healingwavelesser"; "" if unknown. */
  readonly name: string;
  /** "icons/<name>.webp"; null when the client gives no texture name. */
  readonly path: string | null;
  readonly width: number;
  readonly height: number;
}

export type Power = 'Mana' | 'Rage' | 'Focus' | 'Energy' | 'Combo Points' | 'Happiness' | 'Health';
export type School = 'Physical' | 'Holy' | 'Fire' | 'Nature' | 'Frost' | 'Shadow' | 'Arcane';
export type ClassSlug = 'warrior' | 'paladin' | 'hunter' | 'rogue' | 'priest' | 'shaman' | 'mage' | 'warlock' | 'druid';

export interface Class {
  /** Client ChrClasses.ID. */
  readonly id: number;
  readonly name: string;
  /** Client token, e.g. "PALADIN". */
  readonly token: string;
  readonly slug: ClassSlug;
  readonly color: { readonly r: number; readonly g: number; readonly b: number };
  readonly icon: Icon;
  /** Character creation's class icon, 128 x 128. */
  readonly portrait: Image | null;
  /** Primary first. */
  readonly powers: readonly Power[];
}

export interface Race {
  /** Client ChrRaces.ID. */
  readonly id: number;
  readonly name: string;
  readonly token: string;
  readonly slug: string;
  readonly faction: 'Alliance' | 'Horde';
  /** The classes this race may play, by slug. */
  readonly classes: readonly ClassSlug[];
  /** Character creation's portraits, 128 x 128 (Skyborne 256 x 256). */
  readonly portraits: { readonly male: Image | null; readonly female: Image | null };
}

export interface Faction {
  readonly id: number;
  readonly name: 'Alliance' | 'Horde';
  readonly slug: 'alliance' | 'horde';
  /** 256 x 256. */
  readonly emblem: Image;
}

/** A group role with the group finder's icon (64 x 64). */
export interface Role {
  readonly slug: 'tank' | 'healer' | 'damage';
  readonly name: 'Tank' | 'Healer' | 'Damage';
  readonly image: Image;
}

/** A magic school with the character sheet's school icon (16 x 16) and resistance icon (32 x 29). */
export interface SchoolArt {
  readonly name: Exclude<School, 'Physical'>;
  readonly image: Image;
  /** Null for Holy, which has no resistance. */
  readonly resistance: Image | null;
}

export declare const build: Build;
export declare function classes(): readonly Class[];
export declare function races(): readonly Race[];
/** A class by slug ("paladin") or token ("PALADIN"). */
export declare function klass(key: string): Class | null;
export declare function classById(id: number): Class | null;
/** A race by slug ("troll") or token ("Troll"). */
export declare function race(key: string): Race | null;
export declare function raceById(id: number): Race | null;
export declare function factions(): readonly Faction[];
export declare function roles(): readonly Role[];
export declare function schools(): readonly SchoolArt[];

// {1 Images}

/** This package's version. */
export declare const version: string;
/** Where images load from by default: jsDelivr, pinned to this exact version of the package. */
export declare const assetBase: string;
/**
 * A URL for an image or icon. By default from jsDelivr (this exact package version; nothing to
 * set up). To serve them yourself, copy the folder (`npx everforge copy-assets public/everforge`)
 * and pass where it is served: `assetUrl(image, { base: '/everforge/' })`. Bundlers can also
 * import a file directly: `import tank from 'everforge/assets/roles/tank.webp'`. Null for an
 * icon without a texture.
 */
export declare function assetUrl(
  asset: { readonly path: string | null } | null | undefined,
  opts?: { base?: string },
): string | null;

// {1 Spells}

export interface SpellEffect {
  readonly index: number;
  /** Client SpellEffect.Effect (2 school damage, 6 apply aura, 10 heal, ...). */
  readonly opcode: number;
  /** Client EffectAura when the effect applies an aura, else 0. */
  readonly aura: number;
  readonly basePoints: number;
  readonly pointsPerLevel: number;
  readonly pointsPerComboPoint: number;
  readonly variance: number;
  readonly periodMs: number;
  readonly spellPowerCoefficient: number;
  readonly attackPowerCoefficient: number;
  readonly chainTargets: number;
  readonly radiusYards: number;
  readonly triggerSpell: number | null;
  /** EffectMiscValue_0: the stat, school mask or modifier the effect targets. */
  readonly misc: number;
}

export interface SpellCost {
  readonly power: Power;
  readonly amount: number;
  readonly perLevel: number;
  readonly perSecond: number;
  /** Percent of base mana; resolve with a level. */
  readonly percentOfBase: number;
}

/** One client spell: one rank of an ability, a talent's spell, an item's effect. */
export interface Spell {
  /** Client Spell.ID. */
  readonly id: number;
  readonly name: string;
  /** "Rank 3", or "". */
  readonly rank: string;
  /** The tooltip template; render it with `tooltip()`. */
  readonly description: string;
  readonly auraDescription: string;
  readonly icon: Icon;
  readonly schools: readonly School[];
  readonly level: number;
  readonly baseLevel: number;
  readonly maxLevel: number;
  readonly castTimeMs: number;
  /** Until it can be used again, before talents: its own cooldown or its category's, whichever is longer. */
  readonly cooldownMs: number;
  readonly gcdMs: number;
  /** At the spell's own level; null for spells without a duration, -1 for "until canceled". */
  readonly durationMs: number | null;
  readonly rangeYards: number;
  readonly costs: readonly SpellCost[];
  readonly passive: boolean;
  readonly channeled: boolean;
  readonly effects: readonly SpellEffect[];
}

export declare function spell(id: number): Spell | null;
export declare function spellCount(): number;
/** Spells whose name contains the text, case-insensitive. */
export declare function searchSpells(text: string): readonly Spell[];

// {1 Server facts}

/** What a fact the client lacks rests on. */
export interface Provenance {
  /**
   * `official`: Blizzard's notes. `measured`: observed in Forever, such as combat logs. `client`: read from
   * the client's tables. `estimate`: Classic-era behaviour, not confirmed for Forever. `assumption`: a
   * modelling choice.
   */
  readonly kind: 'official' | 'measured' | 'client' | 'estimate' | 'assumption';
  /** The source's web address, where it has one. */
  readonly url: string | null;
  /** The day it was published or observed, YYYY-MM-DD. */
  readonly date: string | null;
  /** The source in its own words, address included; empty for official notes. */
  readonly detail: string;
}

/** How the server treats a spell where the client's tables are silent or wrong. */
export interface Correction {
  readonly spell: number;
  /**
   * What it is about: `proc_chance` (percent), `cooldown_ms`, `effect_value`, `coefficient`, or a named mechanic
   * such as `attack_power_coefficient` or `threat_bonus`.
   */
  readonly rule: string;
  /** For `effect_value` and `coefficient`: the effect's index. */
  readonly effectIndex: number | null;
  /** The numbers, one per rank or talent point; empty for a named mechanic. */
  readonly values: readonly number[];
  /** A named mechanic's parameters, such as `{ effect: 0, coefficient: 0.03 }`. */
  readonly params: Readonly<Record<string, unknown>> | null;
  readonly provenance: Provenance;
  readonly note: string;
}

/** The server facts recorded for exactly this spell ID (each rank has its own); empty where there are none. */
export declare function corrections(spellId: number): readonly Correction[];

// {1 Abilities}

export interface AbilityRank {
  /** 1-based. */
  readonly rank: number;
  /** The rank's client spell ID. */
  readonly spell: number;
  /** Earliest level a character can learn it. */
  readonly learnedAt: number;
}

/** An ability as players know it: every rank of Healing Wave as one family. */
export interface Ability {
  /** Stable address: "shaman/restoration/healing-wave", "races/orc/blood-fury". */
  readonly path: string;
  /** Kebab-case name, unique per class. */
  readonly slug: string;
  readonly name: string;
  readonly icon: Icon;
  readonly kind: 'class' | 'racial' | 'pet' | 'demon' | 'general';
  /** Talent tab, for class abilities of a tab: "Restoration". */
  readonly tab: string | null;
  /** Who may learn it; empty for everyone. */
  readonly classes: readonly ClassSlug[];
  readonly races: readonly string[];
  /** The talent node that grants it. */
  readonly talent: number | null;
  /** Whether Forever players can learn it: evidence, not just client rows. */
  readonly availability: 'verified' | 'unverified' | 'quarantined' | 'removed';
  readonly ranks: readonly AbilityRank[];
}

/** By slug (with `class` to disambiguate, e.g. "healing-wave") or by path. */
export declare function ability(slugOrPath: string, opts?: { class?: string }): Ability | null;
/** All abilities, or one class's or race's. */
export declare function abilities(opts?: { class?: string; race?: string }): readonly Ability[];
/** The ability a spell is a rank of. */
export declare function abilityOfSpell(spellId: number): Ability | null;

// {1 Talents}

export interface TalentNode {
  /** Client TraitNode.ID. */
  readonly id: number;
  /** "shaman/restoration/tidal-focus". */
  readonly path: string;
  readonly slug: string;
  readonly name: string;
  readonly icon: Icon;
  /** TalentTab.ID. */
  readonly tab: number;
  /** 0-based; each row needs five more points in the tab. */
  readonly row: number;
  readonly column: number;
  readonly maxRanks: number;
  /** The node's spell; its effects carry every rank's value. */
  readonly spell: number;
  /** Prerequisites: any one of them with the ranks opens the node. */
  readonly requires: readonly { readonly node: number; readonly ranks: number }[];
}

export interface TalentTree {
  readonly class: ClassSlug;
  /** The three tabs, in client order. */
  readonly tabs: readonly {
    readonly id: number;
    readonly name: string;
    readonly icon: Icon | null;
    /** The talent frame's background for the tab, 320 x 384. */
    readonly background: Image | null;
    readonly nodes: readonly TalentNode[];
  }[];
}

/** A checked talent build. */
export interface TalentBuild {
  readonly class: ClassSlug;
  /** Canonical build code, `<class>.<tab>.<tab>.<tab>`: one digit per node. */
  readonly code: string;
  readonly spent: number;
  readonly perTab: readonly number[];
  readonly ranks: readonly { readonly node: number; readonly rank: number }[];
  /** Why the build is not legal at the level; empty when it is. */
  readonly errors: readonly string[];
}

export declare function talentTree(klass: string): TalentTree | null;
/**
 * Reads and checks a build code at a level (default 60), with the Legacy perk Talented's rank.
 * Throws on a malformed code.
 */
export declare function talentBuild(code: string, opts?: { level?: number; talented?: number }): TalentBuild;

// {1 Items}

export type StatKey =
  | 'strength' | 'agility' | 'stamina' | 'intellect' | 'spirit' | 'health' | 'mana'
  | 'defenseRating' | 'dodgeRating' | 'parryRating' | 'blockRating' | 'blockValue'
  | 'hitRating' | 'critRating' | 'hasteRating' | 'meleeHitRating' | 'rangedHitRating'
  | 'spellHitRating' | 'meleeCritRating' | 'rangedCritRating' | 'spellCritRating'
  | 'attackPower' | 'rangedAttackPower' | 'spellPower' | 'spellDamage' | 'healing'
  | 'mp5' | 'hp5' | 'spellPenetration' | 'bonusArmor'
  | 'holyResistance' | 'fireResistance' | 'natureResistance' | 'frostResistance'
  | 'shadowResistance' | 'arcaneResistance';

export type Quality = 'poor' | 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary' | 'artifact' | 'heirloom';

export interface Item {
  /** Client Item.ID. */
  readonly id: number;
  /** Stable public slug. */
  readonly slug: string;
  /** Listing group: "weapon", "armor", "relic", "potion", ... */
  readonly group: string;
  readonly name: string;
  readonly description: string;
  readonly icon: Icon;
  readonly quality: Quality;
  readonly itemLevel: number;
  readonly requiredLevel: number;
  readonly slot:
    | 'head' | 'neck' | 'shoulder' | 'back' | 'chest' | 'shirt' | 'tabard' | 'wrist' | 'hands'
    | 'waist' | 'legs' | 'feet' | 'finger' | 'trinket' | 'mainHand' | 'offHand' | 'twoHand'
    | 'oneHand' | 'ranged' | 'relic' | 'ammo' | 'bag' | 'none';
  readonly armor: number;
  /** Stat values as the tooltip shows them (ratings stay ratings), caster weapons' spell power included. */
  readonly stats: Readonly<Partial<Record<StatKey, number>>>;
  readonly weapon: {
    readonly min: number;
    readonly max: number;
    readonly speedMs: number;
    readonly dps: number;
    readonly schools: readonly School[];
  } | null;
  /** Item set ID. */
  readonly set: number | null;
  readonly equipSpells: readonly number[];
  readonly useSpells: readonly number[];
  readonly chanceOnHitSpells: readonly number[];
}

export interface ItemSet {
  readonly id: number;
  readonly slug: string;
  readonly name: string;
  readonly items: readonly number[];
  readonly bonuses: readonly { readonly pieces: number; readonly spell: number }[];
}

export interface Enchant {
  /** Client SpellItemEnchantment.ID. */
  readonly id: number;
  readonly name: string;
  readonly icon: Icon | null;
  readonly spells: readonly number[];
  readonly charges: number;
  readonly durationS: number;
  readonly minLevel: number;
}

/** By ID or slug. Items ship from a curated scope, not all of the client's. */
export declare function item(idOrSlug: number | string): Item | null;
export declare function items(opts?: { group?: string }): readonly Item[];
export declare function searchItems(text: string): readonly Item[];
export declare function itemSet(idOrSlug: number | string): ItemSet | null;
export declare function enchant(id: number): Enchant | null;

// {1 Characters and their sheet}

export type GearSlot =
  | 'head' | 'neck' | 'shoulder' | 'back' | 'chest' | 'wrist' | 'hands' | 'waist' | 'legs'
  | 'feet' | 'finger1' | 'finger2' | 'trinket1' | 'trinket2' | 'mainHand' | 'offHand' | 'ranged'
  | 'relic';

/** An item ID, or the item with its permanent enchant and temporary one (oil, stone, poison). */
export type GearPiece = number | { readonly item: number; readonly enchant?: number; readonly temporary?: number };

/** A character, as plain data. Only class and race are required. */
export interface CharacterSpec {
  readonly class: string;
  readonly race: string;
  /** Default 60. */
  readonly level?: number;
  /** A talent build code (see `talentBuild`). */
  readonly talents?: string;
  readonly gear?: Readonly<Partial<Record<GearSlot, GearPiece>>>;
  /** Aura spell IDs the character has (Blessing of Kings 25898, Rockbiter's passive 16313, ...). */
  readonly buffs?: readonly number[];
  /** Active shapeshift form, client SpellShapeshiftForm.ID (1 Cat, 5 Bear). */
  readonly form?: number;
  /** Trained skills below the level's maximum, by skill line: `{ 95: 280 }` is Defense 280. */
  readonly skills?: Readonly<Record<number, number>>;
  /** Legacy perks by slug with their rank: `{ talented: 5 }`. */
  readonly legacy?: Readonly<Record<string, number>>;
  /** Flat stats on top, for what-ifs and stat weights. */
  readonly extra?: Readonly<Partial<Record<StatKey, number>>>;
  /** Kinds of weapon worn beside `gear`, when you do not know the items: talents that need one count. */
  readonly worn?: readonly WornKind[];
}

export type WornKind =
  | 'axe' | 'twoHandAxe' | 'bow' | 'gun' | 'mace' | 'twoHandMace'
  | 'polearm' | 'sword' | 'twoHandSword' | 'staff' | 'fistWeapon' | 'dagger'
  | 'thrown' | 'crossbow' | 'wand' | 'shield';

export interface BySchool {
  readonly holy: number;
  readonly fire: number;
  readonly nature: number;
  readonly frost: number;
  readonly shadow: number;
  readonly arcane: number;
}

export interface Weapon {
  readonly min: number;
  readonly max: number;
  readonly speedMs: number;
}

/** The character sheet, as the game computes it. Chances are fractions (0.05 is 5%). */
export interface Sheet {
  readonly health: number;
  readonly mana: number;
  readonly strength: number;
  readonly agility: number;
  readonly stamina: number;
  readonly intellect: number;
  readonly spirit: number;
  readonly armor: number;
  readonly resistances: BySchool;
  readonly attackPower: number;
  readonly rangedAttackPower: number;
  readonly spellPower: BySchool;
  readonly healing: number;
  readonly meleeCrit: number;
  readonly rangedCrit: number;
  readonly spellCrit: BySchool;
  readonly meleeHit: number;
  readonly offHandHit: number;
  readonly rangedHit: number;
  readonly spellHit: number;
  /** Multipliers, 1 for none. */
  readonly meleeHaste: number;
  readonly spellHaste: number;
  readonly defense: number;
  /** Main-hand weapon skill (unarmed without a weapon). */
  readonly weaponSkill: number;
  /** 0 without a ranged weapon. */
  readonly rangedSkill: number;
  readonly dodge: number;
  readonly parry: number;
  /** Shown for every class that may use a shield; blocking needs one (`shield`). */
  readonly block: number;
  readonly blockValue: number;
  readonly shield: boolean;
  /** Mana every five seconds from gear and buffs. */
  readonly mp5: number;
  /** Fraction of Spirit regeneration kept while casting. */
  readonly manaRegenWhileCasting: number;
  readonly spiritManaPerSecond: number;
  readonly mainHand: Weapon | null;
  readonly offHand: Weapon | null;
  readonly rangedWeapon: Weapon | null;
}

export interface Preset {
  /** "Healer level 60". */
  readonly name: string;
  readonly role: 'Tank' | 'Healer' | 'Melee' | 'Ranged' | 'Caster';
  readonly level: number;
  /** A typical real Forever character of the class, role and level: its build and median gear as stats. */
  readonly character: CharacterSpec;
}

/** The character's sheet. Throws on an unknown class, race, slot, item or a bad talent code. */
export declare function sheet(character: CharacterSpec): Sheet;
/** What makes the character impossible in game (talent points, gear it cannot wear); empty when legal. */
export declare function validate(character: CharacterSpec): readonly string[];
/** Typical characters of a class, per role and level band. */
export declare function presets(klass: string): readonly Preset[];

// {1 Tooltips}

export type TooltipResult =
  | { readonly ok: true; readonly text: string; readonly missing: readonly [] }
  | {
      readonly ok: false;
      readonly text: null;
      /** Inputs the template needs that are not given, e.g. a server-side variable. */
      readonly missing: readonly { readonly name: string; readonly why: string }[];
    };

export interface TooltipOptions {
  /** The spell's own text (default) or its aura's ("aura": what the buff says). */
  readonly text?: 'spell' | 'aura';
  /** Render for this character: its level, stats, talents, known spells and buffs. */
  readonly character?: CharacterSpec;
  /** Without a character: the inputs, all optional. */
  readonly level?: number;
  readonly spellPower?: number;
  readonly healing?: number;
  readonly attackPower?: number;
  readonly rangedAttackPower?: number;
  readonly spirit?: number;
  readonly comboPoints?: number;
  readonly stacks?: number;
  readonly female?: boolean;
  /** The class's base mana, for costs in percent of it. */
  readonly baseMana?: number;
  /** With or without a character: where the hearthstone is set (Astral Recall). */
  readonly home?: string;
  /**
   * With or without a character: values by the name `missing` reports, without the `$`:
   * `mws` (main-hand weapon speed in seconds), `mcrit` (melee crit chance in percent), ...
   * A character's sheet fills in both; a value given here wins.
   */
  readonly overrides?: Readonly<Record<string, number>>;
}

/** A spell's tooltip with its numbers, as the game prints it; null for an unknown spell. */
export declare function tooltip(spellId: number, opts?: TooltipOptions): TooltipResult | null;
/** The tooltip with formulas instead of numbers ("18 + spell power × 0.429"); never fails. */
export declare function formula(spellId: number, opts?: { text?: 'spell' | 'aura' }): string | null;

// {1 Rules}

/** The combat rules the client does not carry, as measured in Forever or estimated from Classic. */
export interface Rules {
  /** Share of physical damage armor takes away, at most 0.75. */
  armorReduction(o: { armor: number; attackerLevel?: number }): number;
  /** Armor needed for a reduction. */
  armorFor(o: { reduction: number; attackerLevel?: number }): number;
  /**
   * What resistance does to spells: the average, the chance of losing 0%, 10%, ... 100% of a hit,
   * the share a landed hit loses on average, and the chance an all-or-nothing spell lands.
   */
  resistance(o: { resistance: number; casterLevel?: number }): {
    readonly average: number;
    readonly partials: readonly number[];
    readonly lost: number;
    readonly binaryHit: number;
  };
  /** Mana every five seconds from Spirit while not casting; the same for every class with mana. */
  spiritMana(o: { spirit: number }): number;
  /** Health every five seconds out of combat from Spirit. */
  spiritHealth(o: { class: string; spirit: number; level?: number }): number;
  /** Rage from a landed white hit; `speed` is the weapon's in seconds. Damage plays no part. */
  rageFromHit(o: { speed: number; offHand?: boolean; twoHand?: boolean; crit?: boolean }): number;
  /**
   * Rage from damage taken: white hits before armor, other physical hits after it, spells and ticks.
   * An attacker that uses mana or energy (`attackerUsesRage: false`) gives half.
   */
  rageFromDamage(o: {
    damage: number;
    attackerLevel?: number;
    kind?: 'white' | 'physical' | 'spell';
    attackerUsesRage?: boolean;
  }): number;
  /** Share of its spell power coefficient a rank keeps; `maxLevel` is where the rank stops growing. */
  downrank(o: { maxLevel: number; casterLevel?: number; healing?: boolean }): number;
  /** How a swing at a creature resolves; the outcomes sum to 1. Skill defaults to 5 per level. */
  meleeTable(o?: {
    attack?: 'white' | 'dualWield' | 'special' | 'ranged';
    attackerLevel?: number;
    weaponSkill?: number;
    defenderLevel?: number;
    fromBehind?: boolean;
    blocks?: boolean;
    hit?: number;
    /**
     * The whole crit chance, as a fraction. A creature takes 0.002 off it per point of its Defense (5 per
     * level) above `weaponSkill`: 1% per level above an attacker with full skill.
     */
    crit?: number;
    /**
     * The part of `crit` from gear, talents and buffs, not from the class base or Agility: creatures
     * three or more levels above take that part off too, at most 0.018. Default 0.
     */
    auraCrit?: number;
  }): {
    readonly miss: number;
    readonly dodge: number;
    readonly parry: number;
    readonly glancing: number;
    readonly block: number;
    readonly crit: number;
    readonly hit: number;
    /** Average damage multiplier of a glancing blow. */
    readonly glancingDamage: number;
  };
  /** Chance a spell lands, before resistance. */
  spellHit(o?: { attackerLevel?: number; defenderLevel?: number; defenderIsPlayer?: boolean; hit?: number }): number;
  /** What one point of an attribute is worth to a class at a level. */
  attributes(o: { class: string; level?: number }): {
    readonly agilityPerCrit: number;
    readonly agilityPerDodge: number;
    /** Null for classes whose Intellect gives none. */
    readonly intellectPerSpellCrit: number | null;
    readonly attackPowerPerStrength: number;
    readonly attackPowerPerAgility: number;
    readonly healthPerStamina: number;
    readonly manaPerIntellect: number;
    readonly armorPerAgility: number;
  };
  /**
   * Threat needed to pull (times the victim's), and threat per point healed or gained. The heal, rage
   * and energy values are measured (`sources.healingAndRageThreat`).
   */
  readonly threat: {
    readonly pullMelee: number;
    readonly pullRanged: number;
    readonly perHealing: number;
    readonly perMana: number;
    readonly perRage: number;
    readonly perEnergy: number;
  };
  /**
   * Where each rule comes from. `critCurves` is melee crit per Agility and spell crit per Intellect,
   * `dodgeCurve` dodge per Agility from level 10, `dodgeCurveBelow10` below it.
   */
  readonly sources: Readonly<
    Record<
      | 'armor' | 'resistance' | 'spiritMana' | 'spiritHealth' | 'rage' | 'downrank' | 'attackTable'
      | 'threat' | 'healingAndRageThreat' | 'attributes' | 'critCurves' | 'dodgeCurve'
      | 'dodgeCurveBelow10' | 'stamina',
      Provenance
    >
  >;
}
export declare const rules: Rules;

// {1 Random numbers}

/** A seeded generator whose stream is identical in OCaml and JavaScript (xoshiro128**). */
export interface Rng {
  /** Uniform in [0, 1), 24 bits. */
  float(): number;
  /** Next raw 32-bit word, unsigned. */
  bits32(): number;
  /** True with probability p. */
  chance(p: number): boolean;
  /** Uniform in [lo, hi). */
  range(lo: number, hi: number): number;
}
export declare function rng(seed: number): Rng;

// {1 Parity vectors: used by everforge's own tests, not API}

/** @internal */
export declare function _rulesVector(): number[];
/** @internal */
export declare function _tooltipVector(): string[];
/** @internal */
export declare function _sheetVector(): number[];
