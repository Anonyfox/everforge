(* Abilities: rank families of player-learned spells.

   Stages:
   1. Talent facts: rank spells, tiers, tabs, and the active spells talents grant.
   2. Candidate rows: SkillLineAbility rows of rooted lines, plus synthetic rows for spells a
      talent grants without a skill-line row (Lava Burst, Binding Heal in this build) and their
      higher ranks found by name in the spell closure.
   3. Families. SupercedesSpell is mostly 0 in this client (even Healing Wave's ten ranks carry
      none), so a family is keyed by what the client does say consistently: the owner's scope,
      the resolved class, the skill line and the base name. Ranks come from NameSubtext
      "Rank N", or from a Roman numeral ending the name ("Deadly Poison III"); a subtext that is
      not a rank names a variant ("Polymorph" + "Turtle") with a family of its own.
   4. Paths: scope and slug, the same addresses anonyfox.com uses
      ("shaman/restoration/healing-wave", "hunter/pets/claw", "races/orc/blood-fury").

   Left out of families (the spells stay in the spell catalog):
   - AcquireMethod 3 rows when a family has ordinary rows: alternate versions granted by
     another spell or a rune (Cat Swipe, triggered Holy Light heals, rune copies);
   - passive spells of live talent nodes (Impact 1-5): the talent catalog holds
     them;
   - client-internal helpers named "(DND)" or "(DNT)".
   Two spells claiming the same rank of one family resolve to the lower SkillLineAbility row,
   the client's original, and are reported on stderr. *)

open Printf
open Ctx

type row = {
  sla : int;
      (** 0 for a synthetic row (talent grant without a skill-line row). *)
  acquire : int;
  line : int;
  spell : int;
  class_ : int option;
      (** Resolved from the row's mask, else the line's class. *)
  class_mask : int;
      (** The row's own ClassMask; several classes for shared rows. *)
  race_lo : int;
  race_hi : int;
  name : string;
  rank_text : string;
}

let classes_of_mask m =
  if m = 0 || m = -1 then []
  else
    List.filter
      (fun c -> m land (1 lsl (c - 1)) <> 0)
      [ 1; 2; 3; 4; 5; 7; 8; 9; 11 ]

let rank_number s =
  if String.length s > 5 && String.sub s 0 5 = "Rank " then
    int_of_string_opt (String.sub s 5 (String.length s - 5))
  else None

let romans =
  [
    ("I", 1);
    ("II", 2);
    ("III", 3);
    ("IV", 4);
    ("V", 5);
    ("VI", 6);
    ("VII", 7);
    ("VIII", 8);
    ("IX", 9);
    ("X", 10);
  ]

(* "Deadly Poison III" -> ("Deadly Poison", 3). *)
let roman_split name =
  match String.rindex_opt name ' ' with
  | Some i -> (
      let tail = String.sub name (i + 1) (String.length name - i - 1) in
      match List.assoc_opt tail romans with
      | Some n -> Some (String.sub name 0 i, n)
      | None -> None)
  | None -> None

let contains ~sub s =
  let ls = String.length sub and ln = String.length s in
  let rec at i = i + ls <= ln && (String.sub s i ls = sub || at (i + 1)) in
  at 0

let generate ctx b =
  (* --- lookups ------------------------------------------------------------------------- *)
  let sl = table ctx "SkillLine" in
  let line_cat = Hashtbl.create 256 and line_name = Hashtbl.create 256 in
  Array.iter
    (fun r ->
      Hashtbl.replace line_cat (Table.int sl "ID" r)
        (Table.int sl "CategoryID" r);
      Hashtbl.replace line_name (Table.int sl "ID" r)
        (Table.str sl "DisplayName_lang" r))
    sl.rows;
  let line_name_of l =
    Option.value ~default:"" (Hashtbl.find_opt line_name l)
  in
  let srci = table ctx "SkillRaceClassInfo" in
  let line_class = Hashtbl.create 128 in
  Array.iter
    (fun r ->
      match classes_of_mask (Table.int srci "ClassMask" r) with
      | [ c ] -> Hashtbl.replace line_class (Table.int srci "SkillID" r) c
      | _ -> ())
    srci.rows;
  let cls = table ctx "ChrClasses" in
  let class_slug = Hashtbl.create 16 in
  Array.iter
    (fun r ->
      Hashtbl.replace class_slug (Table.int cls "ID" r)
        (slugify (Table.str cls "Name_lang" r)))
    cls.rows;
  let races = table ctx "ChrRaces" in
  let race_bits = ref [] and race_slug = Hashtbl.create 16 in
  Array.iter
    (fun r ->
      let id = Table.int races "ID" r in
      if List.mem id Roots.playable_races then begin
        race_bits := (Table.int races "PlayableRaceBit" r, id) :: !race_bits;
        Hashtbl.replace race_slug id
          (match Roots.race_slug id with
          | "" -> slugify (Table.str races "Name_lang" r)
          | s -> s)
      end)
    races.rows;
  let races_of lo hi =
    if (lo = 0 && hi = 0) || (lo = -1 && hi = -1) then []
    else
      List.filter_map
        (fun (bit, id) ->
          let w = if bit < 32 then lo else hi in
          if w land (1 lsl (bit mod 32)) <> 0 then Some id else None)
        !race_bits
      |> List.sort compare
  in
  let cf = table ctx "CreatureFamily" in
  let line_family = Hashtbl.create 64 in
  Array.iter
    (fun r ->
      let l = Table.int cf "SkillLine_0" r in
      if l > 0 then
        Hashtbl.replace line_family l
          (Table.int cf "ID" r
          :: Option.value ~default:[] (Hashtbl.find_opt line_family l)))
    cf.rows;
  let is_pet_line l =
    let n = line_name_of l in
    (String.length n > 6 && String.sub n 0 6 = "Pet - ")
    || l = 270 (* Pet - Generic *)
  in
  let is_demon_line l = List.mem l Roots.demon_lines in
  let names = Table.index (table ctx "SpellName") "ID" in
  let texts = Table.index (table ctx "Spell") "ID" in
  let name_of s =
    match Hashtbl.find_opt names s with
    | Some r -> Table.str (table ctx "SpellName") "Name_lang" r
    | None -> ""
  in
  let rank_of s =
    match Hashtbl.find_opt texts s with
    | Some r -> Table.str (table ctx "Spell") "NameSubtext_lang" r
    | None -> ""
  in
  let misc = Spells.by_spell ctx "SpellMisc" in
  let passive s =
    match Spells.one misc s with
    | Some r -> Table.int (fst misc) "Attributes_0" r land 0x40 <> 0
    | None -> false
  in
  let icon_of s =
    match Spells.one misc s with
    | Some r -> Table.int (fst misc) "SpellIconFileDataID" r
    | None -> 0
  in
  let levels = Spells.by_spell ctx "SpellLevels" in
  let learn_level s =
    match Spells.one levels s with
    | Some r ->
        let sp = Table.int (fst levels) "SpellLevel" r in
        if sp > 0 then sp else Table.int (fst levels) "BaseLevel" r
    | None -> 0
  in
  let curated_levels = Hashtbl.create 8 in
  List.iter
    (fun (where, s, l) ->
      if Spells.one misc s = None then
        failwith (sprintf "%s: spell %d is not in the client" where s);
      Hashtbl.replace curated_levels s l)
    (Curation.learn_levels ctx);
  let learn_level s =
    Option.value ~default:(learn_level s) (Hashtbl.find_opt curated_levels s)
  in
  let class_opts = Spells.by_spell ctx "SpellClassOptions" in
  let family_set s =
    match Spells.one class_opts s with
    | Some r -> Table.int (fst class_opts) "SpellClassSet" r
    | None -> 0
  in
  let is_internal n =
    let l = String.length n in
    l > 6
    && (String.sub n (l - 5) 5 = "(DND)" || String.sub n (l - 5) 5 = "(DNT)")
  in
  (* --- 1. talents: the live trait trees (Talents) ------------------------------------ *)
  let grants = Talents.grants ctx in
  let talent_nodes, _, _, _ = Talents.compute ctx in
  let talent_of s = Hashtbl.find_opt grants s in
  (* Passive spells of live talent nodes (Impact, Omen of Clarity) are talents, not abilities:
     the talent catalog holds them. Active spells a node grants stay abilities. *)
  let node_spells = Hashtbl.create 1024 in
  List.iter
    (fun (n : Talents.node) ->
      List.iter
        (fun s -> Hashtbl.replace node_spells s ())
        (n.spell :: n.rank_spells))
    talent_nodes;
  (* Legacy Talent rows of talents no longer in a live tree count too: their passives are not
     learnable abilities either. *)
  let tal = table ctx "Talent" in
  Array.iter
    (fun r ->
      for i = 0 to 8 do
        let s = Table.int tal (sprintf "SpellRank_%d" i) r in
        if s > 0 then Hashtbl.replace node_spells s ()
      done)
    tal.rows;
  (* The client keeps nodes of retired trees; a passive the ledger has seen learnable on its own
     (Omen of Clarity, a trainer passive in Forever) stays an ability. *)
  let verified = Curation.verified ctx in
  let multi_rank_talent_passive s =
    Hashtbl.mem node_spells s && passive s
    && not (Hashtbl.mem verified s && not (Hashtbl.mem grants s))
  in
  (* --- 2. candidate rows --------------------------------------------------------------- *)
  let resolve_class mask line =
    match classes_of_mask mask with
    | [ c ] -> Some c
    | _ -> Hashtbl.find_opt line_class line
  in
  let t = table ctx "SkillLineAbility" in
  let g = Table.int t in
  let sla_spells = Hashtbl.create 8192 in
  let rows =
    Array.to_list t.rows
    |> List.filter_map (fun r ->
        let l = g "SkillLine" r and s = g "Spell" r in
        match Hashtbl.find_opt line_cat l with
        | Some c
          when Spells.rooted_line c l && Hashtbl.mem names s
               && (not (is_internal (name_of s)))
               && not (multi_rank_talent_passive s) ->
            Hashtbl.replace sla_spells s ();
            Some
              {
                sla = g "ID" r;
                acquire = g "AcquireMethod" r;
                line = l;
                spell = s;
                class_ = resolve_class (i32 (g "ClassMask" r)) l;
                class_mask = i32 (g "ClassMask" r);
                race_lo = i32 (g "RaceMasks_0" r);
                race_hi = i32 (g "RaceMasks_1" r);
                name = name_of s;
                rank_text = rank_of s;
              }
        | _ -> None)
  in
  (* Talent grants without a skill-line row, and their higher ranks by name in the closure. *)
  let closure = Spells.closure_ids ctx in
  let synthetic =
    Hashtbl.fold
      (fun s (n : Talents.node) acc ->
        if Hashtbl.mem sla_spells s || passive s || not (Hashtbl.mem names s)
        then acc
        else
          let mk sp =
            {
              sla = 0;
              acquire = -1;
              line = n.line;
              spell = sp;
              class_ = Some n.class_;
              class_mask = 0;
              race_lo = 0;
              race_hi = 0;
              name = name_of sp;
              rank_text = rank_of sp;
            }
          in
          let higher =
            List.filter
              (fun sp ->
                sp <> s
                && (not (Hashtbl.mem sla_spells sp))
                && String.equal (name_of sp) (name_of s)
                && Int.equal (family_set sp) (family_set s)
                &&
                match rank_number (rank_of sp) with
                | Some k -> k >= 2
                | None -> false)
              closure
          in
          (mk s :: List.map mk higher) @ acc)
      grants []
    |> List.sort_uniq (fun a c -> compare a.spell c.spell)
  in
  let rows = rows @ synthetic in
  (* --- 3. families --------------------------------------------------------------------- *)
  let base_and_rank r =
    let base, roman =
      match roman_split r.name with
      | Some (b, n) -> (b, Some n)
      | None -> (r.name, None)
    in
    match (rank_number r.rank_text, roman) with
    | Some n, _ -> (base, n, "")
    | None, Some n when r.rank_text = "" -> (base, n, "")
    | None, _ when r.rank_text = "" -> (base, 1, "")
    | None, _ -> (base, 1, r.rank_text)
  in
  let key r =
    let base, _, variant = base_and_rank r in
    let v = if variant = "" then "" else " (" ^ variant ^ ")" in
    if is_pet_line r.line then
      if is_demon_line r.line then sprintf "demon:%d:%s%s" r.line base v
      else sprintf "hunterpet:%s%s" base v
    else
      sprintf "line:%d:%s:%s%s" r.line
        (match (r.class_, classes_of_mask r.class_mask) with
        | Some c, _ -> string_of_int c
        | None, [] -> "-"
        | None, cs -> String.concat "+" (List.map string_of_int cs))
        base v
  in
  let families = Hashtbl.create 2048 and order = ref [] in
  List.iter
    (fun r ->
      let k = key r in
      if not (Hashtbl.mem families k) then order := k :: !order;
      Hashtbl.replace families k
        (r :: Option.value ~default:[] (Hashtbl.find_opt families k)))
    rows;
  (* A subtext names a variant only when the same base has siblings ("Polymorph" and "Polymorph:
     Turtle"); alone it is a label ("Summon", "Shapeshift", "Racial", "Passive") and is dropped. *)
  let base_key k =
    match String.index_opt k '(' with Some i -> String.sub k 0 i | None -> k
  in
  let siblings = Hashtbl.create 2048 in
  Hashtbl.iter
    (fun k _ ->
      let bk = base_key k in
      Hashtbl.replace siblings bk
        (1 + Option.value ~default:0 (Hashtbl.find_opt siblings bk)))
    families;
  let overrides = Curation.slug_overrides ctx in
  let removed = Curation.removed ctx in
  let quarantined = Curation.quarantined ctx in
  (* --- 4. emit ------------------------------------------------------------------------- *)
  let scope_slugs = Hashtbl.create 4096 in
  let conflicts = ref 0 in
  let emitted = ref 0 in
  bprintf b "let all : Schema.ability array = [|\n";
  List.iter
    (fun k ->
      let members = List.rev (Hashtbl.find families k) in
      if List.for_all (fun r -> Hashtbl.mem removed r.spell) members then ()
      else
        let members =
          match List.filter (fun r -> r.acquire <> 3) members with
          | [] -> members
          | l -> l
        in
        (* Ranks the availability ledger marks removed are dropped; quarantined ranks too, except
         the family's first rank, which keeps the family visible with its quarantined status
         (curation/availability.tsv). *)
        let members =
          List.filter (fun r -> not (Hashtbl.mem removed r.spell)) members
        in
        let lowest =
          List.fold_left
            (fun acc r -> match base_and_rank r with _, n, _ -> min acc n)
            max_int members
        in
        let members =
          List.filter
            (fun r ->
              let _, n, _ = base_and_rank r in
              n = lowest || not (Hashtbl.mem quarantined r.spell))
            members
        in
        let by_spell = Hashtbl.create 16 in
        List.iter
          (fun r ->
            match Hashtbl.find_opt by_spell r.spell with
            | Some o when o.sla <= r.sla -> ()
            | _ -> Hashtbl.replace by_spell r.spell r)
          members;
        let uniq = Hashtbl.fold (fun _ r acc -> r :: acc) by_spell [] in
        let numbered =
          List.map
            (fun r ->
              let _, n, _ = base_and_rank r in
              (n, r))
            uniq
          (* Real rows before synthetic ones, then the client's original (lower) row. *)
          |> List.sort (fun (a, x) (c, y) ->
              compare
                (a, x.sla = 0, x.sla, x.spell)
                (c, y.sla = 0, y.sla, y.spell))
        in
        let rec dedupe = function
          | (n, r) :: (m, r') :: rest when n = m ->
              ignore (k, r'.spell);
              incr conflicts;
              dedupe ((n, r) :: rest)
          | x :: rest -> x :: dedupe rest
          | [] -> []
        in
        let ranks = dedupe numbered in
        let first = snd (List.hd ranks) in
        let base, _, variant = base_and_rank first in
        let display =
          if variant = "" || Hashtbl.find siblings (base_key k) = 1 then base
          else base ^ " (" ^ variant ^ ")"
        in
        let talent = List.find_map (fun (_, r) -> talent_of r.spell) ranks in
        let races = races_of first.race_lo first.race_hi in
        let classes =
          match (first.class_, classes_of_mask first.class_mask) with
          | Some c, _ -> [ c ]
          | None, cs -> cs
        in
        let cat =
          Option.value ~default:0 (Hashtbl.find_opt line_cat first.line)
        in
        let line_slug = rust_slug (line_name_of first.line) in
        let race_scope () =
          match races with
          | [ r ] -> Hashtbl.find race_slug r
          | _ ->
              rust_slug
                (String.trim
                   (Str.global_replace
                      (Str.regexp "Racial\\| - ")
                      "" (line_name_of first.line)))
        in
        let owner, scope =
          if String.length k > 10 && String.sub k 0 10 = "hunterpet:" then
            let fams =
              List.concat_map
                (fun r ->
                  Option.value ~default:[] (Hashtbl.find_opt line_family r.line))
                members
              |> List.sort_uniq compare
            in
            ( sprintf "Hunter_pet %s"
                (Emit.list
                   (sprintf "Id.Creature_family.Creature_family %d")
                   fams),
              "hunter/pets" )
          else if String.length k > 6 && String.sub k 0 6 = "demon:" then
            ( sprintf "Demon (Id.Skill_line.Skill_line %d)" first.line,
              "warlock/pets" )
          else
            let line = first.line in
            match
              (List.assoc_opt line Roots.talent_tab_lines, first.class_)
            with
            | Some tab, Some c ->
                ( sprintf
                    "Class_tab { class_ = Id.Class.Class %d; skill_line = \
                     Id.Skill_line.Skill_line %d; tab = %d }"
                    c line tab,
                  if races = [] then Hashtbl.find class_slug c ^ "/" ^ line_slug
                  else Hashtbl.find class_slug c ^ "/racials/" ^ race_scope ()
                )
            | _ when cat = 9 && contains ~sub:"Racial" (line_name_of line) ->
                ( sprintf "Racial { skill_line = Id.Skill_line.Skill_line %d }"
                    line,
                  "races/" ^ race_scope () )
            | _, Some c when cat = 7 || cat = 9 ->
                ( sprintf
                    "Class_utility { class_ = Id.Class.Class %d; skill_line = \
                     Id.Skill_line.Skill_line %d }"
                    c line,
                  if races = [] then Hashtbl.find class_slug c ^ "/" ^ line_slug
                  else Hashtbl.find class_slug c ^ "/racials/" ^ race_scope ()
                )
            | _ ->
                ( sprintf "General (Id.Skill_line.Skill_line %d)" line,
                  "general/" ^ line_slug )
        in
        let base_slug = rust_slug display in
        (* On a collision inside a scope, a family of one class outside its class scope (Gnome
         "Eureka" per class) takes the class name; anything else a number. *)
        let free s = not (Hashtbl.mem scope_slugs (scope ^ "/" ^ s)) in
        let generated =
          if free base_slug then base_slug
          else
            match classes with
            | [ c ] when free (base_slug ^ "-" ^ Hashtbl.find class_slug c) ->
                base_slug ^ "-" ^ Hashtbl.find class_slug c
            | _ ->
                let rec pick n =
                  let s = sprintf "%s-%d" base_slug n in
                  if free s then s else pick (n + 1)
                in
                pick 2
        in
        (* Published slugs that differ from the generated one (curation/slugs.tsv). *)
        let slug =
          match List.assoc_opt (scope ^ "/" ^ generated) overrides with
          | Some s -> s
          | None -> generated
        in
        let path = scope ^ "/" ^ slug in
        if (not (String.equal slug generated)) && not (free slug) then
          failwith ("abilities: duplicate path " ^ path);
        Hashtbl.replace scope_slugs (scope ^ "/" ^ generated) ();
        Hashtbl.replace scope_slugs path ();
        let prev = ref 0 in
        (* A talent grants its first rank when its row opens (10, 15, ... as in
           [Catalog.Talent.level_for_row]), whatever the client's spell level says; a trainer
           never teaches a later rank before it. *)
        let talent_level =
          Option.map (fun (n : Talents.node) -> 10 + (5 * n.row)) talent
        in
        let rank_lits =
          List.mapi
            (fun i (n, r) ->
              let learned_at =
                match talent_level with
                | Some l when i = 0 -> l
                | l -> max (Option.value ~default:1 l) (learn_level r.spell)
              in
              let lit =
                sprintf
                  "{ number = %d; spell = Id.Spell.Spell %d; learned_at = %d; \
                   replaces = %s; skill_line_ability = %d }"
                  n r.spell learned_at
                  (if !prev > 0 then sprintf "Some (Id.Spell.Spell %d)" !prev
                   else "None")
                  r.sla
              in
              prev := r.spell;
              lit)
            ranks
        in
        incr emitted;
        bprintf b
          "  { path = %S; slug = %S; name = %S; icon = %s;\n\
          \    owner = %s;\n\
          \    classes = %s; races = %s; talent = %s;\n\
          \    ranks = [|\n\
          \      %s |] };\n"
          path slug display
          (icon ctx (icon_of first.spell))
          owner
          (Emit.list (sprintf "Id.Class.Class %d") classes)
          (Emit.list (sprintf "Id.Race.Race %d") races)
          (match talent with
          | Some (n : Talents.node) ->
              sprintf "Some (Id.Talent_node.Talent_node %d)" n.id
          | None -> "None")
          (String.concat ";\n      " rank_lits))
    (List.rev !order);
  bprintf b "|]\n";
  eprintf
    "abilities: %d families; %d same-rank spells resolved to the original row\n\
     %!"
    !emitted !conflicts
