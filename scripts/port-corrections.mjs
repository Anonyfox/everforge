#!/usr/bin/env node
// Rung 4.5: builds curation/corrections.tsv from the reviewed rows in
// curation/review/corrections/<class>.tsv (verdicts port-value and port-rule). Checks every
// row: the spell exists in build 71346, values are numbers, rule parameters are JSON, the
// provenance is well-formed. Per-rank threat estimates (rule:threat_by_rank) become one
// rule:threat_bonus row per rank spell, taking the rank spells from the Rust record. A row may
// list several rank spells.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
// --check: fail if curation/corrections.tsv differs from what the reviews produce (npm test).
import { gunzipSync } from 'node:zlib';

const dir = 'curation/review/corrections';
const spells = new Set(
  gunzipSync(readFileSync('inputs/wowf-1.60.1.71346/SpellName.csv.gz')).toString().trim().split('\n').slice(1).map((l) => +l.split(',')[0]),
);
const inputs = new Map();
for (const f of readdirSync(dir).filter((f) => f.endsWith('.input.jsonl')))
  for (const l of readFileSync(`${dir}/${f}`, 'utf8').trim().split('\n')) { const o = JSON.parse(l); inputs.set(o.id, o); }

const out = [];
const errors = [];
const clean = (s) => (s ?? '').replace(/[\t\n]/g, ' ').trim();
for (const f of readdirSync(dir).filter((f) => f.endsWith('.tsv')).sort()) {
  const [head, ...rows] = readFileSync(`${dir}/${f}`, 'utf8').split('\n').filter((l) => l.trim() !== '');
  if (!head.startsWith('id\tverdict')) { errors.push(`${f}: bad header`); continue; }
  for (const r of rows) {
    const [id, verdict, spell, field, values, provenance, , action] = r.split('\t');
    if (!['port-value', 'port-rule'].includes(verdict)) continue;
    const where = `${f} ${id}`;
    if (!inputs.has(id)) errors.push(`${where}: unknown id`);
    if (!/^(client:.+|official:\S+\|\d{4}-\d{2}-\d{2}|measured:\d{4}-\d{2}-\d{2}\|.+|historical:.+|assumption:.+)$/.test(provenance ?? '')) errors.push(`${where}: provenance ${provenance}`);
    if (verdict === 'port-rule') {
      if (!/^rule:[a-z0-9_]+$/.test(field)) errors.push(`${where}: field ${field}`);
      try { JSON.parse(values); } catch { errors.push(`${where}: params are not JSON`); }
    } else {
      if (!/^(proc_chance|cooldown_ms|effect_value:\d+|coefficient:\d+)$/.test(field)) errors.push(`${where}: field ${field}`);
      if (!values.split(',').every((v) => v.trim() !== '' && !Number.isNaN(Number(v)))) errors.push(`${where}: values ${values}`);
    }
    if (field === 'rule:threat_by_rank') {
      const p = JSON.parse(values);
      const pairs = [...inputs.get(id).rust.matchAll(/spell_id: SpellId::new\((\d+)\),\s*flat_bonus: (\d+)/g)].map((m) => [+m[1], +m[2]]);
      if (pairs.length !== p.flat_bonus.length || pairs.some(([, b], i) => b !== p.flat_bonus[i])) errors.push(`${where}: rank spells do not match the bonuses`);
      for (const [s, b] of pairs) {
        if (!spells.has(s)) errors.push(`${where}: spell ${s} not in 71346`);
        out.push([s, 'rule:threat_bonus', JSON.stringify({ flat: b, damage_percent: p.damage_percent, distribution: p.distribution }), provenance, clean(action), id]);
      }
      continue;
    }
    // A row may name several rank spells: a rule applies to each; values are one per spell when
    // the counts agree, else the whole list applies to each spell.
    const ids = spell.split(',').map((x) => x.trim()).filter(Boolean).map(Number);
    const vals = values.split(',');
    for (const [i, s] of ids.entries()) {
      if (!spells.has(s)) errors.push(`${where}: spell ${s} not in 71346`);
      const v = verdict === 'port-value' && ids.length > 1 && vals.length === ids.length ? vals[i].trim() : values;
      out.push([s, field, v, provenance, clean(action), id]);
    }
  }
}
if (errors.length) { console.error(errors.join('\n')); process.exit(1); }
out.sort((a, b) => a[0] - b[0] || a[1].localeCompare(b[1]));
const text = ['spell\tfield\tvalues\tprovenance\tnote\torigin', ...out.map((r) => r.join('\t'))].join('\n') + '\n';
if (process.argv.includes('--check')) {
  if (readFileSync('curation/corrections.tsv', 'utf8') !== text) {
    console.error('curation/corrections.tsv is out of date: run node scripts/port-corrections.mjs');
    process.exit(1);
  }
  console.log(`corrections: ${out.length}, in sync with the reviews`);
} else {
  writeFileSync('curation/corrections.tsv', text);
  console.log(`${out.length} corrections`);
}
