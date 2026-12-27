(* Tooltips: templates, formulas and values against Forever's own tooltips and the Rust core's. *)
open Everforge
open Check

(* {1 Fixture reading} A JSON string field, decoded (escapes included). *)
let json_string_at l i =
  let b = Buffer.create 64 in
  let rec go i =
    match l.[i] with
    | '"' -> i + 1
    | '\\' -> (
        match l.[i + 1] with
        | 'n' ->
            Buffer.add_char b '\n';
            go (i + 2)
        | 'r' ->
            Buffer.add_char b '\r';
            go (i + 2)
        | 't' ->
            Buffer.add_char b '\t';
            go (i + 2)
        | 'u' ->
            let code = int_of_string ("0x" ^ String.sub l (i + 2) 4) in
            Buffer.add_utf_8_uchar b (Uchar.of_int code);
            go (i + 6)
        | c ->
            Buffer.add_char b c;
            go (i + 2))
    | c ->
        Buffer.add_char b c;
        go (i + 1)
  in
  let next = go i in
  (Buffer.contents b, next)

let field l key =
  let k = "\"" ^ key ^ "\":" in
  match Str.search_forward (Str.regexp_string k) l 0 with
  | exception Not_found -> None
  | i ->
      let j = i + String.length k in
      if l.[j] = '"' then Some (fst (json_string_at l (j + 1)))
      else
        let e = ref j in
        while !e < String.length l && not (List.mem l.[!e] [ ','; '}' ]) do
          incr e
        done;
        Some (String.sub l j (!e - j))

(* [{"ok":"..."}] or [{"err":"..."}] under [key]. *)
let outcome l key =
  let k = "\"" ^ key ^ "\":{\"" in
  let i = Str.search_forward (Str.regexp_string k) l 0 + String.length k in
  let ok = String.equal (String.sub l i 2) "ok" in
  let s, _ = json_string_at l (i + if ok then 5 else 6) in
  if ok then Ok s else Error s

let lines path =
  let ic = open_in path in
  let all = In_channel.input_all ic in
  close_in ic;
  String.split_on_char '\n' all
  |> List.filter (fun l -> not (String.equal l ""))

(* {1 5.1 Template.parse} Every description, aura description and description
   variable set of the build parses. *)
let () =
  let templates = ref 0 and failed = ref [] in
  Spell.iter (fun s ->
      List.iter
        (fun t ->
          if not (String.equal t "") then (
            incr templates;
            match Tooltip.Template.parse t with
            | Ok _ -> ()
            | Error e -> failed := (Id.Spell.to_int s.id, e, t) :: !failed))
        [ s.description; s.aura_description ];
      if not (String.equal s.description_variables "") then (
        incr templates;
        match Tooltip.Template.variables s.description_variables with
        | Ok _ -> ()
        | Error e ->
            failed :=
              (Id.Spell.to_int s.id, e, s.description_variables) :: !failed));
  List.iter
    (fun (id, e, t) -> Printf.printf "  parse %d: %s\n    %S\n" id e t)
    (List.rev !failed);
  eq_int "templates that fail to parse" (List.length !failed) 0;
  (* No token falls back to text: a '$' left in text is a token the parser
     missed. *)
  let leftovers = ref [] in
  let rec scan id = function
    | Tooltip.Template.Text t when String.contains t '$' ->
        leftovers := (id, t) :: !leftovers
    | Choice { yes; no; _ } ->
        List.iter (scan id) yes;
        List.iter (scan id) no
    | _ -> ()
  in
  Spell.iter (fun s ->
      List.iter
        (fun t ->
          match Tooltip.Template.parse t with
          | Ok nodes -> List.iter (scan (Id.Spell.to_int s.id)) nodes
          | Error _ -> ())
        [ s.description; s.aura_description ]);
  List.iter (fun (id, t) -> Printf.printf "  leftover %d: %S\n" id t) !leftovers;
  eq_int "tokens left as text" (List.length !leftovers) 0;
  Printf.printf "parse: %d templates\n" !templates

