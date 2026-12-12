import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { rngFloats, rngWords } from '../../dist/everforge.js';

const fixture = JSON.parse(readFileSync(new URL('../../test/fixtures/rng.json', import.meta.url)));

test('RNG stream is identical to native OCaml', () => {
  for (const [seed, words] of Object.entries(fixture)) {
    assert.deepEqual(rngWords(Number(seed), words.length), words, `seed ${seed}`);
  }
});

test('RNG floats are in [0, 1)', () => {
  const xs = rngFloats(7, 10000);
  assert.ok(xs.every((x) => x >= 0 && x < 1));
});
