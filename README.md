# everforge

World of Warcraft: Forever as a library. Every class, race, spell rank and talent of the game,
plus the items, sets and enchants that matter, all under Blizzard's own IDs. On top of that
data: the game's formulas, tooltips rendered as the client prints them, talent build checks and
the character sheet. Pure computation, with no I/O, no global state and no network. English
only. An unofficial fan project; see [NOTICE.md](NOTICE.md).

OCaml first. The same code compiles with Melange to **one self-contained, typed JavaScript
file** for Node and browsers. The game's images come along in the same package, ready to use
from a CDN, from your bundler or from disk, and cost nothing until you use one.


| | |
| --- | --- |
| Client build | `wowf 1.60.1.71346` (enUS), with the client's hotfixes |
| Spells | 4,665 (every rank of every class, racial, pet and talent spell, plus the scoped items' and enchants' spells) |
| Abilities | 1,333 rank families, each with its learn levels and availability evidence |
| Talents | 467 nodes in 9 trees, values per rank from the client's curves |
| Items | 69 curated items, 3 sets, 333 enchants ([curation/scope](curation/scope)) |
| Images | 1,090, extracted from the client: every spell, item and talent icon, class and race portraits, faction emblems, talent tab backgrounds, role, school and resistance icons |

## How exact it is

Everything is checked against the game itself, not against memory of Classic:

- **Tooltips:** 1,314 spell and 1,210 talent-rank tooltips equal Forever's own as 60.tools
  renders them from the same client. Every difference has a named cause. 458 item tooltip
  values match with 0 mismatches.
- **Character sheets:** 2,513 real Forever characters from Blizzard's Profile API, with their
  talents and gear, against the sheet the game reports. Per field, 84% (health, which logs out
  below maximum) to 100% (Defense) are exact. What remains is logout state: buffs, auras,
  current health.
- **Talents:** 2,000 real builds are legal at their level and read back from their codes.
- **Server facts the client lacks** (threat, coefficients, Forever's changes) come from
  Forever combat logs and Blizzard's notes, each with its source
  ([curation/corrections.tsv](curation/corrections.tsv)).
- **Native and JavaScript agree bit for bit** on 1,039 formula values, 2,227 tooltips and
  every reference character's sheet.

What is still an estimate, and what would settle it:
[curation/review/corrections/MEASURE.md](curation/review/corrections/MEASURE.md).

## JavaScript

```sh
npm install everforge
```

```js
import { ability, sheet, tooltip, talentBuild, item, presets } from 'everforge';

const shaman = { class: 'shaman', race: 'troll', level: 60, talents: '7...05', gear: { mainHand: 270018 } };

sheet(shaman).mana;                                   // 2485
const hw = ability('healing-wave', { class: 'shaman' });
tooltip(hw.ranks.at(-1).spell, { character: shaman }).text;
// "Heals a friendly target for 1508 to 1722."

talentBuild('7...05', { level: 12 }).errors;           // ["5 talent points spent, 3 available at this level"]
item('thunderfury-blessed-blade-of-the-windseeker').stats;
// { agility: 5, stamina: 8, fireResistance: 8, natureResistance: 9 }
presets('shaman').find((p) => p.role === 'Healer' && p.level === 60).character;
// a typical real level 60 Restoration Shaman, ready for sheet() and tooltip()
```

The full API with documentation is [`js/everforge.d.ts`](js/everforge.d.ts): classes and races,
spells, abilities, talent trees and builds, items, sets and enchants, characters and their
sheet, tooltips (with numbers or as formulas), icons, and a seeded random generator whose
stream is identical in OCaml and JavaScript.

| Format | File |
| --- | --- |
| ESM (Node, bundlers, `<script type="module">`) | `everforge` → `dist/everforge.js` |
| CommonJS | `require('everforge')` → `dist/everforge.cjs` |
| Plain `<script>` (global `Everforge`) | `everforge/global` → `dist/everforge.global.js` |
| Types | `dist/everforge.d.ts` |

The bundle is about 670 KB gzipped and imports in about 35 ms (data tables are parsed on
first use); a full level 60 character sheet takes about 0.23 ms in Node.

## OCaml

```sh
opam install everforge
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

The facade [`lib/everforge.ml`](lib/everforge.ml) lists every module, layer by layer:
the catalog (`Class`, `Race`, `Spell`, `Ability`, `Talent`, `Item`, `Enchant`, `Icon`), curated
evidence (`Curated`, `Correction`), mechanics (`Effect`, `Aura`, `Spell_mod`, `Proc`), `Rules`
(the formulas), `Tooltip`, the player (`Talents`, `Loadout`, `Character`, `Sheet`, `Reference`)
and `Rng`. [`examples/`](examples) holds programs that run with `dune test`.

## Images

Every entity carries its images as plain data: `{ path, width, height }`, with `path` relative
to the package's `assets/` folder (lossless WebP, as the client draws them). Icons are 64 × 64;
talent backgrounds 320 × 384; portraits 128 × 128.

```js
import { assetUrl, talentTree, races, roles } from 'everforge';

const resto = talentTree('shaman').tabs[2];
assetUrl(resto.background);   // https://cdn.jsdelivr.net/npm/everforge@0.1.0/assets/talents/shaman/restoration.webp
assetUrl(resto.icon);         // the tab's icon
races()[0].portraits.female;  // { path: 'races/human-female.webp', width: 128, height: 128 }
roles();                      // tank, healer, damage, each with the group finder's icon
```

Pick how they load; nothing else to configure:

| Where | How |
| --- | --- |
| Anywhere, no setup | `assetUrl(image)`: jsDelivr, pinned to the installed version. |
| Your own server or CDN | `npx everforge copy-assets public/everforge` once per release, then `assetUrl(image, { base: '/everforge/' })`. |
| A bundler (Vite, webpack, esbuild, Rollup) | `import tank from 'everforge/assets/roles/tank.webp'`: the bundler emits and hashes that file. |
| Node (servers, site builds) | `import { assetsDir, assetFile, copyAssets } from 'everforge/node'`, e.g. `express.static(assetsDir)`. |
| OCaml | The opam package installs the same files; `Everforge_assets.dir ()` and `Everforge_assets.file image` (library `everforge.assets`). |

The JavaScript bundle holds only the paths. An image is fetched, emitted or copied only when you
use it. The art is Blizzard Entertainment's; see [NOTICE.md](NOTICE.md).

## What it is not

A simulator. everforge gives you the game's data and rules, exactly; fights, rotations and
optimisers are built on top of it, in your code. `Rng` and `rng()` give the same random
stream in both languages, so a simulation can run natively and in the browser with equal
results.

## Develop

```sh
opam install . --deps-only --with-test   # OCaml >= 5.3, dune >= 3.23, melange >= 6
npm ci
npm test         # snapshot hashes, OCaml build and tests, bundle, JS tests, types, icons
npm run budgets  # bundle size, cold import and per-call timings, native and Node
```

- **How the repository works and its rules:** [AGENTS.md](AGENTS.md).
- **Status and what comes next:** [PLAN.md](PLAN.md).
- **The hand-kept data and its evidence:** [curation/README.md](curation/README.md).
- **Changes:** [CHANGELOG.md](CHANGELOG.md).

## License

The code is MIT. Game data and icon art are Blizzard Entertainment's. everforge is a fan
project, not affiliated with or endorsed by Blizzard; see [NOTICE.md](NOTICE.md).
