(** Resource regeneration and Rage, as measured on Forever.

    Most numbers here come from Forever combat logs and character data gathered
    by wowsims/forever (MIT), each with an evidence file
    ([https://github.com/wowsims/forever/tree/master/docs/evidence]):

    - Mana from Spirit (EV-0253, Blizzard's character API, twelve characters of
      five classes): Spirit / 4 a second up to 50 Spirit, 6.25 + Spirit / 8
      above, the same for every class with mana. Mana regenerates in 100 ms
      ticks (EV-0107).
    - Health (EV-0158, logs of every class, levels 8 to 60): a per-player tick
      every 2.02 s; HP5 credits HP5 / 5 a second over the tick; out of combat
      Spirit adds 1.517 × the class's rate (a rate per Spirit up to 50 and
      another above, TBC Classic's level 60 table, which Forever's client does
      not carry); in combat no Spirit regen, except Troll Regeneration's 20%.
    - Rage from hits dealt (EV-0053, EV-0037): independent of damage, 3.46 × the
      weapon's swing time in seconds per landed main-hand white hit, half for
      the off hand, × 4.5 / 3.46 for two-handed weapons, doubled by a crit.
    - Rage from damage taken (EV-0048, EV-0052, EV-0118):
      [2.5 × (1 − A) × damage / c(attacker level)] for a white melee hit before
      armor, where [A] is the armor reduction the game assumes for the
      attacker's level; twice that for spell or periodic damage, and for other
      physical hits on the damage left after armor and block.

    The level 60 health rates and the assumed-armor curve are wowsims' fits; the
    rest are direct readings. *)

open Basics

let five_second_rule_ms = 5000
let mana_tick_ms = 100
let health_tick_ms = 2020
let per_five_to_per_second x = x /. 5.
let per_second_to_per_five x = x *. 5.
let uses_mana c = match Id.Class.to_int c with 1 | 4 -> false | _ -> true

(** Mana a second from Spirit outside the five-second rule. *)
let spirit_mana_per_second ~spirit =
  let s = Float.max 0. spirit in
  if s <= 50. then s /. 4. else 6.25 +. (s /. 8.)

(** Mana per five seconds from Spirit outside the five-second rule. [None] for
    classes without mana. *)
let spirit_mana_per_five ~class_ ~spirit =
  if uses_mana class_ then
    Some (per_second_to_per_five (spirit_mana_per_second ~spirit))
  else None

(* Level 60 rates per Spirit (up to 50, above 50), before the 1.517 scale. *)
let health_rates c =
  match Id.Class.to_int c with
  | 1 -> Some (5. /. 8., 1. /. 2.)
  | 2 -> Some (5. /. 19., 1. /. 8.)
  | 3 -> Some (5. /. 25., 1. /. 8.)
  | 4 -> Some (5. /. 14., 1. /. 3.)
  | 5 -> Some (5. /. 26., 1. /. 24.)
  | 7 -> Some (5. /. 29., 1. /. 14.)
  | 8 -> Some (5. /. 42., 1. /. 24.)
  | 9 -> Some (5. /. 39., 1. /. 22.)
  | 11 -> Some (5. /. 36., 1. /. 16.)
  | _ -> None

let spirit_health_scale = 1.517

(* Classic CMaNGOS OCTRegenHPPerSpirit, health per 2 s tick: the rule below level 60,
   where Forever's level-dependent rates are not published. A level 20 Forever Warrior's
   sheet reads 86 HP5 at 46 Spirit; this gives 88.4. *)
let classic_health_tick c spirit =
  let t =
    match Id.Class.to_int c with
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
  Float.max 0. t

(** Health per five seconds out of combat from Spirit. At level 60 the measured
    rule (1.517 × the class rate, on a 2.02 s tick); below it the Classic rule,
    a historical estimate ([spirit_health_source]). *)
let spirit_health_per_five ~class_ ?(level = 60) ~spirit () =
  let s = Float.max 0. spirit in
  if level >= 60 then
    match health_rates class_ with
    | None -> 0.
    | Some (base, bonus) ->
        spirit_health_scale
        *. ((base *. Float.min s 50.) +. (bonus *. Float.max 0. (s -. 50.)))
        *. 5000.
        /. float_of_int health_tick_ms
  else classic_health_tick class_ s *. 2.5

(** Share of out-of-combat Spirit health regen kept in combat: none, except
    Troll Regeneration's 20%. *)
let in_combat_spirit_health_share ~troll = if troll then 0.2 else 0.

(** Health a tick from HP5 (in and out of combat): HP5 / 5 a second. *)
let hp5_per_tick ~hp5 = hp5 /. 5. *. float_of_int health_tick_ms /. 1000.

(** Mana per five while casting (inside the five-second rule): MP5 and the share
    of Spirit regeneration that talents or effects allow. *)
let casting_mana_per_five ~spirit_per_five ~allowed_fraction ~mp5 =
  mp5 +. (spirit_per_five *. allowed_fraction)

let energy_per_second = 10.

(** {1 Rage} *)

let rage_conversion ~level =
  let l = float_of_int level in
  (0.0091107836 *. l *. l) +. (3.225598133 *. l) +. 4.2652911

type hand = Main_hand | Off_hand

let base_rage_hit_factor = 3.46
let two_hand_rage_hit_factor = 4.5

(** Rage from a landed white hit: [3.46 × swing seconds], half for the off hand,
    × 4.5 / 3.46 with a two-handed weapon, doubled on a crit. The damage plays
    no part. *)
let rage_from_white_hit ~swing_ms ~hand ~two_hand ~crit =
  let factor =
    match hand with
    | Main_hand -> base_rage_hit_factor
    | Off_hand -> base_rage_hit_factor /. 2.
  in
  let r = factor *. float_of_int swing_ms /. 1000. in
  let r =
    if two_hand then r *. two_hand_rage_hit_factor /. base_rage_hit_factor
    else r
  in
  if crit then r *. 2. else r

(* The armor reduction the game assumes for an attacker's level, linear between
   the measured points (wowsims rage.go). *)
let assumed_armor =
  [|
    (38, 0.218);
    (42, 0.239);
    (44, 0.31);
    (46, 0.36);
    (47, 0.377);
    (50, 0.38);
    (55, 0.381);
    (59, 0.38);
    (63, 0.40);
  |]

let assumed_armor_reduction ~attacker_level =
  let n = Array.length assumed_armor in
  let l0, r0 = assumed_armor.(0) in
  if attacker_level <= l0 then r0
  else
    let rec go i =
      if i >= n then snd assumed_armor.(n - 1)
      else
        let hl, hr = assumed_armor.(i) in
        if attacker_level <= hl then
          let ll, lr = assumed_armor.(i - 1) in
          lr
          +. (hr -. lr)
             *. float_of_int (attacker_level - ll)
             /. float_of_int (hl - ll)
        else go (i + 1)
    in
    go 1

type damage_taken =
  | White_melee  (** A melee auto attack; [damage] before armor. *)
  | Physical_other
      (** Any other physical direct hit; [damage] after armor and block. *)
  | Spell_or_periodic  (** Any other school, or a periodic tick. *)

(** Rage from damage taken. A full block, miss or avoid grants none (pass 0). An
    attacker whose power is mana or energy gives about half: 0.50 to 0.55
    measured for warriors and bears (EV-0048, EV-0052). *)
let rage_from_damage_taken ?(attacker_uses_rage = true) ~attacker_level ~damage
    ~kind () =
  let base =
    2.5
    *. (1. -. assumed_armor_reduction ~attacker_level)
    *. Float.max 0. damage
    /. rage_conversion ~level:attacker_level
    *. if attacker_uses_rage then 1. else 0.5
  in
  match kind with
  | White_melee -> base
  | Physical_other | Spell_or_periodic -> base *. 2.

let source_url = "https://github.com/wowsims/forever/tree/master/docs/evidence"

let spirit_health_source ~level =
  if level >= 60 then
    Provenance.Measured
      {
        date = "2026-11-25";
        note = "Forever combat logs, EV-0158; wowsims/forever " ^ source_url;
      }
  else
    Provenance.Historical_estimate
      { source = "CMaNGOS Classic OCTRegenHPPerSpirit" }

let spirit_source =
  Provenance.Measured
    {
      date = "2026-11-25";
      note =
        "Forever: mana from Spirit EV-0253 (Blizzard character API), health \
         regen EV-0158 (combat logs); wowsims/forever " ^ source_url;
    }

let rage_source =
  Provenance.Measured
    {
      date = "2026-11-14";
      note =
        "Forever combat logs: EV-0037, EV-0048, EV-0052, EV-0053, EV-0118; \
         wowsims/forever " ^ source_url;
    }
