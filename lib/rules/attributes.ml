open Basics

type form = Humanoid | Cat | Bear | Other_form

(* 15 since Blizzard's hotfix of 2026-12-01 ("Stamina now provides 15 health per point (was 10
   health per point) of Stamina above 20 points"); the client's hppersta table still says 10.
   302 level 60 players' logs read 10 before 21:40 UTC that day and 15 after (wowsims/forever
   EV-0245). *)
let health_per_stamina = 15.
let mana_per_intellect = 15.
let armor_per_agility = 2.
let block_value_per_strength = 20.
let defense_per_point = 0.04
let stat_break = 20.

let from_attribute ~after_break total =
  let total = Float.max 0. total in
  Float.min total stat_break
  +. (Float.max 0. (total -. stat_break) *. after_break)

let health_from_stamina = from_attribute ~after_break:health_per_stamina
let class_is c ids = List.exists (fun id -> Id.Class.to_int c = id) ids
let uses_mana c = not (class_is c [ 1; 4 ])

let mana_from_intellect ~class_ i =
  if uses_mana class_ then from_attribute ~after_break:mana_per_intellect i
  else 0.

let record c = Catalog.Class.get c

let melee_attack_power ~class_ ?(form = Humanoid) ~strength ~agility () =
  let r = record class_ in
  let per_agi =
    float_of_int r.attack_power_per_agility
    +. match form with Cat when class_is class_ [ 11 ] -> 1. | _ -> 0.
  in
  (strength *. float_of_int r.attack_power_per_strength) +. (agility *. per_agi)

let ranged_attack_power ~class_ ~agility =
  agility *. float_of_int (record class_).ranged_attack_power_per_agility

let armor_from_agility a = a *. armor_per_agility

let block_value_from_strength s =
  Float.floor (Float.max 0. s /. block_value_per_strength)

(* Classic level-1 and level-60 Agility per 1% crit and dodge (CMaNGOS Player.cpp
   GetMeleeCritFromAgility / GetDodgeFromAgility), interpolated linearly in level. *)
let curve c =
  match Id.Class.to_int c with
  | 1 -> (3.9, 20.0, 3.9, 20.0)
  | 2 | 7 | 11 -> (4.6, 20.0, 4.6, 20.0)
  | 3 -> (3.5, 53.0, 1.8, 26.5)
  | 4 -> (2.2, 29.0, 1.1, 14.5)
  | 5 -> (11.0, 20.0, 11.0, 20.0)
  | 8 -> (12.9, 20.0, 12.9, 20.0)
  | 9 -> (8.4, 20.0, 8.4, 20.0)
  | _ -> (20.0, 20.0, 20.0, 20.0)

let interpolate at1 at60 level =
  let level = float_of_int (max 1 (min 60 level)) in
  at1 +. ((at60 -. at1) *. (level -. 1.) /. 59.)

let agility_per_melee_crit ~class_ ~level =
  let c1, c60, _, _ = curve class_ in
  interpolate c1 c60 level

let agility_per_dodge ~class_ ~level =
  let _, _, d1, d60 = curve class_ in
  interpolate d1 d60 level

let melee_crit_from_agility ~class_ ~level a =
  a /. agility_per_melee_crit ~class_ ~level

let dodge_from_agility ~class_ ~level a = a /. agility_per_dodge ~class_ ~level

(* Classic Intellect per 1% spell crit: base + per level (CMaNGOS Player.cpp). *)
let intellect_per_spell_crit ~class_ ~level =
  let l = float_of_int level in
  match Id.Class.to_int class_ with
  | 2 | 8 -> Some (14.77 +. (0.65 *. l))
  | 5 -> Some (10.03 +. (0.82 *. l))
  | 7 -> Some (11.51 +. (0.80 *. l))
  | 9 -> Some (11.30 +. (0.82 *. l))
  | 11 -> Some (12.41 +. (0.79 *. l))
  | _ -> None

let spell_crit_from_intellect ~class_ ~level i =
  Option.map (fun per -> i /. per) (intellect_per_spell_crit ~class_ ~level)

let basic_attack_crit_rage_multiplier c =
  if class_is c [ 1; 11 ] then 2. else 1.

let crit_curve_source =
  Provenance.Historical_estimate
    { source = "CMaNGOS Classic Player.cpp crit and dodge curves" }

let stamina_source =
  Provenance.Official_notes
    {
      url = "https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes/2403040";
      date = "2026-12-01";
    }

let sheet_source =
  Provenance.Measured
    {
      date = "2026-10";
      note =
        "Forever beta character sheets (anonyfox.com attributes.rs): Shaman \
         13, Druid 16, Warrior 20";
    }
