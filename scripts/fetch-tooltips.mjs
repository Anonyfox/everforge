#!/usr/bin/env node
// Fetches Forever item tooltips for the reference sample (curation/scope/test-items.tsv) from
// 60.tools, a WoW Forever database built from client 1.60.1.71346, into
// test/fixtures/tooltips/items.jsonl: the tooltip's text lines per item. One request at a time
// with a pause; run by hand, never in tests.
import { readFileSync, writeFileSync } from 'node:fs';
const ids = readFileSync('curation/scope/test-items.tsv', 'utf8').trim().split('\n').slice(1).map((l) => Number(l.split('\t')[0]));
const out = [];
for (const id of ids) {
  const res = await fetch(`https://www.60.tools/items/${id}`);
  const html = await res.text();
  // The page embeds the tooltip as {"left":"...","tone":...} lines inside an escaped RSC payload.
  const unescaped = html.replace(/\\\\"/g, '"').replace(/\\"/g, '"');
  const m = /"lines":\[(.*?)\]\}\}/.exec(unescaped);
  const lines = m ? [...m[1].matchAll(/"left":"((?:[^"\\]|\\.)*)"(?:,"tone":"?[^,]*"?)?,"right":"?((?:[^"\\]|\\.)*?)"?,/g)].map((x) => [x[1], x[2] === '$undefined' ? '' : x[2]]) : [];
  out.push(JSON.stringify({ id, url: `https://www.60.tools/items/${id}`, fetched: new Date().toISOString().slice(0, 10), lines }));
  await new Promise((r) => setTimeout(r, 400));
}
writeFileSync('test/fixtures/tooltips/items.jsonl', out.join('\n') + '\n');
console.log(`${out.length} tooltips, ${out.filter((l) => JSON.parse(l).lines.length === 0).length} without lines`);
