open Basics

type t = Schema.spell
type effect_row = Schema.spell_effect

let todo f = Todo.todo ("Spell." ^ f ^ " (rung 2.3)")
let find (_ : Id.Spell.t) : t option = todo "find"
let get id = match find id with Some s -> s | None -> raise Not_found
let mem id = Option.is_some (find id)
let count () : int = todo "count"
let iter (_ : t -> unit) : unit = todo "iter"
let search (_ : string) : t list = todo "search"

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
