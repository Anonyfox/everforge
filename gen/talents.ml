(* Talents: the live trait trees.

   Forever gives each class one trait tree holding its three tabs side by side. The live trees
   are the nine that SkillLineXTraitTree names; other trees in the client are alternates or
   unused (tree 1081 still holds Lava Burst, which build 71346 removed from the live Shaman tree
   1082). Adventure (Legacy) trees are not class talents and are handled with the Legacy perks.

   For each node: its entry and definition, the spell, ranks, position, tab and prerequisites.
   - Tab: the tree lays its three tabs out side by side as x blocks (columns of 600, blocks
     starting near 1020, 5020 and 9080). Nodes are clustered by x (a gap of more than two
     columns separates blocks) and the blocks map to the class's tabs in TalentTab.OrderIndex
     order.
   - Row: (PosY - lowest PosY of the tree) / 600; column: (PosX - lowest PosX of the block) / 600.
   - Prerequisites: only TraitEdge.Type 2 rows into the node (other edge types are layout);
     the parent must be fully ranked. The client also links Bestial Wrath back up to
     Intimidation, its own prerequisite; a parent in a later row is skipped. Evidence: every threshold anonyfox.com verified (Tactical
     Mastery 5 -> Anger Management, Improved Rend 3 -> Deep Wounds, Sweeping Strikes 1 -> Mortal
     Strike) equals the parent's maximum, while legacy Talent.PrereqRank disagrees in places
     (Illumination). Published slugs that differ from the client's current name come from
     curation/slugs.tsv.
   - Legacy rank spells (Talent.SpellRank_N) are kept beside the node when a legacy row
     matches. *)

open Printf
open Ctx

type node = {
  id : int;
  tree : int;
  class_ : int;
  tab : int;
  line : int;
  name : string;
  icon : int;
  x : int;
  y : int;
  row : int;
  column : int;
  max_ranks : int;
  entry : int;
  definition : int;
  spell : int;
  rank_spells : int list;
  legacy : int option;  (** Talent.ID *)
  edges : (int * int * int * int) list;
      (** parent node, ranks, edge id, edge type *)
}

