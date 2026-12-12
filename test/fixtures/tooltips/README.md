# Forever tooltips

Rendered tooltips from 60.tools, a WoW Forever database built from client 1.60.1.71346, used as
independent ground truth:

- `items.jsonl`: the rules exam's 210 reference items (`scripts/fetch-tooltips.mjs`), checked by
  `test/tooltip_exam.ml`.
- `talents.jsonl`: every talent of the nine classes with the text of each rank
  (`scripts/fetch-talent-tooltips.mjs`), checked by `test/mechanics_test.ml`.

Fetched by hand, never in tests.
