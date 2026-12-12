#!/usr/bin/env node
// Triage of test/fixtures/rust/parity-abilities.json against the Rust core's own client builds.
// For every difference it reads the raw value in the build the Rust file names in its header
// (70009, 70170, 70245, 70291 or 70338; fetched with
//   node ingest/fetch.mjs --version 1.60.1.<build> --tables ...)
// and labels it:
//   client-change   Rust's build matches Rust, 71346 matches everforge: the client changed. Auto-accepted.
//   rust-curated    Rust's build already matches everforge: Rust deliberately differs from its own
//                   client (a correction, an estimate or a bug). Needs review.
//   everforge-read  Neither build's raw value matches everforge: everforge reads it wrong.
//   other           Could not be decided mechanically (text, missing spells, composite fields).
// Writes curation/review/<owner>.diffs.json, the input for the review workers.
import { readFileSync, writeFileSync, mkdirSync, readdirSync, statSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync } from 'node:zlib';

const parseCsv = (text) => {
  const rows = [];
  let row = [], field = '', q = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (q) {
      if (c === '"') { if (text[i + 1] === '"') { field += '"'; i++; } else q = false; }
      else field += c;
    } else if (c === '"') q = true;
    else if (c === ',') { row.push(field); field = ''; }
    else if (c === '\n') { row.push(field); rows.push(row); row = []; field = ''; }
    else if (c !== '\r') field += c;
  }
  if (field || row.length) { row.push(field); rows.push(row); }
  const [h, ...rest] = rows;
  return rest.map((r) => Object.fromEntries(h.map((k, i) => [k, r[i] ?? ''])));
};
// Build 71346 is read with the client's hotfixes applied, as the generator does (D15).
const withHotfixes = (rows, t) => {
  const path = `inputs/wowf-1.60.1.71346/hotfixes/${t}.csv.gz`;
  if (!existsSync(path)) return rows;
  const byId = new Map(rows.map((r) => [r.ID, r]));
  for (const h of parseCsv(gunzipSync(readFileSync(path)).toString('utf8'))) {
    if (h.HotfixStatus === '2') byId.delete(h.ID);
    else if (h.HotfixStatus === '1') {
      const base = byId.get(h.ID) ?? {};
      const merged = { ...base };
      for (const k of Object.keys(h)) if (!k.endsWith('_lang') && !k.startsWith('_') && !k.startsWith('Hotfix')) merged[k] = h[k];
      byId.set(h.ID, merged);
    }
  }
  return [...byId.values()];
};
const load = (build, t) => build === 'new'
  ? withHotfixes(parseCsv(gunzipSync(readFileSync(`inputs/wowf-1.60.1.71346/${t}.csv.gz`)).toString('utf8')), t)
  : parseCsv(gunzipSync(readFileSync(`.cache/reference/wowf-1.60.1.${build}/${t}.csv.gz`)).toString('utf8'));

// Each Rust ability file names the client build it was taken from ("Exact client build
// 1.60.1.70291"); compare against that build, not a single one.
const RUST = `${process.env.HOME}/projects/QuantumPylonLabs/anonyfox.com/data/forever/src`;
const slugBuild = new Map();
const walk = (d) => {
  for (const f of readdirSync(d)) {
    const p = join(d, f);
    if (statSync(p).isDirectory()) walk(p);
    else if (p.endsWith('.rs')) {
      const src = readFileSync(p, 'utf8');
      const b = /client build 1\.60\.1\.(\d+)/.exec(src)?.[1];
      if (!b) continue;
      for (const m of src.matchAll(/slug: "([^"]+)"/g)) if (!slugBuild.has(m[1])) slugBuild.set(m[1], b);
    }
  }
};
walk(RUST);
const indexBy = (rows, k, filter = () => true) => {
  const m = new Map();
  for (const r of rows) if (filter(r)) { const key = Number(r[k]); if (!m.has(key)) m.set(key, r); }
  return m;
};
const builds = {};
for (const b of ['70009', '70170', '70245', '70291', '70338', 'new']) {
  const d0 = (r) => !r.DifficultyID || r.DifficultyID === '0';
  builds[b] = {
    effect: indexBy(load(b, 'SpellEffect'), 'ID'),
    misc: indexBy(load(b, 'SpellMisc'), 'SpellID', d0),
    cast: indexBy(load(b, 'SpellCastTimes'), 'ID'),
    dur: indexBy(load(b, 'SpellDuration'), 'ID'),
    power: indexBy(load(b, 'SpellPower'), 'SpellID'),
    cd: indexBy(load(b, 'SpellCooldowns'), 'SpellID', d0),
    text: indexBy(load(b, 'Spell'), 'ID'),
    levels: indexBy(load(b, 'SpellLevels'), 'SpellID', d0),
    sla: indexBy(load(b, 'SkillLineAbility'), 'Spell'),
  };
}

