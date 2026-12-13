#!/usr/bin/env node
// Builds assets/: every image the shipped data references, extracted from the installed Forever
// client. tools/assets.exe lists the jobs (path, kind, arguments):
//   0  a whole texture (FileDataID): icons, school icons, faction emblems;
//   1  a region of a texture (FileDataID, x, y, w, h): atlas members (portraits) and sprite cells
//      (roles, resistances);
//   2  the talent frame's four quadrants (top-left, top-right, bottom-left, bottom-right), drawn
//      as one 320 x 384 background.
// Each texture is read from the client's local CASC storage (ingest/casc.mjs), decoded here
// (BLP2: palette, DXT1/3/5 or raw BGRA) and written as lossless WebP by ImageMagick. The
// manifest records every file's size, SHA-256 and source. Files no longer referenced are
// removed. `--check` verifies files and manifest against the jobs without the client (npm test).
//
//   npm run assets            (needs the client in /Applications/World of Warcraft, or WOW_DIR)
//   npm run assets -- --check
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';

const root = new URL('..', import.meta.url).pathname;
const assetsDir = join(root, 'assets');
const manifestPath = join(root, 'assets/manifest.json');
const check = process.argv.includes('--check');

const wanted = execFileSync('dune', ['exec', '--no-print-directory', 'tools/assets.exe'], { cwd: root, encoding: 'utf8' })
  .trim()
  .split('\n')
  .map((l) => {
    const [path, kind, args] = l.split('\t');
    return { path, kind: Number(kind), args: args.split(' ').map(Number) };
  });

const sha256 = (b) => createHash('sha256').update(b).digest('hex');

if (check) {
  const manifest = existsSync(manifestPath) ? JSON.parse(readFileSync(manifestPath, 'utf8')) : { files: [] };
  const byPath = new Map(manifest.files.map((f) => [f.path, f]));
  const errors = [];
  for (const w of wanted) {
    const m = byPath.get(w.path);
    const file = join(assetsDir, w.path);
    if (!m || !existsSync(file)) errors.push(`missing ${w.path}`);
    else if (m.sha256 !== sha256(readFileSync(file))) errors.push(`${w.path} differs from the manifest`);
  }
  const paths = new Set(wanted.map((w) => w.path));
  for (const m of manifest.files) if (!paths.has(m.path)) errors.push(`${m.path} is no longer referenced`);
  if (errors.length) {
    console.error(errors.slice(0, 20).join('\n'));
    console.error(`${errors.length} problem(s); run npm run assets`);
    process.exit(1);
  }
  console.log(`assets: ${wanted.length} files, all present`);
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

function crop({ w, h, px }, x, y, cw, ch) {
  const out = Buffer.alloc(cw * ch * 4);
  for (let r = 0; r < ch; r++) px.copy(out, r * cw * 4, ((y + r) * w + x) * 4, ((y + r) * w + x + cw) * 4);
  return { w: cw, h: ch, px: out };
}

function paste(dst, src, x, y) {
  for (let r = 0; r < src.h; r++) src.px.copy(dst.px, ((y + r) * dst.w + x) * 4, r * src.w * 4, (r + 1) * src.w * 4);
}

const texture = (id) => decodeBlp(casc.file(id));

function render(job) {
  const a = job.args;
  if (job.kind === 0) return texture(a[0]);
  if (job.kind === 1) return crop(texture(a[0]), a[1], a[2], a[3], a[4]);
  // The talent frame: 256 + 64 wide, 256 + 128 high.
  const out = { w: 320, h: 384, px: Buffer.alloc(320 * 384 * 4) };
  const cells = [[0, 0, 256, 256], [256, 0, 64, 256], [0, 256, 256, 128], [256, 256, 64, 128]];
  cells.forEach(([x, y, w, h], i) => paste(out, crop(texture(a[i]), 0, 0, w, h), x, y));
  return out;
}

const files = [];
const failed = [];
for (const job of wanted) {
  try {
    const { w, h, px } = render(job);
    const out = join(assetsDir, job.path);
    mkdirSync(dirname(out), { recursive: true });
    execFileSync('magick', ['-size', `${w}x${h}`, '-depth', '8', 'rgba:-', '-strip', '-define', 'webp:lossless=true', '-define', 'webp:method=6', out], { input: px });
    const bytes = readFileSync(out);
    files.push({ path: job.path, width: w, height: h, bytes: bytes.length, sha256: sha256(bytes), source: { kind: job.kind, args: job.args } });
  } catch (e) {
    failed.push(`${job.path}: ${e.message}`);
  }
}
const keep = new Set(files.map((f) => f.path));
for (const f of readdirSync(assetsDir, { recursive: true }))
  if (f.endsWith('.webp') && !keep.has(f)) rmSync(join(assetsDir, f));
const manifest = {
  build: JSON.parse(readFileSync(join(root, 'ingest/build.json'), 'utf8')).version,
  source: 'extracted from the installed client (CASC, BLP2), lossless WebP; source kind 0 file, 1 region, 2 talent quadrants',
  files,
};
writeFileSync(manifestPath, JSON.stringify(manifest) + '\n');
const total = files.reduce((a, f) => a + f.bytes, 0);
console.log(`assets: ${files.length} files, ${(total / 1024).toFixed(0)} KiB`);
if (failed.length) {
  console.error(`${failed.length} failed:\n${failed.join('\n')}`);
  process.exit(1);
}
