// everforge/node: the images as files, for servers, static site builds and scripts. Node only;
// browsers and bundlers use assetUrl() or import a file (`everforge/assets/roles/tank.webp`).
import { cpSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

// dist/node.{js,cjs} sits next to the package's assets/ folder; js/build.mjs sets __ESM__.
const here = __ESM__ ? dirname(fileURLToPath(import.meta.url)) : __dirname;

/** The package's assets folder: serve it as is (`express.static(assetsDir)`). */
export const assetsDir = join(here, '..', 'assets');

/** An image's or icon's file on disk, or null for an icon without a texture. */
export function assetFile(asset) {
  return asset && asset.path ? join(assetsDir, asset.path) : null;
}

/** Copies every image (and manifest.json) into `dest`, e.g. a static site's public folder. */
export function copyAssets(dest) {
  cpSync(assetsDir, dest, {
    recursive: true,
    filter: (src) => !/\.(ml|mli)$|[/\\]dune$/.test(src),
  });
}
