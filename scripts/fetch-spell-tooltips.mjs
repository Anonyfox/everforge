#!/usr/bin/env node
// Fetches Forever's rendered spell tooltips from 60.tools' spellbook pages (a WoW Forever
// database built from client 1.60.1.71346) into test/fixtures/tooltips/spells.jsonl: spell ID,
// the level the page rendered it at, and the description text. 60.tools renders the client's
// base values ("before talents, gear and level scaling"), so these test Render.values with no
// stats at that level. Nine requests with a pause; run by hand, never in tests. Used by the
// tooltip exam.
import { writeFileSync } from 'node:fs';
const classes = ['warrior', 'paladin', 'hunter', 'rogue', 'priest', 'shaman', 'mage', 'warlock', 'druid'];
const unescape = (s) =>
  s.replace(/<!-- -->/g, '').replace(/<br\/?>/g, '\n').replace(/<[^>]+>/g, '')
    .replace(/&#x27;/g, "'").replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
const out = new Map();
for (const c of classes) {
  const html = await (await fetch(`https://www.60.tools/spellbook/${c}`)).text();
  // A Forever tip: <h4>Forever<small>level N</small></h4> ... <p class="change-tip-text">TEXT</p>
  // ... <p class="change-tip-source">Forever client, build 1.60.1.71346, spell ID</p>
  const re = /<div class="change-tip"><h4>Forever<small>(?:level (\d+))?<\/small><\/h4>((?:(?!<\/div>).)*?)<p class="change-tip-source">Forever client, build 1\.60\.1\.71346(?:<!-- -->)?, spell (?:<!-- -->)?(\d+)<\/p>/gs;
  for (const m of html.matchAll(re)) {
    const texts = [...m[2].matchAll(/<p class="change-tip-text">((?:(?!<\/p>).)*)<\/p>/gs)].map((t) => unescape(t[1]));
    if (texts.length === 0) continue;
    const row = { class: c, spell: +m[3], level: m[1] ? +m[1] : null, description: texts.join('\n') };
    const key = `${row.spell}`;
    if (!out.has(key)) out.set(key, row);
  }
  await new Promise((r) => setTimeout(r, 500));
}
writeFileSync('test/fixtures/tooltips/spells.jsonl', [...out.values()].map((r) => JSON.stringify(r)).join('\n') + '\n');
console.log(`${out.size} spells`);
