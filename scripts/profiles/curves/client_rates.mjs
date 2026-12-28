// The client's own crit rates: per class and level, percent of melee crit per Agility and of spell
// crit per Intellect, from the DB2 table PlayerExpectedStat of the installed client (local CASC, no
// network). Writes .cache/profiles/client_rates.tsv, which emit_curves.py reads.
//
//   node scripts/profiles/curves/client_rates.mjs
//
// The table is not in inputs/ yet, so this reads the WDC5 file itself: one section, no sparse
// records, fields either packed bits (level), a palette index (class) or a plain float (the rates).
// The layout hash is checked: a build that changes the table stops here instead of being misread.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { openCasc } from '../../../ingest/casc.mjs';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const build = JSON.parse(readFileSync(resolve(root, 'ingest/build.json'), 'utf8'));
const casc = openCasc(resolve(build.client, '..'), build.product);
if (casc.build !== build.version) throw new Error(`client is ${casc.build}, pinned ${build.version}`);

const FILE = 7667204; // PlayerExpectedStat in WoWDBDefs' manifest.json
const LAYOUT = 0x0c2b97bf;
const LEVEL = 1, CLASS = 2, CRIT_PER_AGILITY = 7, CRIT_PER_INTELLECT = 8;

const b = casc.file(FILE);
const HEADER = 136; // magic, version, build text
const u32 = (i) => b.readUInt32LE(HEADER + 4 * i);
const fieldCount = u32(1), recordSize = u32(2), layout = u32(5);
const sections = b.readUInt32LE(HEADER + 64);
if (b.toString('latin1', 0, 4) !== 'WDC5' || layout !== LAYOUT || sections !== 1)
  throw new Error('PlayerExpectedStat changed its layout');
const section = HEADER + 68;
const recordsAt = b.readUInt32LE(section + 8), recordCount = b.readUInt32LE(section + 12);
const storage = section + 40 + 4 * fieldCount;
const palette = storage + 24 * fieldCount; // only the class has one
const bits = (record, i) => {
  const at = b.readUInt16LE(storage + 24 * i), size = b.readUInt16LE(storage + 24 * i + 2);
  let v = 0;
  for (let k = 0; k < size; k++) v += ((b[record + ((at + k) >> 3)] >> ((at + k) & 7)) & 1) * 2 ** k;
  return v;
};
const float = Buffer.alloc(4);
// Fractions per point stored as 32-bit floats; as percent they are four-decimal numbers.
const percent = (record, i) => {
  float.writeUInt32LE(bits(record, i));
  return (float.readFloatLE(0) * 100).toFixed(4);
};
const lines = [];
for (let i = 0; i < recordCount; i++) {
  const r = recordsAt + i * recordSize;
  const level = bits(r, LEVEL), class_ = b.readUInt32LE(palette + 4 * bits(r, CLASS));
  if (level <= 60) lines.push([class_, level, percent(r, CRIT_PER_AGILITY), percent(r, CRIT_PER_INTELLECT)]);
}
lines.sort((x, y) => x[0] - y[0] || x[1] - y[1]);
if (lines.length !== 9 * 60) throw new Error(`expected 540 rows, found ${lines.length}`);
writeFileSync(
  resolve(root, '.cache/profiles/client_rates.tsv'),
  `# ${casc.build}\n` + lines.map((l) => l.join('\t') + '\n').join(''),
);
console.log(`client rates: ${lines.length} rows of ${casc.build}`);
