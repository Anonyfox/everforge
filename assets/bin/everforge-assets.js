#!/usr/bin/env node
// npx everforge-assets copy <dir>: copy every icon into a static site's folder.
import { copyIcons, iconsDir } from '../node.js';

const [cmd, dest] = process.argv.slice(2);
if (cmd === 'copy' && dest) {
  copyIcons(dest);
  console.log(`copied icons from ${iconsDir} to ${dest}`);
} else if (cmd === 'path') {
  console.log(iconsDir);
} else {
  console.error('usage: everforge-assets copy <dir> | everforge-assets path');
  process.exit(1);
}
