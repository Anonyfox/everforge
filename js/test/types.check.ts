// Compile-only usage of the public types (npm run test:types).
import type { Ability, CharacterSpec, Sheet, TooltipResult } from '../everforge.d.ts';
import { ability, item, presets, rng, sheet, talentBuild, tooltip } from '../everforge.js';

const spec: CharacterSpec = { class: 'shaman', race: 'troll', level: 60, talents: '7...05', gear: { mainHand: 19364 } };
const s: Sheet = sheet(spec);
const hw: Ability | null = ability('healing-wave', { class: 'shaman' });
const t: TooltipResult | null = hw ? tooltip(hw.ranks[0].spell, { character: spec }) : null;
if (t?.ok) {
  const text: string = t.text;
  void text;
} else if (t) {
  const missing: string[] = t.missing.map((m) => m.name);
  void missing;
}
const sp: number = item('thunderfury-blessed-blade-of-the-windseeker')?.stats.agility ?? 0;
const healer = presets('shaman').find((p) => p.role === 'Healer');
const code: string = talentBuild('7...05', { level: 40 }).code;
const r = rng(42);
const x: number = r.float() + r.range(1, 2) + (r.chance(0.5) ? 1 : 0) + r.bits32();
void s, sp, healer, code, x;
