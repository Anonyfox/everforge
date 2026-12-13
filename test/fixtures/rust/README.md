# Fixtures from the Rust core

Exported from anonyfox.com `data/forever` at commit `7edde0ec` with
`cargo run --release --example export_everforge | gzip -9 > abilities.jsonl.gz`
(`data/forever/examples/export_everforge.rs`). One JSON line per ability rank: slug, owner,
icon, spell, levels, tooltip texts, and Rust's Debug strings of cast, costs, requirements and
effects. The ability files name their own client builds (70009 to 70338).

These stay here because the Rust core will be deleted once everforge passes rung 10
(PLAN.md, O5). `parity-*.json` are the latest outputs of `scripts/parity-*.mjs`.

`tooltips.jsonl` is the Rust renderer's output for every rank's description and aura description
(`export_everforge --tooltips`): the template, the formula render, and values renders at level 60 with
no stats ("bare"), with stats ("full") and at level 20 ("low"). `tooltip-differences.tsv` names the
reason for each render everforge prints differently (`scripts/classify-tooltip-differences.mjs`);
`tooltip-resolvers.txt` lists the abilities whose Rust record carried a hand-written tooltip resolver.
The rung 5 exam is `test/tooltip_test.ml`.

`procs.jsonl` and `talent-modifiers.jsonl` are extracted from the Rust sources by
`scripts/extract-rust-procs.mjs` and `scripts/extract-rust-talent-modifiers.mjs` (every `Proc { ... }` and
`TalentModifier { ... }` that names its client row). The rung 4 exam (`test/mechanics_test.ml`) checks
them against the client data; `scripts/triage-talent-modifiers.mjs` sorts value differences into
client changes since build 70338 and Rust's own conventions or Classic values.
