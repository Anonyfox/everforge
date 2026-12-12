#!/usr/bin/env node
// Extracts the Rust core's proc records (anonyfox.com data/forever, every `Proc { ... }` that
// names its client options) into test/fixtures/rust/procs.jsonl for the rung 4.3 exam: the
// spell that owns the SpellAuraOptions row, the proc masks, charges and the chance model.
// Run by hand: node scripts/extract-rust-procs.mjs ~/projects/QuantumPylonLabs/anonyfox.com/data/forever
import { readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';
import { gunzipSync } from 'node:zlib';

const root = process.argv[2];
if (!root) throw new Error('usage: extract-rust-procs.mjs <data/forever>');
const files = [];
const walk = (d) => { for (const f of readdirSync(d)) { const p = join(d, f); statSync(p).isDirectory() ? walk(p) : p.endsWith('.rs') && files.push(p); } };
walk(join(root, 'src'));

// SpellAuraOptions.ID -> SpellID, from this build and every reference build (the Rust files name
// older builds' rows).
const owner = new Map();
const builds = ['inputs/wowf-1.60.1.71346', ...readdirSync('.cache/reference').map((b) => `.cache/reference/${b}`)];
for (const b of builds) {
  let csv;
  try { csv = gunzipSync(readFileSync(join(b, 'SpellAuraOptions.csv.gz'))).toString(); } catch { continue; }
  const [head, ...rows] = csv.trim().split('\n');
  const cols = head.split(',');
  const id = cols.indexOf('ID'), sp = cols.indexOf('SpellID');
  for (const r of rows) { const c = r.split(','); if (!owner.has(+c[id])) owner.set(+c[id], +c[sp]); }
}

const out = [];
for (const f of files) {
  const src = readFileSync(f, 'utf8');
  for (const m of src.matchAll(/\bProc \{/g)) {
    // The block up to its matching brace.
    let depth = 0, i = m.index + m[0].length - 1, end = -1;
    for (; i < src.length; i++) { if (src[i] === '{') depth++; else if (src[i] === '}' && --depth === 0) { end = i; break; } }
    const block = src.slice(m.index, end + 1);
    const opts = /ProcClientOptions \{\s*source_id: (\d+),\s*mask_0: (\d+),\s*mask_1: (\d+)/.exec(block);
    if (!opts) continue;
    const charges = /charges: (None|Some\((\d+)\))/.exec(block);
    const chance = /chance: ProcChance::(\w+)(?:\((\d+)\)|\s*\{([^}]*)\})/.exec(block);
    const chanceValues = chance && chance[3] ? (/(?:values: &\[([\d, ]*)\]|client_percent: (\d+)|chance_per_point: (\d+))/.exec(chance[3]) ?? []) : [];
    out.push({
      file: relative(root, f),
      aura_options: +opts[1],
      spell: owner.get(+opts[1]) ?? null,
      mask: [+opts[2], +opts[3]],
      charges: charges && charges[2] ? +charges[2] : 0,
      chance: chance ? chance[1] : null,
      percent: chance && chance[2] ? +chance[2] : chanceValues[2] ? +chanceValues[2] : null,
      by_rank: chanceValues[1] ? chanceValues[1].split(',').map((x) => +x.trim()).filter((x) => !Number.isNaN(x)) : null,
    });
  }
}
writeFileSync('test/fixtures/rust/procs.jsonl', out.map((o) => JSON.stringify(o)).join('\n') + '\n');
console.log(`${out.length} procs, ${out.filter((o) => o.spell === null).length} without an owning spell`);
