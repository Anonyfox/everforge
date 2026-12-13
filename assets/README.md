# everforge-assets

Optional companion to `everforge`: every icon the library's data references (1,019 for build
71346), as lossless WebP named by the client texture (`icons/<name>.webp`, the client's native
64 × 64), plus `manifest.json` (FileDataID, name, size, SHA-256 per file). Every icon is read
from the game client's own files.

The library never needs it: `icon.url` links to Blizzard's originals. Install it when an app
must work offline or serve icons itself. It ships only the icons the library's data references,
so it grows with the curated scope.

## Use

```js
import { iconUrl, klass } from 'everforge';
const icon = klass('druid').icon;

// 1. No copying: jsDelivr serves this exact package version.
import { cdnBase } from 'everforge-assets';
iconUrl(icon, { base: cdnBase });

// 2. A bundler (Vite, webpack, esbuild, Rollup) emits the file and returns its URL.
import { iconFile } from 'everforge-assets';
iconFile(icon).href;

// 3. Serve the folder yourself.
import { iconsDir } from 'everforge-assets/node';
app.use('/static/icons', express.static(iconsDir));
iconUrl(icon, { base: '/static/icons/' });
```

For a static site build, copy the folder once:

```sh
npx everforge-assets copy public/static/icons
```

OCaml: the opam package `everforge-assets` installs the same files in dune's `share` section.
`Everforge_assets.dir ()` returns the folder and `Everforge_assets.icon_path icon` one file; link
to your copy with `Icon.url ~cdn:(Self_hosted "/static/icons/") icon`.

## Credits

The art is Blizzard Entertainment's; this is a fan project. See [NOTICE.md](NOTICE.md).

Built by `npm run assets` in the repository root (`scripts/assets.mjs`), from the installed
client; `npm test` checks that every icon the data references has its file.