(* {1 Comparing texts} Line endings and runs of spaces do not count. [conventions]
   also forgives what both renderers may print differently on purpose (written
   up when the renderer was built): "60 min" for "1 hour", the Rust core's "1 sec seconds",
   and numbers within float noise (formula mode) or 0.005 (values print two
   decimals). The same rules live in scripts/classify-tooltip-differences.mjs. *)
let norm s =
  let s = Str.global_replace (Str.regexp_string "\r\n") "\n" s in
  String.trim (Str.global_replace (Str.regexp "[ \t]+") " " s)

let hours s =
  let re = Str.regexp "\\b\\([0-9]+\\) min\\b" in
  Str.global_substitute re
    (fun t ->
      let n = int_of_string (Str.matched_group 1 t) in
      let e = Str.match_end () in
      let minutes =
        e + 4 <= String.length t && String.equal (String.sub t e 4) "utes"
      in
      if (not minutes) && n >= 60 && n mod 60 = 0 then
        Printf.sprintf "%d hour%s" (n / 60) (if n = 60 then "" else "s")
      else Str.matched_string t)
    s

let conv s =
  norm s |> hours
  |> Str.global_replace (Str.regexp_string " sec seconds") " seconds"
  |> Str.global_replace (Str.regexp_string " sec second") " second"

let number_re = Str.regexp "-?[0-9]+\\(\\.[0-9]+\\)?"

let numbers s =
  let rec go pos acc =
    match Str.search_forward number_re s pos with
    | exception Not_found -> List.rev acc
    | _ -> go (Str.match_end ()) (float_of_string (Str.matched_string s) :: acc)
  in
  go 0 []

let close ~tol a b =
  let a = conv a and b = conv b in
  String.equal
    (Str.global_replace number_re "#" a)
    (Str.global_replace number_re "#" b)
  && List.for_all2
       (fun x y ->
         Float.abs (x -. y)
         <= Float.max tol
              (1e-4 *. Float.max 1. (Float.max (Float.abs x) (Float.abs y))))
       (numbers a) (numbers b)

(* [spell<TAB>…<TAB>category] rows of a differences file, keyed by their first
   columns. *)
let differences path ~key_columns =
  let tbl = Hashtbl.create 512 in
  (match lines path with
  | _header :: rows ->
      List.iter
        (fun l ->
          let cols = String.split_on_char '\t' l in
          let key =
            String.concat "\t" (List.filteri (fun i _ -> i < key_columns) cols)
          in
          Hashtbl.replace tbl key (List.nth cols key_columns))
        rows
  | [] -> ());
  tbl

let unrendered t =
  (* 60.tools prints "?" for a value it cannot compute and keeps unknown tokens. *)
  String.contains t '$'
  ||
  match
    Str.search_forward
      (Str.regexp "\\(^\\|[ \t\n]\\)\\?\\([ \t\n%.,;]\\|$\\)")
      t 0
  with
  | _ -> true
  | exception Not_found -> false

let module_counts () = Hashtbl.create 16

let bump tbl k =
  Hashtbl.replace tbl k (1 + Option.value ~default:0 (Hashtbl.find_opt tbl k))

let show_counts name tbl =
  Hashtbl.fold (fun k v acc -> (k, v) :: acc) tbl []
  |> List.sort compare
  |> List.iter (fun (k, v) -> Printf.printf "  %s %s: %d\n" name k v)

module R = Tooltip.Render

