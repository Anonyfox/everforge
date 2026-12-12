# In-game measurements for the estimated corrections

These corrections carry the Rust core's value as a historical estimate because neither the
client data nor Blizzard's notes state it. One measurement each would confirm or replace it
(then the row's provenance becomes `measured:<date>|<note>`). Generated from the reviews.

- **druid**, `rule:faerie_fire_swing_timer` (spell 770,778,9749,9907): record the melee swing timer before and after casting each Faerie Fire rank while autoattacking
- **druid**, `rule:enter_druid_form` (spell 24858): test Moonkin Form against a new disarm and while already disarmed; measure threat and Rage from critical attacks
- **druid**, `rule:estimated_proc_rate` (spell 16864): log eligible spell and weapon hits, Omen procs, and elapsed combat time at rank 1
- **druid**, `rule:enter_druid_form` (spell 5487): test new and existing disarms in Bear Form, measure threat against a fixed target, and compare Rage from critical and noncritical attacks
- **druid**, `rule:enter_druid_form` (spell 9634): test new and existing disarms in Dire Bear Form, measure threat against a fixed target, and compare Rage from critical and noncritical attacks
- **druid**, `rule:cooldown_starts_on_aura_removal` (spell 5215,6783,9913): record Rank 1 Prowl cooldown after cast and after stealth removal; note when cooldown begins
- **druid**, `rule:regrowth_refresh_restarts_ticks` (spell 8936,8938,8939,8940,8941,9750,9856,9857,9858): refresh Rank 1 Regrowth between ticks on the same target and record whether the next tick follows the refresh or original schedule
- **druid**, `rule:rejuvenation_refresh_restarts_ticks` (spell 774,1058,1430,2090,2091,3627,8910,9839,9840,9841,25299): refresh Rank 1 Rejuvenation between ticks on the same target and record whether the next tick follows the refresh or original schedule
- **hunter**, `rule:requires_no_current_pet` (spell 1515): attempt Tame Beast on an eligible tameable beast with an active current pet and then with no current pet; record which casts are accepted
- **paladin**, `rule:holy_strike_damage_scaling` (spell 679): At level 60, cast rank 8 with fixed weapon, AP, and SP; vary SP and target Holy vulnerability, and record damage to confirm scaling order.
- **paladin**, `rule:vindication_attack_power_steal` (spell 9452): At each Vindication rank, use a target with known AP and record target AP loss and caster AP gain on a proc to confirm the stolen percentage.
- **shaman**, `rule:call_of_the_elements_setup_cost` (spell 66842): Cast a ready saved bar with several fractional Totemic Focus discounts and verify per-totem truncation; separately test partial affordability behavior.
- **shaman**, `rule:totem_pulse_on_placement` (spell 2484): Place Earthbind Totem beside a target and timestamp placement and first slow application to confirm an immediate first pulse.
- **shaman**, `rule:totem_owner_stat_inheritance` (spell 8190): Change spell power and spell crit after placing Magma Totem; compare pulse damage and crit before and after to confirm whether owner stats refresh dynamically.
- **shaman**, `rule:totem_owner_stat_inheritance` (spell 3599): Change spell power and spell crit after placing Searing Totem; compare bolt damage and crit before and after to confirm whether owner stats refresh dynamically.
- **shaman**, `rule:totemic_recall_refund` (spell 36936): Recall active totems with known undiscounted costs and fractional 25% refunds; compare returned mana against per-totem truncation, cost modifiers, and the missing-mana cap.
- **shaman**, `rule:totem_pulse_on_placement` (spell 8177): Cast Grounding Totem immediately before a hostile spell and check whether it intercepts before its first 10 s pulse.
- **shaman**, `rule:stormstrike_normalized_ap_damage` (spell 17364): At level 60, record weapon damage, speed, and AP, then compare controlled Stormstrike hits with white hits to confirm the normalized AP time base.
- **shaman**, `rule:totem_pulse_on_placement` (spell 8170): Place Disease Cleansing Totem beside a party member with a removable disease and timestamp placement and first removal to confirm the immediate first pulse.
- **shaman**, `rule:totem_pulse_on_placement` (spell 8166): Place Poison Cleansing Totem beside a poisoned party member and timestamp placement and first removal to confirm the immediate first pulse.
- **shaman**, `rule:triggered_weapon_damage_proc_eligibility` (spell 30160): With Elemental Devastation talented, trigger a critical Flametongue Weapon proc and observe whether it activates the 10 s buff.
