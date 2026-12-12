#!/usr/bin/env node
// Compares the Rust core's items, sets and pet families (test/fixtures/rust/{items,pets}.jsonl.gz)
// with everforge's: names, levels, icons, weapon damage, use effects, diets, skill lines and
// demon summons. Writes test/fixtures/rust/parity-items.json.
import { readFileSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { execFileSync } from 'node:child_process';

const fx = (f) => gunzipSync(readFileSync(`test/fixtures/rust/${f}`)).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
const dump = (what) => execFileSync('dune', ['exec', '--no-print-directory', 'tools/dump.exe', '--', what], { encoding: 'utf8', maxBuffer: 1 << 28 })
  .trim().split('\n').map((l) => JSON.parse(l));
const ours = new Map(dump('items').map((i) => [i.id, i]));
const diffs = [];
let exact = 0;
const rustItems = fx('items.jsonl.gz').filter((x) => x.id);
for (const r of rustItems) {
  const o = ours.get(r.id);
  if (!o) { diffs.push({ id: r.id, slug: r.slug, field: 'missing' }); continue; }
  const d = [];
  if (r.name !== o.name) d.push(['name', r.name, o.name]);
  if (r.slug !== o.slug) d.push(['slug', r.slug, o.slug]);
  if (r.item_level !== o.item_level) d.push(['item_level', r.item_level, o.item_level]);
  if ((r.required_level ?? 0) !== o.required_level && !(r.required_level === null && o.required_level <= 1)) d.push(['required_level', r.required_level, o.required_level]);
  const icon = Number(/FileDataId\((\d+)\)/.exec(r.icon)?.[1]);
  if (icon && icon !== o.icon) d.push(['icon', icon, o.icon]);
  if (r.weapon && JSON.stringify(r.weapon) !== JSON.stringify(o.weapon)) d.push(['weapon', r.weapon, o.weapon]);
  const cd = /cooldowns: Cooldowns \{ spell_ms: (\d+)/.exec(r.use)?.[1];
  if (cd !== undefined) {
    const use = o.effects.find((e) => e.trigger === 0 || e.trigger === 5);
    const ocd = use ? Math.max(use.cooldown_ms, use.category_cooldown_ms) : null;
    if (Number(cd) !== ocd) d.push(['use_cooldown_ms', Number(cd), ocd]);
  }
  if (d.length === 0) exact++;
  for (const [field, rv, ov] of d) diffs.push({ id: r.id, slug: r.slug, field, rust: rv, everforge: ov });
}
const pets = new Map(dump('pets').map((p) => [p.slug, p]));
// Demons are matched by slug among the demon records (they carry summons, families do not).
let petExact = 0;
for (const r of fx('pets.jsonl.gz')) {
  const o = r.demon ? [...pets.values()].find((p) => p.summons && p.slug === r.slug) : pets.get(r.slug) ?? [...pets.values()].find((p) => p.name === r.name);
  if (!o) { diffs.push({ pet: r.slug, field: 'missing' }); continue; }
  const d = [];
  if (r.hunter_family) {
    if (r.food_mask !== o.diet) d.push(['diet', r.food_mask, o.diet]);
    const lines = [r.skill_line, r.shared_skill_line].filter((x) => x !== null);
    if (JSON.stringify(lines) !== JSON.stringify(o.skill_lines)) d.push(['skill_lines', lines, o.skill_lines]);
    const icon = Number(/FileDataId\((\d+)\)/.exec(r.icon)?.[1]);
    if (icon && icon !== o.icon) d.push(['icon', icon, o.icon]);
  } else {
    const rs = JSON.stringify(r.summons.map((s) => [s[0], s[1]]).sort());
    const os = JSON.stringify(o.summons.slice().sort());
    if (rs !== os) d.push(['summons', rs, os]);
  }
  if (d.length === 0) petExact++;
  for (const [field, rv, ov] of d) diffs.push({ pet: r.slug, field, rust: rv, everforge: ov });
}
console.log(`items: ${rustItems.length} in Rust, ${ours.size} in everforge, ${exact} identical; pets: ${petExact} identical`);
const byField = {};
for (const x of diffs) byField[x.field] = (byField[x.field] ?? 0) + 1;
console.log(byField);
writeFileSync('test/fixtures/rust/parity-items.json', JSON.stringify(diffs, null, 1));
