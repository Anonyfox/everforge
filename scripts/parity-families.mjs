#!/usr/bin/env node
// Compares the Rust core's ability families (test/fixtures/rust/abilities.jsonl) with everforge's
// generated families: same spells, same rank numbers, same learn levels, and the slug mapping.
// Writes test/fixtures/rust/parity-families.json.
import { readFileSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';

const rust = gunzipSync(readFileSync('test/fixtures/rust/abilities.jsonl.gz')).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
const ours = execFileSync('dune', ['exec', '--no-print-directory', 'tools/dump.exe', '--', 'abilities'], { encoding: 'utf8', maxBuffer: 1 << 28 })
  .trim().split('\n').map((l) => JSON.parse(l));
const spellFamily = new Map();
for (const f of ours) for (const r of f.ranks) spellFamily.set(r.spell, f);

// Rust families: by slug plus owner (Rust reuses a slug for the bear and cat Swipe).
const fams = new Map();
for (const r of rust) {
  const k = `${r.slug}|${r.owner}`;
  if (!fams.has(k)) fams.set(k, { slug: r.slug, owner: r.owner, ranks: [] });
  fams.get(k).ranks.push(r);
}

const result = { exact: [], slug_differs: [], ranks_differ: [], levels_differ: [], split: [], missing: [] };
for (const f of fams.values()) {
  const targets = new Set(f.ranks.map((r) => spellFamily.get(r.spell)).filter(Boolean));
  if (targets.size === 0) { result.missing.push({ slug: f.slug, spells: f.ranks.map((r) => r.spell) }); continue; }
  if (targets.size > 1) { result.split.push({ slug: f.slug, into: [...targets].map((t) => t.slug) }); continue; }
  const o = [...targets][0];
  const rs = f.ranks.map((r) => `${r.rank}:${r.spell}`).join(' ');
  const os = o.ranks.map((r) => `${r.number}:${r.spell}`).join(' ');
  const issues = [];
  if (rs !== os) result.ranks_differ.push({ slug: f.slug, everforge: o.slug, rust: rs, ours: os });
  else {
    // Rust's unlock level includes talent row gates; everforge's Ability.unlock_level too.
    const lv = f.ranks.map((r) => Math.max(1, r.unlock_level)).join(',');
    const olv = o.ranks.map((r) => r.unlock).join(',');
    if (lv !== olv) result.levels_differ.push({ slug: f.slug, rust: lv, ours: olv, spells: f.ranks.map((r) => r.spell).join(',') });
    else if (f.slug !== o.slug) result.slug_differs.push({ rust: f.slug, ours: o.slug, path: o.path });
    else result.exact.push(f.slug);
  }
}
console.log(`rust families: ${fams.size}; everforge families: ${ours.length}`);
console.log(Object.fromEntries(Object.entries(result).map(([k, v]) => [k, v.length])));
writeFileSync('test/fixtures/rust/parity-families.json', JSON.stringify(result, null, 1));
