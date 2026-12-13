#!/usr/bin/env node
// Builds the everforge-assets package's icons from the installed Forever client:
//   1. tools/icons.exe lists every icon the shipped data references (FileDataID, texture name);
//   2. each icon's BLP file is read from the client's local CASC storage (ingest/casc.mjs);
//   3. it is decoded here (BLP2: palette, DXT1/3/5 or raw BGRA) and written as lossless WebP at
//      its native size by ImageMagick (`magick`), as assets/icons/<name>.webp;
//   4. assets/manifest.json records each file's FileDataID, name, size and SHA-256.
// Files no longer referenced are removed. `--check` only verifies that every referenced icon
// has a file and the manifest matches the files (npm test runs it). Offline: no network.
//
//   npm run assets            (needs the client in /Applications/World of Warcraft, or WOW_DIR)
//   npm run assets -- --check
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const root = new URL('..', import.meta.url).pathname;
const iconsDir = join(root, 'assets/icons');
const manifestPath = join(root, 'assets/manifest.json');
const check = process.argv.includes('--check');

const wanted = execFileSync('dune', ['exec', '--no-print-directory', 'tools/icons.exe'], { cwd: root, encoding: 'utf8' })
  .trim()
  .split('\n')
  .map((l) => {
    const [id, name] = l.split('\t');
    return { fileDataId: Number(id), name };
  });

const sha256 = (b) => createHash('sha256').update(b).digest('hex');

if (check) {
  const manifest = existsSync(manifestPath) ? JSON.parse(readFileSync(manifestPath, 'utf8')) : { icons: [] };
  const byName = new Map(manifest.icons.map((i) => [i.name, i]));
  const errors = [];
  for (const w of wanted) {
    const m = byName.get(w.name);
    const file = join(iconsDir, `${w.name}.webp`);
    if (!m || !existsSync(file)) errors.push(`missing icon ${w.name} (${w.fileDataId})`);
    else if (m.sha256 !== sha256(readFileSync(file))) errors.push(`icon ${w.name} differs from the manifest`);
  }
  const names = new Set(wanted.map((w) => w.name));
  for (const m of manifest.icons) if (!names.has(m.name)) errors.push(`icon ${m.name} is no longer referenced`);
  if (errors.length) {
    console.error(errors.slice(0, 20).join('\n'));
    console.error(`${errors.length} problem(s); run npm run assets`);
    process.exit(1);
  }
  console.log(`assets: ${wanted.length} icons, all present`);
  process.exit(0);
}

const { openCasc } = await import('../ingest/casc.mjs');
const casc = openCasc(process.env.WOW_DIR ?? '/Applications/World of Warcraft', 'wowf');

// {1 BLP2}

const rgb565 = (c) => [((c >> 11) & 31) * 255 / 31, ((c >> 5) & 63) * 255 / 63, (c & 31) * 255 / 31];

function colorBlock(b, o, out, dxt1) {
  const c0 = b.readUInt16LE(o), c1 = b.readUInt16LE(o + 2);
  const p0 = rgb565(c0), p1 = rgb565(c1);
  const pal = [p0, p1];
  if (!dxt1 || c0 > c1) {
    pal.push(p0.map((v, i) => (2 * v + p1[i]) / 3), p0.map((v, i) => (v + 2 * p1[i]) / 3));
  } else {
    pal.push(p0.map((v, i) => (v + p1[i]) / 2), [0, 0, 0]);
  }
  const bits = b.readUInt32LE(o + 4);
  for (let i = 0; i < 16; i++) {
    const k = (bits >>> (2 * i)) & 3;
    out[i] = [...pal[k].map(Math.round), dxt1 && c0 <= c1 && k === 3 ? 0 : 255];
  }
}

