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
  assert.equal(E.klass('nope'), null);
});

test('icons link to the originals', () => {
  const icon = E.klass('druid').icon;
  assert.equal(icon.url, 'https://render.worldofwarcraft.com/classic-us/icons/56/classicon_druid.jpg');
  assert.equal(icon.asset, 'icons/classicon_druid.webp');
  assert.equal(E.iconUrl(icon, { size: 'medium', cdn: 'wowhead' }), 'https://wow.zamimg.com/images/wow/icons/medium/classicon_druid.jpg');
  assert.equal(E.iconUrl(icon, { base: '/static/icons/' }), '/static/icons/classicon_druid.webp');
});

test('CommonJS build matches ESM', () => {
  const C = createRequire(import.meta.url)('../../dist/everforge.cjs');
  assert.deepEqual(C.classes(), E.classes());
});
