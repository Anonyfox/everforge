// Game tables from the installed client (gametables/*.txt in its CASC storage): base health and
// mana per class and level, health per Stamina, combat ratings, the armor constant per level,
// experience, spell scaling. Snapshotted into inputs/<product>-<version>/gametables/<name>.txt.gz
// with manifest.json (bytes, SHA-256). The FileDataIDs come from ingest/gametables.json
// (wago.tools file list, `gametables/` entries).
//
//   node ingest/gametables.mjs           read the tables from the client
//   node ingest/gametables.mjs --check   verify the snapshot against its manifest
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';
import { openCasc } from './casc.mjs';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const build = JSON.parse(readFileSync(resolve(root, 'ingest/build.json'), 'utf8'));
const dir = resolve(root, 'inputs', `${build.product}-${build.version}`, 'gametables');
const sha256 = (b) => createHash('sha256').update(b).digest('hex');

if (process.argv.includes('--check')) {
  const m = JSON.parse(readFileSync(resolve(dir, 'manifest.json'), 'utf8'));
  for (const [name, t] of Object.entries(m.tables))
    if (sha256(gunzipSync(readFileSync(resolve(dir, `${name}.txt.gz`)))) !== t.sha256) {
      console.log(`hash mismatch: ${name}`);
      process.exit(1);
    }
  console.log(`game tables ok: ${Object.keys(m.tables).length}`);
  process.exit(0);
}

const files = JSON.parse(readFileSync(resolve(root, 'ingest/gametables.json'), 'utf8'));
const casc = openCasc(resolve(build.client, '..'), build.product);
if (casc.build !== build.version) throw new Error(`client is ${casc.build}, pinned ${build.version}`);
mkdirSync(dir, { recursive: true });
const manifest = { product: build.product, version: build.version, source: 'installed client CASC', tables: {} };
for (const [id, path] of Object.entries(files)) {
  const name = path.replace(/^gametables\//, '').replace(/\.txt$/, '');
  if (!casc.has(Number(id))) continue;
  let buf;
  try { buf = casc.file(Number(id)); } catch (e) { console.log(`${name}: ${e.message}`); continue; }
  const text = Buffer.from(buf.toString('utf8').replace(/\r/g, ''));
  writeFileSync(resolve(dir, `${name}.txt.gz`), gzipSync(text, { level: 9 }));
  manifest.tables[name] = { fileDataId: Number(id), bytes: text.length, sha256: sha256(text) };
}
writeFileSync(resolve(dir, 'manifest.json'), JSON.stringify(manifest, null, 1) + '\n');
console.log(`game tables: ${Object.keys(manifest.tables).join(', ')}`);
