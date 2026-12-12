// Hotfixes from the installed client. Blizzard changes live data between client builds by pushing
// hotfix records, which the client keeps in Cache/ADB/<locale>/DBCache.bin. This script decodes
// that cache for every table in ingest/tables.txt and snapshots the hotfixed rows into
// inputs/<product>-<version>/hotfixes/<Table>.csv.gz (same columns as the base export, plus
// HotfixStatus and HotfixPushID), with hotfixes/manifest.json. The generator overlays them on
// the base tables. Builds stay offline and reproducible; run this by hand after the game client
// has downloaded new hotfixes, and commit the result.
//
//   node ingest/hotfixes.mjs --layouts   extract this build's layouts from WoWDBDefs into
//                                        ingest/layouts.json (needs .cache/dbd, see below)
//   node ingest/hotfixes.mjs             decode the client's DBCache.bin into inputs/.../hotfixes
//   node ingest/hotfixes.mjs --check     verify the hotfix snapshot against its manifest
//
// Layouts: WoWDBDefs definitions (https://github.com/wowdev/WoWDBDefs), pinned by commit in
// ingest/layouts.json. To refresh: download definitions/<Table>.dbd and manifest.json of a commit
// into .cache/dbd/ (with a COMMIT file), then run --layouts.
//
// Text: the cache holds the client's locale (deDE on the owner's machine). Text columns of
// hotfixed rows are therefore never applied over the English base text; the generator uses
// numeric columns only and lists text hotfixes for review.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync, mkdirSync, statSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const build = JSON.parse(readFileSync(resolve(root, 'ingest/build.json'), 'utf8'));
const tables = readFileSync(resolve(root, 'ingest/tables.txt'), 'utf8')
  .split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#'));
const layoutsPath = resolve(root, 'ingest/layouts.json');

// --- layouts --------------------------------------------------------------------------------

function parseDbd(text, version) {
  const columns = new Map();
  const lines = text.split('\n');
  let i = 0;
  if (lines[0].trim() === 'COLUMNS') {
    for (i = 1; i < lines.length && lines[i].trim() !== ''; i++) {
      const m = /^(\w+)(?:<[^>]*>)?\s+(\w+)\??/.exec(lines[i].trim());
      if (m) columns.set(m[2], m[1]);
    }
  }
  // Blocks: header lines (LAYOUT/BUILD/COMMENT) followed by field lines, separated by blanks.
  const blocks = [];
  let cur = null;
  for (; i < lines.length; i++) {
    const l = lines[i].trim();
    if (l === '') { if (cur) { blocks.push(cur); cur = null; } continue; }
    cur ??= { builds: [], fields: [] };
    if (l.startsWith('BUILD ')) cur.builds.push(...l.slice(6).split(',').map((s) => s.trim()));
    else if (l.startsWith('LAYOUT') || l.startsWith('COMMENT')) continue;
    else cur.fields.push(l);
  }
  if (cur) blocks.push(cur);
  const block = blocks.find((b) => b.builds.includes(version));
  if (!block) return null;
  return block.fields.map((f) => {
    const m = /^(\$([^$]*)\$)?(\w+)(?:<(u?)(\d+)>)?(?:\[(\d+)\])?/.exec(f);
    const annotations = (m[2] ?? '').split(',').filter(Boolean);
    const name = m[3];
    const type = columns.get(name) ?? 'int';
    return {
      name,
      type, // int | float | string | locstring
      bits: m[5] ? Number(m[5]) : 32,
      unsigned: m[4] === 'u',
      count: m[6] ? Number(m[6]) : 1,
      noninline: annotations.includes('noninline'),
      id: annotations.includes('id'),
      relation: annotations.includes('relation'),
    };
  });
}

if (process.argv.includes('--layouts')) {
  const dbd = resolve(root, '.cache/dbd');
  const commit = readFileSync(resolve(dbd, 'COMMIT'), 'utf8').trim();
  const manifest = JSON.parse(readFileSync(resolve(dbd, 'manifest.json'), 'utf8'));
  const out = { source: 'https://github.com/wowdev/WoWDBDefs', commit, version: build.version, tables: {} };
  for (const t of tables) {
    const path = resolve(dbd, `${t}.dbd`);
    if (!existsSync(path)) { console.log(`no definition: ${t}`); continue; }
    const fields = parseDbd(readFileSync(path, 'utf8'), build.version);
    const hash = manifest.find((m) => m.tableName === t)?.tableHash;
    if (!fields || !hash) { console.log(`no ${build.version} layout or hash: ${t}`); continue; }
    out.tables[t] = { hash: hash.toUpperCase(), fields };
  }
  writeFileSync(layoutsPath, JSON.stringify(out, null, 1) + '\n');
  console.log(`layouts: ${Object.keys(out.tables).length} tables, WoWDBDefs ${commit.slice(0, 10)}`);
  process.exit(0);
}

// --- decoding ------------------------------------------------------------------------------

const layouts = JSON.parse(readFileSync(layoutsPath, 'utf8'));
if (layouts.version !== build.version) throw new Error(`ingest/layouts.json is for ${layouts.version}, not ${build.version}`);
const byHash = new Map(Object.entries(layouts.tables).map(([t, l]) => [parseInt(l.hash, 16) >>> 0, { table: t, ...l }]));
const outDir = resolve(root, 'inputs', `${build.product}-${build.version}`, 'hotfixes');
const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');

