# Forever tooltips

Rendered tooltips from 60.tools, a WoW Forever database built from client 1.60.1.71346, used as
independent ground truth:

- `items.jsonl`: the rules exam's 210 reference items (`scripts/fetch-tooltips.mjs`), checked by
  `test/tooltip_exam.ml`.
- `talents.jsonl`: every talent of the nine classes with the text of each rank
  (`scripts/fetch-talent-tooltips.mjs`), checked by `test/mechanics_test.ml`.

- `spells.jsonl`: Forever's rendered spell tooltips from the nine class spellbooks, with the level
  each was rendered at (`scripts/fetch-spell-tooltips.mjs`).
- `spells-differences.tsv`, `talents-differences.tsv`: the reason for each tooltip everforge renders
  differently (`scripts/classify-tooltip-differences.mjs`), checked by `test/tooltip_test.ml`.

60.tools renders the client's base values with its own renderer, so it is ground truth for the
data, not for every rendering rule: it shows negative values inside expressions, prints `$v` as 0,
and lacks this build's hotfixes. The differences files name each case.

Fetched by hand, never in tests.

everforge has moved on to build 71619. Texts whose data changed in between are listed as
`changed-in-71619`; the talents among them are checked against Blizzard's own hotfix notes instead
(`changed_in_71619` in `test/mechanics_test.ml`).
