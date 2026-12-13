// Everforge: World of Warcraft: Forever data, rules and simulation.
// Hand-written contract for dist/everforge.{js,cjs,global.js}; js/test/types.test.mjs and
// `npm run test:api` keep it in step with js/entry.mjs.

export interface Build {
  readonly product: string;
  readonly version: string;
  readonly locale: string;
}

export interface Icon {
  /** Client FileDataID. */
  readonly fileDataId: number;
  /** Lower-case texture name, e.g. "spell_nature_healingwavelesser"; "" if unknown. */
  readonly name: string;
  /** Blizzard's original, 56 px. */
  readonly url: string | null;
  /** Wowhead's mirror, 56 px. */
  readonly wowheadUrl: string | null;
  /** Path inside the everforge-assets package ("icons/<name>.webp"). */
  readonly asset: string | null;
}

export type Power = 'Mana' | 'Rage' | 'Focus' | 'Energy' | 'Combo Points' | 'Happiness' | 'Health';

export interface Class {
  /** Client ChrClasses.ID. */
  readonly id: number;
  readonly name: string;
  /** Client token, e.g. "PALADIN". */
  readonly token: string;
  readonly slug: string;
  readonly color: { readonly r: number; readonly g: number; readonly b: number };
  readonly icon: Icon;
  /** Primary first. */
  readonly powers: readonly Power[];
  readonly spellClassSet: number;
}

export interface Race {
  /** Client ChrRaces.ID. */
  readonly id: number;
  readonly name: string;
  readonly token: string;
  readonly slug: string;
  readonly faction: 'Alliance' | 'Horde';
}

export declare const build: Build;
export declare function classes(): readonly Class[];
export declare function races(): readonly Race[];
/** By slug ("paladin") or token ("PALADIN"). */
export declare function klass(key: string): Class | null;
export declare function classById(id: number): Class | null;
export declare function race(slug: string): Race | null;
export declare function raceById(id: number): Race | null;
/**
 * Blizzard's original (default), Wowhead's mirror, or, with `base`, your own copy of the
 * everforge-assets icons: `iconUrl(icon, { base: '/static/icons/' })` gives
 * "/static/icons/<name>.webp".
 */
export declare function iconUrl(
  icon: Pick<Icon, 'fileDataId' | 'name'>,
  opts?: { size?: 'small' | 'medium' | 'large'; cdn?: 'blizzard' | 'wowhead'; base?: string },
): string | null;
export interface SpellEffect {
  readonly index: number;
  /** SPELL_EFFECT_* opcode. */
  readonly opcode: number;
  /** SPELL_AURA_* when the effect applies an aura, else 0. */
  readonly aura: number;
  /** Midpoint value at the spell's level. */
  readonly basePoints: number;
  readonly pointsPerLevel: number;
  readonly pointsPerComboPoint: number;
  /** Total spread as a fraction: rolls cover basePoints × (1 ± variance / 2). */
  readonly variance: number;
  readonly periodMs: number;
  readonly spellPowerCoefficient: number;
  readonly attackPowerCoefficient: number;
  readonly chainTargets: number;
  readonly radiusYards: number;
  readonly triggerSpell: number | null;
  readonly misc: number;
}
export interface SpellCost {
  readonly power: Power;
  /** Client units (Rage in tenths). */
  readonly amount: number;
  readonly perLevel: number;
  readonly perSecond: number;
  readonly percentOfBase: number;
}
export interface Spell {
  readonly id: number;
  readonly name: string;
  /** "Rank 3", or "" */
  readonly rank: string;
  /** Tooltip template with $ tokens. */
  readonly description: string;
  readonly auraDescription: string;
  readonly icon: Icon;
  readonly schoolMask: number;
  readonly level: number;
  readonly baseLevel: number;
  readonly maxLevel: number;
  readonly castTimeMs: number;
  readonly cooldownMs: number;
  readonly gcdMs: number;
  readonly rangeYards: number;
  readonly costs: readonly SpellCost[];
  readonly passive: boolean;
  readonly channeled: boolean;
  readonly effects: readonly SpellEffect[];
}
/** A client spell (one rank) by ID, or null. */
export declare function spell(id: number): Spell | null;
export declare function spellCount(): number;
/** First `n` raw words of the deterministic generator for `seed` (same stream as native). */
export declare function rngWords(seed: number, n: number): number[];
export declare function rngFloats(seed: number, n: number): number[];
/** Formula self-test vector (tests only). */
export declare function _rulesVector(): number[];
/** Tooltip self-test vector (tests only). */
export declare function _tooltipVector(): string[];
export declare function _sheetVector(): number[];
