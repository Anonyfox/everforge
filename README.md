<div align="center">

<img src="https://raw.githubusercontent.com/Anonyfox/everforge/main/.github/assets/banner.png" alt="everforge: a fox peeking over an anvil in a ring of forge flame" width="560" />

### World of Warcraft: Forever, as a library.

Every class, spell rank, talent and curated item of the game, its formulas, its tooltips and its
character sheet. Read from the official client, checked against thousands of real characters,
and free for anyone to build on.

[![npm](https://img.shields.io/npm/v/everforge?style=flat-square&color=f07a1a)](https://www.npmjs.com/package/everforge)
[![client](https://img.shields.io/badge/client-wowf%201.60.1.71346-5b4fd6?style=flat-square)](#how-exact-it-is)
[![OCaml](https://img.shields.io/badge/OCaml-5.3%2B-ec6813?style=flat-square&logo=ocaml&logoColor=white)](https://ocaml.org/)
[![TypeScript types](https://img.shields.io/badge/types-included-3178c6?style=flat-square&logo=typescript&logoColor=white)](js/everforge.d.ts)
[![License: MIT](https://img.shields.io/badge/license-MIT-2ea44f?style=flat-square)](LICENSE)
[![Sponsor](https://img.shields.io/badge/sponsor-%E2%99%A5-db61a2?style=flat-square&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/Anonyfox)

</div>

---

Every Forever tool rebuilds the same foundations: a talent calculator, a sim, a gear planner, a
guide site with tooltips, a Discord bot. Each one scrapes the same client tables, guesses the same
formulas and goes stale on the same hotfix. **everforge is the shared foundation, kept up to date
in one place:** the game's data and rules as plain functions you can trust, so your project can
start at the fun part.

**One codebase, three ways in:**

| | Use it for | What you get |
| --- | --- | --- |
| 🧮 **OCaml** | Serious number crunching: sims, stat weights, build search, millions of sheets | Native code, typed IDs, a level 60 character sheet in about 56 µs |
| 🌐 **Node.js** | Websites, APIs, static site builds, bots | `npm install everforge`: one self-contained, typed bundle (ESM and CommonJS) |
| ✨ **Browser** | Interactive widgets: tooltips, talent planners, character sheets right on the page | One `<script type="module">` import, no build step, no server |

All three run **the same code** (OCaml, compiled to JavaScript by
[Melange](https://melange.re)), and the test suite proves they agree bit for bit.

## Quick start

### Node.js and bundlers

```sh
npm install everforge
```

```js
import { ability, sheet, tooltip, formula, talentBuild, presets } from 'everforge';

const shaman = { class: 'shaman', race: 'troll', level: 60, talents: '7...05', gear: { mainHand: 270018 } };

sheet(shaman).mana;                                        // 2485

const wave = ability('healing-wave', { class: 'shaman' }).ranks.at(-1).spell;
tooltip(wave, { character: shaman }).text;
// "Heals a friendly target for 1508 to 1722."
formula(wave);
// "Heals a friendly target for 1615 + (min(character level, 65) − 60) × 5.5 + spell power × 0.857.
//  Actual amount varies."

talentBuild('7...05', { level: 12 }).errors;               // ["5 talent points spent, 3 available at this level"]
presets('shaman').find((p) => p.role === 'Healer' && p.level === 60).character;
// a typical real level 60 Restoration Shaman, ready for sheet() and tooltip()
```

Every spell also brings what the client does not say: the server's own rules, each with its source.

```js
import { corrections } from 'everforge';

const [fact] = corrections(779);      // Swipe rank 1; [] for a spell without any
fact.rule;                            // "attack_power_coefficient"
fact.params;                          // { effect: 0, coefficient: 0.03 }
fact.values;                          // [] here; one number per rank for rules such as "proc_chance"
fact.provenance.kind;                 // "official", "measured", "client", "estimate" or "assumption"
fact.provenance.url;                  // Blizzard's note; fact.provenance.date: "2026-10-01"
fact.note;                            // how it was settled
```

A tooltip that needs something you did not pass says so instead of guessing: `tooltip(id).missing`
names each input. Pass it as `spirit`, `baseMana`, `home` and so on, or by name in
`overrides: { mcrit: 20, mws: 2.6 }`. A `character` brings nearly all of them.

### Straight in the browser

No install, no bundler. This is a complete, working tooltip widget:

```html
<div id="spell"></div>
<script type="module">
  import { ability, spell, tooltip, assetUrl } from 'https://cdn.jsdelivr.net/npm/everforge@0.1/dist/everforge.js';

  const fireball = spell(ability('fireball', { class: 'mage' }).ranks.at(-1).spell);
  document.querySelector('#spell').innerHTML = `
    <img src="${assetUrl(fireball.icon)}" width="36" height="36" alt="">
    <strong>${fireball.name}</strong> ${fireball.rank}
    <p>${tooltip(fireball.id, { spellPower: 300 }).text}</p>`;
  // Hurls a fiery ball that causes 725 to 841 Fire damage and an additional 60 Fire damage over 8 sec.
</script>
```

Prefer a plain `<script>` tag? `everforge/global` exposes everything as `window.Everforge`.

### OCaml

```sh
opam install everforge   # native only, no Melange or Node needed
```

```ocaml
open Everforge

let talents = Talents.of_string "7...05" |> Result.get_ok
let gear = Loadout.(equip empty Main_hand (Id.Item.v 270018)) |> Result.get_ok

let sheet =
  Character.make ~class_:Class.shaman ~race:Race.troll ~level:60 ~talents ~gear ()
  |> Sheet.of_character

let () =
  let hw = Ability.by_slug ~class_:Class.shaman "healing-wave" |> Option.get in
  let rank = Ability.highest_rank hw ~level:60 |> Option.get in
  match Sheet.tooltip sheet (Ability.spell rank) with
  | Ok text -> print_endline text            (* Heals a friendly target for 1508 to 1722. *)
  | Error missing -> ignore missing          (* inputs the template needs, by name *)
```

The facade [`lib/everforge.ml`](lib/everforge.ml) lists every module, layer by layer. In
[`examples/`](examples) you'll find runnable programs, and `dune test` runs them too.

## What's inside

| | |
| --- | --- |
| **Classes and races** | 9 classes and 10 races with colours, powers, the classes each race may play, portraits |
| **Spells** | 4,665: every rank of every class, racial, pet and talent spell, with effects, costs, cooldowns, ranges and durations |
| **Abilities** | 1,329 rank families ("Healing Wave", ranks 1 to 10), each with learn levels and evidence that Forever players can learn it |
| **Talents** | 467 nodes in 9 trees, per-rank values from the client's curves, build codes, legality per level |
| **Items** | 69 curated items, 3 sets and 333 enchants with derived stats ([curation/scope](curation/scope)) |
| **Rules** | Attributes and base stats, armor, attack tables, resistances, threat, regeneration and rage, spell scaling and downranking, item stats, weapon damage, movement: `rules` in JavaScript |
| **Tooltips** | Every template rendered as the client prints it, with numbers for any inputs, for a character, or as formulas |
| **Character sheets** | Health, mana, attributes, attack and spell power, crit, hit, haste, avoidance, resistances, regeneration, weapons |
| **Server facts** | 244 rules and numbers the client lacks (threat, coefficients, proc chances), each with source, date and note: `corrections(id)`, in OCaml `Correction` |
| **Presets** | 101 typical real characters per class, role and level band, ready to compute with |
| **Images** | 1,090 images from the client: every icon the data uses, class and race portraits, faction emblems, talent backgrounds, role, school and resistance icons |
| **Random numbers** | A seeded generator with the same stream in OCaml and JavaScript, so a sim gives equal results natively and in the browser |

Every entity uses Blizzard's own IDs, so it links straight to the game, the Battle.net API
and every database site.

## How exact it is

Nothing here is written from memory of Classic. Every value comes from the Forever client (build
`wowf 1.60.1.71346`, with Blizzard's hotfixes) or from evidence with a named source, and the test
suite checks it against the game:

- **Tooltips:** 1,315 spell and 1,208 talent-rank tooltips equal Forever's own, as
  [60.tools](https://60.tools) renders them from the same client. Every difference has a named
  cause. Item tooltips: 458 values, 0 mismatches.
- **Character sheets:** 2,513 real Forever characters from Blizzard's Profile API, with their
  talents and gear, against the sheet the game reports. Per field, 84% (health, which logs out
  below maximum) to 100% (Defense) are exact. What remains is logout state: buffs, auras,
  current health.
- **Talents:** 2,000 real builds are legal at their level and read back from their codes.
- **Server facts the client lacks** (threat, coefficients, Forever's own changes) come from
  Forever combat logs and Blizzard's notes, each with its source
  ([curation/corrections.tsv](curation/corrections.tsv)).
- **OCaml and JavaScript agree bit for bit** on 1,039 formula values, 2,227 tooltips and every
  preset's sheet.

What is still an estimate, and what would settle it:
[curation/review/corrections/MEASURE.md](curation/review/corrections/MEASURE.md).

## Images

Every entity carries its images as plain data: `{ path, width, height }` (lossless WebP, as
the client draws them). Icons are 64 × 64, portraits 128 × 128 and talent backgrounds 320 × 384.

```js
import { assetUrl, talentTree, races, roles } from 'everforge';

const resto = talentTree('shaman').tabs[2];
assetUrl(resto.background);   // https://cdn.jsdelivr.net/npm/everforge@0.1.0/assets/talents/shaman/restoration.webp
assetUrl(resto.icon);         // the tab's icon
races()[0].portraits.female;  // { path: 'races/human-female.webp', width: 128, height: 128 }
roles();                      // tank, healer, damage, each with the group finder's icon
```

Choose how they load. There is nothing else to configure:

| Where | How |
| --- | --- |
| Anywhere, no setup | `assetUrl(image)`: jsDelivr, pinned to the installed version |
| Your own server or CDN | `npx everforge copy-assets public/everforge` once per release, then `assetUrl(image, { base: '/everforge/' })` |
| A bundler (Vite, webpack, esbuild, Rollup) | `import tank from 'everforge/assets/roles/tank.webp'`: the bundler emits and hashes that one file |
| Node (servers, site builds) | `import { assetsDir, assetFile, copyAssets } from 'everforge/node'`, e.g. `express.static(assetsDir)` |
| OCaml | opam installs the same files; `Everforge_assets.file image` gives the path (library `everforge.assets`) |

The JavaScript bundle holds only the paths. An image is fetched, emitted or copied only when you
use it.

## Fast enough for every keystroke

| | Native OCaml | Node.js |
| --- | --- | --- |
| A spell by ID | ~30 ns | ~50 ns |
| A full level 60 character sheet | ~56 µs | ~230 µs |
| Import (data tables parse on first use) | | ~35 ms |
| Bundle | | ~670 KB gzipped, one file, no dependencies |

`npm run budgets` checks these limits on every release.

## What it is not

It is not a simulator. everforge is the foundation: exact data and rules. Fights, rotations and
optimisers are built on top of it, in your code, and `Rng` makes them reproducible in both
languages. Expect the library to grow exactly where your tool needs a missing rule or lookup.

## Staying current

Each release names the client build its data comes from. A new Forever patch means a new
snapshot of the client tables (`npm run ingest`), a regenerated library and the whole exam run
again. Nothing is copied from wikis by hand. See [CHANGELOG.md](CHANGELOG.md).

## Contributing

This is a community project, and the most valuable contribution is **evidence**: a combat log, a
screenshot or a Blizzard note that shows the game doing something everforge gets wrong. Open an
issue with it, and the fix comes with a test that checks it against the game from then on. Code,
examples and docs are just as welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

```sh
opam install . --deps-only --with-test   # OCaml >= 5.3, dune >= 3.23; Melange >= 6 for the JavaScript build
npm ci
npm test         # snapshot hashes, OCaml build and tests, the bundle, JS tests, types, images
npm run budgets  # bundle size, import time and per-call timings, native and Node
```

The repository's layout and rules are in [AGENTS.md](AGENTS.md); its status and plan are in
[PLAN.md](PLAN.md); the hand-kept data and its sources are in
[curation/README.md](curation/README.md).

## Support

everforge is free, and it stays free. If it saves your project weeks, please consider
[sponsoring its upkeep on GitHub](https://github.com/sponsors/Anonyfox): it keeps the data current
with every Forever patch.

## License

The code is [MIT](LICENSE). Game data and art are Blizzard Entertainment's. everforge is an
unofficial fan project, not affiliated with or endorsed by Blizzard.

<div align="center">
<sub>Made with ♥ by <a href="https://anonyfox.com">Anonyfox e. K.</a></sub>
</div>
