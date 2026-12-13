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

test('icons link to the originals', () => {
  const icon = E.klass('druid').icon;
  assert.equal(icon.url, 'https://render.worldofwarcraft.com/classic-us/icons/56/classicon_druid.jpg');
  assert.equal(icon.asset, 'icons/classicon_druid.webp');
  assert.equal(E.iconUrl(icon, { size: 'medium', cdn: 'wowhead' }), 'https://wow.zamimg.com/images/wow/icons/medium/classicon_druid.jpg');
  assert.equal(E.iconUrl(icon, { base: '/static/icons/' }), '/static/icons/classicon_druid.webp');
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

test('CommonJS build matches ESM', () => {
  const C = createRequire(import.meta.url)('../../dist/everforge.cjs');
  assert.deepEqual(C.classes(), E.classes());
  assert.deepEqual(C.sheet({ class: 'mage', race: 'gnome' }), E.sheet({ class: 'mage', race: 'gnome' }));
});
