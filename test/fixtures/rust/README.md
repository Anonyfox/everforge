# Fixtures from the Rust core

The Rust core of anonyfox.com (`data/forever`), everforge's predecessor, exported once at commit
`7edde0ec` (client builds 70009 to 70338). They stay as exams after the Rust core is deleted:

- `tooltips.jsonl`: the Rust renderer's output for every rank's description and aura description:
  the template, the formula render, and value renders at level 60 with no stats ("bare"), with
  stats ("full") and at level 20 ("low"). `tooltip-differences.tsv` names the reason for each
  render everforge prints differently (`node scripts/classify-tooltip-differences.mjs` refreshes
  it). Exam: `test/tooltip_test.ml`.
- `procs.jsonl` and `talent-modifiers.jsonl`: every `Proc { ... }` and `TalentModifier { ... }`
  the Rust sources declared with its client row. Exam: `test/mechanics_test.ml` checks them
  against the client data and names each difference (a client change since build 70338, or a
  Rust convention or Classic value).
