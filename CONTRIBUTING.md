# Contributing to everforge

Thank you for helping. everforge is a community foundation for World of Warcraft: Forever tools,
and it is only as good as its evidence.

## The most useful contribution: evidence

When everforge differs from the game, open an issue with the
[**The game does it differently**](https://github.com/Anonyfox/everforge/issues/new?template=wrong-value.md)
template. Say what everforge returns, what the game shows, and how you know: a screenshot, a
combat log excerpt, a Blizzard note or an Armory link. You don't need to write any code. The fix
comes with a test, so the game keeps checking it from then on.

## Ground rules

- **The game is the authority.** Values come from the client tables (`inputs/`, never edited by
  hand), from Blizzard's hotfixes, or from evidence with a named source
  ([curation/](curation/README.md)). Memory of Classic, wikis and guesses are not sources.
- **Every change comes with its exam.** A data or rule change lands with the test or fixture
  that checks it against the game.
- **Both languages stay equal.** The OCaml library and the JavaScript bundle are one codebase;
  a new API appears in both, typed and documented (`lib/everforge.ml`, `js/everforge.d.ts`).
- **No simulation in the library.** Fights, rotations and optimisers belong on top of it, in
  `examples/` or in your own project. What a simulation needs from the game (a rule, a lookup)
  belongs in the library.

## Setup

```sh
opam install . --deps-only --with-test   # OCaml >= 5.3, dune >= 3.23; Melange >= 6 for the JavaScript build
npm ci
npm test                                 # everything CI runs
dune build @fmt --auto-promote           # formatting (ocamlformat 0.29.0)
```

Run builds one at a time. The generator and the bundle are heavy, and parallel builds only fight
over the same files.

## Where things live

[AGENTS.md](AGENTS.md) maps the repository: the client snapshot in `inputs/`, the generator in
`gen/`, hand-kept evidence in `curation/`, the library in `lib/`, the JavaScript bindings in
`js/`, the images in `assets/`. [PLAN.md](PLAN.md) says what is done and what comes next.

## Images

`assets/` is extracted from an installed Forever client (`npm run assets`, which needs the game).
`npm test` checks the files against `assets/manifest.json` without the game, so you never need
the client to contribute code.

## Pull requests

Keep them focused, explain how the change is checked against the game, and add a line to
[CHANGELOG.md](CHANGELOG.md) for anything users will notice. By contributing, you agree that
your work is released under the [MIT license](LICENSE).
