#!/usr/bin/env node
// Prints a spell's attribute flags by name (SpellMisc.Attributes_0..15 of build 71346, hotfixes
// applied when present), named after TrinityCore master's SpellAttr0..15 enums in
// .cache/tc/SharedDefines.h. A research aid for rung 4.5's open questions; not used by tests.
//   node scripts/spell-attributes.mjs 774 5215 ...
import { existsSync, readFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
const header = '.cache/tc/SharedDefines.h';
if (!existsSync(header)) throw new Error(`fetch TrinityCore's SharedDefines.h to ${header} first`);
const names = {};
let word = null;
for (const l of readFileSync(header, 'utf8').split('\n')) {
  const e = /^enum SpellAttr(\d+)\b/.exec(l);
  if (e) { word = +e[1]; names[word] = {}; continue; }
  if (word === null) continue;
  if (/^};/.test(l)) { word = null; continue; }
  const m = /SPELL_ATTR\d+_(\w+)\s*=\s*0x([0-9A-Fa-f]+)/.exec(l);
  if (m) names[word][parseInt(m[2], 16)] = m[1];
}
const read = (p) => {
  if (!existsSync(p)) return [];
  const [h, ...rows] = gunzipSync(readFileSync(p)).toString().trim().split('\n');
  const c = h.split(',');
  return rows.map((r) => { const v = r.split(','); return Object.fromEntries(c.map((k, i) => [k, v[i]])); });
};
const misc = new Map();
for (const r of [...read('inputs/wowf-1.60.1.71346/SpellMisc.csv.gz'), ...read('inputs/wowf-1.60.1.71346/hotfixes/SpellMisc.csv.gz')]) misc.set(+r.SpellID, r);
const nameOf = new Map(read('inputs/wowf-1.60.1.71346/SpellName.csv.gz').map((r) => [+r.ID, r.Name_lang]));
for (const id of process.argv.slice(2).map(Number)) {
  const r = misc.get(id);
  if (!r) { console.log(`${id}: no SpellMisc row`); continue; }
  const flags = [];
  for (let w = 0; w <= 15; w++) {
    const v = (+r[`Attributes_${w}`]) >>> 0;
    for (let b = 0; b < 32; b++) if (v & (2 ** b)) flags.push(`${w}:${names[w]?.[2 ** b] ?? `bit${b}`}`);
  }
  console.log(`${id} ${nameOf.get(id) ?? ''}: ${flags.join(' ')}`);
}
