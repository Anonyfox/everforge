# In-game measurements still open

Of the 21 estimates the first review left for an in-game test, 18 are settled from evidence:
the client's own attribute flags and effect rows, Blizzard's development notes, and published
Forever combat-log measurements (wowsims/forever `docs/evidence`). These remain estimates:
nothing published decides them. Each row keeps Rust's value as a `historical:` correction.

- **shaman**, `rule:call_of_the_elements_setup_cost` (spell 66842): Forever deep dive confirms combined totem cost, but does not specify discount rounding or partial-affordability behavior; verify those two cases in game.
- **shaman**, `rule:totem_owner_stat_inheritance` (spell 8190): Forever discussion describes totems generally as dynamic but does not test Magma Totem; an older Cataclysm Searing Totem report says snapshot. Verify Magma damage and crit after changing owner stats.
- **shaman**, `rule:totem_owner_stat_inheritance` (spell 3599): Forever discussion suggests dynamic stats, while a Cataclysm-era Searing Totem report says snapshot; the older version may not apply. Verify damage and crit after changing owner stats.
