#!/usr/bin/env node
// The tooltip exam: names the reason for every tooltip where everforge differs from a reference.
// Run by hand after `dune build` (it needs .cache, never runs in tests):
//
//   (cd test && ../_build/default/test/tooltip_dump.exe > ../.cache/tooltips-everforge.jsonl)
//   node scripts/classify-tooltip-differences.mjs
//
// Inputs: everforge's renders (.cache/tooltips-everforge.jsonl), the Rust core's renders
// (test/fixtures/rust/tooltips.jsonl), Forever's rendered tooltips from 60.tools
// (test/fixtures/tooltips/spells.jsonl), the builds the Rust core read (.cache/reference/70009,
// 70338) and this build's raw and hotfix tables. Outputs, reviewed and committed:
//
//   test/fixtures/rust/tooltip-differences.tsv     spell, text, mode, category
//   test/fixtures/tooltips/spells-differences.tsv  spell, category
//   test/fixtures/tooltips/talents-differences.tsv class, talent, rank, category
//
// test/tooltip_test.ml then checks every other row is equal (after the conventions it
// normalises) and every listed row still differs. An "unexplained" category fails the exam.
import { readFileSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';

const root = new URL('..', import.meta.url).pathname;
const jsonl = (p) => readFileSync(root + p, 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l));
const table = (p) => {
  const text = gunzipSync(readFileSync(root + p)).toString('utf8');
  const rows = [[]];
  // Quoted fields hold commas, doubled quotes and newlines (Spell.Description_lang).
  for (const m of text.matchAll(/(?:"((?:[^"]|"")*)"|([^,\n]*))(,|\n|$)/g)) {
    rows.at(-1).push(m[1] !== undefined ? m[1].replaceAll('""', '"') : m[2]);
    if (m[3] === '\n') rows.push([]);
    if (m[3] === '') break;
  }
  const h = rows.shift();
  return rows.filter((v) => v.length === h.length).map((v) => Object.fromEntries(h.map((k, i) => [k, v[i]])));
};

const spells = new Map(jsonl('.cache/dump/spells.jsonl').map((s) => [s.id, s]));
const rendered = jsonl('.cache/tooltips-everforge.jsonl');
const mine = new Map(rendered.filter((r) => r.text).map((r) => [`${r.spell}/${r.text}`, r]));
const talentRenders = new Map(rendered.filter((r) => r.talent_node).map((r) => [`${r.class}/${r.name}`, r]));

// {1 What changed since the builds the Rust core read}
const oldBuild = (b) => {
  const P = `.cache/reference/wowf-1.60.1.${b}/`;
  const eff = new Map();
  for (const r of table(P + 'SpellEffect.csv.gz')) {
    if (r.DifficultyID !== '0') continue;
    const id = +r.SpellID;
    if (!eff.has(id)) eff.set(id, new Map());
    eff.get(id).set(+r.EffectIndex, {
      opcode: +r.Effect, aura: +r.EffectAura, base_points: +r.EffectBasePointsF, per_level: +r.EffectRealPointsPerLevel,
      variance: +r.Variance, period_ms: +r.EffectAuraPeriod, sp: +r.EffectBonusCoefficient, ap: +r.BonusCoefficientFromAP,
      chain_amplitude: +r.EffectChainAmplitude, trigger: +r.EffectTriggerSpell || null,
    });
  }
  const dur = new Map(table(P + 'SpellDuration.csv.gz').map((r) => [r.ID, +r.Duration]));
  const misc = new Map();
  for (const r of table(P + 'SpellMisc.csv.gz')) if (r.DifficultyID === '0') misc.set(+r.SpellID, dur.get(r.DurationIndex) ?? null);
  const levels = new Map();
  for (const r of table(P + 'SpellLevels.csv.gz'))
    if (r.DifficultyID === '0') levels.set(+r.SpellID, [+r.BaseLevel, +r.SpellLevel, +r.MaxLevel]);
  return { eff, misc, levels };
};
const OLD = ['70009', '70338'].map(oldBuild);
const near = (a, b) => (a ?? 0) === (b ?? 0) || Math.abs((a ?? 0) - (b ?? 0)) < 1e-4;
const changedSince = (id) => {
  const s = spells.get(id);
  if (!s) return true;
  return OLD.some(({ eff, misc, levels }) => {
    if (!eff.has(id) && !misc.has(id)) return true;
    for (const e of s.effects) {
      const o = eff.get(id)?.get(e.index);
      if (!o) return true;
      for (const k of ['opcode', 'aura', 'base_points', 'per_level', 'variance', 'period_ms', 'sp', 'ap', 'chain_amplitude'])
        if (!near(e[k], o[k])) return true;
      if ((e.trigger ?? null) !== (o.trigger ?? null)) return true;
    }
    const d = s.duration_ms, od = misc.get(id);
    const none = (x) => x == null || x <= 0;
    if (!(none(d) && none(od)) && d !== od) return true;
    const l = levels.get(id);
    return l ? l.some((x, i) => x !== s.levels[i]) : false;
  });
};

