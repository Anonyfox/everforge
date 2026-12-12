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
/** First `n` raw words of the deterministic generator for `seed` (same stream as native). */
export declare function rngWords(seed: number, n: number): number[];
export declare function rngFloats(seed: number, n: number): number[];
