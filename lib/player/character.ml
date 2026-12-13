open Basics

type t = {
  class_ : Id.Class.t;
  race : Id.Race.t;
  level : int;
  talents : Talents.t;
  gear : Loadout.t;
  buffs : (Id.Spell.t * int) list;
  legacy : Curated.Legacy.ranks;
  form : int option;
  extra : (Stat.item * float) list;
  skills : (int * int) list;
}

let make ~class_ ~race ~level ?talents ?(gear = Loadout.empty) ?(buffs = [])
    ?(legacy = []) ?form ?(extra = []) ?(skills = []) () =
  {
    class_;
    race;
    level;
    talents = Option.value talents ~default:(Talents.empty class_);
    gear;
    buffs = List.map (fun b -> (b, 1)) buffs;
    legacy;
    form;
    extra;
    skills;
  }

let max_skill t = 5 * t.level

let skill t line =
  match List.assoc_opt line t.skills with
  | Some v -> max 1 (min v (max_skill t))
  | None -> max_skill t

let talented t = Curated.Legacy.rank t.legacy "talented"

(* Skill lines Forever does not use for player spells: rune engraving (Season of Discovery). *)
let excluded_lines = [ 2851 ]

let known_spells t =
  let module A = Catalog.Ability in
  let talented = talented t in
  let member x xs eq = match xs with [] -> true | _ -> List.exists (eq x) xs in
  let line_ok l = not (List.mem (Id.Skill_line.to_int l) excluded_lines) in
  let equipment_skill l =
    let k = Id.Skill_line.to_int l in
    Array.exists (fun (s, _, _, _, _, _) -> Int.equal s k) Data.Skill_access_data.rows
  in
  let fits (a : A.t) =
    let f = a.family in
    A.playable a
    && (match f.owner with
       | General l when equipment_skill l -> true (* SkillRaceClassInfo decides, below *)
       | _ -> member t.class_ f.classes Id.Class.equal && member t.race f.races Id.Race.equal)
    && (match f.talent with Some n -> Talents.ranks t.talents n > 0 | None -> true)
    &&
    match f.owner with
    | Class_tab { class_; skill_line; _ } | Class_utility { class_; skill_line } ->
        Id.Class.equal class_ t.class_ && line_ok skill_line
    | Racial _ -> member t.race f.races Id.Race.equal
    | General l ->
        if equipment_skill l then
          Loadout.can_use_skill ~class_:t.class_ ~race:t.race ~level:t.level (Id.Skill_line.to_int l)
        else true
    | Hunter_pet _ | Demon _ -> false
  in
  let from_families =
    List.concat_map
      (fun (a : A.t) ->
        if fits a then List.map (fun (r : A.rank) -> r.spell) (A.ranks_at ~talented a ~level:t.level)
        else [])
      (A.all ())
  in
  (* The taken talents' spells, and what they teach (Spirit Weapons teaches Parry). *)
  let from_talents =
    Talents.rank_spells t.talents
    @ List.concat_map (fun ((n : Catalog.Talent.node), _) -> Catalog.Talent.grants n) (Talents.nodes t.talents)
  in
  List.sort_uniq (fun a b -> Int.compare (Id.Spell.to_int a) (Id.Spell.to_int b))
    (from_families @ from_talents)
