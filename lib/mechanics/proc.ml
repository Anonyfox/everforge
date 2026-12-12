(** Procs: when an aura fires. Decodes [SpellAuraOptions.ProcTypeMask] (the
    modern client's PROC_FLAG bits, TrinityCore master [ProcFlags], checked in
    rung 4.3 against the Rust core's 46 proc records) and holds the chance
    model: a flat percent, or procs per minute scaled by weapon speed.

    What a proc then does (which spell it casts, extra conditions such as "Fire
    spells only") is the aura's trigger spell and family mask, or a curated rule
    where the server decides. *)

type trigger =
  | Heartbeat  (** bit 0 *)
  | Kill
  | Deal_melee_swing  (** White melee swings dealt. *)
  | Take_melee_swing
  | Deal_melee_ability  (** Melee-class abilities dealt. *)
  | Take_melee_ability
  | Deal_ranged_attack  (** Auto Shot and wand shots. *)
  | Take_ranged_attack
  | Deal_ranged_ability
  | Take_ranged_ability
  | Deal_helpful_ability  (** Helpful spells without a damage class. *)
  | Take_helpful_ability
  | Deal_harmful_ability
  | Take_harmful_ability
  | Deal_helpful_spell  (** Helpful magic spells. *)
  | Take_helpful_spell
  | Deal_harmful_spell  (** Harmful magic spells. *)
  | Take_harmful_spell
  | Deal_harmful_periodic
  | Take_harmful_periodic
  | Take_any_damage
  | Deal_helpful_periodic  (** Also trap activation. *)
  | Main_hand_weapon_swing  (** Main-hand attacks, white and special. *)
  | Off_hand_weapon_swing
  | Death
  | Jump
  | Proc_clone_spell
  | Enter_combat
  | Encounter_start
  | Cast_ended
  | Looted
  | Take_helpful_periodic  (** bit 31 *)
  | Other of int  (** Bits of the second mask word: 32 + bit. *)

let by_bit =
  [|
    Heartbeat;
    Kill;
    Deal_melee_swing;
    Take_melee_swing;
    Deal_melee_ability;
    Take_melee_ability;
    Deal_ranged_attack;
    Take_ranged_attack;
    Deal_ranged_ability;
    Take_ranged_ability;
    Deal_helpful_ability;
    Take_helpful_ability;
    Deal_harmful_ability;
    Take_harmful_ability;
    Deal_helpful_spell;
    Take_helpful_spell;
    Deal_harmful_spell;
    Take_harmful_spell;
    Deal_harmful_periodic;
    Take_harmful_periodic;
    Take_any_damage;
    Deal_helpful_periodic;
    Main_hand_weapon_swing;
    Off_hand_weapon_swing;
    Death;
    Jump;
    Proc_clone_spell;
    Enter_combat;
    Encounter_start;
    Cast_ended;
    Looted;
    Take_helpful_periodic;
  |]

(** The events of a [ProcTypeMask] (two 32-bit words), lowest bit first. *)
let triggers (mask : int array) : trigger list =
  let word w = if w < Array.length mask then mask.(w) land 0xFFFFFFFF else 0 in
  let acc = ref [] in
  for bit = 31 downto 0 do
    if word 1 land (1 lsl bit) <> 0 then acc := Other (32 + bit) :: !acc
  done;
  for bit = 31 downto 0 do
    if word 0 land (1 lsl bit) <> 0 then acc := by_bit.(bit) :: !acc
  done;
  !acc

(** The mask bit of a trigger ([Other n] is bit [n] across both words). *)
let bit = function
  | Other n -> n
  | t ->
      let rec find i = if by_bit.(i) == t then i else find (i + 1) in
      find 0

type chance = Percent of float | Per_minute of float

type t = {
  triggers : trigger list;
  chance : chance;
  charges : int option;  (** [None] is unlimited. *)
  cooldown_ms : int;  (** Internal cooldown between procs; 0 for none. *)
  max_stacks : int;
}

(** The chance model of aura options: procs per minute when the spell has a
    [SpellProcsPerMinute] rate, else the flat [ProcChance] (101, "always",
    becomes 100). *)
let chance_of (o : Basics.Schema.aura_options) =
  match o.procs_per_minute with
  | Some ppm when ppm > 0. -> Per_minute ppm
  | _ -> Percent (Float.of_int (min 100 o.proc_chance))

(** A spell's proc, if its aura options name any trigger. *)
let of_spell (s : Basics.Schema.spell) =
  match s.aura_options with
  | Some o when Array.exists (fun m -> m <> 0) o.proc_type_mask ->
      Some
        {
          triggers = triggers o.proc_type_mask;
          chance = chance_of o;
          charges = (if o.proc_charges > 0 then Some o.proc_charges else None);
          cooldown_ms = o.proc_cooldown_ms;
          max_stacks = o.max_stacks;
        }
  | _ -> None

(** Per-hit chance of a proc on a weapon of the given speed: a percent as is,
    procs per minute as [ppm × speed / 60]. *)
let chance_per_hit chance ~weapon_speed_ms =
  match chance with
  | Percent p -> p /. 100.
  | Per_minute ppm -> ppm *. (float_of_int weapon_speed_ms /. 1000.) /. 60.
