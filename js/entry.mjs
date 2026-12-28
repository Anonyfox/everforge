// The npm package's single entry: the public names and argument shapes of the Melange bindings
// (js/src/everforge_js.ml). esbuild flattens the module graph into one file per format.
// Types and documentation: js/everforge.d.ts.
import * as b from './generated/js/everforge_js.js';

const opt = (v) => (v === undefined ? null : v);

// {1 Build, classes, races, icons}

export const build = b.build;
export const classes = b.classes;
export const races = b.races;
export const klass = b.klass;
export const classById = b.klass_by_id;
export const race = b.race_by;
export const raceById = b.race_by_id;

export const factions = b.factions;
export const roles = b.roles;
export const schools = b.schools;

// {1 Images}

// The package version, set by js/build.mjs: the default base pins images to this exact release.
export const version = __EVERFORGE_VERSION__;
export const assetBase = `https://cdn.jsdelivr.net/npm/everforge@${version}/assets/`;

export function assetUrl(asset, opts = {}) {
  if (!asset || !asset.path) return null;
  const base = opts.base ?? assetBase;
  return base.endsWith('/') ? base + asset.path : `${base}/${asset.path}`;
}

// {1 Spells and abilities}

export const spell = b.spell;
export const spellCount = b.spell_count;
export const searchSpells = b.search_spells;

export function ability(slugOrPath, opts = {}) {
  return b.ability(slugOrPath, opt(opts.class));
}
export function abilities(opts = {}) {
  return b.abilities(opt(opts.class), opt(opts.race));
}
export const abilityOfSpell = b.ability_of_spell;

// {1 Server facts}

export function corrections(spellId) {
  return b.corrections(spellId).map((c) => ({ ...c, params: c.params ? JSON.parse(c.params) : null }));
}

// {1 Talents}

export const talentTree = b.talent_tree;
export function talentBuild(code, opts = {}) {
  return b.talent_build(code, opts.level ?? 60, opts.talented ?? 0);
}

// {1 Items}

export function item(idOrSlug) {
  return typeof idOrSlug === 'number' ? b.item_by_id(idOrSlug) : b.item_by_slug(idOrSlug);
}
export function items(opts = {}) {
  return b.items(opt(opts.group));
}
export const searchItems = b.search_items;
export function itemSet(idOrSlug) {
  return typeof idOrSlug === 'number' ? b.item_set_by_id(idOrSlug) : b.item_set_by_slug(idOrSlug);
}
export const enchant = b.enchant;

// {1 Characters}

const gearRows = (gear = {}) =>
  Object.entries(gear).map(([slot, g]) =>
    typeof g === 'number' ? [slot, g, 0, 0] : [slot, g.item, g.enchant ?? 0, g.temporary ?? 0],
  );

function character(spec) {
  if (!spec || typeof spec !== 'object') throw new TypeError('everforge: a character spec is an object');
  return b.character(
    spec.class,
    spec.race,
    spec.level ?? 60,
    opt(spec.talents),
    gearRows(spec.gear),
    spec.buffs ?? [],
    opt(spec.form),
    Object.entries(spec.skills ?? {}).map(([k, v]) => [Number(k), v]),
    Object.entries(spec.legacy ?? {}),
    Object.entries(spec.extra ?? {}),
    spec.worn ?? [],
  );
}

export function sheet(spec) {
  return b.sheet(character(spec));
}
export function validate(spec) {
  return b.validate(character(spec));
}
export const presets = b.presets;

// {1 Tooltips}

export function tooltip(spellId, opts = {}) {
  const aura = opts.text === 'aura';
  const overrides = Object.entries(opts.overrides ?? {});
  if (opts.character) return b.character_tooltip(spellId, aura, character(opts.character), opt(opts.home), overrides);
  return b.tooltip(
    spellId,
    aura,
    opts.level ?? 60,
    opts.spellPower ?? 0,
    opts.healing ?? 0,
    opts.attackPower ?? 0,
    opts.rangedAttackPower ?? 0,
    opts.spirit ?? 0,
    opts.comboPoints ?? 0,
    opts.stacks ?? 1,
    opts.female ?? false,
    opt(opts.baseMana),
    opt(opts.home),
    overrides,
  );
}
export function formula(spellId, opts = {}) {
  return b.formula(spellId, opts.text === 'aura');
}

// {1 Rules}

export const rules = Object.freeze({
  armorReduction: ({ armor, attackerLevel = 60 }) => b.armor_reduction(armor, attackerLevel),
  armorFor: ({ reduction, attackerLevel = 60 }) => b.armor_for(reduction, attackerLevel),
  resistance: ({ resistance, casterLevel = 60 }) => b.resistance(resistance, casterLevel),
  spiritMana: ({ spirit }) => b.spirit_mana(spirit),
  spiritHealth: ({ class: c, spirit, level = 60 }) => b.spirit_health(c, spirit, level),
  rageFromHit: ({ speed, offHand = false, twoHand = false, crit = false }) => b.rage_from_hit(speed, offHand, twoHand, crit),
  rageFromDamage: ({ damage, attackerLevel = 60, kind = 'white', attackerUsesRage = true }) =>
    b.rage_from_damage(damage, attackerLevel, kind, attackerUsesRage),
  downrank: ({ maxLevel, casterLevel = 60, healing = true }) => b.downrank(healing, maxLevel, casterLevel),
  meleeTable: ({ attack = 'white', attackerLevel = 60, weaponSkill = 5 * attackerLevel, defenderLevel = attackerLevel, fromBehind = true, blocks = false, hit = 0, crit = 0, auraCrit = 0 } = {}) =>
    b.melee_table(attack, attackerLevel, weaponSkill, defenderLevel, fromBehind, blocks, hit, crit, auraCrit),
  spellHit: ({ attackerLevel = 60, defenderLevel = attackerLevel, defenderIsPlayer = false, hit = 0 } = {}) =>
    b.spell_hit(attackerLevel, defenderLevel, defenderIsPlayer, hit),
  attributes: ({ class: c, level = 60 }) => b.attribute_worth(c, level),
  threat: b.threat_values,
  sources: b.rule_sources,
});

// {1 Random numbers}

export function rng(seed) {
  const r = b.rng(seed);
  return {
    float: () => r.float(),
    bits32: () => r.bits32() >>> 0,
    chance: (p) => r.chance(p),
    range: (lo, hi) => r.range(lo, hi),
  };
}

// {1 Parity vectors: tests only, not API}

export const _rulesVector = b.rules_vector;
export const _tooltipVector = b.tooltip_vector;
export const _sheetVector = b.sheet_vector;
