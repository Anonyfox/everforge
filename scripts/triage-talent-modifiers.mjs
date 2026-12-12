#!/usr/bin/env node
// Rung 4.4 triage: for each Rust talent modifier (test/fixtures/rust/talent-modifiers.jsonl),
// computes the per-rank value in an older reference build and in the pinned build from the raw
// DB2 tables (TraitDefinitionEffectPoints curves, else base points), so a difference between the
// Rust value and everforge's can be classified as a client change or a real discrepancy.
// Hotfixes are not applied here; the exam in test/mechanics_test.ml uses the shipped data.
//   node scripts/triage-talent-modifiers.mjs [old build dir]
import { readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
const oldDir = process.argv[2] ?? '.cache/reference/wowf-1.60.1.70338';
const read = (dir, t) => {
  const [h, ...rows] = gunzipSync(readFileSync(`${dir}/${t}.csv.gz`)).toString().trim().split('\n');
  const c = h.split(',');
  return rows.map((l) => { const v = l.split(','); return Object.fromEntries(c.map((k, i) => [k, v[i]])); });
};
const model = (dir) => {
  const eff = new Map(read(dir, 'SpellEffect').map((r) => [+r.ID, { spell: +r.SpellID, index: +r.EffectIndex, base: +r.EffectBasePointsF }]));
  const defs = read(dir, 'TraitDefinition');
  const points = read(dir, 'TraitDefinitionEffectPoints');
  const curves = new Map();
  for (const p of read(dir, 'CurvePoint')) { const k = +p.CurveID; if (!curves.has(k)) curves.set(k, []); curves.get(k).push([+p.Pos_0, +p.Pos_1]); }
  const entries = read(dir, 'TraitNodeEntry');
  const at = (curve, x) => { const pts = (curves.get(curve) ?? []).sort((a, b) => a[0] - b[0]); let v = pts[0]?.[1]; for (const [px, py] of pts) if (px <= x) v = py; return v; };
  return (effectId) => {
    const e = eff.get(effectId);
    if (!e) return null;
    const ds = defs.filter((d) => +d.SpellID === e.spell);
    for (const d of ds) {
      const maxRanks = Math.max(1, ...entries.filter((x) => +x.TraitDefinitionID === +d.ID).map((x) => +x.MaxRanks));
      const p = points.find((q) => +q.TraitDefinitionID === +d.ID && +q.EffectIndex === e.index);
      if (p) return Array.from({ length: maxRanks }, (_, i) => Math.round(at(+p.CurveID, i + 1) * (+p.OperationType === 1 ? e.base : 1)));
    }
    const maxRanks = Math.max(1, ...ds.flatMap((d) => entries.filter((x) => +x.TraitDefinitionID === +d.ID).map((x) => +x.MaxRanks)));
    return Array.from({ length: maxRanks }, () => Math.round(e.base));
  };
};
const oldM = model(oldDir), newM = model('inputs/wowf-1.60.1.71346');
const tm = readFileSync('test/fixtures/rust/talent-modifiers.jsonl', 'utf8').trim().split('\n').map(JSON.parse);
const same = (a, b) => a && b && a.length === b.length && a.every((x, i) => x === b[i]);
const out = { agree: [], client_change: [], unexplained: [] };
for (const t of tm) {
  if (!t.values.length) continue;
  const o = oldM(t.effect), n = newM(t.effect);
  const row = `${t.file.split('/').pop()} eff ${t.effect} ${t.stat} rust [${t.values}] old [${o}] new [${n}]`;
  if (same(t.values, n)) out.agree.push(row);
  else if (same(t.values, o) && !same(o, n)) out.client_change.push(row);
  else out.unexplained.push(row);
}
console.log(`agree ${out.agree.length}, client change ${out.client_change.length}, unexplained ${out.unexplained.length}`);
for (const r of out.unexplained) console.log('UNEXPLAINED', r);
if (process.argv.includes('--changes')) for (const r of out.client_change) console.log('CHANGE', r);
