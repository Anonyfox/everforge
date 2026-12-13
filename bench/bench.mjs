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
// The same reference character as bench.ml: the level 60 Shaman healer preset.
const healer = E.presets('shaman').find((p) => p.role === 'Healer' && p.level === 60).character;
const workloads = [
  ['sheet.of_character', () => E.sheet(healer), 200],
  ['class.find', () => E.classById(11)],
  ['race.by_slug', () => E.race('windshaper-skyborne')],
  ['spell.find', () => E.spell(25292)],
  ['rng.float x1000', () => { const r = E.rng(1); for (let i = 0; i < 1000; i++) r.float(); }],
];
const t0 = performance.now();
await import('../dist/everforge.js?cold');
console.log(`${'cold import'.padEnd(24)} ${(performance.now() - t0).toFixed(2).padStart(10)} ms`);
for (const [name, f, runs = 10_000] of workloads) console.log(`${name.padEnd(24)} ${time(runs, f).toFixed(1).padStart(10)} ns`);
// Cost per tooltip over the self-test vector's 2,227 renders, as in bench.ml.
const n = E._tooltipVector().length;
console.log(`${'tooltip.render'.padEnd(24)} ${(time(1, () => E._tooltipVector()) / n).toFixed(1).padStart(10)} ns`);
