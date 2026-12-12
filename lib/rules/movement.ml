(** Movement speeds.

    - Base run 7 yards per second and swim 4.722222, the client-compatible
      Classic values (vmangos and CMaNGOS Unit.cpp baseMoveSpeed; anonyfox.com
      movement.rs).
    - Speed auras are the client's: [SPELL_AURA_MOD_INCREASE_SPEED] (31) for run
      speed (Aspect of the Cheetah 30%, Ghost Wolf 40%), [MOD_DECREASE_SPEED]
      (33) for snares, [MOD_INCREASE_MOUNTED_SPEED] (32) for mounts, read from
      the spells themselves.
    - A mount's speed comes from its capability's speed spell (Mount ->
      MountTypeXCapability -> MountCapability.ModSpellAuraID): 60% for a regular
      mount, 100% for a swift one in this build.
    - Stacking: the strongest increase and the strongest snare apply, as the
      client combines non-stacking speed auras. *)

open Basics

let base_run_yards_per_second = 7.0
let base_swim_yards_per_second = 4.722222

let aura_percent (s : Schema.spell) aura =
  Array.fold_left
    (fun acc (e : Schema.spell_effect) ->
      if Int.equal e.aura aura then Some e.base_points else acc)
    None s.effects

(** Run-speed increase of a spell's aura, in percent ([None] if it has none). *)
let speed_increase (s : Schema.spell) = aura_percent s 31

let snare (s : Schema.spell) = Option.map Float.abs (aura_percent s 33)
let mounts = Data.Mounts_data.all

let mount_of_spell id =
  Array.find_opt (fun (m : Schema.mount) -> Id.Spell.equal m.spell id) mounts

(** Mounted speed increase in percent for a mount at a riding skill: the best
    capability the skill allows. *)
let mount_speed ?(riding_skill = 300) (m : Schema.mount) =
  List.fold_left
    (fun best (c : Schema.mount_capability) ->
      if c.riding_skill > riding_skill then best
      else
        match c.speed_spell with
        | Some s -> (
            match Catalog.Spell.find s with
            | Some sp -> (
                match aura_percent sp 32 with
                | Some p -> Some (Float.max p (Option.value ~default:0. best))
                | None -> best)
            | None -> best)
        | None -> best)
    None m.capabilities

(** Speed after the strongest increase and the strongest snare (percent). *)
let speed ~base ~increases ~snares =
  let best l = List.fold_left Float.max 0. l in
  base
  *. (1. +. (best increases /. 100.))
  *. Float.max 0. (1. -. (best snares /. 100.))

let travel_seconds ~yards ~yards_per_second =
  if yards_per_second <= 0. then infinity else yards /. yards_per_second

let base_source =
  Provenance.Historical_estimate
    {
      source =
        "vmangos / CMaNGOS Unit.cpp baseMoveSpeed (anonyfox.com movement.rs)";
    }
