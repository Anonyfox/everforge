#!/usr/bin/env node
// Rung 4.5 input: every fact in the Rust core (anonyfox.com data/forever) that names a source
// outside the client (MechanicSource::HistoricalEstimate, CommunityExtraction,
// OfficialPatchNotes), except talent rank values (TalentModifierValue), which everforge reads from
// the client's TraitDefinitionEffectPoints curves and checks against Forever's tooltips. Talent
// rank values whose client effect this build dropped are kept. One JSON line per fact, with the
// enclosing Rust record, into curation/review/corrections/<class>.input.jsonl.
//   node scripts/extract-rust-corrections.mjs ~/projects/QuantumPylonLabs/anonyfox.com/data/forever
import { mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';

const root = process.argv[2];
if (!root) throw new Error('usage: extract-rust-corrections.mjs <data/forever>');
const gone = new Set([1340809, 1214147, 1239748, 1341131, 1341132, 1349371, 1083991, 1214195, 1340456, 1358554]);
const files = [];
const walk = (d) => { for (const f of readdirSync(d)) { const p = join(d, f); statSync(p).isDirectory() ? walk(p) : p.endsWith('.rs') && files.push(p); } };
walk(join(root, 'src'));

// The block opened by the `{` at index i, and the name written before it.
const blockAt = (src, i) => {
  let depth = 0, end = i;
  for (; end < src.length; end++) { if (src[end] === '{') depth++; else if (src[end] === '}' && --depth === 0) break; }
  const name = (/([\w:]+)\s*$/.exec(src.slice(Math.max(0, i - 80), i).trimEnd()) ?? [])[1] ?? '?';
  return { start: i, end, name };
};
// Enclosing blocks of position p, innermost first.
const enclosing = (src, p) => {
  const out = []; let depth = 0;
  for (let i = p; i >= 0; i--) {
    if (src[i] === '}') depth++;
    else if (src[i] === '{') { if (depth === 0) out.push(blockAt(src, i)); else depth--; }
  }
  return out;
};
const classOf = (rel) => {
  const m = /src\/(?:abilities|talents)\/(\w+)\//.exec(rel);
  if (m) return m[1];
  if (/racial/.test(rel)) return 'racial';
  if (/shaman/.test(rel)) return 'shaman';
  return 'general';
};
const byClass = {};
let kept = 0, skipped = 0, tests = 0;
for (const f of files) {
  const src = readFileSync(f, 'utf8');
  const rel = relative(root, f);
  for (const m of src.matchAll(/MechanicSource::(HistoricalEstimate|CommunityExtraction|OfficialPatchNotes)\b(\s*\(\s*"([^"]*)"\s*\))?/g)) {
    const blocks = enclosing(src, m.index);
    // Unit tests that name a source are assertions, not facts.
    if (blocks.some((b) => b.name === 'tests')) { tests++; continue; }
    const tm = blocks.find((b) => b.name === 'TalentModifier');
    if (tm) {
      const eff = /source_effect_id: (\d+)/.exec(src.slice(tm.start, tm.end));
      if (!eff || !gone.has(+eff[1])) { skipped++; continue; }
    }
    const record = blocks.find((b) => ['SupplementalMechanic', 'Proc', 'TalentModifier', 'Talent', 'Ability'].includes(b.name)) ?? blocks[Math.min(1, blocks.length - 1)];
    const text = record ? src.slice(Math.max(0, record.start - 60), record.end + 1) : src.slice(Math.max(0, m.index - 600), m.index + 600);
    const line = src.slice(0, m.index).split('\n').length;
    const cls = classOf(rel);
    (byClass[cls] ??= []).push({
      id: `${rel}:${line}`,
      file: rel,
      line,
      source: m[1],
      citation: m[3] ?? null,
      record: record ? record.name : null,
      rust: text.length > 4000 ? text.slice(0, 4000) + '\n/* truncated */' : text,
    });
    kept++;
  }
}
mkdirSync('curation/review/corrections', { recursive: true });
for (const [c, items] of Object.entries(byClass)) {
  writeFileSync(`curation/review/corrections/${c}.input.jsonl`, items.map((x) => JSON.stringify(x)).join('\n') + '\n');
}
console.log(`kept ${kept}, skipped ${skipped} talent rank values and ${tests} unit-test mentions`);
console.log(Object.fromEntries(Object.entries(byClass).map(([c, v]) => [c, v.length])));
