(* Readers for curation/*.tsv: hand-kept generator inputs. Every line is validated;
   errors name the file and line. *)

let dir (ctx : Ctx.ctx) =
  Filename.concat (Filename.dirname (Filename.dirname ctx.dir)) "curation"

(* Tab-separated rows without the header and without comment lines. *)
let rows ctx name =
  let path = Filename.concat (dir ctx) name in
  if not (Sys.file_exists path) then []
  else
    In_channel.with_open_text path In_channel.input_lines
    |> List.mapi (fun i l -> (i + 1, l))
    |> List.filter (fun (i, l) -> i > 1 && l <> "" && l.[0] <> '#')
    |> List.map (fun (i, l) ->
        (Printf.sprintf "%s:%d" name i, String.split_on_char '\t' l))

(* curation/slugs.tsv: generated path -> published slug. *)
let slug_overrides ctx =
  rows ctx "slugs.tsv"
  |> List.map (function
    | _, generated :: slug :: _ -> (generated, slug)
    | where, _ -> failwith (where ^ ": expected generated_path, slug, note"))

(* curation/learn-levels.tsv: spell -> learn level, where the client's level is not when a
   player gets the spell (quest rewards). *)
let learn_levels ctx =
  rows ctx "learn-levels.tsv"
  |> List.map (function
    | where, [ spell; level; source ] when source <> "" -> (
        match (int_of_string_opt spell, int_of_string_opt level) with
        | Some s, Some l when l >= 1 && l <= 60 -> (where, s, l)
        | _ -> failwith (where ^ ": expected a spell ID and a level 1 to 60"))
    | where, _ -> failwith (where ^ ": expected spell, level, source"))

type availability = {
  spell : int;
  status : string;
  date : string;
  source : string;
  note : string;
}

(* curation/availability.tsv: per-spell evidence that a player can (or cannot) learn it. *)
let availability ctx =
  rows ctx "availability.tsv"
  |> List.map (function
    | where, spell :: status :: date :: source :: rest ->
        let spell =
          match int_of_string_opt spell with
          | Some n -> n
          | None -> failwith (where ^ ": spell must be a client spell ID")
        in
        if
          not
            (List.mem status
               [ "verified"; "unverified"; "quarantined"; "removed" ])
        then
          failwith
            (where
           ^ ": status must be verified, unverified, quarantined or removed");
        { spell; status; date; source; note = String.concat " " rest }
    | where, _ ->
        failwith (where ^ ": expected spell, status, date, source, note"))

let removed ctx =
  let h = Hashtbl.create 64 in
  List.iter
    (fun a -> if a.status = "removed" then Hashtbl.replace h a.spell ())
    (availability ctx);
  h

(* Spells the ledger has seen learnable in Forever. *)
let verified ctx =
  let h = Hashtbl.create 512 in
  List.iter
    (fun a -> if a.status = "verified" then Hashtbl.replace h a.spell ())
    (availability ctx);
  h

(* Ranks a family must not ship: removed, or quarantined (no learning path shown). *)
let quarantined ctx =
  let h = Hashtbl.create 64 in
  List.iter
    (fun a -> if a.status = "quarantined" then Hashtbl.replace h a.spell ())
    (availability ctx);
  h

let availability_module ctx b =
  Printf.bprintf b
    "let all : (int * string * string * string * string) list = [\n";
  List.iter
    (fun a ->
      Printf.bprintf b "  (%d, %S, %S, %S, %S);\n" a.spell a.status a.date
        a.source a.note)
    (availability ctx);
  Printf.bprintf b "]\n"

(* curation/base-attributes.tsv: race, class, level, five attributes, source. *)
let base_attributes ctx b =
  Printf.bprintf b
    "(* race, class, level, [| Str; Agi; Sta; Int; Spi |] *)\n\
     let rows : (int * int * int * int array) array = [|\n";
  (* Sorted by race, class and level: the library binary-searches the table. *)
  let prev = ref (-1) in
  List.iter
    (function
      | where, r :: c :: l :: s :: a :: st :: i :: sp :: _ ->
          let n x =
            match int_of_string_opt x with
            | Some v -> v
            | None -> failwith (where ^ ": not a number")
          in
          let key = (n r * 1_000_000) + (n c * 1000) + n l in
          if key <= !prev then
            failwith (where ^ ": rows must be sorted by race, class, level");
          prev := key;
          Printf.bprintf b "  (%d, %d, %d, [|%d; %d; %d; %d; %d|]);\n" (n r)
            (n c) (n l) (n s) (n a) (n st) (n i) (n sp)
      | where, _ ->
          failwith
            (where ^ ": expected race, class, level, 5 attributes, source"))
    (rows ctx "base-attributes.tsv");
  Printf.bprintf b "|]\n"

(* curation/corrections.tsv: facts the client does not carry. Columns: spell, field,
   values, provenance, note, origin. Fields: proc_chance, effect_value:<i>, coefficient:<i>,
   cooldown_ms, rule:<name>. Values: numbers per rank, or a rule's parameters as JSON.
   Provenance: official:<url>|<date>, measured:<date>|<note>, historical:<source>,
   assumption:<text>. *)
let corrections ctx b =
  let ok_field f =
    List.mem f [ "proc_chance"; "cooldown_ms" ]
    ||
    match String.index_opt f ':' with
    | Some i -> (
        let k = String.sub f 0 i
        and v = String.sub f (i + 1) (String.length f - i - 1) in
        match k with
        | "effect_value" | "coefficient" -> Option.is_some (int_of_string_opt v)
        | "rule" -> v <> ""
        | _ -> false)
    | None -> false
  in
  let provenance where p =
    let after k =
      String.sub p (String.length k) (String.length p - String.length k)
    in
    let starts k =
      String.length p > String.length k && String.sub p 0 (String.length k) = k
    in
    let split2 s =
      match String.index_opt s '|' with
      | Some i ->
          (String.sub s 0 i, String.sub s (i + 1) (String.length s - i - 1))
      | None -> failwith (where ^ ": provenance needs a | separator")
    in
    if starts "client:" then
      Printf.sprintf "Provenance.Client { build = %S }"
        ("1.60.1.71346 " ^ after "client:")
    else if starts "official:" then
      let url, date = split2 (after "official:") in
      Printf.sprintf "Provenance.Official_notes { url = %S; date = %S }" url
        date
    else if starts "measured:" then
      let date, note = split2 (after "measured:") in
      Printf.sprintf "Provenance.Measured { date = %S; note = %S }" date note
    else if starts "historical:" then
      Printf.sprintf "Provenance.Historical_estimate { source = %S }"
        (after "historical:")
    else if starts "assumption:" then
      Printf.sprintf "Provenance.Assumption %S" (after "assumption:")
    else
      failwith
        (where
       ^ ": provenance must be client:, official:, measured:, historical: or \
          assumption:")
  in
  Printf.bprintf b
    "\n\
    \     (** (spell, field, values, rule parameters, provenance, note, \
     origin) from curation/corrections.tsv. *)\n\
     let all : (int * string * float array * string * Provenance.t * string * \
     string) list = [\n";
  List.iter
    (function
      | where, spell :: field :: values :: prov :: note :: origin :: _ ->
          let spell =
            match int_of_string_opt spell with
            | Some n -> n
            | None -> failwith (where ^ ": spell must be a client spell ID")
          in
          if not (ok_field field) then
            failwith (where ^ ": unknown field " ^ field);
          let is_rule =
            String.length field > 5 && String.sub field 0 5 = "rule:"
          in
          let nums, params =
            if is_rule then ("[||]", values)
            else
              ( "[|"
                ^ String.concat "; "
                    (List.map
                       (fun v ->
                         match float_of_string_opt (String.trim v) with
                         | Some f -> Printf.sprintf "%h" f
                         | None -> failwith (where ^ ": not a number: " ^ v))
                       (String.split_on_char ',' values))
                ^ "|]",
                "" )
          in
          Printf.bprintf b "  (%d, %S, %s, %S, %s, %S, %S);\n" spell field nums
            params (provenance where prov) note origin
      | where, _ ->
          failwith
            (where ^ ": expected spell, field, values, provenance, note, origin"))
    (rows ctx "corrections.tsv");
  Printf.bprintf b "]\n"

(* curation/sheet-curves.tsv: per class and level, percent of dodge and melee crit per Agility and
   of spell crit per Intellect, with the class bases (Forever profiles; scripts/profiles). *)
let sheet_curves ctx b =
  Printf.bprintf b
    "(* class, level, dodge, melee crit, spell crit per point (percent), base \
     dodge, base crit, base spell crit *)\n\
     let rows : (int * int * float * float * float * float * float * float) \
     array = [|\n";
  (* Sorted by class and level: the library binary-searches the table. *)
  let prev = ref (-1) in
  List.iter
    (function
      | where, c :: l :: d :: k :: s :: bd :: bc :: bs :: _ ->
          let f x =
            match float_of_string_opt x with
            | Some v -> v
            | None -> failwith (where ^ ": not a number")
          in
          let n x =
            match int_of_string_opt x with
            | Some v -> v
            | None -> failwith (where ^ ": not a number")
          in
          let key = (n c * 1000) + n l in
          if key <= !prev then
            failwith (where ^ ": rows must be sorted by class, level");
          prev := key;
          Printf.bprintf b "  (%d, %d, %s, %s, %s, %s, %s, %s);\n" (n c) (n l)
            (Emit.float (f d))
            (Emit.float (f k))
            (Emit.float (f s))
            (Emit.float (f bd))
            (Emit.float (f bc))
            (Emit.float (f bs))
      | where, _ -> failwith (where ^ ": expected 8 columns and a source"))
    (rows ctx "sheet-curves.tsv");
  Printf.bprintf b "|]\n"

(* curation/presets.tsv: reference characters per class, role and level band. *)
let presets ctx b =
  Printf.bprintf b
    "(* class, role, level, characters behind the build, characters behind the \
     gear, talents (TraitDefinition:rank), gear totals (stat=value), item \
     armor, weapon and shield kinds worn (class/subclass) *)\n\
     let rows : (int * string * int * int * int * string * string * int * \
     string) array = [|\n";
  List.iter
    (function
      | ( where,
          c :: role :: l :: nb :: ng :: talents :: gear :: armor :: worn :: _ )
        ->
          let n x =
            match int_of_string_opt x with
            | Some v -> v
            | None -> failwith (where ^ ": not a number")
          in
          Printf.bprintf b "  (%d, %S, %d, %d, %d, %S, %S, %d, %S);\n" (n c)
            role (n l) (n nb) (n ng) talents gear (n armor) worn
      | where, _ -> failwith (where ^ ": expected 9 columns"))
    (rows ctx "presets.tsv");
  Printf.bprintf b "|]\n"
