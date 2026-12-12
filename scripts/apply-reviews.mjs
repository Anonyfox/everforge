#!/usr/bin/env node
// Turns accepted review verdicts (curation/review/<class>.tsv) into availability rows
// (curation/availability.tsv), so the evidence lives in the data, not only in review files:
//   - `missing` or `family` rows with verdict removed-or-moved, for spells the client still has:
//     status `removed` (a deleted spell needs no row; it is simply gone);
//   - `family` rows whose action names the ranks that ship ("ranks: a,b,c"): every other rank of
//     that everforge family becomes `quarantined` (no learning path shown in Forever).
// Rows it writes carry the source "review <class>.tsv" and are replaced on every run. Prints
// what it would write with --dry-run.
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';

const dry = process.argv.includes('--dry-run');
const families = execFileSync('dune', ['exec', '--no-print-directory', 'tools/dump.exe', '--', 'abilities'], { encoding: 'utf8', maxBuffer: 1 << 28 })
  .trim().split('\n').map((l) => JSON.parse(l));
const spells = new Set(execFileSync('dune', ['exec', '--no-print-directory', 'tools/dump.exe', '--', 'spells'], { encoding: 'utf8', maxBuffer: 1 << 30 })
  .trim().split('\n').map((l) => JSON.parse(l).id));
const familyOf = new Map();
for (const f of families) for (const r of f.ranks) familyOf.set(r.spell, f);

const out = [];
for (const file of readdirSync('curation/review').filter((f) => /^[a-z]+\.tsv$/.test(f))) {
  const [header, ...lines] = readFileSync(`curation/review/${file}`, 'utf8').trim().split('\n');
  const cols = header.split('\t');
  for (const line of lines) {
    const r = Object.fromEntries(line.split('\t').map((v, i) => [cols[i], v]));
    const evidence = (r.evidence ?? '').replace(/\s+/g, ' ').slice(0, 400);
    if (r.verdict === 'removed-or-moved' && (r.field === 'missing' || r.field === 'family')) {
      for (const s of (r.spell ?? '').split(/[,; ]+/).map(Number).filter(Boolean))
        if (spells.has(s)) out.push([s, 'removed', '2026-12-12', `review ${file}`, `${r.slug}: ${evidence}`]);
    }
    const m = /ranks:\s*([\d,\s]+)/.exec(r.action ?? '');
    if (r.field === 'family' && m) {
      const keep = new Set(m[1].split(',').map((x) => Number(x.trim())).filter(Boolean));
      const fam = [...keep].map((s) => familyOf.get(s)).find(Boolean);
      if (!fam) continue;
      for (const rank of fam.ranks)
        if (!keep.has(rank.spell)) out.push([rank.spell, 'quarantined', '2026-12-12', `review ${file}`, `${fam.path} rank ${rank.number}: not among the ranks shown learnable (${[...keep].join(',')}). ${evidence}`]);
    }
  }
}
const seen = new Set();
const rows = out.filter(([s]) => (seen.has(s) ? false : (seen.add(s), true)));
if (dry) { for (const r of rows) console.log(r.slice(0, 4).join('\t'), '|', r[4].slice(0, 120)); process.exit(0); }
const path = 'curation/availability.tsv';
const [head, ...existing] = readFileSync(path, 'utf8').trim().split('\n');
const kept = existing.filter((l) => !l.split('\t')[3]?.startsWith('review '));
const owned = new Set(kept.map((l) => Number(l.split('\t')[0])));
const add = rows.filter(([s]) => !owned.has(s)).map((r) => r.join('\t').replace(/\n/g, ' '));
writeFileSync(path, [head, ...kept, ...add].join('\n') + '\n');
console.log(`availability rows from reviews: ${add.length}`);
