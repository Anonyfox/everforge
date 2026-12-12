#!/usr/bin/env node
// Extracts the Rust core's talent modifiers (anonyfox.com data/forever, every
// `TalentModifier { source_effect_id, scope, stat, value }`) into
// test/fixtures/rust/talent-modifiers.jsonl for the rung 4.4 exam: each one must come back from
// the client's own effect row (a spell modifier, an aura, or a documented server rule).
// Run by hand: node scripts/extract-rust-talent-modifiers.mjs ~/projects/QuantumPylonLabs/anonyfox.com/data/forever
import { readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';

const root = process.argv[2];
if (!root) throw new Error('usage: extract-rust-talent-modifiers.mjs <data/forever>');
const files = [];
const walk = (d) => { for (const f of readdirSync(d)) { const p = join(d, f); statSync(p).isDirectory() ? walk(p) : p.endsWith('.rs') && files.push(p); } };
walk(join(root, 'src'));
const out = [];
for (const f of files) {
  const src = readFileSync(f, 'utf8');
  for (const m of src.matchAll(/\bTalentModifier \{/g)) {
    let depth = 0, i = m.index + m[0].length - 1, end = -1;
    for (; i < src.length; i++) { if (src[i] === '{') depth++; else if (src[i] === '}' && --depth === 0) { end = i; break; } }
    const b = src.slice(m.index, end + 1);
    const eff = /source_effect_id: (\d+)/.exec(b);
    const stat = /stat: TalentModifierStat::(\w+)/.exec(b);
    const scope = /scope: TalentModifierScope::(\w+)/.exec(b);
    const scopeText = b.slice(b.indexOf('scope:'), b.indexOf('stat:'));
    const values = /values: &\[([-\d, ]*)\]/.exec(b);
    if (!eff || !stat) continue;
    out.push({
      file: relative(root, f),
      effect: +eff[1],
      stat: stat[1],
      scope: scope ? scope[1] : null,
      scope_spells: [...scopeText.matchAll(/SpellId::new\((\d+)\)/g)].map((x) => +x[1]),
      scope_schools: (/from_client_bits\((\d+)\)/.exec(scopeText) ?? [])[1] ? +/from_client_bits\((\d+)\)/.exec(scopeText)[1] : null,
      values: values ? values[1].split(',').map((x) => x.trim()).filter(Boolean).map(Number) : [],
    });
  }
}
writeFileSync('test/fixtures/rust/talent-modifiers.jsonl', out.map((o) => JSON.stringify(o)).join('\n') + '\n');
console.log(`${out.length} talent modifiers from ${new Set(out.map((o) => o.file)).size} files`);
