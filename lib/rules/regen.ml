(** Resource regeneration.

    - Spirit to mana outside the five-second rule, per class: Classic
      [OCTRegenMPPerSpirit]: (base + Spirit / divisor) per 2-second tick.
    - Spirit to health out of combat: Classic [OCTRegenHPPerSpirit] class lines;
      a level-20 Forever Warrior reads 86 HP5 at 46 Spirit, the curve 88.4.
    - Energy: 20 every 2 seconds. Rage from damage dealt and taken: the Classic
      conversion [c(L) = 0.0091107836 L² + 3.225598133 L + 4.2652911], 7.5 ×
      damage / c dealt, 2.5 × damage / c taken. Forever changed incoming-hit
      Rage on 2026-10-08 without publishing the new denominator, so these remain
      historical estimates.

    Sources: CMaNGOS Classic Unit.cpp and Player.cpp; anonyfox.com attributes.rs
    and abilities/resource.rs. *)

open Basics

let five_second_rule_ms = 5000
let tick_ms = 2000
let per_five_to_per_second x = x /. 5.
let per_second_to_per_five x = x *. 5.

let mana_rule c =
  match Id.Class.to_int c with
  | 2 | 3 | 9 | 11 -> Some (15.0, 5.0)
  | 5 | 8 -> Some (12.5, 4.0)
  | 7 -> Some (17.0, 5.0)
  | _ -> None

(** Mana per five seconds from Spirit outside the five-second rule. [None] for
    classes without mana. *)
let spirit_mana_per_five ~class_ ~spirit =
  Option.map
    (fun (base, div) -> (base +. (spirit /. div)) *. 5. /. 2.)
    (mana_rule class_)

let spirit_health_per_five ~class_ ~spirit =
  let tick =
    match Id.Class.to_int class_ with
    | 1 -> (spirit *. 1.26) -. 22.6
    | 2 -> spirit *. 0.25
    | 3 -> (spirit *. 0.43) -. 5.5
    | 4 -> (spirit *. 0.84) -. 13.0
    | 5 -> (spirit *. 0.15) +. 1.4
    | 7 -> (spirit *. 0.28) -. 3.6
    | 8 | 11 -> (spirit *. 0.11) +. 1.0
    | 9 -> (spirit *. 0.12) +. 1.5
    | _ -> 0.
  in
  Float.max 0. tick *. 2.5

(** Mana per five while casting (inside the five-second rule): only MP5 and the
    share of Spirit regeneration that talents or effects allow. *)
let casting_mana_per_five ~spirit_per_five ~allowed_fraction ~mp5 =
  mp5 +. (spirit_per_five *. allowed_fraction)

let energy_per_second = 10.

let rage_conversion ~level =
  let l = float_of_int level in
  (0.0091107836 *. l *. l) +. (3.225598133 *. l) +. 4.2652911

let rage_from_damage_dealt ~level ~damage =
  7.5 *. damage /. rage_conversion ~level

let rage_from_damage_taken ~level ~damage =
  2.5 *. damage /. rage_conversion ~level

let spirit_source =
  Provenance.Historical_estimate
    { source = "CMaNGOS Classic OCTRegenMPPerSpirit / OCTRegenHPPerSpirit" }

let rage_source =
  Provenance.Historical_estimate
    {
      source =
        "Classic rage conversion; Forever's 2026-10-08 incoming-rage change is \
         unpublished";
    }
