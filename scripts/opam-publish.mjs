#!/usr/bin/env node
// Submits a tagged release of the opam package `everforge` to ocaml/opam-repository.
//   1. packs the tag into _build/release/everforge-<version>.tar.gz (git archive, reproducible)
//   2. builds, tests and documents that tarball outside this checkout, as opam does
//   3. attaches it to the GitHub release and checks the served file's sha256 and sha512
//   4. writes the opam file (without `version`, with `url` and checksums) and lints it
//   5. commits it on a branch of the fork <you>/opam-repository and opens or updates the PR
// Once a version is merged its archive must never change; until then a rerun updates the PR.
//
//   node scripts/opam-publish.mjs --dry-run            steps 1, 2 and 4; HEAD if there is no tag
//   node scripts/opam-publish.mjs                      everything, for v<package.json version>
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { join } from 'node:path';
import { gzipSync } from 'node:zlib';

const root = new URL('..', import.meta.url).pathname;
const dryRun = process.argv.includes('--dry-run');
const run = (cmd, args, cwd = root) => execFileSync(cmd, args, { cwd, encoding: 'utf8', maxBuffer: 1 << 28 }).trim();
const show = (cmd, args, cwd = root) => execFileSync(cmd, args, { cwd, stdio: 'inherit' });
const ok = (f) => { try { f(); return true; } catch { return false; } };
const fail = (m) => { console.error(`opam-publish: ${m}`); process.exit(1); };
const hash = (algo, b) => createHash(algo).update(b).digest('hex');

const version = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8')).version;
const tag = `v${version}`;
const repo = 'Anonyfox/everforge';
const upstream = 'ocaml/opam-repository';
const name = `everforge-${version}`;
const url = `https://github.com/${repo}/releases/download/${tag}/${name}.tar.gz`;

const tagged = ok(() => run('git', ['rev-parse', '--verify', '--quiet', `refs/tags/${tag}`]));
if (!tagged && !dryRun) fail(`no tag ${tag}`);
const commit = run('git', ['rev-parse', `${tagged ? tag : 'HEAD'}^{commit}`]);

// 1. Pack.
const out = join(root, '_build/release');
mkdirSync(out, { recursive: true });
const tarball = join(out, `${name}.tar.gz`);
const tar = execFileSync('git', ['archive', '--format=tar', `--prefix=${name}/`, commit], { cwd: root, maxBuffer: 1 << 28 });
writeFileSync(tarball, gzipSync(tar, { level: 9 }));
const bytes = readFileSync(tarball);
console.log(`${tarball}: ${(bytes.length / 1e6).toFixed(1)} MB from ${commit.slice(0, 8)}`);

// 2. Prove the tarball.
const work = mkdtempSync(join(tmpdir(), 'everforge-opam-'));
try {
  run('tar', ['xzf', tarball, '-C', work]);
  const src = join(work, name);
  const opamVersion = /^version: "(.*)"$/m.exec(readFileSync(join(src, 'everforge.opam'), 'utf8'))?.[1];
  if (opamVersion !== version) fail(`everforge.opam says ${opamVersion}, package.json ${version}`);
  show('opam', ['exec', '--', 'dune', 'build', '-p', 'everforge', '-j', '4', '--promote-install-files=false', '@install', '@runtest', '@doc'], src);

  // 4. The opam file for opam-repository.
  const opam = `${readFileSync(join(src, 'everforge.opam'), 'utf8')
    .replace(/^#.*\n/, '')
    .replace(/^version: .*\n/m, '')
    .trimEnd()}
url {
  src: "${url}"
  checksum: [
    "sha256=${hash('sha256', bytes)}"
    "sha512=${hash('sha512', bytes)}"
  ]
}
x-commit-hash: "${commit}"
`;
  const recipe = join(out, `everforge.${version}`, 'opam');
  mkdirSync(join(out, `everforge.${version}`), { recursive: true });
  writeFileSync(recipe, opam);
  show('opam', ['lint', recipe]);
  if (dryRun) {
    console.log(`dry run: would submit ${recipe}`);
    process.exitCode = 0;
  } else await submit(opam);
} finally {
  rmSync(work, { recursive: true, force: true });
}

async function submit(opam) {
  // 3. Attach the tarball and check what GitHub serves.
  if (!ok(() => run('gh', ['release', 'view', tag, '-R', repo])))
    show('gh', ['release', 'create', tag, '-R', repo, '--verify-tag', '--title', tag, '--notes', `See [CHANGELOG.md](https://github.com/${repo}/blob/${tag}/CHANGELOG.md).`]);
  show('gh', ['release', 'upload', tag, tarball, '-R', repo, '--clobber']);
  const res = await fetch(url);
  if (!res.ok) fail(`${url}: HTTP ${res.status}`);
  if (hash('sha512', Buffer.from(await res.arrayBuffer())) !== hash('sha512', bytes)) fail('the served tarball differs');

  // 5. Branch, commit, pull request.
  const owner = run('gh', ['api', 'user', '--jq', '.login']);
  const fork = `${owner}/opam-repository`;
  const branch = `release-${name}`;
  show('gh', ['repo', 'sync', fork, '--source', upstream, '--branch', 'master']);
  const clone = process.env.OPAM_REPO_CLONE ?? join(homedir(), 'git/opam-repository');
  if (!existsSync(clone))
    show('git', ['clone', '--filter=blob:none', '--single-branch', '--branch', 'master', `https://github.com/${fork}.git`, clone]);
  // A worktree of its own: the clone may be in use for another package's release.
  const tree = join(work, 'opam-repository');
  run('git', ['fetch', 'origin', 'master'], clone);
  run('git', ['worktree', 'add', '--force', '-B', branch, tree, 'origin/master'], clone);
  try {
    const known = existsSync(join(tree, 'packages/everforge'));
    const title = `[${known ? 'new release' : 'new package'}] everforge (${version})`;
    const dir = join(tree, 'packages/everforge', `everforge.${version}`);
    mkdirSync(dir, { recursive: true });
    writeFileSync(join(dir, 'opam'), opam);
    run('git', ['add', 'packages/everforge'], tree);
    run('git', ['commit', '-m', title], tree);
    show('git', ['push', '--force', 'origin', branch], tree);
    const open = run('gh', ['pr', 'list', '-R', upstream, '--author', owner, '--head', branch, '--state', 'open', '--json', 'url', '--jq', '.[].url']);
    if (open) return console.log(`updated ${open}`);
    const body = [
      'World of Warcraft: Forever as a pure library: game data, rules, tooltips and character sheets.',
      '',
      `- Homepage: https://github.com/${repo}`,
      `- Changes: https://github.com/${repo}/blob/${tag}/CHANGELOG.md`,
      '- Native OCaml, no Melange; the tests run offline. 64-bit only (`available`).',
      '',
      '🤖 Generated with [Claude Code](https://claude.com/claude-code)',
    ].join('\n');
    show('gh', ['pr', 'create', '-R', upstream, '--base', 'master', '--head', `${owner}:${branch}`, '--title', title, '--body', body]);
  } finally {
    run('git', ['worktree', 'remove', '--force', tree], clone);
  }
}
