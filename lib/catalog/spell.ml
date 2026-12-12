open Basics

type t = Schema.spell
type effect_row = Schema.spell_effect

let table = Data.Spells_data.all

(* The generator sorts by ID, so lookups are a binary search with no index to build. *)
let find id =
  let k = Id.Spell.to_int id in
  let rec go lo hi =
    if lo > hi then None
    else
      let mid = (lo + hi) lsr 1 in
      let c = Id.Spell.to_int (Array.unsafe_get table mid).id in
      if c = k then Some (Array.unsafe_get table mid)
      else if c < k then go (mid + 1) hi
      else go lo (mid - 1)
  in
  go 0 (Array.length table - 1)

let get id = match find id with Some s -> s | None -> raise Not_found
let mem id = Option.is_some (find id)
let count () = Array.length table
let iter f = Array.iter f table
let lower = String.lowercase_ascii

let contains ~sub s =
  let n = String.length sub and m = String.length s in
  let rec at i =
    i + n <= m && (String.equal (String.sub s i n) sub || at (i + 1))
  in
  n = 0 || at 0

let search q =
  let q = lower q in
  Array.fold_right
    (fun (s : t) acc ->
      if contains ~sub:q (lower s.name) then s :: acc else acc)
    table []

let effect_at (s : t) i =
  Array.find_opt (fun (e : effect_row) -> Int.equal e.index i) s.effects

let has_attribute (s : t) ~word ~bit =
  word < Array.length s.attributes && s.attributes.(word) land (1 lsl bit) <> 0

let is_passive s = has_attribute s ~word:0 ~bit:6

let is_channeled s =
  has_attribute s ~word:1 ~bit:2 || has_attribute s ~word:1 ~bit:6

let is_ranged_weapon_attack s = has_attribute s ~word:0 ~bit:1
let is_next_melee s = has_attribute s ~word:0 ~bit:2

let triggered (s : t) =
  Array.to_list s.effects
  |> List.filter_map (fun (e : effect_row) -> e.trigger_spell)

let duration_ms (s : t) ~level =
  match s.duration with
  | None -> None
  | Some d when d.base_ms < 0 -> Some (-1)
  | Some d ->
      let grown =
        d.base_ms + (d.per_level_ms * max 0 (level - s.levels.spell))
      in
      Some (if d.max_ms > 0 then min grown d.max_ms else grown)

let family_matches (s : t) ~set ~mask =
  match s.class_options with
  | None -> false
  | Some o ->
      Int.equal o.set set
      &&
      let hit = ref false in
      Array.iteri
        (fun i m ->
          if i < Array.length o.mask && o.mask.(i) land m <> 0 then hit := true)
        mask;
      !hit