// Raw client value of a parity field, in the units parity-abilities.mjs compares.
function raw(b, d) {
  const B = builds[b];
  const m = /^effect (\d+)\.(\w+)$/.exec(d.field);
  if (m) {
    const e = [...B.effect.values()].find((r) => Number(r.SpellID) === d.spell && Number(r.EffectIndex) === Number(m[1]) && r.DifficultyID === '0');
    if (!e) return undefined;
    const f = {
      base_points: Number(e.EffectBasePointsF), opcode: Number(e.Effect), aura: Number(e.EffectAura),
      variance: Math.round(Number(e.Variance) * 1e6), per_level: Math.round(Number(e.EffectRealPointsPerLevel) * 1000),
      sp: Math.round(Number(e.EffectBonusCoefficient) * 1e6), ap: Math.round(Number(e.BonusCoefficientFromAP) * 1e6),
      period_ms: Number(e.EffectAuraPeriod), chain_targets: Number(e.EffectChainTargets), misc: Number(e.EffectMiscValue_0),
      trigger: Number(e.EffectTriggerSpell) || null,
    }[m[2]];
    return f;
  }
  const misc = B.misc.get(d.spell);
  switch (d.field) {
    case 'cast_ms': return misc ? Number(B.cast.get(Number(misc.CastingTimeIndex))?.Base ?? 0) : undefined;
    case 'duration_ms': {
      const r = misc && B.dur.get(Number(misc.DurationIndex));
      return r ? Number(r.Duration) : null;
    }
    case 'cooldown_ms': { const r = B.cd.get(d.spell); return r ? Number(r.RecoveryTime) || Number(r.CategoryRecoveryTime) : 0; }
    case 'gcd_ms': { const r = B.cd.get(d.spell); return r ? Number(r.StartRecoveryTime) : 0; }
    case 'description': return B.text.get(d.spell)?.Description_lang;
    case 'aura_description': return B.text.get(d.spell)?.AuraDescription_lang;
    case 'cost': { const r = B.power.get(d.spell); return r ? `${r.ManaCost}|${r.PowerCostPct}` : null; }
    case 'missing': return B.sla.has(d.spell) ? 'in SkillLineAbility' : (B.misc.has(d.spell) ? 'exists, no SkillLineAbility row' : 'absent');
    default: return undefined;
  }
}

const eq = (a, b) => (typeof a === 'number' && typeof b === 'number' ? Math.abs(a - b) <= 1e-6 * Math.max(1, Math.abs(a)) : a === b);
const near = (rust, v) => typeof v === 'number' && typeof rust === 'number' && (eq(rust, v) || Math.round(v) === rust || Math.trunc(v) === rust);
const evNum = (d) => (Array.isArray(d.everforge) ? d.everforge[0] : d.everforge);

const { diffs } = JSON.parse(readFileSync('test/fixtures/rust/parity-abilities.json', 'utf8'));
const out = {};
const counts = {};
for (const d of diffs) {
  const ref = slugBuild.get(d.slug) ?? '70009';
  const old = raw(ref, d), now = raw('new', d);
  let verdict = 'other';
  if (d.field === 'missing') verdict = 'other';
  else if (old !== undefined && now !== undefined) {
    const rustOk = (v) => near(d.rust, v) || v === d.rust;
    const ourOk = (v) => eq(v, evNum(d)) || (typeof v === 'number' && typeof d.everforge === 'object' && d.everforge?.includes?.(v));
    if (d.field === 'cost') verdict = old !== now ? 'client-change' : 'other';
    else if (rustOk(old) && !rustOk(now)) verdict = 'client-change';
    else if (old === now || eq(old, now)) verdict = rustOk(old) ? 'other' : 'rust-curated';
    else if (!ourOk(now)) verdict = 'everforge-read';
  }
  counts[verdict] = (counts[verdict] ?? 0) + 1;
  (out[d.owner] ??= []).push({ ...d, rust_build: `1.60.1.${ref}`, client_rust_build: old, client_71346: now, verdict });
}
mkdirSync('curation/review', { recursive: true });
for (const [owner, list] of Object.entries(out))
  writeFileSync(`curation/review/${owner.toLowerCase()}.diffs.json`, JSON.stringify(list, null, 1));
console.log(counts);
console.log(Object.fromEntries(Object.entries(out).map(([k, v]) => [k, v.filter((x) => x.verdict !== 'client-change').length])));
