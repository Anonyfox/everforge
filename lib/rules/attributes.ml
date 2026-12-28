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

(* Per class and level, from curation/sheet-curves.tsv: percent of dodge and melee crit per
   Agility, of spell crit per Intellect, and the class bases (sources below). *)
(* Rows are sorted by class and level (the generator checks): binary search. *)
let curve_row ~class_ ~level =
  let rows = Data.Sheet_curves_data.rows in
  let k = (Id.Class.to_int class_ * 1000) + max 1 (min 60 level) in
  let rec go lo hi =
    if lo > hi then None
    else
      let mid = (lo + hi) lsr 1 in
      let ((c, l, _, _, _, _, _, _) as r) = rows.(mid) in
      let m = (c * 1000) + l in
      if Int.equal m k then Some r
      else if m < k then go (mid + 1) hi
      else go lo (mid - 1)
  in
  go 0 (Array.length rows - 1)

let per_point f ~class_ ~level =
  match curve_row ~class_ ~level with Some r -> f r | None -> 0.

let melee_crit_per_agility = per_point (fun (_, _, _, k, _, _, _, _) -> k)
let dodge_per_agility = per_point (fun (_, _, d, _, _, _, _, _) -> d)
let spell_crit_per_intellect = per_point (fun (_, _, _, _, s, _, _, _) -> s)
let inverse x = if x > 0. then 1. /. x else Float.infinity

let agility_per_melee_crit ~class_ ~level =
  inverse (melee_crit_per_agility ~class_ ~level)

let agility_per_dodge ~class_ ~level =
  inverse (dodge_per_agility ~class_ ~level)

let melee_crit_from_agility ~class_ ~level a =
  a *. melee_crit_per_agility ~class_ ~level

let dodge_from_agility ~class_ ~level a = a *. dodge_per_agility ~class_ ~level

let intellect_per_spell_crit ~class_ ~level =
  let x = spell_crit_per_intellect ~class_ ~level in
  if x > 0. then Some (1. /. x) else None

let spell_crit_from_intellect ~class_ ~level i =
  let x = spell_crit_per_intellect ~class_ ~level in
  if x > 0. then Some (i *. x) else None

let basic_attack_crit_rage_multiplier c =
  if class_is c [ 1; 11 ] then 2. else 1.

let crit_curve_source =
  Provenance.Client
    {
      build =
        "1.60.1.71619 PlayerExpectedStat: melee crit per Agility and spell \
         crit per Intellect, per class and level";
    }

let dodge_curve_source ~level =
  if level < 10 then
    Provenance.Assumption
      "the client's melee crit per Agility times the class ratio (2 for \
       Hunters and Rogues, else 1) that every measured level from 10 to 60 \
       shows; Blizzard lists no character below level 10"
  else
    Provenance.Measured
      {
        date = "2026-12-13";
        note =
          "14,006 Forever character sheets of level 10 to 60 (Blizzard's \
           Profile API): dodge per Agility per class and level";
      }

let stamina_source =
  Provenance.Official_notes
    {
      url =
        "https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes/2403040";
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

(* {1 Level and class bases} Fitted on Forever character profiles (Blizzard's Profile API,
   2026-12-13; scripts/profiles); see the .mli. *)

let attack_power_from_level ~class_ ~level =
  let l = float_of_int level in
  match Id.Class.to_int class_ with
  | 1 | 2 -> (3. *. l) -. 20.
  | 3 | 4 | 7 -> (2. *. l) -. 20.
  | 11 -> -20.
  | _ -> -10.

let ranged_attack_power_from_level ~class_ ~level =
  let l = float_of_int level in
  match Id.Class.to_int class_ with
  | 3 -> (2. *. l) -. 20.
  | 1 | 4 -> l -. 20.
  | _ -> 0.

let base_melee_crit = per_point (fun (_, _, _, _, _, _, bc, _) -> bc)
let base_spell_crit = per_point (fun (_, _, _, _, _, _, _, bs) -> bs)
let base_dodge = per_point (fun (_, _, _, _, _, bd, _, _) -> bd)