// {1 What hotfixes changed in this build}
const hotfixed = new Set();
{
  const raw = new Map(table('inputs/wowf-1.60.1.71619/SpellEffect.csv.gz').map((r) => [r.ID, r]));
  for (const r of table('inputs/wowf-1.60.1.71619/hotfixes/SpellEffect.csv.gz')) {
    if (!r.SpellID) continue;
    const o = raw.get(r.ID);
    const cols = ['Effect', 'EffectAura', 'EffectBasePointsF', 'EffectRealPointsPerLevel', 'EffectAuraPeriod', 'EffectTriggerSpell', 'Variance'];
    if (!o || cols.some((c) => Math.abs(+o[c] - +r[c]) > 1e-6)) hotfixed.add(+r.SpellID);
  }
  const rawMisc = new Map(table('inputs/wowf-1.60.1.71619/SpellMisc.csv.gz').map((r) => [r.ID, r]));
  for (const r of table('inputs/wowf-1.60.1.71619/hotfixes/SpellMisc.csv.gz')) {
    const o = rawMisc.get(r.ID);
    if (r.SpellID && o && o.DurationIndex !== r.DurationIndex) hotfixed.add(+r.SpellID);
  }
}

// {1 What changed between the build 60.tools rendered (71346) and this one}
const moved = new Set();
{
  const P = '.cache/reference/wowf-1.60.1.71346/', Q = 'inputs/wowf-1.60.1.71619/';
  for (const [name, key, cols] of [
    ['SpellEffect', 'SpellID', ['Effect', 'EffectAura', 'EffectBasePointsF', 'EffectRealPointsPerLevel', 'EffectAuraPeriod', 'EffectTriggerSpell', 'Variance']],
    ['SpellMisc', 'SpellID', ['DurationIndex', 'RangeIndex']],
    ['Spell', 'ID', ['Description_lang']],
  ]) {
    const old = new Map(table(`${P}${name}.csv.gz`).map((r) => [r.ID, r]));
    for (const r of table(`${Q}${name}.csv.gz`)) {
      const o = old.get(r.ID);
      if (!o || cols.some((c) => o[c] !== r[c])) moved.add(+r[key]);
    }
  }
  // Talents also change through their curves: definition -> effect curve -> points.
  const curve = (dir) => {
    const points = new Map();
    for (const r of table(`${dir}CurvePoint.csv.gz`)) points.set(r.CurveID, `${points.get(r.CurveID) ?? ''}|${r.Pos_0},${r.Pos_1}`);
    const by = new Map();
    for (const r of table(`${dir}TraitDefinitionEffectPoints.csv.gz`))
      by.set(r.TraitDefinitionID, `${by.get(r.TraitDefinitionID) ?? ''};${r.EffectIndex}:${points.get(r.CurveID)}`);
    return by;
  };
  const before = curve(P), now = curve(Q);
  for (const r of table(`${Q}TraitDefinition.csv.gz`)) if (before.get(r.ID) !== now.get(r.ID)) moved.add(+r.SpellID);
}

