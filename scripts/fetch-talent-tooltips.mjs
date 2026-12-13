#!/usr/bin/env node
// Fetches Forever's per-rank talent tooltips from 60.tools (a WoW Forever database built from
// client 1.60.1.71346) into test/fixtures/tooltips/talents.jsonl: class, talent name, max
// ranks and the rendered description of every rank. Nine requests with a pause; run by hand,
// never in tests. Used by the talent-rank exam (per-rank talent values).
import { writeFileSync } from 'node:fs';
const classes = ['warrior', 'paladin', 'hunter', 'rogue', 'priest', 'shaman', 'mage', 'warlock', 'druid'];
const out = [];
for (const c of classes) {
  const res = await fetch(`https://www.60.tools/talents/${c}`);
  const html = (await res.text()).replace(/\\"/g, '"');
  // The page embeds each tree's talents as {"id":N,"name":"...","row":..,"max_rank":N,...,"descriptions":[...]}.
  const seen = new Set();
  for (const m of html.matchAll(/\{"id":(\d+),"name":"((?:[^"\\]|\\.)*)","row":(\d+),"col":(\d+),"max_rank":(\d+),"icon":\d+,"descriptions":\[((?:"(?:[^"\\]|\\.)*",?)*)\]/g)) {
    if (seen.has(m[1])) continue;
    seen.add(m[1]);
    const descriptions = JSON.parse(`[${m[6]}]`);
    out.push(JSON.stringify({ class: c, talent: +m[1], name: JSON.parse(`"${m[2]}"`), row: +m[3], column: +m[4], max_ranks: +m[5], descriptions }));
  }
  await new Promise((r) => setTimeout(r, 500));
}
writeFileSync('test/fixtures/tooltips/talents.jsonl', out.join('\n') + '\n');
console.log(`${out.length} talents`);
