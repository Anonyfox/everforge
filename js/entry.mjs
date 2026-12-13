// The npm package's single entry. Re-exports the Melange bindings under their JS names.
// Everything is in one module graph that esbuild flattens into one file per format.
import * as b from './generated/js/src/everforge_js.js';

/** Pinned client build the data comes from. */
export const build = b.build;
/** All nine classes. */
export const classes = b.classes;
/** All playable races. */
export const races = b.races;
/** A class by slug ("paladin") or client token ("PALADIN"); null if unknown. */
export const klass = b.klass;
export const classById = b.klass_by_id;
export const race = b.race_by;
export const raceById = b.race_by_id;

/**
 * Link to Blizzard's original icon, Wowhead's mirror, or your own copy of the
 * everforge-assets icons: `iconUrl(icon, { base: '/static/icons/' })`.
 * @param {{fileDataId:number,name:string}} icon
 * @param {{size?:'small'|'medium'|'large', cdn?:'blizzard'|'wowhead', base?:string}} [opts]
 */
export function iconUrl(icon, opts = {}) {
  return b.icon_url(icon.fileDataId, icon.name, opts.size ?? 'large', opts.cdn ?? 'blizzard', opts.base ?? null);
}

/** A client spell by ID (one rank), or null. Cached per ID. */
export const spell = b.spell;
/** Number of spells shipped. */
export const spellCount = b.spell_count;

/** Raw 32-bit words of the deterministic generator (unsigned), for tests and custom sims. */
export function rngWords(seed, n) {
  return Array.from(b.rng_words(seed, n), (w) => w >>> 0);
}
export const rngFloats = b.rng_floats;
/** Formula self-test vector (tests only; same numbers as the native build). */
export const _rulesVector = b.rules_vector;
/** Tooltip self-test vector (tests only; same texts as the native build). */
export const _tooltipVector = b.tooltip_vector;
export const _sheetVector = b.sheet_vector;