function decodeDxt(b, off, w, h, kind) {
  const px = Buffer.alloc(w * h * 4);
  const blockBytes = kind === 1 ? 8 : 16;
  let o = off;
  const block = new Array(16);
  for (let by = 0; by < h; by += 4)
    for (let bx = 0; bx < w; bx += 4) {
      const alpha = new Array(16).fill(255);
      if (kind === 3) {
        for (let i = 0; i < 16; i++) alpha[i] = ((b[o + (i >> 1)] >> ((i & 1) * 4)) & 15) * 17;
      } else if (kind === 5) {
        const a0 = b[o], a1 = b[o + 1];
        const a = [a0, a1];
        if (a0 > a1) for (let i = 1; i < 7; i++) a.push(((7 - i) * a0 + i * a1) / 7);
        else { for (let i = 1; i < 5; i++) a.push(((5 - i) * a0 + i * a1) / 5); a.push(0, 255); }
        let bits = 0n;
        for (let i = 0; i < 6; i++) bits |= BigInt(b[o + 2 + i]) << BigInt(8 * i);
        for (let i = 0; i < 16; i++) alpha[i] = Math.round(a[Number((bits >> BigInt(3 * i)) & 7n)]);
      }
      colorBlock(b, kind === 1 ? o : o + 8, block, kind === 1);
      for (let i = 0; i < 16; i++) {
        const x = bx + (i & 3), y = by + (i >> 2);
        if (x >= w || y >= h) continue;
        const p = (y * w + x) * 4;
        const [r, g, bl, a] = block[i];
        px[p] = r; px[p + 1] = g; px[p + 2] = bl; px[p + 3] = kind === 1 ? a : alpha[i];
      }
      o += blockBytes;
    }
  return px;
}

function decodeBlp(b) {
  if (b.toString('latin1', 0, 4) !== 'BLP2') throw new Error('not a BLP2 file');
  const compression = b[8], alphaDepth = b[9], alphaType = b[10];
  const w = b.readUInt32LE(12), h = b.readUInt32LE(16);
  const off = b.readUInt32LE(20);
  if (compression === 2) return { w, h, px: decodeDxt(b, off, w, h, alphaDepth <= 1 ? 1 : alphaType === 7 ? 5 : 3) };
  const px = Buffer.alloc(w * h * 4);
  if (compression === 3) {
    for (let i = 0; i < w * h; i++) {
      px[i * 4] = b[off + i * 4 + 2]; px[i * 4 + 1] = b[off + i * 4 + 1]; px[i * 4 + 2] = b[off + i * 4]; px[i * 4 + 3] = b[off + i * 4 + 3];
    }
    return { w, h, px };
  }
  if (compression === 1) {
    const pal = 148; // after the 16 mip offsets and 16 mip sizes
    const n = w * h;
    for (let i = 0; i < n; i++) {
      const c = b[off + i] * 4;
      px[i * 4] = b[pal + c + 2]; px[i * 4 + 1] = b[pal + c + 1]; px[i * 4 + 2] = b[pal + c];
      let a = 255;
      if (alphaDepth === 8) a = b[off + n + i];
      else if (alphaDepth === 4) a = ((b[off + n + (i >> 1)] >> ((i & 1) * 4)) & 15) * 17;
      else if (alphaDepth === 1) a = (b[off + n + (i >> 3)] >> (i & 7)) & 1 ? 255 : 0;
      px[i * 4 + 3] = a;
    }
    return { w, h, px };
  }
  throw new Error(`BLP compression ${compression}`);
}

// {1 Build}

mkdirSync(iconsDir, { recursive: true });
const icons = [];
const failed = [];
for (const w of wanted) {
  try {
    const { w: width, h: height, px } = decodeBlp(casc.file(w.fileDataId));
    const out = join(iconsDir, `${w.name}.webp`);
    execFileSync('magick', ['-size', `${width}x${height}`, '-depth', '8', 'rgba:-', '-strip', '-define', 'webp:lossless=true', '-define', 'webp:method=6', out], { input: px });
    const bytes = readFileSync(out);
    icons.push({ fileDataId: w.fileDataId, name: w.name, width, height, bytes: bytes.length, sha256: sha256(bytes) });
  } catch (e) {
    failed.push(`${w.name} (${w.fileDataId}): ${e.message}`);
  }
}
const names = new Set(icons.map((i) => i.name));
for (const f of readdirSync(iconsDir)) if (f.endsWith('.webp') && !names.has(f.slice(0, -5))) rmSync(join(iconsDir, f));
const manifest = {
  build: JSON.parse(readFileSync(join(root, 'ingest/build.json'), 'utf8')),
  source: 'extracted from the installed client (CASC, BLP2), lossless WebP at native size',
  icons,
};
writeFileSync(manifestPath, JSON.stringify(manifest, null, 1) + '\n');
const total = icons.reduce((a, i) => a + i.bytes, 0);
console.log(`assets: ${icons.length} icons, ${(total / 1024).toFixed(0)} KiB`);
if (failed.length) {
  console.error(`${failed.length} failed:\n${failed.join('\n')}`);
  process.exit(1);
}
