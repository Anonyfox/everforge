# Fixtures from the Rust core

Exported from anonyfox.com `data/forever` at commit `7edde0ec` with
`cargo run --release --example export_everforge | gzip -9 > abilities.jsonl.gz`
(`data/forever/examples/export_everforge.rs`). One JSON line per ability rank: slug, owner,
icon, spell, levels, tooltip texts, and Rust's Debug strings of cast, costs, requirements and
effects. The ability files name their own client builds (70009 to 70338).

These stay here because the Rust core will be deleted once everforge passes rung 10
(PLAN.md, O5). `parity-*.json` are the latest outputs of `scripts/parity-*.mjs`.
