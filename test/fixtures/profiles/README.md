# Profile fixtures

Real Forever characters from Blizzard's Profile API (`profile-forever-eu`, read 2026-12-13 by
`scripts/base-attributes/talents.py`), without names: class, race and level, the active talent
build as client TraitDefinition IDs with ranks, and the points the API reports per tree.
`test/player_test.ml` checks that each build passes everforge's rules at its level, that the
per-tree points match, and that build codes read back.
