// everforge-assets: the icon files Everforge references, as WebP, named by texture.
// Works in Node and in bundlers (Vite, webpack, esbuild and Rollup all resolve
// `new URL(..., import.meta.url)` to an emitted asset).
//
//   import { iconFile, cdnBase } from 'everforge-assets';
//   iconFile(klass('druid').icon)                    // URL of icons/classicon_druid.webp here
//   iconUrl(icon, { base: cdnBase })                 // no copying: jsDelivr serves this version
//   iconUrl(icon, { base: '/static/icons/' })        // after `npx everforge-assets copy public/static/icons`
import pkg from './package.json' with { type: 'json' };

/** This package's version; icons are pinned to it. */
export const version = pkg.version;

/** jsDelivr base URL for this exact version, usable as everforge's `iconUrl(icon, { base })`. */
export const cdnBase = `https://cdn.jsdelivr.net/npm/everforge-assets@${pkg.version}/icons/`;

/** The bundled file for an Everforge icon, or null when the client has no texture name. */
export function iconFile(icon) {
  return icon && icon.name ? new URL(`./icons/${icon.name}.webp`, import.meta.url) : null;
}
