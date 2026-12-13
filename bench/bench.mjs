// JS benchmarks over dist/everforge.js: the same workloads as bench/bench.ml, so native and JS
// costs can be compared line by line.
import * as E from '../dist/everforge.js';

const time = (runs, f) => {
  const samples = [];
  for (let s = 0; s < 15; s++) {
    const t0 = process.hrtime.bigint();
    for (let i = 0; i < runs; i++) f();
    samples.push(Number(process.hrtime.bigint() - t0) / runs);
  }
  return samples.sort((a, b) => a - b)[7];
};
const workloads = [
  ['class.find', () => E.classById(11)],
  ['race.by_slug', () => E.race('windshaper-skyborne')],
  ['spell.find', () => E.spell(25292)],
  ['rng.float x1000', () => E.rngFloats(1, 1000)],
];
const t0 = performance.now();
await import('../dist/everforge.js?cold');
console.log(`${'cold import'.padEnd(24)} ${(performance.now() - t0).toFixed(2).padStart(10)} ms`);
for (const [name, f] of workloads) console.log(`${name.padEnd(24)} ${time(10_000, f).toFixed(1).padStart(10)} ns`);
// Cost per tooltip over the self-test vector's 2,227 renders, as in bench.ml.
const n = E._tooltipVector().length;
console.log(`${'tooltip.render'.padEnd(24)} ${(time(1, () => E._tooltipVector()) / n).toFixed(1).padStart(10)} ns`);
