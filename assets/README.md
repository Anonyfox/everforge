# everforge-assets

Optional companion to `everforge`: every icon the library's data references, as WebP files
named by the client texture (`icons/<name>.webp`, the client's native 64 px), plus
`manifest.json` (FileDataID, name, size, SHA-256, and whether it was extracted from the client
or fetched from Blizzard's render service).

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

OCaml: the opam package `everforge-assets` installs the same files under dune's `share`
section, and `Everforge_assets.dir ()` returns that folder. Link with
`Icon.url ~cdn:(Icon.Self_hosted "/static/icons/")`.

## Credits

The art is Blizzard Entertainment's; this is a fan project. See [NOTICE.md](NOTICE.md).

Built by `npm run assets` in the repository root (PLAN.md, rung 8).
