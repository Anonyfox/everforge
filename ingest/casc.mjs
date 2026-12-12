// Minimal reader for the installed client's local CASC storage: build config -> encoding ->
// root -> FileDataID -> BLTE-decoded bytes. Enough to read game tables (and later icons)
// straight from the client, which is the ground truth (PLAN.md, sources of truth).
//
//   import { openCasc } from './casc.mjs';
//   const casc = openCasc('/Applications/World of Warcraft', 'wowf');
//   casc.file(1391664)   // Buffer of gametables/basemp.txt
//
// Formats: https://wowdev.wiki/CASC, /TACT (BLTE), /Root (TSFM). Encrypted BLTE chunks ('E') are
// reported, never guessed.
import { readFileSync, readdirSync, openSync, readSync, closeSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { inflateSync } from 'node:zlib';

const hex = (b) => b.toString('hex');

function readConfig(path) {
  const out = {};
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const m = /^([\w-]+) = (.*)$/.exec(line.trim());
    if (m) out[m[1]] = m[2].split(' ');
  }
  return out;
}

function buildInfo(root, product) {
  const lines = readFileSync(join(root, '.build.info'), 'utf8').trim().split('\n');
  const head = lines[0].split('|').map((h) => h.split('!')[0]);
  const rows = lines.slice(1).map((l) => Object.fromEntries(l.split('|').map((v, i) => [head[i], v])));
  const row = rows.find((r) => r.Product === product);
  if (!row) throw new Error(`no ${product} in .build.info`);
  return row;
}

// Local index files: the newest .idx per bucket maps the first 9 bytes of an encoding key to
// (archive, offset, size).
function readIndices(dataDir) {
  const latest = new Map();
  for (const f of readdirSync(dataDir).filter((f) => f.endsWith('.idx'))) {
    const bucket = f.slice(0, 2);
    const version = parseInt(f.slice(2, 10), 16);
    if (!latest.has(bucket) || latest.get(bucket).version < version) latest.set(bucket, { f, version });
  }
  const map = new Map();
  for (const { f } of latest.values()) {
    const b = readFileSync(join(dataDir, f));
    const headerSize = b.readUInt32LE(0);
    // Header v7: version u16, bucket u8, extra u8, size length, offset length, key length,
    // offset bits.
    const sizeBytes = b[12];
    const offsetBytes = b[13];
    const keySize = b[14];
    const offsetBits = b[15];
    let p;
    p = 8 + headerSize;
    p = (p + 15) & ~15;
    const entriesSize = b.readUInt32LE(p);
    p += 8;
    const entryLen = keySize + offsetBytes + sizeBytes;
    for (let e = p; e + entryLen <= p + entriesSize; e += entryLen) {
      const key = hex(b.subarray(e, e + keySize));
      if (map.has(key)) continue;
      let packed = 0n;
      for (let i = 0; i < offsetBytes; i++) packed = (packed << 8n) | BigInt(b[e + keySize + i]);
      const archive = Number(packed >> BigInt(offsetBits));
      const offset = Number(packed & ((1n << BigInt(offsetBits)) - 1n));
      const size = b.readUInt32LE(e + keySize + offsetBytes);
      map.set(key, { archive, offset, size });
    }
  }
  return map;
}

function blte(buf) {
  if (buf.toString('latin1', 0, 4) !== 'BLTE') throw new Error('not BLTE');
  const headerSize = buf.readUInt32BE(4);
  const chunks = [];
  if (headerSize === 0) {
    chunks.push({ data: buf.subarray(8) });
  } else {
    const count = buf.readUIntBE(9, 3);
    let p = 12;
    let d = headerSize;
    for (let i = 0; i < count; i++) {
      const comp = buf.readUInt32BE(p);
      chunks.push({ data: buf.subarray(d, d + comp) });
      d += comp;
      p += 24;
    }
  }
  const out = [];
  for (const { data } of chunks) {
    const mode = String.fromCharCode(data[0]);
    if (mode === 'N') out.push(data.subarray(1));
    else if (mode === 'Z') out.push(inflateSync(data.subarray(1)));
    else if (mode === 'F') out.push(blte(data.subarray(1)));
    else if (mode === 'E') throw new Error('encrypted BLTE chunk');
    else throw new Error(`unknown BLTE mode ${mode}`);
  }
  return Buffer.concat(out);
}