(* A curve's value at x: the point itself, linear between points, flat beyond the ends. *)
let curve_at ctx =
  let t = table ctx "CurvePoint" in
  let by_curve = Table.group t "CurveID" in
  let x = Table.float t "Pos_0" and y = Table.float t "Pos_1" in
  fun curve at ->
    match Hashtbl.find_opt by_curve curve with
    | None | Some [] ->
        failwith (sprintf "talents: curve %d has no points" curve)
    | Some rows ->
        let pts = List.map (fun r -> (x r, y r)) rows |> List.sort compare in
        let rec go = function
          | [ (_, v) ] -> v
          | (x0, v0) :: ((x1, v1) :: _ as rest) ->
              if at <= x0 then v0
              else if at <= x1 then
                v0 +. ((v1 -. v0) *. (at -. x0) /. (x1 -. x0))
              else go rest
          | [] -> assert false
        in
        go pts

(* TraitDefinitionEffectPoints of a definition: (effect index, multiply?, value per rank). The
   client knows two operations, 0 Set and 1 Multiply (TrinityCore TraitPointsOperationType). *)
let rank_points ctx definition max_ranks =
  let t = table ctx "TraitDefinitionEffectPoints" in
  let at = curve_at ctx in
  Array.to_list t.rows
  |> List.filter (fun r -> Table.int t "TraitDefinitionID" r = definition)
  |> List.map (fun r ->
      let op = Table.int t "OperationType" r in
      if op <> 0 && op <> 1 then
        failwith
          (sprintf "talents: definition %d has operation %d" definition op);
      let curve = Table.int t "CurveID" r in
      ( Table.int t "EffectIndex" r,
        op = 1,
        List.init max_ranks (fun i -> at curve (float_of_int (i + 1))) ))
  |> List.sort compare

let step = 600
let memo = ref None

let compute ctx =
  match !memo with
  | Some r -> r
  | None ->
      let live =
        let t = table ctx "SkillLineXTraitTree" in
        Array.to_list t.rows
        |> List.map (fun r ->
            (Table.int t "TraitTreeID" r, Table.int t "SkillLineID" r))
      in
      (* Class of each live tree, from its skill line's tab. *)
      let tabs = table ctx "TalentTab" in
      let tab_class = Hashtbl.create 32
      and tab_name = Hashtbl.create 32
      and tab_order = Hashtbl.create 32 in
      Array.iter
        (fun r ->
          let id = Table.int tabs "ID" r in
          let m = Table.int tabs "ClassMask" r in
          let c =
            List.find
              (fun c -> m land (1 lsl (c - 1)) <> 0)
              [ 1; 2; 3; 4; 5; 7; 8; 9; 11 ]
          in
          Hashtbl.replace tab_class id c;
          Hashtbl.replace tab_name id (Table.str tabs "Name_lang" r);
          Hashtbl.replace tab_order id (Table.int tabs "OrderIndex" r))
        tabs.rows;
      let tab_line = List.map (fun (l, t) -> (t, l)) Roots.talent_tab_lines in
      let tree_class =
        List.map
          (fun (tree, line) ->
            match List.assoc_opt line Roots.talent_tab_lines with
            | Some tab -> (tree, Hashtbl.find tab_class tab)
            | None ->
                failwith
                  (sprintf "talents: tree %d line %d is not a talent tab" tree
                     line))
          live
      in
      let class_tabs c =
        Hashtbl.fold
          (fun t c' acc -> if c = c' then t :: acc else acc)
          tab_class []
        |> List.sort (fun a b ->
            compare (Hashtbl.find tab_order a) (Hashtbl.find tab_order b))
      in
      (* Legacy Talent rows by first-rank spell. *)
      let tal = table ctx "Talent" in
      let legacy_by_spell = Hashtbl.create 512
      and legacy_by_id = Hashtbl.create 512 in
      Array.iter
        (fun r ->
          let ranks =
            List.filter
              (fun s -> s > 0)
              (List.init 9 (fun i -> Table.int tal (sprintf "SpellRank_%d" i) r))
          in
          let id = Table.int tal "ID" r in
          let prereqs =
            List.init 3 (fun i ->
                ( Table.int tal (sprintf "PrereqTalent_%d" i) r,
                  Table.int tal (sprintf "PrereqRank_%d" i) r ))
            |> List.filter (fun (t, _) -> t > 0)
          in
          Hashtbl.replace legacy_by_id id
            (Table.int tal "TabID" r, ranks, prereqs);
          match ranks with
          | s :: _ -> Hashtbl.replace legacy_by_spell s id
          | [] -> ())
        tal.rows;
      (* Trait graph. *)
      let tn = table ctx "TraitNode" in
      let xe = table ctx "TraitNodeXTraitNodeEntry" in
      let entries = Table.index (table ctx "TraitNodeEntry") "ID" in
      let defs = Table.index (table ctx "TraitDefinition") "ID" in
      let et = table ctx "TraitNodeEntry"
      and dt = table ctx "TraitDefinition" in
      let node_entries = Table.group xe "TraitNodeID" in
      let names = Table.index (table ctx "SpellName") "ID" in
      let spell_name s =
        match Hashtbl.find_opt names s with
        | Some r -> Table.str (table ctx "SpellName") "Name_lang" r
        | None -> ""
      in
      let misc = Spells.by_spell ctx "SpellMisc" in
      let spell_icon s =
        match Spells.one misc s with
        | Some r -> Table.int (fst misc) "SpellIconFileDataID" r
        | None -> 0
      in
      let raw =
        Array.to_list tn.rows
        |> List.filter_map (fun r ->
            let tree = Table.int tn "TraitTreeID" r in
            match List.assoc_opt tree tree_class with
            | None -> None
            | Some class_ -> (
                let id = Table.int tn "ID" r in
                match
                  Option.value ~default:[] (Hashtbl.find_opt node_entries id)
                with
                | [] -> None
                | x :: _ ->
                    let eid = Table.int xe "TraitNodeEntryID" x in
                    let e = Hashtbl.find entries eid in
                    let did = Table.int et "TraitDefinitionID" e in
                    let d = Hashtbl.find defs did in
                    let spell = Table.int dt "SpellID" d in
                    let name =
                      match Table.str dt "OverrideName_lang" d with
                      | "" -> spell_name spell
                      | n -> n
                    in
                    let icon =
                      match Table.int dt "OverrideIcon" d with
                      | 0 -> spell_icon spell
                      | i -> i
                    in
                    Some
                      ( id,
                        tree,
                        class_,
                        Table.int tn "PosX" r,
                        Table.int tn "PosY" r,
                        Table.int et "MaxRanks" e,
                        eid,
                        did,
                        spell,
                        name,
                        icon )))
      in
      (* Tabs: x blocks per tree, in tab order. *)
      let tree_blocks = Hashtbl.create 16 in
      List.iter
        (fun (tree, class_) ->
          let xs =
            List.filter_map
              (fun (_, t, _, x, _, _, _, _, _, _, _) ->
                if t = tree then Some x else None)
              raw
            |> List.sort_uniq compare
          in
          let blocks =
            List.fold_left
              (fun acc x ->
                match acc with
                | (lo, hi) :: rest when x - hi <= 2 * step -> (lo, x) :: rest
                | _ -> (x, x) :: acc)
              [] xs
            |> List.rev
          in
          let tabs = class_tabs class_ in
          if List.length blocks <> List.length tabs then
            failwith
              (sprintf "talents: tree %d has %d x blocks for %d tabs" tree
                 (List.length blocks) (List.length tabs));
          Hashtbl.replace tree_blocks tree (List.combine blocks tabs))
        tree_class;
      let block_of tree x =
        List.find
          (fun ((lo, hi), _) -> x >= lo && x <= hi)
          (Hashtbl.find tree_blocks tree)
      in
      let tree_min_y = Hashtbl.create 16 in
      List.iter
        (fun (_, tree, _, _, y, _, _, _, _, _, _) ->
          Hashtbl.replace tree_min_y tree
            (min y
               (Option.value ~default:max_int
                  (Hashtbl.find_opt tree_min_y tree))))
        raw;
      let with_tab =
        List.map
          (fun ((_, tree, _, x, _, _, _, _, _, _, _) as n) ->
            let (lo, _), tab = block_of tree x in
            (n, tab, lo))
          raw
      in
      (* Edges. *)
      let te = table ctx "TraitEdge" in
      let incoming = Table.group te "RightTraitNodeID" in
      let node_of_legacy = Hashtbl.create 512 in
      List.iter
        (fun ((id, _, _, _, _, _, _, _, spell, _, _), _, _) ->
          match Hashtbl.find_opt legacy_by_spell spell with
          | Some lid -> Hashtbl.replace node_of_legacy lid id
          | None -> ())
        with_tab;
      let max_ranks_of = Hashtbl.create 1024 in
      let y_of = Hashtbl.create 1024 in
      List.iter
        (fun ((id, _, _, _, y, mr, _, _, _, _, _), _, _) ->
          Hashtbl.replace max_ranks_of id mr;
          Hashtbl.replace y_of id y)
        with_tab;
      let nodes =
        List.map
          (fun ( (id, tree, class_, x, y, mr, eid, did, spell, name, icon),
                 tab,
                 block_x ) ->
            let legacy = Hashtbl.find_opt legacy_by_spell spell in
            let rank_spells, prereqs =
              match legacy with
              | Some lid ->
                  let _, ranks, pre = Hashtbl.find legacy_by_id lid in
                  (ranks, pre)
              | None -> ([], [])
            in
            let edges =
              Option.value ~default:[] (Hashtbl.find_opt incoming id)
              |> List.filter_map (fun e ->
                  let parent = Table.int te "LeftTraitNodeID" e in
                  if
                    Table.int te "Type" e <> 2
                    || (not (Hashtbl.mem max_ranks_of parent))
                    || Hashtbl.find y_of parent > y
                  then None
                  else
                    let ranks = Hashtbl.find max_ranks_of parent in
                    Some
                      (parent, ranks, Table.int te "ID" e, Table.int te "Type" e))
              |> List.sort compare
            in
            {
              id;
              tree;
              class_;
              tab;
              line = List.assoc tab tab_line;
              name;
              icon;
              x;
              y;
              row = (y - Hashtbl.find tree_min_y tree) / step;
              column = (x - block_x) / step;
              max_ranks = mr;
              entry = eid;
              definition = did;
              spell;
              rank_spells;
              legacy;
              edges;
            })
          with_tab
        |> List.sort (fun a b ->
            compare
              (a.class_, Hashtbl.find tab_order a.tab, a.row, a.column, a.id)
              (b.class_, Hashtbl.find tab_order b.tab, b.row, b.column, b.id))
      in
      let r = (nodes, tree_class, class_tabs, tab_name) in
      memo := Some r;
      r

(* Spells a node makes learnable: its own spell when active, and what it teaches through
   SpellLearnSpell or SPELL_EFFECT_LEARN_SPELL. Used by the ability generator. *)
let grants ctx =
  let nodes, _, _, _ = compute ctx in
  let learn = table ctx "SpellLearnSpell" in
  let learns = Table.group learn "SpellID" in
  let eff = table ctx "SpellEffect" in
  let effects = Table.group eff "SpellID" in
  let h = Hashtbl.create 512 in
  List.iter
    (fun n ->
      let sources = n.spell :: n.rank_spells in
      List.iter
        (fun s ->
          List.iter
            (fun l -> Hashtbl.replace h (Table.int learn "LearnSpellID" l) n)
            (Option.value ~default:[] (Hashtbl.find_opt learns s));
          List.iter
            (fun e ->
              if
                Table.int eff "Effect" e = 36
                && Table.int eff "DifficultyID" e = 0
              then Hashtbl.replace h (Table.int eff "EffectTriggerSpell" e) n)
            (Option.value ~default:[] (Hashtbl.find_opt effects s)))
        sources;
      if not (Hashtbl.mem h n.spell) then Hashtbl.replace h n.spell n)
    nodes;
  h

let generate ctx b =
  let nodes, tree_class, class_tabs, tab_name = compute ctx in
  let cls = table ctx "ChrClasses" in
  let class_slug = Hashtbl.create 16 in
  Array.iter
    (fun r ->
      Hashtbl.replace class_slug (Table.int cls "ID" r)
        (slugify (Table.str cls "Name_lang" r)))
    cls.rows;
  let sl = table ctx "SkillLine" in
  let line_name = Table.index sl "ID" in
  let line_slug l =
    rust_slug (Table.str sl "DisplayName_lang" (Hashtbl.find line_name l))
  in
  let tab_line = List.map (fun (l, t) -> (t, l)) Roots.talent_tab_lines in
  let seen = Hashtbl.create 1024 in
  let overrides = Curation.slug_overrides ctx in
  bprintf b "let nodes : Schema.talent_node array = [|\n";
  List.iter
    (fun n ->
      let scope = Hashtbl.find class_slug n.class_ ^ "/" ^ line_slug n.line in
      let base = rust_slug n.name in
      let rec pick k =
        let s = if k = 1 then base else sprintf "%s-%d" base k in
        if Hashtbl.mem seen (scope ^ "/" ^ s) then pick (k + 1) else s
      in
      let generated = pick 1 in
      let slug =
        match
          List.assoc_opt ("talents/" ^ scope ^ "/" ^ generated) overrides
        with
        | Some s -> s
        | None -> generated
      in
      let path = scope ^ "/" ^ slug in
      Hashtbl.replace seen (scope ^ "/" ^ generated) ();
      Hashtbl.replace seen path ();
      let points = rank_points ctx n.definition n.max_ranks in
      bprintf b
        "  { id = Id.Talent_node.Talent_node %d; tree = \
         Id.Talent_tree.Talent_tree %d; class_ = Id.Class.Class %d;\n\
        \    tab = %d; skill_line = Id.Skill_line.Skill_line %d; path = %S; \
         slug = %S; name = %S;\n\
        \    icon = %s; row = %d; column = %d; x = %d; y = %d; max_ranks = %d;\n\
        \    entry = %d; definition = %d; spell = Id.Spell.Spell %d; \
         rank_spells = %s;\n\
        \    rank_points = %s;\n\
        \    edges = %s };\n"
        n.id n.tree n.class_ n.tab n.line path slug n.name (icon ctx n.icon)
        n.row n.column n.x n.y n.max_ranks n.entry n.definition n.spell
        (Emit.array (sprintf "Id.Spell.Spell %d") n.rank_spells)
        (Emit.list
           (fun (i, mul, vs) ->
             sprintf "{ effect_index = %d; multiply = %b; by_rank = %s }" i mul
               (Emit.array Emit.float vs))
           points)
        (Emit.list
           (fun (p, rk, e, k) ->
             sprintf
               "Requires { node = Id.Talent_node.Talent_node %d; ranks = %d; \
                edge = %d; kind = %d }"
               p rk e k)
           n.edges))
    nodes;
  bprintf b "|]\n\nlet trees : Schema.talent_tree list = [\n";
  List.iter
    (fun (tree, c) ->
      bprintf b
        "  { id = Id.Talent_tree.Talent_tree %d; class_ = Id.Class.Class %d; \
         tabs = %s };\n"
        tree c
        (Emit.list
           (fun t ->
             sprintf "(%d, Id.Skill_line.Skill_line %d, %S)" t
               (List.assoc t tab_line) (Hashtbl.find tab_name t))
           (class_tabs c)))
    (List.sort compare tree_class);
  bprintf b "]\n";
  eprintf "talents: %d nodes in %d trees\n%!" (List.length nodes)
    (List.length tree_class)

(* Legacy perks: nodes of the trait trees of TraitSystem 45. Nodes whose spell is the client's
   placeholder "Unknown" (1317256, two per tree) are left out. *)
let legacy ctx b =
  let tt = table ctx "TraitTree" in
  let trees =
    Array.to_list tt.rows
    |> List.filter (fun r -> Table.int tt "TraitSystemID" r = 45)
    |> List.map (fun r -> Table.int tt "ID" r)
  in
  let tn = table ctx "TraitNode"
  and xe = table ctx "TraitNodeXTraitNodeEntry" in
  let et = table ctx "TraitNodeEntry" and dt = table ctx "TraitDefinition" in
  let entries = Table.index et "ID" and defs = Table.index dt "ID" in
  let node_entries = Table.group xe "TraitNodeID" in
  let names = Table.index (table ctx "SpellName") "ID" in
  let spell_name s =
    match Hashtbl.find_opt names s with
    | Some r -> Table.str (table ctx "SpellName") "Name_lang" r
    | None -> ""
  in
  let misc = Spells.by_spell ctx "SpellMisc" in
  let spell_icon s =
    match Spells.one misc s with
    | Some r -> Table.int (fst misc) "SpellIconFileDataID" r
    | None -> 0
  in
  let te = table ctx "TraitEdge" in
  let incoming = Table.group te "RightTraitNodeID" in
  let placeholder = 1317256 in
  bprintf b "let perks : Schema.legacy_perk array = [|\n";
  let n = ref 0 in
  Array.iter
    (fun r ->
      let tree = Table.int tn "TraitTreeID" r and id = Table.int tn "ID" r in
      if List.mem tree trees then
        let xs =
          Option.value ~default:[] (Hashtbl.find_opt node_entries id)
          |> List.sort (fun a c ->
              compare (Table.int xe "_Index" a) (Table.int xe "_Index" c))
          |> List.filter_map (fun x ->
              Hashtbl.find_opt entries (Table.int xe "TraitNodeEntryID" x))
        in
        let ds =
          List.filter_map
            (fun e ->
              Hashtbl.find_opt defs (Table.int et "TraitDefinitionID" e))
            xs
        in
        match ds with
        | [] -> ()
        | d :: _ ->
            let spell = Table.int dt "SpellID" d in
            if spell <> placeholder then begin
              incr n;
              let name =
                match Table.str dt "OverrideName_lang" d with
                | "" -> spell_name spell
                | x -> x
              in
              let max_ranks =
                if List.length xs > 1 then List.length xs
                else Table.int et "MaxRanks" (List.hd xs)
              in
              let requires =
                Option.value ~default:[] (Hashtbl.find_opt incoming id)
                |> List.map (fun e -> Table.int te "LeftTraitNodeID" e)
                |> List.sort_uniq compare
              in
              bprintf b
                "  { node = Id.Talent_node.Talent_node %d; tree = \
                 Id.Talent_tree.Talent_tree %d; slug = %S; name = %S; spell = \
                 Id.Spell.Spell %d; icon = %s; max_ranks = %d; definitions = \
                 %s; requires = %s; x = %d; y = %d };\n"
                id tree (rust_slug name) name spell
                (icon ctx
                   (match Table.int dt "OverrideIcon" d with
                   | 0 -> spell_icon spell
                   | i -> i))
                max_ranks
                (Emit.list string_of_int
                   (List.map (fun d -> Table.int dt "ID" d) ds))
                (Emit.list (sprintf "Id.Talent_node.Talent_node %d") requires)
                (Table.int tn "PosX" r) (Table.int tn "PosY" r)
            end)
    tn.rows;
  bprintf b "|]\n";
  eprintf "legacy perks: %d\n%!" !n