// {1 Conventions both sides may differ in} (test/tooltip_test.ml normalises the same way)
const norm = (s) => s.replace(/\r\n/g, '\n').replace(/[ \t]+/g, ' ').trim();
const NUM = /-?\d+(?:\.\d+)?/g;
const conv = (s) =>
  norm(s)
    .replace(/\b(\d+) min\b(?!utes)/g, (m, n) => (+n >= 60 && +n % 60 === 0 ? `${+n / 60} hour${+n === 60 ? '' : 's'}` : m))
    .replace(/ sec seconds/g, ' seconds')
    .replace(/ sec second/g, ' second');
const close = (a, b, tol) => {
  a = conv(a); b = conv(b);
  if (a.replace(NUM, '#') !== b.replace(NUM, '#')) return false;
  const x = a.match(NUM) ?? [], y = b.match(NUM) ?? [];
  return x.every((v, i) => Math.abs(+v - +y[i]) <= Math.max(tol, 1e-4 * Math.max(1, Math.abs(+v), Math.abs(+y[i]))));
};
const refs = (src, self) => new Set([self, ...[...src.matchAll(/\$(\d{2,})[a-zA-Z]/g)].map((m) => +m[1])]);
const weaponStrike = (s) => {
  const ops = new Set(s.effects.map((e) => e.opcode));
  return ops.has(31) && [17, 58, 121].some((o) => ops.has(o));
};
const powerTerms = (t) => (t.match(/(spell|attack) power ×/g) ?? []).length;
const levelTerms = (t) => (t.match(/character level/g) ?? []).length;

// Effects that grow from the spell's own level where the references start at level 1; settled by
// hand against Forever's sheets (the generator keeps the reasons in curation/).
const growth = new Set([468766, 444681, 9452]);

// {1 The Rust core}
// Abilities whose Rust record carried a hand-written tooltip resolver.
const resolvers = new Set(readFileSync(root + '.cache/tooltip-resolvers.txt', 'utf8').split('\n').filter(Boolean));
const rustRows = [];
const counts = {};
const bump = (k) => (counts[k] = (counts[k] ?? 0) + 1);
for (const r of jsonl('test/fixtures/rust/tooltips.jsonl')) {
  const e = mine.get(`${r.spell}/${r.text}`);
  if (!spells.has(r.spell)) { bump('spell gone'); continue; }
  const sp = spells.get(r.spell);
  const src71346 = r.text === 'description' ? sp.description : sp.aura_description;
  if (src71346 !== r.source) { bump('template changed'); continue; }
  if (!e) continue; // empty on both sides
  const s = spells.get(r.spell);
  for (const mode of ['formula', 'bare']) {
    const rv = mode === 'formula' ? r.formula.ok : r[mode].ok;
    if (rv == null) continue;
    const ev = mode === 'formula' ? e.formula : e[mode].ok;
    const tol = mode === 'formula' ? 0 : 0.0051;
    if (ev != null && close(ev, rv, tol)) continue;
    const src = r.source;
    const R = refs(src, r.spell);
    let c;
    if (resolvers.has(r.slug)) c = 'rust-resolver';
    else if (ev != null && close(ev, rv.replace(/ -(\d)/g, ' $1'), tol)) c = 'bare-token-sign';
    else if (weaponStrike(s) && /\$s1/.test(src)) c = 'weapon-percent';
    else if ([...R].some(changedSince)) c = 'data-changed';
    else if (/about \d/.test(rv)) c = 'rust-about';
    else if (/\$\/10;/.test(src)) c = 'rust-rage-tenths';
    else if (ev != null && powerTerms(ev) > powerTerms(rv)) c = 'client-coefficient';
    else if (ev != null && / Actual amount varies\.$/.test(ev) && !/ Actual amount varies\.$/.test(rv)) c = 'variance';
    else if (ev != null && mode === 'bare' && / to \d/.test(ev) && !/ to \d/.test(rv)) c = 'variance';
    else if (/÷ 1\b|\(1\+0 ÷ 100\)|if effect \d value|× \(\d+ ÷ 100\)/.test(rv)) c = 'rust-expression';
    else if (ev != null && mode === 'formula' && levelTerms(ev) > levelTerms(rv)) c = 'rust-drops-level-growth';
    else if (growth.has(r.spell)) c = 'rust-growth-from-spell-level';
    else if (R.size > 1) c = 'helper-terms';
    else c = 'unexplained';
    bump(`${mode}: ${c}`);
    rustRows.push([r.spell, r.text, mode, c]);
  }
}
writeFileSync(
  root + 'test/fixtures/rust/tooltip-differences.tsv',
  'spell\ttext\tmode\tcategory\n' + rustRows.map((r) => r.join('\t')).join('\n') + '\n',
);

