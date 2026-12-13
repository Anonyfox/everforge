// Builds the npm package's dist/ from the Melange output: ONE self-contained file per format,
// no chunks and no subpath bundles.
//   dist/everforge.js         ESM (Node, bundlers, <script type="module">)
//   dist/everforge.cjs        CommonJS (require)
//   dist/everforge.global.js  IIFE for a plain <script>, exposes globalThis.Everforge
//   dist/everforge.d.ts       hand-written types (js/everforge.d.ts), also as .d.cts
// Prints sizes; `npm run budgets` checks them against budgets.json.
import { execFileSync } from 'node:child_process';
import { copyFile, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { dirname, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';
import { build } from 'esbuild';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
execFileSync('dune', ['build', '@melange'], { cwd: root, stdio: 'inherit' });

// The entry must sit next to the generated tree so relative and node_modules imports resolve.
const staged = resolve(root, '_build/default/js/entry.mjs');
await writeFile(staged, await readFile(resolve(here, 'entry.mjs')));

// Melange emits bare `everforge/...` and `melange/...` imports; point them at the generated tree
// (a bare `everforge` would otherwise resolve to this repository's own package.json).
const modules = resolve(root, '_build/default/js/generated/node_modules');
const melange = {
  name: 'melange',
  setup(b) {
    b.onResolve({ filter: /^(everforge|melange)(\.[\w.]+)?\// }, (a) => ({ path: resolve(modules, a.path) }));
  },
};

// Deferred data (Data's lazy tables, gen/everforge_gen.ml) must stay deferred in the bundle.
// Melange writes a lazy body as `VAL: (function () {...})`, and V8 compiles a parenthesized
// function eagerly at load (its guess for an immediately invoked one), which is most of the
// cold-import cost. Dropping the parentheses leaves V8 to pre-parse the body until first use.
// The rewrite is exact: as many openings as closings, or the build fails.
const lazyData = {
  name: 'lazy-data',
  setup(b) {
    b.onLoad({ filter: /everforge\.data\/[a-z0-9_]+\.js$/ }, async (a) => {
      const src = await readFile(a.path, 'utf8');
      const open = src.split('VAL: (function () {').length - 1;
      if (open === 0) return undefined;
      const close = src.split('\n  })\n};').length - 1;
      if (open !== close) throw new Error(`${a.path}: ${open} lazy openings, ${close} closings`);
      return { contents: src.replaceAll('VAL: (function () {', 'VAL: function () {').replaceAll('\n  })\n};', '\n  }\n};'), loader: 'js' };
    });
  },
};

const dist = resolve(root, 'dist');
await rm(dist, { recursive: true, force: true });
await mkdir(dist, { recursive: true });

const common = {
  entryPoints: [staged],
  bundle: true,
  minify: true,
  treeShaking: true,
  legalComments: 'none',
  metafile: true,
  logLevel: 'warning',
  plugins: [lazyData, melange],
};
const outputs = [
  { outfile: 'everforge.js', format: 'esm', platform: 'neutral', target: 'es2020' },
  { outfile: 'everforge.cjs', format: 'cjs', platform: 'node', target: 'node18' },
  { outfile: 'everforge.global.js', format: 'iife', platform: 'browser', target: 'es2020', globalName: 'Everforge' },
];
for (const o of outputs) {
  const out = resolve(dist, o.outfile);
  const { outfile: _, ...opts } = o;
  await build({ ...common, ...opts, outfile: out });
  const bytes = await readFile(out);
  console.log(`${relative(root, out).padEnd(28)} ${String(bytes.length).padStart(9)} B  ${String(gzipSync(bytes).length).padStart(8)} B gz`);
}
await copyFile(resolve(here, 'everforge.d.ts'), resolve(dist, 'everforge.d.ts'));
await copyFile(resolve(here, 'everforge.d.ts'), resolve(dist, 'everforge.d.cts'));
