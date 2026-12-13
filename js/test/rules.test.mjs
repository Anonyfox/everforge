import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import * as E from '../../dist/everforge.js';

test('every formula gives the native result, bit for bit', () => {
  const native = JSON.parse(readFileSync(new URL('../../test/fixtures/rules.json', import.meta.url), 'utf8'));
  const js = Array.from(E._rulesVector());
  assert.equal(js.length, native.length);
  const off = [];
  for (let i = 0; i < js.length; i++) if (!Object.is(js[i], native[i]) && !(js[i] === native[i])) off.push([i, native[i], js[i]]);
  assert.deepEqual(off.slice(0, 10), []);
});

test('every tooltip renders as in the native build', () => {
  const native = JSON.parse(readFileSync(new URL('../../test/fixtures/tooltips-native.json', import.meta.url), 'utf8'));
  const js = Array.from(E._tooltipVector());
  assert.equal(js.length, native.length);
  const off = [];
  for (let i = 0; i < js.length; i++) if (js[i] !== native[i]) off.push([i, native[i], js[i]]);
  assert.deepEqual(off.slice(0, 5), []);
});

test('every reference preset sheet equals the native one, bit for bit', () => {
  const native = JSON.parse(readFileSync(new URL('../../test/fixtures/sheets-native.json', import.meta.url), 'utf8'));
  const js = Array.from(E._sheetVector());
  assert.equal(js.length, native.length);
  const off = [];
  for (let i = 0; i < js.length; i++) if (!Object.is(js[i], native[i]) && !(js[i] === native[i])) off.push([i, native[i], js[i]]);
  assert.deepEqual(off.slice(0, 10), []);
});
