import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { rng } from '../../dist/everforge.js';

const fixture = JSON.parse(readFileSync(new URL('../../test/fixtures/rng.json', import.meta.url)));

test('rng streams are identical to native OCaml', () => {
  for (const [seed, words] of Object.entries(fixture)) {
    const r = rng(Number(seed));
    assert.deepEqual(words.map(() => r.bits32()), words, `seed ${seed}`);
  }
});

test('rng floats are in [0, 1), ranges and chances behave', () => {
  const r = rng(7);
  const xs = Array.from({ length: 10000 }, () => r.float());
  assert.ok(xs.every((x) => x >= 0 && x < 1));
  const mean = xs.reduce((a, b) => a + b) / xs.length;
  assert.ok(Math.abs(mean - 0.5) < 0.02);
  const y = r.range(10, 20);
  assert.ok(y >= 10 && y < 20);
  assert.equal(r.chance(0), false);
  assert.equal(r.chance(1), true);
});
