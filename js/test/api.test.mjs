// The public API, one test per area. Every export of js/entry.mjs is exercised here or in the
// parity tests (rules.test.mjs, rng.test.mjs).
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { test } from 'node:test';
import * as E from '../../dist/everforge.js';

test('build is the pinned client', () => {
  assert.equal(E.build.product, 'wowf');
  assert.match(E.build.version, /^1\.60\.1\.\d+$/);
});

test('classes and races', () => {
  assert.equal(E.classes().length, 9);
  assert.equal(E.races().length, 10);
  assert.equal(E.klass('PALADIN'), E.klass('paladin'));
  assert.equal(E.classById(2).name, 'Paladin');
  assert.equal(E.race('troll').faction, 'Horde');
  assert.equal(E.raceById(8), E.race('troll'));
  assert.ok(E.race('tauren').classes.includes('druid'));
  assert.ok(!E.race('tauren').classes.includes('mage'));
  assert.equal(E.klass('nope'), null);
});

test('spells and abilities', () => {
  assert.ok(E.spellCount() > 4000);
  const hw = E.ability('healing-wave', { class: 'shaman' });
  assert.equal(hw.path, 'shaman/restoration/healing-wave');
  assert.equal(E.ability(hw.path), hw);
  assert.equal(hw.kind, 'class');
  assert.equal(hw.tab, 'Restoration');
  assert.equal(hw.ranks[0].rank, 1);
  const top = E.spell(hw.ranks.at(-1).spell);
  assert.equal(top.name, 'Healing Wave');
  assert.deepEqual(top.schools, ['Nature']);
  assert.ok(top.castTimeMs > 0);
  assert.equal(E.abilityOfSpell(top.id), hw);
  assert.ok(E.abilities({ class: 'mage' }).every((a) => a.classes.includes('mage') || a.classes.length === 0));
  assert.ok(E.abilities({ race: 'orc' }).some((a) => a.slug === 'blood-fury'));
  assert.ok(E.searchSpells('healing wave').every((s) => s.name.toLowerCase().includes('healing wave')));
  assert.equal(E.spell(-1), null);
  assert.equal(E.spell(3044).castTimeMs, 0); // Arcane Shot leaves with the ranged weapon
  assert.equal(E.ability('stormstrike', { class: 'shaman' }).ranks[0].learnedAt, 25); // its talent's row
  assert.equal(E.ability('holy-shock', { class: 'paladin' }).ranks.length, 4);
});

test('talents: trees and builds', () => {
  const tree = E.talentTree('shaman');
  assert.deepEqual(tree.tabs.map((t) => t.name), ['Elemental', 'Enhancement', 'Restoration']);
  const tidal = tree.tabs[2].nodes.find((n) => n.slug === 'tidal-focus');
  assert.equal(tidal.maxRanks, 5);
  const ok = E.talentBuild('7...05');
  assert.equal(ok.class, 'shaman');
  assert.equal(ok.spent, 5);
  assert.deepEqual(ok.errors, []);
  assert.ok(E.talentBuild('7...05', { level: 9 }).errors.length > 0);
  assert.throws(() => E.talentBuild('nonsense'));
});

test('items, sets and enchants', () => {
  const all = E.items();
  assert.ok(all.length > 50);
  const weapon = all.find((i) => i.weapon);
  assert.equal(E.item(weapon.id), weapon);
  assert.equal(E.item(weapon.slug), weapon);
  assert.ok(weapon.weapon.max >= weapon.weapon.min);
  const inSet = all.find((i) => i.set);
  const set = E.itemSet(inSet.set);
  assert.ok(set.items.includes(inSet.id));
  assert.deepEqual(E.itemSet(set.slug), set);
  assert.ok(E.items({ group: weapon.group }).includes(weapon));
  assert.equal(E.enchant(1643).name, 'Sharpened +8');
  assert.equal(E.item(1), null);
});

