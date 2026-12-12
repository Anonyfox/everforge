#!/usr/bin/env node
// Compares every ability rank the Rust core knows (test/fixtures/rust/abilities.jsonl, exported
// from anonyfox.com data/forever at client build 1.60.1.70009) with everforge's generated spells
// (build 1.60.1.71346). Prints a summary and writes test/fixtures/rust/parity-abilities.json with
// every difference, grouped by owner, for review.
//
//   npm run parity:abilities            (builds tools/dump.exe first)
//   node scripts/parity-abilities.mjs --class Shaman
import { readFileSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';

const args = process.argv.slice(2);
const only = args.includes('--class') ? args[args.indexOf('--class') + 1] : null;

const rust = gunzipSync(readFileSync('test/fixtures/rust/abilities.jsonl.gz')).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
const dump = execFileSync('dune', ['exec', '--no-print-directory', 'tools/dump.exe', '--', 'spells'], {
  encoding: 'utf8',
  maxBuffer: 1 << 30,
});
const ours = new Map(dump.trim().split('\n').map((l) => { const s = JSON.parse(l); return [s.id, s]; }));

const num = (re, s) => { const m = re.exec(s); return m ? Number(m[1]) : null; };
const close = (a, b, eps = 1e-6) => Math.abs(a - b) <= eps * Math.max(1, Math.abs(a), Math.abs(b));

// Rust Debug strings -> plain values.
function rustEffects(s) {
  const out = [];
  const re = /Effect \{ source_id: (\d+), target: [^,]+, kind: (\w+)/g;
  let m;
  while ((m = re.exec(s))) {
    const start = m.index;
    const next = s.indexOf('Effect { source_id:', start + 10);
    const body = s.slice(start, next < 0 ? s.length : next);
    out.push({
      id: Number(m[1]),
      kind: m[2],
      opcode: num(/opcode: (-?\d+)/, body),
      aura: num(/aura_opcode: (-?\d+)/, body),
      base_points: num(/base_points: (-?\d+)/, body),
      variance: num(/variance_millionths: (-?\d+)/, body),
      per_level: num(/points_per_level_milli: (-?\d+)/, body),
      sp: num(/spell_power_coefficient_millionths: (-?\d+)/, body),
      ap: num(/attack_power_coefficient_millionths: (-?\d+)/, body),
      period_ms: num(/period_ms: (-?\d+)/, body),
      chain_targets: num(/chain_targets: (-?\d+)/, body),
      trigger: num(/trigger_spell: Some\(SpellId\((\d+)\)\)/, body),
      misc: num(/misc_value: (-?\d+)/, body),
      per_combo: num(/points_per_resource_milli: (-?\d+)/, body),
    });
  }
  return out;
}

function ownerKey(o) {
  const cls = /class_id: (\w+)/.exec(o);
  if (cls) return cls[1];
  if (o.startsWith('Racial')) return 'Racial';
  if (o.startsWith('HunterPet')) return 'Hunter';
  if (o.startsWith('Pet')) return 'Warlock';
  return o.split(' ')[0];
}

const diffs = [];
const add = (r, field, rustV, oursV, note = '') =>
  diffs.push({ owner: ownerKey(r.owner), slug: r.slug, rank: r.rank, spell: r.spell, field, rust: rustV, everforge: oursV, note });

for (const r of rust) {
  if (only && ownerKey(r.owner) !== only) continue;
  const s = ours.get(r.spell);
  if (!s) { add(r, 'missing', r.spell, null, 'spell not in everforge closure'); continue; }
  const cast = num(/cast_ms: (\d+)/, r.cast);
  if (cast !== null && cast !== s.cast_ms) add(r, 'cast_ms', cast, s.cast_ms);
  const maxY = num(/max_yards: (\d+)/, r.cast);
  if (maxY !== null && !close(maxY, s.range[1]) && !close(maxY, s.range[2])) add(r, 'range_max', maxY, s.range.slice(1));
  const cd = num(/spell_ms: (\d+)/, r.cast);
  if (cd !== null && cd !== s.recovery_ms && cd !== s.category_recovery_ms)
    add(r, 'cooldown_ms', cd, [s.recovery_ms, s.category_recovery_ms]);
  const gcd = num(/global: Some\(CategoryCooldown \{ category_id: \d+, recovery_ms: (\d+)/, r.cast);
  if (gcd !== null && gcd !== s.gcd_ms) add(r, 'gcd_ms', gcd, s.gcd_ms);
  // Rust wrote "until cancelled" (-1) as no duration.
  const ourDur = s.duration_ms === -1 ? null : s.duration_ms;
  if ((r.duration_ms ?? null) !== (ourDur ?? null)) add(r, 'duration_ms', r.duration_ms, s.duration_ms);
  if (r.description !== s.description) add(r, 'description', r.description, s.description);
  if ((r.aura_description ?? '') !== s.aura_description) add(r, 'aura_description', r.aura_description, s.aura_description);
  const flat = num(/Flat\((\d+)\)/, r.costs);
  const ourCost = s.costs[0];
  if (flat !== null && (!ourCost || (ourCost.flat !== flat && ourCost.flat !== flat * 10)))
    add(r, 'cost', r.costs, s.costs);
  // Talent spells have no SpellLevels row; their level comes from the talent tier (rung 2.5).
  const noLevels = s.levels.every((l) => l === 0);
  if (!noLevels && r.required_level !== s.levels[0] && r.required_level !== s.levels[1])
    add(r, 'required_level', r.required_level, s.levels);
  const re = rustEffects(r.effects);
  const byId = new Map(s.effects.map((e) => [e.id, e]));
  for (const e of re) {
    if (e.kind !== 'ClientEffect') continue;
    const o = byId.get(e.id);
    if (!o) { add(r, `effect ${e.id}`, 'present', 'absent'); continue; }
    const cmp = (f, rv, ov) => { if (rv !== null && !close(rv, ov, 1e-5)) add(r, `effect ${o.index}.${f}`, rv, ov); };
    cmp('opcode', e.opcode, o.opcode);
    cmp('aura', e.aura, o.aura);
    // Rust stored the rounded integer base; everforge keeps the client's float.
    if (e.base_points !== null && Math.round(o.base_points) !== e.base_points && Math.trunc(o.base_points) !== e.base_points)
      add(r, `effect ${o.index}.base_points`, e.base_points, o.base_points);
    cmp('variance', e.variance, Math.round(o.variance * 1e6));
    cmp('per_level', e.per_level, Math.round(o.per_level * 1000));
    cmp('sp', e.sp, Math.round(o.sp * 1e6));
    cmp('ap', e.ap, Math.round(o.ap * 1e6));
    cmp('period_ms', e.period_ms, o.period_ms);
    cmp('chain_targets', e.chain_targets, o.chain_targets);
    cmp('misc', e.misc, o.misc);
    if ((e.trigger ?? null) !== (o.trigger ?? null)) add(r, `effect ${o.index}.trigger`, e.trigger, o.trigger);
  }
}

const byOwner = {};
for (const d of diffs) (byOwner[d.owner] ??= []).push(d);
const byField = {};
for (const d of diffs) { const f = d.field.replace(/^effect \d+\./, 'effect.'); byField[f] = (byField[f] ?? 0) + 1; }
const ranks = rust.filter((r) => !only || ownerKey(r.owner) === only).length;
console.log(`ranks compared: ${ranks}; differences: ${diffs.length}`);
console.log('by field:', byField);
console.log('by owner:', Object.fromEntries(Object.entries(byOwner).map(([k, v]) => [k, v.length])));
writeFileSync('test/fixtures/rust/parity-abilities.json', JSON.stringify({ ranks, diffs }, null, 1));
