#!/usr/bin/env node
// One-off port of anonyfox.com data/forever/ABILITY_AVAILABILITY.json into
// curation/availability.tsv (keyed by client spell ID; see curation/README.md). Re-running
// rewrites only the rows it owns (source column starting with "anonyfox.com").
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';

const RUST = `${process.env.HOME}/projects/QuantumPylonLabs/anonyfox.com/data/forever`;
const ledger = JSON.parse(readFileSync(`${RUST}/ABILITY_AVAILABILITY.json`, 'utf8'));
const ranks = gunzipSync(readFileSync('test/fixtures/rust/abilities.jsonl.gz')).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
const keyOf = (r) => {
  const cls = /class_id: (\w+)/.exec(r.owner)?.[1]?.toLowerCase();
  return cls ? `${cls}::${r.slug.replace(/-/g, '_')}` : null;
};
const firstRank = new Map();
for (const r of ranks) {
  const k = keyOf(r);
  if (k && r.rank === 1 && !firstRank.has(k)) firstRank.set(k, r.spell);
}
const lookup = (key) => {
  const [cls, , ab] = key.split('::');
  return firstRank.get(`${cls}::${ab}`);
};
const rows = [];
const unmapped = [];
for (const [key, v] of Object.entries(ledger.verified ?? {})) {
  const spell = lookup(key);
  if (!spell) { unmapped.push(key); continue; }
  rows.push([spell, 'verified', v.verified_at, `anonyfox.com ${RUST.split('/').pop()} ${v.evidence} (client ${v.client_build}, commit ${v.reviewed_shipped_commit.slice(0, 8)})`, key]);
}
for (const v of ledger.quarantined ?? []) {
  for (const spell of v.spell_ids ?? [lookup(v.key)].filter(Boolean))
    rows.push([spell, 'quarantined', v.quarantined_at ?? v.date ?? '', `anonyfox.com ${v.evidence ?? ''}`.trim(), `${v.key}: ${v.reason ?? v.missing_evidence ?? ""}`.replace(/\t|\n/g, ' ')]);
}
for (const v of ledger.removed ?? []) {
  for (const spell of v.spell_ids) rows.push([spell, 'removed', v.removed_at ?? '2026-10-09', `anonyfox.com ${v.evidence}`, `${v.key}: ${v.reason}`.replace(/\t|\n/g, ' ')]);
}
const header = 'spell\tstatus\tdate\tsource\tnote';
const kept = existsSync('curation/availability.tsv')
  ? readFileSync('curation/availability.tsv', 'utf8').trim().split('\n').slice(1).filter((l) => !l.split('\t')[3]?.startsWith('anonyfox.com'))
  : [];
writeFileSync('curation/availability.tsv', [header, ...kept, ...rows.map((r) => r.join('\t'))].join('\n') + '\n');
console.log(`rows: ${rows.length}; unmapped keys: ${unmapped.length}`, unmapped.slice(0, 10));