// {1 Forever's tooltips on 60.tools}
const sixty = [];
for (const r of jsonl('test/fixtures/tooltips/spells.jsonl')) {
  const t = r.description;
  if (/(^|\s)\?(\s|$|%|[.,;])/.test(t) || t.includes('$')) continue; // 60.tools could not render it
  const e = mine.get(`${r.spell}/description`);
  if (!e) continue;
  const at = e.at[String(r.level ?? Math.max(1, e.base_level))];
  if (at?.ok != null && norm(at.ok) === norm(t)) continue;
  const s = spells.get(r.spell), src = e.source;
  const R = refs(src, r.spell);
  let c;
  if ([...R].some((x) => moved.has(x))) c = 'changed-in-71619';
  else if (/\$v\b/.test(src)) c = '60tools-v-as-zero';
  else if (/\$z\b/.test(src)) c = 'hearthstone-destination';
  else if (/\$m\d\/-/.test(src)) c = '60tools-drops-m-sign';
  else if (weaponStrike(s)) c = 'weapon-percent';
  else if ([...R].some((x) => hotfixed.has(x))) c = 'hotfixed';
  else if (growth.has(r.spell)) c = '60tools-growth-from-spell-level';
  else if (R.size > 1) c = '60tools-helper-at-own-level';
  else c = 'unexplained';
  bump(`60.tools: ${c}`);
  sixty.push([r.spell, c]);
}
writeFileSync(
  root + 'test/fixtures/tooltips/spells-differences.tsv',
  'spell\tcategory\n' + sixty.map((r) => r.join('\t')).join('\n') + '\n',
);
// {1 Forever's talent tooltips on 60.tools}
const talentDiffs = [];
const strip = (t) => t.replace(/\|[cC][0-9a-fA-F]{8}|\|[rR]/g, '').replace(/\\r\\n/g, '\n');
for (const t of jsonl('test/fixtures/tooltips/talents.jsonl')) {
  const m = talentRenders.get(`${t.class}/${t.name}`);
  if (!m) { bump('talents: no node'); continue; }
  t.descriptions.forEach((raw, i) => {
    const txt = strip(raw);
    if (/(^|\s)\?(\s|$|%|[.,;])/.test(txt) || txt.includes('$')) return;
    const o = m.ranks[i];
    if (o?.ok != null && norm(o.ok) === norm(txt)) return;
    let c;
    if ([...refs(spells.get(m.spell)?.description ?? '', m.spell)].some((x) => moved.has(x))) c = 'changed-in-71619';
    else if (o?.ok != null && norm(o.ok) === norm(txt.replace(/ -(\d)/g, ' $1'))) c = '60tools-sign-in-expression';
    else if (o?.err && /\$a\d: no radius/.test(o.err)) c = 'template-reads-removed-effect';
    else if (/by up to 0\b/.test(txt)) c = '60tools-prints-zero';
    else if (growth.has(m.spell)) c = '60tools-growth-from-spell-level';
    else if (t.name === 'Blood Splatter') c = '60tools-older-data'; // client 4000/6000 ms, raw and hotfix alike
    else c = 'unexplained';
    bump(`talents: ${c}`);
    talentDiffs.push([t.class, t.name, i + 1, c]);
  });
}
writeFileSync(
  root + 'test/fixtures/tooltips/talents-differences.tsv',
  'class\ttalent\trank\tcategory\n' + talentDiffs.map((r) => r.join('\t')).join('\n') + '\n',
);
console.log(Object.entries(counts).sort().map(([k, v]) => `${k}: ${v}`).join('\n'));