(* {1 5.2 Forever's own spell tooltips} 60.tools renders the client's base values
   (test/fixtures/tooltips/spells.jsonl, scripts/fetch-spell-tooltips.mjs). Every
   spell it renders fully equals [values] at the same level with no stats, unless
   tooltips-differences lists why not; a listed spell must still differ. *)
let () =
  let listed =
    differences "fixtures/tooltips/spells-differences.tsv" ~key_columns:1
  in
  let equal = ref 0 and counts = module_counts () in
  List.iter
    (fun l ->
      let spell = int_of_string (Option.get (field l "spell")) in
      let text = Option.get (field l "description") in
      if not (unrendered text) then
        match Spell.find (Id.Spell.v spell) with
        | None -> ()
        | Some s -> (
            let level =
              match field l "level" with
              | Some "null" | None -> max 1 s.levels.base
              | Some n -> int_of_string n
            in
            let mine = R.values (R.context ~level ()) s in
            let same =
              match mine with
              | Ok t -> String.equal (norm t) (norm text)
              | Error _ -> false
            in
            match (same, Hashtbl.find_opt listed (string_of_int spell)) with
            | true, None -> incr equal
            | true, Some c ->
                check
                  (Printf.sprintf "spell %d listed (%s) but equal" spell c)
                  false
            | false, Some c -> bump counts c
            | false, None ->
                check
                  (Printf.sprintf "spell %d at level %d: %S, 60.tools %S" spell
                     level
                     (match mine with
                     | Ok t -> t
                     | Error m ->
                         String.concat "; "
                           (List.map
                              (fun (m : R.missing) -> m.var ^ " " ^ m.why)
                              m))
                     text)
                  false))
    (lines "fixtures/tooltips/spells.jsonl");
  Printf.printf "60.tools spells: %d equal\n" !equal;
  show_counts "listed" counts;
  check "most of Forever's spell tooltips equal" (!equal >= 1280)

(* {1 Forever's talent tooltips} Every rank of every talent
   (test/fixtures/tooltips/talents.jsonl), rendered with only that talent at that
   rank, at its spell's level. *)
let () =
  let listed =
    differences "fixtures/tooltips/talents-differences.tsv" ~key_columns:3
  in
  let equal = ref 0 and counts = module_counts () in
  let decode s =
    let hex = "[0-9a-fA-F]" in
    Str.global_replace
      (Str.regexp
         ("|[cC]" ^ String.concat "" (List.init 8 (fun _ -> hex)) ^ "\\||[rR]"))
      "" s
    |> Str.global_replace (Str.regexp_string "\\r\\n") "\n"
  in
  let texts l =
    let i =
      Str.search_forward (Str.regexp_string "\"descriptions\":[") l 0 + 16
    in
    let rec go i acc =
      if Char.equal l.[i] ']' then List.rev acc
      else
        let i = if Char.equal l.[i] ',' then i + 1 else i in
        let s, next = json_string_at l (i + 1) in
        go next (s :: acc)
    in
    go i []
  in
  List.iter
    (fun l ->
      let cls = Option.get (field l "class")
      and name = Option.get (field l "name") in
      let class_ = (Option.get (Class.by_slug cls)).id in
      match
        List.filter
          (fun (n : Talent.node) -> String.equal n.name name)
          (Talent.of_class class_)
      with
      | [ n ] ->
          List.iteri
            (fun i raw ->
              let text = decode raw and rank = i + 1 in
              (* Iron Will has three ranks since 71619, five in the snapshot. *)
              if rank <= n.max_ranks && not (unrendered text) then
                let s = Option.get (Talent.rank_spell n rank) in
                let ctx =
                  {
                    (R.context ~level:(max 1 s.levels.base) ()) with
                    talents = [ (n.id, rank) ];
                  }
                in
                let mine = R.values ctx s in
                let same =
                  match mine with
                  | Ok t -> String.equal (norm t) (norm text)
                  | Error _ -> false
                in
                let key = Printf.sprintf "%s\t%s\t%d" cls name rank in
                match (same, Hashtbl.find_opt listed key) with
                | true, None -> incr equal
                | true, Some c ->
                    check
                      (Printf.sprintf "talent %s listed (%s) but equal" key c)
                      false
                | false, Some c -> bump counts c
                | false, None ->
                    check
                      (Printf.sprintf "talent %s rank %d: %S, 60.tools %S" name
                         rank
                         (match mine with Ok t -> t | Error _ -> "error")
                         text)
                      false)
            (texts l)
      | _ -> check ("talent " ^ name ^ " maps to one node") false)
    (lines "fixtures/tooltips/talents.jsonl");
  Printf.printf "60.tools talent ranks: %d equal\n" !equal;
  show_counts "listed" counts;
  check "most talent ranks equal" (!equal >= 1150)

(* {1 The Rust core's renderer} test/fixtures/rust/tooltips.jsonl holds its
   formula and values renders of every rank it knew (export_everforge --tooltips).
   Where the template is unchanged, every formula render and every values render
   at level 60 without stats equals everforge's after [conventions], or
   tooltip-differences.tsv names the reason. Changed templates and spells gone
   from this build are counted. *)
let () =
  let listed =
    differences "fixtures/rust/tooltip-differences.tsv" ~key_columns:3
  in
  let equal = ref 0
  and conventions = ref 0
  and gone = ref 0
  and changed = ref 0 in
  let gone_ids = Hashtbl.create 16 in
  let counts = module_counts () in
  List.iter
    (fun l ->
      let spell = int_of_string (Option.get (field l "spell")) in
      let which = Option.get (field l "text") in
      match Spell.find (Id.Spell.v spell) with
      | None ->
          incr gone;
          Hashtbl.replace gone_ids spell ()
      | Some s ->
          let text =
            if String.equal which "description" then R.Description
            else R.Aura_description
          in
          let src =
            match text with
            | R.Description -> s.description
            | Aura_description -> s.aura_description
          in
          if not (String.equal src (Option.get (field l "source"))) then
            incr changed
          else
            List.iter
              (fun mode ->
                match outcome l mode with
                | Error _ -> ()
                | Ok rust -> (
                    let mine, tol =
                      match mode with
                      | "formula" -> (Ok (R.formula ~text s), 0.)
                      | _ -> (R.values ~text (R.context ()) s, 0.0051)
                    in
                    let key = Printf.sprintf "%d\t%s\t%s" spell which mode in
                    let exact =
                      match mine with
                      | Ok t -> String.equal (norm t) (norm rust)
                      | Error _ -> false
                    in
                    let near =
                      match mine with
                      | Ok t -> close ~tol t rust
                      | Error _ -> false
                    in
                    match (near, Hashtbl.find_opt listed key) with
                    | true, None ->
                        if exact then incr equal else incr conventions
                    | true, Some c ->
                        check
                          (Printf.sprintf "%s listed (%s) but equal" key c)
                          false
                    | false, Some c -> bump counts (mode ^ " " ^ c)
                    | false, None ->
                        check
                          (Printf.sprintf "%s: %S, Rust %S" key
                             (match mine with Ok t -> t | Error _ -> "error")
                             rust)
                          false))
              [ "formula"; "bare" ])
    (lines "fixtures/rust/tooltips.jsonl");
  Printf.printf
    "Rust renders: %d equal, %d equal under conventions; templates changed \
     since: %d, spells gone: %d\n"
    !equal !conventions !changed !gone;
  show_counts "listed" counts;
  (* 11 of them through hotfixes alone (curation/text.tsv): Life Tap, Explosive
     Trap and Touch of the Grave. *)
  eq_int "Rust ranks whose template changed in this build" !changed 378;
  eq_int "Rust ranks whose spell is gone" !gone 22;
  (* The 16 spells behind them: 7 the client deleted (the Blessings of Light 19977-19979,
     Greater Blessing of Salvation 25895 and Light 25890, Blessing of Salvation 1038, the old
     Mutilate strike 1310707), and 9 old rank copies it keeps without any way to learn them
     (no SkillLineAbility, SpellLearnSpell or TraitDefinition row): Primal Bite 1238073,
     Lava Burst 1238299/1238300, Binding Heal 1240770-1240774 and Savage 20574. The
     abilities themselves are in the catalog under their current spells. *)
  eq_str "Rust spells gone"
    (Hashtbl.fold (fun k () a -> k :: a) gone_ids []
    |> List.sort compare |> List.map string_of_int |> String.concat " ")
    "1038 19977 19978 19979 20574 25890 25895 1238073 1238299 1238300 1240770 \
     1240771 1240772 1240773 1240774 1310707";
  check "most Rust renders equal" (!equal >= 3190)

(* {1 Rendering rules, one example each} *)
let () =
  let sp n = Spell.get (Id.Spell.v n) in
  let ok = function
    | Ok s -> s
    | Error ms ->
        "missing: "
        ^ String.concat "; " (List.map (fun (m : R.missing) -> m.var) ms)
  in
  let has name hay needle =
    check
      (Printf.sprintf "%s: %S in %S" name needle hay)
      (match Str.search_forward (Str.regexp_string needle) hay 0 with
      | _ -> true
      | exception Not_found -> false)
  in
  let talent cls slug =
    Option.get (Talent.by_slug (Option.get (Class.by_slug cls)).id slug)
  in
  (* Parse trees. *)
  (match Tooltip.Template.parse "$?s123[a][b]" with
  | Ok [ Choice { cond = Known id; yes = [ Text "a" ]; no = [ Text "b" ] } ] ->
      check "known condition" (Id.Spell.to_int id = 123)
  | _ -> check "parse $?s123[a][b]" false);
  (match Tooltip.Template.parse "${$m1/-1000}.1 sec" with
  | Ok [ Value { precision = Some 1; bare = false; _ }; Text " sec" ] -> ()
  | _ -> check "parse precision suffix" false);
  (match Tooltip.Template.parse "$s3 combo $lpoint:points;" with
  | Ok
      [
        Value { bare = true; _ };
        Text " combo ";
        Plural { singular = "point"; plural = "points" };
      ] ->
      ()
  | _ -> check "parse plural" false);
  (match Tooltip.Template.parse "$/10;17057s1" with
  | Ok
      [
        Value
          {
            expr = Binop (Div, Var (Other _, Effect_value 1), Num 10.);
            bare = true;
            _;
          };
      ] ->
      ()
  | _ -> check "parse scaled reference" false);
  (* Rolls round to the nearest, ties to even (EV-0101); ends print as a range. *)
  check "round 10.5 to 10" (Float.equal (Effect.round_even 10.5) 10.);
  check "round 13.5 to 14" (Float.equal (Effect.round_even 13.5) 14.);
  eq_str "Lightning Bolt rank 1 at level 1"
    (ok (R.values (R.context ~level:1 ()) (sp 403)))
    "Casts a bolt of lightning at the target for 15 to 17 Nature damage.";
  (match R.segments (R.context ~level:1 ()) (sp 403) with
  | Ok
      [
        Plain _;
        Number { value = 15.; _ };
        Plain " to ";
        Number { value = 17.; _ };
        Plain _;
      ] ->
      ()
  | _ -> check "segments of a roll" false);
  (* A weapon strike's flat damage scales with its weapon percent (EV-0101). *)
  has "Holy Strike rank 1 at level 20"
    (ok (R.values (R.context ~level:20 ()) (sp 679)))
    "plus an additional 2 to 4 as Holy damage";
  (* Formulas: midpoint, level growth, coefficient, and the variance note. *)
  eq_str "Fireball rank 1 formula"
    (R.formula (sp 133))
    "Hurls a fiery ball that causes 20 + (min(character level, 5) − 1) × 0.2 + \
     spell power × 0.429 Fire damage and an additional 2 Fire damage over 4 \
     sec. Actual amount varies.";
  (* Spell power counts per tick of a periodic effect. *)
  has "Corruption rank 1 with 300 spell power"
    (ok (R.values { (R.context ()) with spell_power = 300. } (sp 172)))
    "causing 280 Shadow damage over 12 sec";
  (* Bare tokens print their size; expressions keep the sign. *)
  let benediction = talent "paladin" "benediction" in
  has "Benediction rank 1"
    (ok
       (R.values
          { (R.context ()) with talents = [ (benediction.id, 1) ] }
          (sp (Id.Spell.to_int benediction.spell))))
    "by 2%";
  has "Benediction formula"
    (R.formula (sp (Id.Spell.to_int benediction.spell)))
    "by 2/4/6/8/10%";
  let slam = talent "warrior" "improved-slam" in
  has "Improved Slam rank 1"
    (ok
       (R.values
          { (R.context ()) with talents = [ (slam.id, 1) ] }
          (sp (Id.Spell.to_int slam.spell))))
    "by 2.5 sec, the cast time and global cooldown by 0.25 sec";
  (* [${$s1/-1000}]: the sign of [$s1] counts inside an expression too. *)
  let flash = talent "rogue" "flash-of-steel" in
  has "Flash of Steel rank 5"
    (ok
       (R.values
          { (R.context ()) with talents = [ (flash.id, 5) ] }
          (sp (Id.Spell.to_int flash.spell))))
    "reduces its cooldown by 2.0 sec";
  has "Eclipse's buff prints the size of its amount"
    (ok (R.values ~text:Aura_description (R.context ()) (sp 408255)))
    "has 0.5 sec reduced";
  has "Improved Fire Blast formula" (R.formula (sp 11078)) "spell by 1/2 sec";
  (* Each rank's own multiplier, not both ranks inside one sum. *)
  has "Life Tap formula" (R.formula (sp 1454)) "\u{00D7} 1.1/1.2 Mana for you";
  (* The template's hyphen between two formulas is a range, not a minus. *)
  has "Eviscerate rank 1 formula"
    (R.formula (sp 2098))
    "\u{00D7} effect multiplier to ";
  (* Growth counts from the base level, here 0, as in the values. *)
  has "Shadow Cleave formula"
    (R.formula (sp 403835))
    "4 + min(character level, 5) \u{00D7} 0.13";
  (* Talents modify the spells they name, unless the template applies them itself. *)
  let ipws = fst (Option.get (Talent.of_spell (Id.Spell.v 14748))) in
  has "Power Word: Shield rank 1"
    (ok (R.values (R.context ()) (sp 17)))
    "absorbing 62 damage";
  has "Power Word: Shield with Improved Power Word: Shield 3/3"
    (ok (R.values { (R.context ()) with talents = [ (ipws.id, 3) ] } (sp 17)))
    "absorbing 74.4 damage";
  let ifw = fst (Option.get (Talent.of_spell (Id.Spell.v 11094))) in
  has "Fire Ward with Improved Fire Ward 2/2"
    (ok (R.values { (R.context ()) with talents = [ (ifw.id, 2) ] } (sp 543)))
    "grants a 20% chance";
  (* A scaled token scales the roll's midpoint. *)
  has "Seal of Command's judgement"
    (ok (R.values (R.context ()) (sp 20375)))
    "causing 70.9 Holy damage, 138 to 146";
  (* Official server coefficients the client lacks (Correction). *)
  has "Swipe formula" (R.formula (sp 779)) "attack power × 0.03";
  (* Missing inputs are named, never guessed. *)
  (match R.values (R.context ()) (sp 556) with
  | Error [ { var = "$z"; _ } ] -> ()
  | _ -> check "Astral Recall needs the hearthstone destination" false);
  has "Astral Recall with a home"
    (ok (R.values { (R.context ()) with home = Some "Orgrimmar" } (sp 556)))
    "twisting nether back to Orgrimmar.";
  let missing_vars ctx s =
    match R.values ctx s with
    | Ok _ -> ""
    | Error ms -> String.concat " " (List.map (fun (m : R.missing) -> m.var) ms)
  in
  (* Expected texts below: Wowhead's Forever tooltips, read 2026-12-27. *)
  (* A hotfix moved Explosive Trap's burn to a spell of its own and changed the
     template with it (curation/text.tsv). *)
  has "Explosive Trap rank 1"
    (ok (R.values (R.context ()) (sp 13813)))
    "causing 105 to 135 Fire damage and 150 additional Fire damage over 20 sec \
     to all within 10 yards";
  eq_str "the burn's own aura"
    (ok (R.values ~text:R.Aura_description (R.context ()) (sp 1334727)))
    "15 Fire damage every 2 seconds.";
  has "Touch of the Grave"
    (ok (R.values (R.context ()) (sp 1260189)))
    "dealing up to 4% and restoring 5% of your maximum Health";
  (* An untaken talent adds nothing to a sum; a taken one counts once. *)
  let ilt = fst (Option.get (Talent.of_spell (Id.Spell.v 18182))) in
  has "Life Tap rank 1"
    (ok (R.values { (R.context ()) with spirit = 100. } (sp 1454)))
    "Converts 130 Health into 130 Mana";
  has "Life Tap rank 1 with Improved Life Tap 2/2"
    (ok
       (R.values
          { (R.context ()) with spirit = 100.; talents = [ (ilt.id, 2) ] }
          (sp 1454)))
    "Converts 130 Health into 156 Mana";
  eq_str "Improved Life Tap's own text needs its rank"
    (missing_vars (R.context ()) (sp 18182))
    "talent Improved Life Tap";
  eq_str "a talent known without its rank is not guessed"
    (missing_vars
       { (R.context ()) with known_spells = [ Id.Spell.v 18182 ] }
       (sp 1454))
    "talent Improved Life Tap";
  (* Frost Ward's template applies Frost Warding's third effect itself; the
     second still raises the spell's chance to negate. *)
  let fw = fst (Option.get (Talent.of_spell (Id.Spell.v 11189))) in
  has "Frost Ward"
    (ok (R.values { (R.context ()) with spell_power = 100. } (sp 6143)))
    "Absorbs 221 Frost damage.";
  has "Frost Ward with Frost Warding 2/2"
    (ok
       (R.values
          { (R.context ()) with spell_power = 100.; talents = [ (fw.id, 2) ] }
          (sp 6143)))
    "Absorbs 223 Frost damage and grants a 20% chance to negate";
  (* Variables whose names start with a digit: $1h=${0.0765*$SPH}. *)
  has "Seal of Righteousness rank 1 with 100 spell power"
    (ok (R.values { (R.context ()) with spell_power = 100. } (sp 20154)))
    "an additional 10.13 to 20.64 Holy damage";
  (* $apm is melee attack power; Defensive Stance (71) lowers the share. *)
  let ap = { (R.context ()) with attack_power = 1000. } in
  has "Revenge rank 1"
    (ok (R.values ap (sp 6572)))
    "for 270.31 to 273.69 damage";
  has "Revenge rank 1 in Defensive Stance"
    (ok (R.values { ap with active_auras = [ Id.Spell.v 71 ] } (sp 6572)))
    "for 245.31 to 248.69 damage";
  has "Revenge formula"
    (R.formula (sp 6572))
    "otherwise: 0.25) \u{00D7} (if Improved Revenge is active: 1.2/1.4/1.6; \
     otherwise: 1) \u{00D7} attack power";
  eq_str "Death Mark needs the crit chance"
    (missing_vars ap (sp 1316709))
    "$mcrit";
  has "Death Mark with 20% crit"
    (ok (R.values { ap with overrides = [ ("mcrit", 20.) ] } (sp 1316709)))
    "1 point  : 12% stored, 369 damage cap";
  (* An effect number the spell no longer has means its only effect... *)
  has "Piercing Howl" (ok (R.values (R.context ()) (sp 12323))) "within 10 yds";
  has "Contingency Plan rank 5"
    (ok (R.values (R.context ()) (sp 1277640)))
    "a shield absorbing 926 damage and begin healing for 670 Health over 15 sec";
  (* ... unless the text reads that effect by its own number, or there are more. *)
  eq_str "Savage Rend's second effect is gone"
    (missing_vars (R.context ()) (sp 1265831))
    "$1265065s2";
  eq_str "Divine Steed's speed is not one of its two effects"
    (missing_vars (R.context ()) (sp 461607))
    "$s2";
  (* A duration without an end. *)
  has "Find Treasure"
    (ok (R.values (R.context ()) (sp 2481)))
    "Lasts until canceled.";
  has "Find Treasure formula" (R.formula (sp 2481)) "Lasts until canceled.";
  (* A cost in percent of base mana. *)
  has "Shifting Power formula"
    (R.formula (sp 1322605))
    "Instantly convert 55% of base Mana into 40 Energy.";
  eq_str "Shifting Power needs the base mana"
    (missing_vars (R.context ()) (sp 1322605))
    "$c";
  has "Shifting Power with a level 60 Druid's base mana"
    (ok (R.values { (R.context ()) with base_mana = Some 1244 } (sp 1322605)))
    "Instantly convert 684 Mana into 40 Energy.";
  (* Exact halves round up whatever their double: 128.75 + 83 x 0.025. *)
  has "Mend Pet rank 4 with 83 spell power"
    (ok (R.values { (R.context ()) with spell_power = 83. } (sp 3662)))
    "Heals your pet 130.83 health";
  has "Astral Recall formula"
    (R.formula (sp 556))
    "back to hearthstone destination";
  eq_str "format 139.5" (R.format_number 139.5) "139.5";
  eq_str "format 2.4827586" (R.format_number (72. /. 29.)) "2.482759"

(* References to spells the client does not ship: every one is resolved by an alias
   (Curated.Spell_alias: Riposte, Berserking, Flamestrike's aura) or sits in text a Forever
   player never reads. The expected set, by reason:
   - helper and superseded copies whose own text the game never shows (the player versions
     401859, 413259, 439748 and 1240826/7 carry complete templates): Prayer of Mending 401863
     (41635, 48111, 48113), Mind Sear 413260 (48045), Starfall 439753/439756 (48505, 50288,
     50294), Wild Strikes 407975 (8514);
   - Season of Discovery engraving text (skill line 2851) and the rune override spells it
     describes: 399963, 403338, 407613, 407624, 407631, 407669, 407676, 407993, 409541,
     409552, 426158. *)
let () =
  let module T = Tooltip.Template in
  let found = Hashtbl.create 32 in
  let unresolved id =
    (not (Spell.mem id)) && Option.is_none (Curated.Spell_alias.find id)
  in
  let note id =
    if unresolved id then Hashtbl.replace found (Id.Spell.to_int id) ()
  in
  let rec expr = function
    | T.Var (T.Other id, _) -> note id
    | T.Neg e -> expr e
    | T.Binop (_, a, b) ->
        expr a;
        expr b
    | T.Call (_, es) -> List.iter expr es
    | T.If (c, a, b) ->
        cond c;
        expr a;
        expr b
    | _ -> ()
  and cond = function
    | T.Compare (a, _, b) ->
        expr a;
        expr b
    | T.Not c -> cond c
    | T.Any cs | T.All cs -> List.iter cond cs
    | _ -> ()
  in
  let rec nodes ns =
    List.iter
      (function
        | T.Value { expr = e; _ } -> expr e
        | T.Choice { cond = c; yes; no } ->
            cond c;
            nodes yes;
            nodes no
        | T.Include { spell; _ } -> note spell
        | _ -> ())
      ns
  in
  Spell.iter (fun s ->
      List.iter
        (fun t -> match T.parse t with Ok n -> nodes n | Error _ -> ())
        [ s.description; s.aura_description ];
      match T.variables s.description_variables with
      | Ok vs -> List.iter (fun (_, n) -> nodes n) vs
      | Error _ -> ());
  let got =
    Hashtbl.fold (fun k () acc -> k :: acc) found [] |> List.sort compare
  in
  let expected =
    [
      8514;
      41635;
      48045;
      48111;
      48113;
      48505;
      50288;
      50294;
      399963;
      403338;
      407613;
      407624;
      407631;
      407669;
      407676;
      407993;
      409541;
      409552;
      426158;
    ]
  in
  eq_str "unresolved references, each with a reason"
    (String.concat " " (List.map string_of_int got))
    (String.concat " " (List.map string_of_int expected));
  let sp id = Spell.get (Id.Spell.v id) in
  eq_str "Riposte resolves its disarm"
    (R.formula (sp 14251))
    "A strike that becomes active after parrying an opponent's attack.  This \
     attack deals 150% weapon damage and disarms the target for 6 sec.";
  eq_str "Berserking resolves its duration"
    (R.formula (sp 20554))
    "Increases your spellcasting and attack speed by 10% for 15 sec."

let () = finish ()
