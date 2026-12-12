#!/usr/bin/env node
// Compares the Rust core's talents (test/fixtures/rust/talents.jsonl.gz) with everforge's trait
// nodes, by TraitNode ID: tab, position, ranks, entry, definition, spell, prerequisites and slug.
// Writes test/fixtures/rust/parity-talents.json.
import { readFileSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';

const rust = gunzipSync(readFileSync('test/fixtures/rust/talents.jsonl.gz')).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
const ours = new Map(execFileSync('dune', ['exec', '--no-print-directory', 'tools/dump.exe', '--', 'talents'], { encoding: 'utf8', maxBuffer: 1 << 28 })
  .trim().split('\n').map((l) => { const n = JSON.parse(l); return [n.node, n]; }));
const lineName = (p) => p.split('/')[1].replace(/-/g, '');
const diffs = [];
let exact = 0;
const seen = new Set();
for (const r of rust) {
  const o = ours.get(r.node);
  seen.add(r.node);
  if (!o) { diffs.push({ node: r.node, slug: r.slug, field: 'missing' }); continue; }
  const d = [];
  const spec = r.spec.toLowerCase();
  if (!spec.endsWith(lineName(o.path))) d.push(['tab', r.spec, o.path]);
  for (const f of ['row', 'column', 'max_ranks', 'entry', 'definition', 'spell', 'x', 'y']) if (r[f] !== o[f]) d.push([f, r[f], o[f]]);
  const rp = JSON.stringify(r.prerequisites.map((p) => [p[0], p[1]]).sort());
  const op = JSON.stringify(o.prerequisites.map((p) => [p[0], p[1]]).sort());
  if (rp !== op) d.push(['prerequisites', rp, op]);
  if (r.slug !== o.slug) d.push(['slug', r.slug, o.slug]);
  if (d.length === 0) exact++;
  for (const [field, rv, ov] of d) diffs.push({ node: r.node, slug: r.slug, name: r.name, field, rust: rv, everforge: ov });
}
const added = [...ours.values()].filter((o) => !seen.has(o.node)).map((o) => ({ node: o.node, path: o.path, name: o.name }));
const byField = {};
for (const d of diffs) byField[d.field] = (byField[d.field] ?? 0) + 1;
console.log(`rust talents: ${rust.length}; everforge: ${ours.size}; identical: ${exact}; new in everforge: ${added.length}`);
console.log(byField);
writeFileSync('test/fixtures/rust/parity-talents.json', JSON.stringify({ exact, diffs, added }, null, 1));
