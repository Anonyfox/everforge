#!/usr/bin/env node
// npx everforge copy-assets <dir>   copy every image into a static site's folder
// npx everforge assets-dir          print where the images are
import { assetsDir, copyAssets } from '../dist/node.js';

const [cmd, dest] = process.argv.slice(2);
if (cmd === 'copy-assets' && dest) {
  copyAssets(dest);
  console.log(`everforge: copied the images to ${dest}; link them with assetUrl(image, { base: '<where ${dest} is served>/' })`);
} else if (cmd === 'assets-dir') {
  console.log(assetsDir);
} else {
  console.error('usage: everforge copy-assets <dir> | everforge assets-dir');
  process.exit(1);
}
