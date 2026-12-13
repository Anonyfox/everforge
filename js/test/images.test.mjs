// Images: every path the API hands out has its file in assets/, URLs follow the documented rules,
// the Node helpers find the files, and the package's exports resolve them by name.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { test } from 'node:test';
import * as E from '../../dist/everforge.js';
import { assetFile, assetsDir } from '../../dist/node.js';

const pkg = JSON.parse(readFileSync(new URL('../../package.json', import.meta.url)));

test('every image and icon the API returns exists', () => {
  const seen = [];
  const add = (x) => x && x.path && seen.push(x);
  for (const c of E.classes()) add(c.icon), add(c.portrait);
  for (const r of E.races()) add(r.portraits.male), add(r.portraits.female);
  for (const f of E.factions()) add(f.emblem);
  for (const r of E.roles()) add(r.image);
  for (const s of E.schools()) add(s.image), add(s.resistance);
  for (const c of E.classes())
    for (const t of E.talentTree(c.slug).tabs) {
      add(t.icon), add(t.background);
      for (const n of t.nodes) add(n.icon);
    }
  for (const a of E.abilities()) add(a.icon);
  for (const i of E.items()) add(i.icon);
  const missing = seen.filter((x) => !existsSync(assetFile(x)));
  assert.deepEqual(missing.map((x) => x.path), []);
  assert.ok(seen.length > 1500);
  assert.equal(E.classes().filter((c) => c.portrait).length, 9);
  assert.equal(E.races().filter((r) => r.portraits.male && r.portraits.female).length, 10);
  assert.equal(E.talentTree('mage').tabs.filter((t) => t.background && t.icon).length, 3);
  assert.deepEqual(E.roles().map((r) => r.slug), ['tank', 'healer', 'damage']);
  assert.equal(E.schools().length, 6);
});

test('assetUrl: jsDelivr for this exact version by default, or your own base', () => {
  const tank = E.roles()[0].image;
  assert.equal(E.version, pkg.version);
  assert.equal(E.assetBase, `https://cdn.jsdelivr.net/npm/everforge@${pkg.version}/assets/`);
  assert.equal(E.assetUrl(tank), `${E.assetBase}roles/tank.webp`);
  assert.equal(E.assetUrl(tank, { base: '/everforge/' }), '/everforge/roles/tank.webp');
  assert.equal(E.assetUrl(tank, { base: 'https://cdn.example.com/wow' }), 'https://cdn.example.com/wow/roles/tank.webp');
  assert.equal(E.assetUrl({ path: null }), null);
  assert.equal(E.assetUrl(null), null);
});

test('everforge/node finds the files, ESM and CommonJS', () => {
  const C = createRequire(import.meta.url)('../../dist/node.cjs');
  assert.equal(C.assetsDir, assetsDir);
  assert.ok(existsSync(`${assetsDir}/manifest.json`));
  assert.ok(existsSync(assetFile(E.talentTree('druid').tabs[0].background)));
  assert.equal(assetFile({ path: null }), null);
});

test('the package exports resolve by name', () => {
  // Self-reference: this repository is the package.
  const r = (s) => import.meta.resolve(s);
  assert.ok(r('everforge').endsWith('/dist/everforge.js'));
  assert.ok(r('everforge/node').endsWith('/dist/node.js'));
  assert.ok(r('everforge/assets/roles/tank.webp').endsWith('/assets/roles/tank.webp'));
  const req = createRequire(import.meta.url);
  assert.ok(req.resolve('everforge').endsWith('/dist/everforge.cjs'));
  assert.ok(req.resolve('everforge/node').endsWith('/dist/node.cjs'));
});
