import test from 'node:test';
import assert from 'node:assert/strict';
import * as E from '../../dist/everforge.js';
import { iconFile, cdnBase, version } from '../../assets/index.js';
import { iconsDir, iconPath } from '../../assets/node.js';

test('everforge-assets resolves icons three ways', () => {
  const icon = E.klass('druid').icon;
  assert.ok(iconFile(icon).href.endsWith('/assets/icons/classicon_druid.webp'));
  assert.equal(iconFile({ name: '' }), null);
  assert.equal(cdnBase, `https://cdn.jsdelivr.net/npm/everforge-assets@${version}/icons/`);
  assert.equal(E.iconUrl(icon, { base: cdnBase }), `${cdnBase}classicon_druid.webp`);
  assert.ok(iconsDir.endsWith('/assets/icons/'));
  assert.equal(iconPath(icon), `${iconsDir}classicon_druid.webp`);
});
