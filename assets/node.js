// Node-only helpers: the icon folder on disk, for static servers and site builds.
//   import { iconsDir } from 'everforge-assets/node';
//   app.use('/static/icons', express.static(iconsDir));
import { cpSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

/** Absolute path of the folder holding every icon file. */
export const iconsDir = fileURLToPath(new URL('./icons/', import.meta.url));

/** Absolute path of one icon's file, or null when the client has no texture name. */
export function iconPath(icon) {
  return icon && icon.name ? `${iconsDir}${icon.name}.webp` : null;
}

/** Copy every icon into `dest` (created if missing), e.g. a static site's public folder. */
export function copyIcons(dest) {
  cpSync(iconsDir, dest, { recursive: true });
}