test('characters: sheet, presets, validation', () => {
  const naked = E.sheet({ class: 'shaman', race: 'troll' });
  assert.equal(naked.weaponSkill, 300);
  assert.ok(naked.health > 1000 && naked.mana > 1000);
  const healer = E.presets('shaman').find((p) => p.role === 'Healer' && p.level === 60);
  const s = E.sheet(healer.character);
  assert.ok(s.healing > naked.healing);
  assert.deepEqual(E.validate(healer.character), []);
  // Cruelty and Conviction need a weapon: a preset says what kind it wears.
  const fury = E.presets('warrior').find((p) => p.role === 'Melee' && p.level === 60).character;
  assert.ok(fury.worn.length > 0);
  assert.ok(E.sheet(fury).meleeCrit > E.sheet({ ...fury, worn: [] }).meleeCrit + 0.03);
  assert.equal(E.sheet({ class: 'warrior', race: 'human', worn: ['shield'] }).shield, true);
  assert.throws(() => E.sheet({ class: 'warrior', race: 'human', worn: ['spoon'] }), /unknown weapon kind/);
  const more = E.sheet({ ...healer.character, extra: { ...healer.character.extra, intellect: (healer.character.extra.intellect ?? 0) + 10 } });
  assert.ok(more.mana > s.mana);
  const defense = E.sheet({ class: 'warrior', race: 'human', skills: { 95: 250 } });
  assert.equal(defense.defense, 250);
  assert.throws(() => E.sheet({ class: 'jedi', race: 'troll' }), /everforge: unknown class/);
  assert.throws(() => E.sheet({ class: 'shaman', race: 'troll', gear: { nose: 1 } }), /unknown slot/);
  assert.ok(E.validate({ class: 'shaman', race: 'troll', level: 5, talents: '7...05' }).length > 0);
});

test('tooltips: with inputs, for a character, as formulas', () => {
  const id = E.ability('healing-wave', { class: 'shaman' }).ranks.at(-1).spell;
  const bare = E.tooltip(id);
  assert.equal(bare.ok, true);
  assert.match(bare.text, /^Heals a friendly target for \d+ to \d+\.$/);
  const healer = E.presets('shaman').find((p) => p.role === 'Healer' && p.level === 60).character;
  const theirs = E.tooltip(id, { character: healer });
  assert.notEqual(theirs.text, bare.text);
  assert.match(E.formula(id), /spell power × 0\.857/);
  assert.equal(E.tooltip(-1), null);
});

test('cooldowns: the spell\'s own or its category\'s, whichever is longer', () => {
  const ms = (id) => E.spell(id).cooldownMs;
  assert.equal(ms(1856), 300_000); // Vanish: category only
  assert.deepEqual([8042, 8050, 8056].map(ms), [6000, 6000, 6000]); // the Shocks share one
  assert.equal(ms(871), 900_000); // Shield Wall: its own
  assert.equal(ms(14251), 6000); // Riposte: 6 s of its own, 1 s on its category
  assert.equal(ms(133), 0);
});

test('tooltips: values the caller passes', () => {
  assert.deepEqual(E.tooltip(556).missing.map((m) => m.name), ['$z']);
  assert.match(E.tooltip(556, { home: 'Orgrimmar' }).text, /back to Orgrimmar\./);
  assert.match(E.tooltip(1322605, { baseMana: 1244 }).text, /convert 684 Mana into 40 Energy/);
  assert.deepEqual(E.tooltip(1316709).missing.map((m) => m.name), ['$mcrit']);
  assert.match(E.tooltip(1316709, { attackPower: 1000, overrides: { mcrit: 20 } }).text, /12% stored, 369 damage cap/);
  // A sheet knows base mana, crit and stance; a weapon speed can stand in for a weapon.
  assert.match(E.tooltip(1322605, { character: { class: 'druid', race: 'tauren' } }).text, /convert 684 Mana/);
  const rogue = { class: 'rogue', race: 'human' };
  assert.ok(E.tooltip(1316709, { character: rogue }).ok);
  assert.notEqual(E.tooltip(1316709, { character: rogue, overrides: { mcrit: 50 } }).text, E.tooltip(1316709, { character: rogue }).text);
  const warrior = { class: 'warrior', race: 'human' };
  assert.notEqual(E.tooltip(6572, { character: { ...warrior, form: 18 } }).text, E.tooltip(6572, { character: warrior }).text);
});

