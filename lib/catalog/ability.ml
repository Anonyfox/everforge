open Basics

type owner = Schema.ability_owner =
  | Class_tab of {
      class_ : Id.Class.t;
      skill_line : Id.Skill_line.t;
      tab : int;
    }
  | Class_utility of { class_ : Id.Class.t; skill_line : Id.Skill_line.t }
  | Racial of { skill_line : Id.Skill_line.t }
  | Hunter_pet of Id.Creature_family.t list
  | Demon of Id.Skill_line.t  (** The demon's skill line; see [Demon]. *)
  | General of Id.Skill_line.t

type rank = Schema.ability_rank = {
  number : int;
  spell : Id.Spell.t;
  learned_at : int;
  replaces : Id.Spell.t option;
  skill_line_ability : int;
}

type family = Schema.ability = {
  path : string;
  slug : string;
  name : string;
  icon : Schema.icon;
  owner : owner;
  classes : Id.Class.t list;
  races : Id.Race.t list;
  talent : Id.Talent_node.t option;
  ranks : rank array;
}

type t = { family : family; availability : Curated.Availability.status }

(* Built on first use: families joined with their availability evidence. *)
let table_ =
  lazy
    (Array.map
       (fun (f : family) ->
         {
           family = f;
           availability = Curated.Availability.status f.ranks.(0).spell;
         })
       (Lazy.force Data.Abilities_data.all))

let table () = Lazy.force table_
let all () = Array.to_list (table ())
let count () = Array.length (table ())

let by_path p =
  Array.find_opt (fun a -> String.equal a.family.path p) (table ())

let by_slug ?class_ s =
  Array.find_opt
    (fun a ->
      String.equal a.family.slug s
      &&
      match class_ with
      | None -> true
      | Some c -> List.exists (Id.Class.equal c) a.family.classes)
    (table ())

let of_spell id =
  Array.find_map
    (fun a ->
      Array.find_map
        (fun (r : rank) ->
          if Id.Spell.equal r.spell id then Some (a, r) else None)
        a.family.ranks)
    (table ())

(* Families grouped once by owner: a class's own (by class ID), racials, shared lines. *)
type groups = { by_class : t list array; racial : t list; general : t list }

let groups =
  lazy
    (let by_class = Array.make 32 [] and racial = ref [] and general = ref [] in
     Array.iter
       (fun a ->
         match a.family.owner with
         | Class_tab { class_; _ } | Class_utility { class_; _ } ->
             let k = Id.Class.to_int class_ in
             if k >= 0 && k < 32 then by_class.(k) <- a :: by_class.(k)
         | Racial _ -> racial := a :: !racial
         | General _ -> general := a :: !general
         | Hunter_pet _ | Demon _ -> ())
       (table ());
     {
       by_class = Array.map List.rev by_class;
       racial = List.rev !racial;
       general = List.rev !general;
     })

let of_class c =
  let k = Id.Class.to_int c in
  if k >= 0 && k < 32 then (Lazy.force groups).by_class.(k) else []

let of_race r =
  List.filter
    (fun a -> List.exists (Id.Race.equal r) a.family.races)
    (Lazy.force groups).racial

let racials () = (Lazy.force groups).racial
let general () = (Lazy.force groups).general

let skill_line_of = function
  | Class_tab { skill_line; _ } | Class_utility { skill_line; _ } ->
      Some skill_line
  | Racial { skill_line } | General skill_line -> Some skill_line
  | Demon l -> Some l
  | Hunter_pet _ -> None

let of_skill_line l =
  List.filter
    (fun a ->
      match skill_line_of a.family.owner with
      | Some l' -> Id.Skill_line.equal l l'
      | None -> false)
    (all ())

let pet_abilities f =
  List.filter
    (fun a ->
      match a.family.owner with
      | Hunter_pet [] -> true
      | Hunter_pet fs -> List.exists (Id.Creature_family.equal f) fs
      | Demon line -> (
          match Creature_family.find f with
          | Some fam -> List.exists (Id.Skill_line.equal line) fam.skill_lines
          | None -> false)
      | _ -> false)
    (all ())

let unlock_level ?(talented = 0) a (r : rank) =
  match a.family.talent with
  | Some node when Int.equal r.number a.family.ranks.(0).number -> (
      match Talent.find node with
      (* The talent grants the first rank when its row opens; the client's SpellLevel is not kept
         in step with the trees (Counterattack 19306 says 30 though Blizzard moved it to row 4,
         level 25, on 2026-09-30; Blade Flurry 13877 says 1 at row 5). *)
      | Some n -> Talent.level_for_row ~talented n.row
      | None -> r.learned_at)
  | _ -> r.learned_at

let ranks_at ?talented a ~level =
  Array.to_list a.family.ranks
  |> List.filter (fun r -> unlock_level ?talented a r <= level)

let highest_rank ?talented a ~level =
  List.fold_left (fun _ r -> Some r) None (ranks_at ?talented a ~level)

let rank a n = Array.find_opt (fun r -> Int.equal r.number n) a.family.ranks
let spell r = Spell.get r.spell

let playable a =
  match a.availability with
  | Curated.Availability.Quarantined _ | Removed _ -> false
  | Verified _ | Unverified -> true
