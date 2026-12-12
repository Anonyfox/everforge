#!/usr/bin/env node
// One-off: base attributes per race, class and level from the mangoszero database
// (World/Setup/FullDB/player_levelstats.sql, fetched into .cache/mangos/) into
// curation/base-attributes.tsv. These are server values the client does not ship; they are a
// historical estimate until measured in Forever, and the Skyborne races have none.
import { readFileSync, writeFileSync } from 'node:fs';
const sql = readFileSync('.cache/mangos/player_levelstats.sql', 'utf8');
const rows = [...sql.matchAll(/\((\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+)\)/g)].map((m) => m.slice(1).map(Number));
const out = ['race\tclass\tlevel\tstrength\tagility\tstamina\tintellect\tspirit\tsource'];
for (const r of rows.filter((r) => r[2] <= 60))
  out.push([...r, 'mangoszero player_levelstats (Classic 1.12; historical estimate)'].join('\t'));
writeFileSync('curation/base-attributes.tsv', out.join('\n') + '\n');
console.log(`${out.length - 1} rows`);
