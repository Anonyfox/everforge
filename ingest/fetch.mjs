// Snapshots the DB2 tables listed in ingest/tables.txt for the build pinned in ingest/build.json
// into inputs/<product>-<version>/<Table>.csv.gz, and records each table's row count and the
// SHA-256 of its uncompressed CSV in manifest.json. The generator (gen/) reads only these files,
// so the build is reproducible offline. Re-running with the same build is a no-op unless --force.
//
//   node ingest/fetch.mjs            fetch missing tables
//   node ingest/fetch.mjs --force    refetch everything
//   node ingest/fetch.mjs --check    verify every snapshot against manifest.json, fetch nothing
//
// Reference builds for comparisons (never read by the generator, kept out of git):
//   node ingest/fetch.mjs --version 1.60.1.70009 --tables Spell,SpellEffect
//     -> .cache/reference/wowf-1.60.1.70009/
import { createHash } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const build = JSON.parse(await readFile(resolve(root, 'ingest/build.json'), 'utf8'));
const arg = (name) => {
  const i = process.argv.indexOf(name);
  return i < 0 ? null : process.argv[i + 1];
};
if (arg('--version')) build.version = arg('--version');
const reference = arg('--version') !== null;
const tables = arg('--tables')
  ? arg('--tables').split(',')
  : (await readFile(resolve(root, 'ingest/tables.txt'), 'utf8'))
      .split('\n')
      .map((l) => l.trim())
      .filter((l) => l && !l.startsWith('#'));
const dir = resolve(root, reference ? '.cache/reference' : 'inputs', `${build.product}-${build.version}`);
const manifestPath = resolve(dir, 'manifest.json');
const force = process.argv.includes('--force');
const check = process.argv.includes('--check');

await mkdir(dir, { recursive: true });
const manifest = existsSync(manifestPath)
  ? JSON.parse(await readFile(manifestPath, 'utf8'))
  : { product: build.product, version: build.version, locale: build.locale, tables: {} };

const sha256 = (buf) => createHash('sha256').update(buf).digest('hex');
const rows = (text) => {
  // Records, not lines: quoted fields may contain newlines.
  let n = 0;
  let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (c === '"') quoted = !quoted;
    else if (c === '\n' && !quoted) n++;
  }
  return n - 1; // header
};

let failed = 0;
for (const table of tables) {
  const file = resolve(dir, `${table}.csv.gz`);
  if (check) {
    const entry = manifest.tables[table];
    if (!entry || !existsSync(file)) {
      console.error(`missing ${table}`);
      failed++;
      continue;
    }
    const csv = gunzipSync(await readFile(file));
    if (sha256(csv) !== entry.sha256) {
      console.error(`hash mismatch ${table}`);
      failed++;
    }
    continue;
  }
  if (!force && existsSync(file) && manifest.tables[table]) continue;
  const url = build.source
    .replace('{table}', table)
    .replace('{version}', build.version)
    .replace('{locale}', build.locale);
  const res = await fetch(url);
  const disposition = res.headers.get('content-disposition') ?? '';
  if (!res.ok || !disposition.includes(`${table}.${build.version}.csv`)) {
    console.error(`skip ${table}: HTTP ${res.status} ${disposition || '(no attachment)'}`);
    failed++;
    continue;
  }
  const csv = Buffer.from(await res.arrayBuffer());
  await writeFile(file, gzipSync(csv, { level: 9, mtime: 0 }));
  manifest.tables[table] = {
    rows: rows(csv.toString('utf8')),
    bytes: csv.length,
    sha256: sha256(csv),
    fetched: new Date().toISOString().slice(0, 10),
  };
  console.log(`${table.padEnd(28)} ${String(manifest.tables[table].rows).padStart(7)} rows`);
}
if (!check) {
  manifest.tables = Object.fromEntries(Object.entries(manifest.tables).sort(([a], [b]) => a.localeCompare(b)));
  await writeFile(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
}
if (failed) {
  console.error(`${failed} table(s) failed`);
  process.exit(1);
}
