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

// Server facts, and tooltip inputs by name.
import type { Correction } from '../everforge.d.ts';
import { corrections } from '../everforge.js';
const facts: readonly Correction[] = corrections(779);
const src: [string | null, string | null] = [facts[0].provenance.url, facts[0].provenance.date];
const params: unknown = facts[0].params?.coefficient;
const dm = tooltip(1316709, { baseMana: 1244, home: 'Orgrimmar', overrides: { mcrit: 20 } });
void src, params, dm;

// Images: data objects carry paths; assetUrl and everforge/node turn them into URLs and files.
import type { Image } from '../everforge.d.ts';
import { assetBase, assetUrl, roles, talentTree, version } from '../everforge.js';
import { assetFile, assetsDir, copyAssets } from '../node.js';
const bg: Image | null = talentTree('shaman')?.tabs[2].background ?? null;
const u1: string | null = assetUrl(bg);
const u2: string | null = assetUrl(roles()[0].image, { base: '/everforge/' });
const f: string | null = assetFile(roles()[0].image);
const d: string = assetsDir + assetBase + version;
void u1, u2, f, d, copyAssets;