test('server facts with their evidence', () => {
  const [swipe] = E.corrections(779);
  assert.equal(swipe.spell, 779);
  assert.equal(swipe.rule, 'attack_power_coefficient');
  assert.deepEqual(swipe.params, { effect: 0, coefficient: 0.03 });
  assert.deepEqual(swipe.values, []);
  assert.equal(swipe.provenance.kind, 'official');
  assert.match(swipe.provenance.url, /^https:\/\/us\.forums\.blizzard\.com\//);
  assert.equal(swipe.provenance.date, '2026-10-01');
  assert.ok(swipe.note);
  // A measurement's address is cut out of its note.
  const measured = E.corrections(3627)[0].provenance;
  assert.equal(measured.kind, 'measured');
  assert.match(measured.url, /EV-0274-restoration-druid-heals\.md$/);
  assert.match(measured.detail, /first tick 3\.00 s/);
  // A plain number has values and no parameters.
  const all = E.searchSpells('').flatMap((s) => E.corrections(s.id));
  const chance = all.find((c) => c.rule === 'proc_chance');
  assert.ok(chance.values.length > 0 && chance.params === null);
  assert.ok(all.every((c) => c.values.length > 0 || c.params));
  assert.deepEqual(E.corrections(-1), []);
});

test('rules: the measured formulas', () => {
  const R = E.rules, near = (a, b, d = 1e-3) => assert.ok(Math.abs(a - b) < d, `${a} is not ${b}`);
  near(R.armorReduction({ armor: 1208, attackerLevel: 20 }), 0.3652); // read off a level 20 Warrior's sheet
  near(R.armorReduction({ armor: R.armorFor({ reduction: 0.5 }) }), 0.5);
  near(R.resistance({ resistance: 499 }).average, 0.5);
  near(R.resistance({ resistance: 200 }).partials.reduce((s, x) => s + x, 0), 1);
  near(R.spiritMana({ spirit: 50 }), 62.5);
  near(R.spiritMana({ spirit: 150 }), 125);
  near(R.rageFromHit({ speed: 2.6 }), 8.996);
  near(R.rageFromHit({ speed: 3.3, twoHand: true, crit: true }), 29.7);
  const taken = R.rageFromDamage({ damage: 500 });
  near(R.rageFromDamage({ damage: 500, attackerUsesRage: false }), taken / 2);
  assert.equal(R.threat.perEnergy, 0.5);
  near(R.downrank({ maxLevel: 38 }), 0.5);
  assert.equal(R.downrank({ maxLevel: 6, healing: false }), 1);
  const t = R.meleeTable({ defenderLevel: 63, crit: 0.3 });
  near(t.miss, 0.08);
  near(t.glancing, 0.4);
  near(t.miss + t.dodge + t.parry + t.glancing + t.block + t.crit + t.hit, 1);
  near(t.crit, 0.27);
  near(R.meleeTable({ defenderLevel: 62, crit: 0.3, auraCrit: 0.2 }).crit, 0.28);
  near(R.meleeTable({ defenderLevel: 63, crit: 0.3, auraCrit: 0.2 }).crit, 0.252);
  near(R.spellHit({ defenderLevel: 63 }), 0.83);
  assert.equal(R.attributes({ class: 'warrior' }).manaPerIntellect, 0);
  assert.equal(R.sources.armor.kind, 'measured');
  assert.equal(R.sources.attackTable.kind, 'estimate');
  assert.equal(R.sources.critCurves.kind, 'client');
  assert.equal(R.sources.dodgeCurve.kind, 'measured');
  assert.equal(R.sources.dodgeCurve.date, '2026-12-13');
  assert.equal(R.sources.dodgeCurveBelow10.kind, 'assumption');
  assert.throws(() => R.rageFromDamage({ damage: 1, kind: 'x' }));
});

test('talents: a requirement never sits in a later row', () => {
  for (const c of E.classes())
    for (const { nodes } of E.talentTree(c.slug).tabs)
      for (const n of nodes)
        for (const q of n.requires) assert.ok(nodes.find((x) => x.id === q.node).row <= n.row, n.name);
});

test('CommonJS build matches ESM', () => {
  const C = createRequire(import.meta.url)('../../dist/everforge.cjs');
  assert.deepEqual(C.classes(), E.classes());
  assert.deepEqual(C.sheet({ class: 'mage', race: 'gnome' }), E.sheet({ class: 'mage', race: 'gnome' }));
});
