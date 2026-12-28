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
  worn : (int * int) list;
}

let kinds =
  [
    ("axe", (2, 0));
    ("twoHandAxe", (2, 1));
    ("bow", (2, 2));
    ("gun", (2, 3));
    ("mace", (2, 4));
    ("twoHandMace", (2, 5));
    ("polearm", (2, 6));
    ("sword", (2, 7));
    ("twoHandSword", (2, 8));
    ("staff", (2, 10));
    ("fistWeapon", (2, 13));
    ("dagger", (2, 15));
    ("thrown", (2, 16));
    ("crossbow", (2, 18));
    ("wand", (2, 19));
    ("shield", (4, 6));
  ]

let kind_of_key k =
  List.find_map (fun (n, v) -> if String.equal n k then Some v else None) kinds

let kind_key (c, s) =
  List.find_map
    (fun (n, (c', s')) ->
      if Int.equal c c' && Int.equal s s' then Some n else None)
    kinds

let make ~class_ ~race ~level ?talents ?(gear = Loadout.empty) ?(buffs = [])
    ?(legacy = []) ?form ?(extra = []) ?(skills = []) ?(worn = []) () =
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
    worn;
  }

let max_skill t = 5 * t.level

let skill t line =
  match
    List.find_map
      (fun (l, v) -> if Int.equal l line then Some v else None)
      t.skills
  with
  | Some v -> max 1 (min v (max_skill t))
  | None -> max_skill t

let talented t = Curated.Legacy.rank t.legacy "talented"

(* Skill lines Forever does not use for player spells: rune engraving (Season of Discovery). *)
let excluded_lines = [ 2851 ]

(* The equipment skill lines (armor and weapon types, Dual Wield, Shield): SkillRaceClassInfo
   decides who may use them, not the ability's class list. *)
(* The shared families (weapons, armor, languages, professions, riding), each with its equipment
   line when it has one: SkillRaceClassInfo then decides who may use it, not the family's class
   list. Built once from the immutable data. *)
let shared =
  lazy
    (let lines =
       Array.fold_left
         (fun acc (s, _, _, _, _, _) ->
           if List.exists (Int.equal s) acc then acc else s :: acc)
         [] Data.Skill_access_data.rows
     in
     List.filter_map
       (fun (a : Catalog.Ability.t) ->
         if not (Catalog.Ability.playable a) then None
         else
           match a.family.owner with
           | General l ->
               let k = Id.Skill_line.to_int l in
               Some (a, if List.exists (Int.equal k) lines then Some k else None)
           | _ -> None)
       (Catalog.Ability.general ()))

(* Insertion sort over runs of 16, then bottom-up merges: monomorphic, so no write barrier and
   no exception (the stdlib's Array.sort throws per call under Melange). *)
let sort_ints (a : int array) =
  let n = Array.length a in
  let run = 16 in
  let lo = ref 0 in
  while !lo < n do
    let hi = min n (!lo + run) in
    for i = !lo + 1 to hi - 1 do
      let x = a.(i) in
      let j = ref (i - 1) in
      while !j >= !lo && a.(!j) > x do
        a.(!j + 1) <- a.(!j);
        decr j
      done;
      a.(!j + 1) <- x
    done;
    lo := hi
  done;
  let src = ref a and dst = ref (Array.make n 0) in
  let width = ref run in
  while !width < n do
    let s = !src and d = !dst in
    let lo = ref 0 in
    while !lo < n do
      let mid = min n (!lo + !width) and hi = min n (!lo + (2 * !width)) in
      let i = ref !lo and j = ref mid in
      for k = !lo to hi - 1 do
        if !i < mid && (!j >= hi || s.(!i) <= s.(!j)) then (
          d.(k) <- s.(!i);
          incr i)
        else (
          d.(k) <- s.(!j);
          incr j)
      done;
      lo := hi
    done;
    src := d;
    dst := s;
    width := 2 * !width
  done;
  if !src != a then Array.blit !src 0 a 0 n

let known_spells t =
  let module A = Catalog.Ability in
  let talented = talented t in
  let member x xs eq =
    match xs with [] -> true | _ -> List.exists (eq x) xs
  in
  let line_ok l =
    not (List.exists (Int.equal (Id.Skill_line.to_int l)) excluded_lines)
  in
  (* The equipment lines this class and race may use at this level, once per character. *)
  let usable_lines =
    Loadout.usable_skills ~class_:t.class_ ~race:t.race ~level:t.level
  in
  let usable k = List.exists (Int.equal k) usable_lines in
  let talent_ok (f : A.family) =
    match f.talent with Some n -> Talents.ranks t.talents n > 0 | None -> true
  in
  let ranks acc (a : A.t) =
    List.fold_left
      (fun acc (r : A.rank) -> r.spell :: acc)
      acc
      (A.ranks_at ~talented a ~level:t.level)
  in
  let own =
    List.fold_left
      (fun acc (a : A.t) ->
        let f = a.family in
        let ok =
          A.playable a && talent_ok f
          && member t.race f.races Id.Race.equal
          &&
          match f.owner with
          | Class_tab { skill_line; _ } | Class_utility { skill_line; _ } ->
              line_ok skill_line
          | _ -> false
        in
        if ok then ranks acc a else acc)
      [] (A.of_class t.class_)
  in
  let racial =
    List.fold_left
      (fun acc (a : A.t) ->
        let f = a.family in
        if
          A.playable a && talent_ok f
          && member t.race f.races Id.Race.equal
          && member t.class_ f.classes Id.Class.equal
        then ranks acc a
        else acc)
      own (A.racials ())
  in
  let all =
    List.fold_left
      (fun acc ((a : A.t), line) ->
        let f = a.family in
        let ok =
          talent_ok f
          &&
          match line with
          | Some k -> usable k
          | None ->
              member t.class_ f.classes Id.Class.equal
              && member t.race f.races Id.Race.equal
        in
        if ok then ranks acc a else acc)
      racial (Lazy.force shared)
  in
  (* The taken talents' spells, and what they teach (Spirit Weapons teaches Parry). *)
  let all =
    List.fold_left
      (fun acc ((n : Catalog.Talent.node), _) ->
        List.rev_append (Catalog.Talent.grants n) (n.spell :: acc))
      all (Talents.nodes t.talents)
  in
  let ids = Array.of_list (List.rev_map Id.Spell.to_int all) in
  sort_ints ids;
  (* Sorted ascending, without duplicates. *)
  let out = ref [] in
  for i = Array.length ids - 1 downto 0 do
    if i = Array.length ids - 1 || not (Int.equal ids.(i) ids.(i + 1)) then
      out := Id.Spell.v ids.(i) :: !out
  done;
  !out