if (process.argv.includes('--check')) {
  const manifest = JSON.parse(readFileSync(resolve(outDir, 'manifest.json'), 'utf8'));
  let bad = 0;
  for (const [t, info] of Object.entries(manifest.tables)) {
    const csv = gunzipSync(readFileSync(resolve(outDir, `${t}.csv.gz`)));
    if (sha256(csv) !== info.sha256) { console.log(`hash mismatch: ${t}`); bad++; }
  }
  if (bad) process.exit(1);
  console.log(`hotfixes ok: ${Object.keys(manifest.tables).length} tables`);
  process.exit(0);
}

const cachePath = build.client
  ? resolve(build.client, 'Cache/ADB', build.clientLocale ?? 'enUS', 'DBCache.bin')
  : null;
if (!cachePath || !existsSync(cachePath)) throw new Error(`no hotfix cache at ${cachePath} (set client and clientLocale in ingest/build.json)`);
const buf = readFileSync(cachePath);
if (buf.toString('latin1', 0, 4) !== 'XFTH') throw new Error('not a DBCache.bin');
const cacheVersion = buf.readUInt32LE(4);
const cacheBuild = buf.readUInt32LE(8);
if (String(cacheBuild) !== build.version.split('.').pop()) throw new Error(`cache is for build ${cacheBuild}, pinned ${build.version}`);
if (cacheVersion !== 9) throw new Error(`DBCache version ${cacheVersion}; this reader knows 9`);

// Entry: XFTH, push id, unique id, (unknown), table hash, record id, data size, status (u8 + pad).
const latest = new Map(); // table -> Map(recordId -> {push, status, data})
let off = 44;
let entries = 0;
while (off + 32 <= buf.length) {
  if (buf.toString('latin1', off, off + 4) !== 'XFTH') throw new Error(`desync at ${off}`);
  const push = buf.readInt32LE(off + 4);
  const hash = buf.readUInt32LE(off + 16);
  const record = buf.readUInt32LE(off + 20);
  const size = buf.readInt32LE(off + 24);
  const status = buf.readUInt8(off + 28);
  const data = buf.subarray(off + 32, off + 32 + size);
  off += 32 + size;
  entries++;
  const l = byHash.get(hash);
  if (!l) continue;
  const m = latest.get(l.table) ?? new Map();
  const prev = m.get(record);
  if (!prev || push >= prev.push) m.set(record, { push, status, data });
  latest.set(l.table, m);
}

function decode(fields, data) {
  const values = {};
  let p = 0;
  const readInt = (bits, unsigned) => {
    let v;
    if (bits === 8) v = unsigned ? data.readUInt8(p) : data.readInt8(p);
    else if (bits === 16) v = unsigned ? data.readUInt16LE(p) : data.readInt16LE(p);
    else if (bits === 64) v = data.readBigInt64LE(p).toString();
    else v = unsigned ? data.readUInt32LE(p) : data.readInt32LE(p);
    p += bits / 8;
    return v;
  };
  const readString = () => {
    const end = data.indexOf(0, p);
    const s = data.toString('utf8', p, end);
    p = end + 1;
    return s;
  };
  // Inline fields in order; non-inline relations follow at the end; a non-inline ID is the
  // record ID from the entry header.
  const inline = fields.filter((f) => !f.noninline);
  const relations = fields.filter((f) => f.noninline && f.relation);
  for (const f of [...inline, ...relations]) {
    for (let k = 0; k < f.count; k++) {
      const col = f.count > 1 ? `${f.name}_${k}` : f.name;
      let v;
      if (f.type === 'float') { v = data.readFloatLE(p); p += 4; }
      else if (f.type === 'string' || f.type === 'locstring') v = readString();
      else v = readInt(f.bits, f.unsigned);
      values[col] = v;
    }
  }
  if (p !== data.length) throw new Error(`decoded ${p} of ${data.length} bytes`);
  return values;
}

const csvField = (v) => {
  const s = typeof v === 'number' ? (Number.isInteger(v) ? String(v) : String(Math.fround(v))) : String(v);
  return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
};

mkdirSync(outDir, { recursive: true });
const manifest = {
  product: build.product,
  version: build.version,
  cache: { locale: build.clientLocale, bytes: buf.length, sha256: sha256(buf), modified: statSync(cachePath).mtime.toISOString(), entries },
  layouts: { source: layouts.source, commit: layouts.commit },
  tables: {},
};
const baseHeader = (t) => gunzipSync(readFileSync(resolve(root, 'inputs', `${build.product}-${build.version}`, `${t}.csv.gz`))).toString('utf8').split('\n', 1)[0].split(',');
for (const [t, records] of [...latest.entries()].sort()) {
  const fields = layouts.tables[t].fields;
  const header = baseHeader(t);
  const rows = [[...header, 'HotfixStatus', 'HotfixPushID'].join(',')];
  let failed = 0;
  for (const [id, { push, status, data }] of [...records.entries()].sort((a, b) => a[0] - b[0])) {
    let values = {};
    if (status === 1) {
      try { values = decode(fields, data); } catch (e) { failed++; continue; }
    }
    const idField = fields.find((f) => f.id);
    if (idField) values[idField.name] = id;
    rows.push([...header.map((c) => csvField(values[c] ?? '')), status, push].join(','));
  }
  const csv = Buffer.from(rows.join('\n') + '\n');
  writeFileSync(resolve(outDir, `${t}.csv.gz`), gzipSync(csv, { level: 9 }));
  manifest.tables[t] = { rows: rows.length - 1, undecodable: failed, sha256: sha256(csv) };
  console.log(`${t.padEnd(28)} ${String(rows.length - 1).padStart(6)} hotfixed rows${failed ? `, ${failed} undecodable` : ''}`);
}
writeFileSync(resolve(outDir, 'manifest.json'), JSON.stringify(manifest, null, 1) + '\n');
console.log(`${entries} cache entries; ${Object.keys(manifest.tables).length} of our tables have hotfixes`);