export function openCasc(root, product) {
  const info = buildInfo(root, product);
  const data = join(root, 'Data');
  const cfgPath = (h) => join(data, 'config', h.slice(0, 2), h.slice(2, 4), h);
  const build = readConfig(cfgPath(info['Build Key']));
  const indices = readIndices(join(data, 'data'));

  const readEKey = (ekey) => {
    const loc = indices.get(ekey.slice(0, 18));
    if (!loc) throw new Error(`encoding key ${ekey} not in local indices`);
    const path = join(data, 'data', `data.${String(loc.archive).padStart(3, '0')}`);
    const fd = openSync(path, 'r');
    const buf = Buffer.alloc(loc.size);
    readSync(fd, buf, 0, loc.size, loc.offset);
    closeSync(fd);
    return blte(buf.subarray(30)); // 30-byte local header: reversed key, size, flags, checksums
  };

  // Encoding: content key -> encoding key.
  const enc = readEKey(build.encoding[1]);
  const ckeySize = enc[3];
  const cPageKB = enc.readUInt16BE(5);
  const cPages = enc.readUInt32BE(9);
  const especSize = enc.readUInt32BE(18);
  let p = 22 + especSize + cPages * 32;
  const c2e = new Map();
  for (let i = 0; i < cPages; i++) {
    const page = p;
    let q = page;
    while (q < page + cPageKB * 1024) {
      const n = enc[q];
      if (n === 0) break;
      const ckey = hex(enc.subarray(q + 6, q + 6 + ckeySize));
      const ekey = hex(enc.subarray(q + 6 + ckeySize, q + 6 + 2 * ckeySize));
      c2e.set(ckey, ekey);
      q += 6 + ckeySize + n * ckeySize;
    }
    p += cPageKB * 1024;
  }

  // Root (TSFM): FileDataID -> content key, preferring entries valid for every locale or enUS.
  const rootBuf = readEKey(c2e.get(build.root[0]));
  const fdid = new Map();
  let r = 0;
  let headerSize = 0;
  let version = 0;
  if (rootBuf.toString('latin1', 0, 4) === 'TSFM') {
    headerSize = rootBuf.readUInt32LE(4);
    version = rootBuf.readUInt32LE(8);
    r = headerSize > 1000 ? 12 : headerSize; // v1 has no header size field
  }
  const ENUS = 0x2;
  while (r < rootBuf.length) {
    const count = rootBuf.readUInt32LE(r);
    let contentFlags, localeFlags;
    if (version >= 2) {
      localeFlags = rootBuf.readUInt32LE(r + 4);
      contentFlags = rootBuf.readUInt32LE(r + 8) | rootBuf.readUInt32LE(r + 12) | (rootBuf[r + 16] << 17);
      r += 17;
    } else {
      contentFlags = rootBuf.readUInt32LE(r + 4);
      localeFlags = rootBuf.readUInt32LE(r + 8);
      r += 12;
    }
    const ids = [];
    let last = -1;
    for (let i = 0; i < count; i++) {
      last = last + 1 + rootBuf.readInt32LE(r + 4 * i);
      ids.push(last);
    }
    r += 4 * count;
    const keys = [];
    for (let i = 0; i < count; i++) keys.push(hex(rootBuf.subarray(r + 16 * i, r + 16 * i + 16)));
    r += 16 * count;
    const noNames = (contentFlags & 0x10000000) !== 0;
    if (!noNames) r += 8 * count;
    const wanted = localeFlags === 0xffffffff || (localeFlags & ENUS) !== 0 || localeFlags === 0;
    for (let i = 0; i < count; i++) if (wanted || !fdid.has(ids[i])) fdid.set(ids[i], keys[i]);
  }

  return {
    build: info.Version,
    has: (id) => fdid.has(id),
    file(id) {
      const ckey = fdid.get(id);
      if (!ckey) throw new Error(`FileDataID ${id} not in root`);
      const ekey = c2e.get(ckey);
      if (!ekey) throw new Error(`content key ${ckey} not in encoding`);
      return readEKey(ekey);
    },
  };
}

export const exists = (root) => existsSync(join(root, '.build.info'));
