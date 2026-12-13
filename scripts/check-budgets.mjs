#!/usr/bin/env node
// The performance gate (PLAN.md, Performance budgets): the gzipped bundle, the cold import and
// every workload of bench/bench.ml and bench/bench.mjs against budgets.json. Fails on any breach.
// Budgets for workloads the bench does not run yet (later rungs) are listed as pending.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { gzipSync } from 'node:zlib';

const budgets = JSON.parse(readFileSync('budgets.json', 'utf8'));
const errors = [];
const lines = [];
const parse = (out) => {
  const m = new Map();
  for (const l of out.split('\n')) {
    const r = /^(\S(?:.*\S)?)\s+([\d.]+) (ns|ms)$/.exec(l.trim());
    if (r) m.set(r[1], { value: +r[2], unit: r[3] });
  }
  return m;
};

for (const [file, limit] of Object.entries(budgets.bundleGzipBytes)) {
  const size = gzipSync(readFileSync(file), { level: 9 }).length;
  lines.push(`${file.padEnd(28)} ${String(size).padStart(10)} B gz   (budget ${limit})`);
  if (size > limit) errors.push(`${file}: ${size} B gzipped, budget ${limit}`);
}

const native = parse(execFileSync('dune', ['exec', '--no-print-directory', '-j', '4', 'bench/bench.exe'], { encoding: 'utf8' }));
const node = parse(execFileSync('node', ['bench/bench.mjs'], { encoding: 'utf8' }));

// Cold import: the median of five fresh processes (one sample swings with machine load).
const colds = Array.from({ length: 5 }, () =>
  +execFileSync('node', ['-e', "const t=performance.now();await import('./dist/everforge.js');console.log(performance.now()-t)", '--input-type=module'], { encoding: 'utf8' }).trim(),
).sort((a, b) => a - b);
const cold = { value: colds[2] };
{
  lines.push(`${'node cold import'.padEnd(28)} ${cold.value.toFixed(2).padStart(10)} ms   (budget ${budgets.coldImportMs})`);
  if (cold.value > budgets.coldImportMs) errors.push(`cold import ${cold.value} ms, budget ${budgets.coldImportMs}`);
}
const pending = [];
for (const [side, measured, limits] of [['native', native, budgets.nativeNs], ['node', node, budgets.nodeNs]]) {
  for (const [name, limit] of Object.entries(limits)) {
    const m = measured.get(name);
    if (!m) { pending.push(`${side} ${name}`); continue; }
    lines.push(`${`${side} ${name}`.padEnd(28)} ${m.value.toFixed(1).padStart(10)} ns   (budget ${limit})`);
    if (m.value > limit) errors.push(`${side} ${name}: ${m.value} ns, budget ${limit}`);
  }
  for (const name of measured.keys())
    if (name !== 'cold import' && !(name in limits)) errors.push(`${side} ${name}: benchmarked without a budget`);
}
console.log(lines.join('\n'));
if (pending.length) console.log(`pending (not benchmarked yet): ${pending.join(', ')}`);
if (errors.length) { console.error(errors.map((e) => `BUDGET ${e}`).join('\n')); process.exit(1); }
