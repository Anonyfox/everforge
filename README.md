# everforge

World of Warcraft: Forever as a library. Game data under Blizzard's own IDs (classes, races,
every rank of every player spell, talents, the items, sets and enchants that matter, icons
with links to the originals), the game's formulas, tooltip rendering, an analytic evaluator
and a deterministic combat engine. Pure computation: no I/O, no global state, no network.
English only. An unofficial fan project; see [NOTICE.md](NOTICE.md).

OCaml first. The same code compiles with Melange to **one self-contained JavaScript file per
format** for Node and browsers, with no chunks and no subpath imports. Icons can also ship
locally through the optional `everforge-assets` package.

> **Status: skeleton.** The build chain, data pipeline and every public interface are in
> place. Classes, races, factions, power types, skill lines and icons are real data from the
> pinned client build; everything else is a typed stub that raises `Not_implemented` and names
> its rung in [PLAN.md](PLAN.md). Run `npm run plan:stubs` to see what is left.

## Data

Pinned build: **`wowf 1.60.1.71346` (enUS)**, the same build as the installed Forever client.
`inputs/` holds a committed, hashed snapshot of 81 client tables (4.5 MB gzipped). The
generator turns it into OCaml modules at build time, so builds are offline and reproducible.

- **Every player spell** comes along automatically, from the client's skill lines and talent
  trees.
- **Items, sets, enchants and recipes** ship when they are listed in `curation/scope/`, one
  line each.
- **Blizzard's later changes** are one file per patch note in `curation/patches/`, applied at
  build time with their source kept.

The formats are in [curation/README.md](curation/README.md).

## OCaml

```ocaml
open Everforge

let paladin = Class.get Class.paladin
let () = print_endline paladin.name                         (* Paladin *)
let url = Icon.url paladin.icon                             (* Blizzard's original icon *)

(* Planned API, rungs 2 to 7: *)
let shaman = Character.make ~class_:Class.shaman ~race:Race.troll ~level:60 () |> Sheet.of_character
let hw = Ability.by_slug "healing-wave" |> Option.get
let best =
  Evaluate.best_rank shaman hw ~target:(Target.ally ())
    ~by:(fun o -> Outcome.per_resource o Power.Mana |> Option.value ~default:0.)
```

## JavaScript

```js
import { classes, klass, races, iconUrl, build } from 'everforge';

klass('paladin').icon.url;   // https://render.worldofwarcraft.com/classic-us/icons/56/classicon_paladin.jpg
races().filter((r) => r.faction === 'Horde').map((r) => r.name);
iconUrl(klass('druid').icon, { base: '/static/icons/' });   // your copy of everforge-assets
```

- **ESM:** `dist/everforge.js`.
- **CommonJS:** `dist/everforge.cjs`.
- **Plain script tag:** `dist/everforge.global.js` (exposes the global `Everforge`).
- **Types:** `dist/everforge.d.ts`.
- **Icons as files:** the optional [`everforge-assets`](assets/README.md) package, served from
  jsDelivr, emitted by your bundler or copied into your static folder.

## Develop

```sh
opam install . --deps-only --with-test   # OCaml >= 5.3, dune >= 3.23, melange >= 6
npm ci
npm test                                 # snapshot check, OCaml build+tests, bundle, JS tests, types
npm run bench                            # native and JS timings, same workloads
npm run plan:stubs                       # what is still a stub, by rung
```

- **Repository rules:** [AGENTS.md](AGENTS.md).
- **Plan and status:** [PLAN.md](PLAN.md).

## License

The code is MIT. Game data and icon art are Blizzard Entertainment's. everforge is a fan
project, not affiliated with or endorsed by Blizzard; see [NOTICE.md](NOTICE.md).
