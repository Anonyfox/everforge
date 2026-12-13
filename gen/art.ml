(* Art beyond spell and item icons, from the client's own textures: class and race portraits
   (texture atlases), faction emblems, talent tab backgrounds (four talent-frame quadrants) and
   tab icons, role icons, school and resistance icons. Every image is a path under assets/ with
   its size; [sources] says how scripts/assets.mjs makes each file from the installed client. *)

open Printf
open Ctx

(* {1 Client lookups} *)

let manifest ctx =
  let t = table ctx "ManifestInterfaceData" in
  let id = Table.int t "ID"
  and path = Table.str t "FilePath"
  and name = Table.str t "FileName" in
  fun dir file ->
    let want = String.lowercase_ascii (dir ^ file) in
    match
      Array.find_opt
        (fun r -> String.equal (String.lowercase_ascii (path r ^ name r)) want)
        t.rows
    with
    | Some r -> id r
    | None -> failwith (sprintf "art: no client file %s%s" dir file)

type region = { fdid : int; x : int; y : int; w : int; h : int }

(* An atlas member by name: its texture file and the committed rectangle. *)
let atlas ctx =
  let m = table ctx "UiTextureAtlasMember" and a = table ctx "UiTextureAtlas" in
  let mi = Table.int m and ms = Table.str m and ai = Table.int a in
  fun name ->
    match
      Array.find_opt (fun r -> String.equal (ms "CommittedName" r) name) m.rows
    with
    | None -> failwith ("art: no atlas member " ^ name)
    | Some r -> (
        let atlas_id = mi "UiTextureAtlasID" r in
        match Array.find_opt (fun x -> ai "ID" x = atlas_id) a.rows with
        | None -> failwith (sprintf "art: atlas %d of %s missing" atlas_id name)
        | Some x ->
            let left = mi "CommittedLeft" r and top = mi "CommittedTop" r in
            {
              fdid = ai "FileDataID" x;
              x = left;
              y = top;
              w = mi "CommittedRight" r - left;
              h = mi "CommittedBottom" r - top;
            })

(* {1 Output} *)

let image path w h = sprintf "{ path = %S; width = %d; height = %d }" path w h

(* path, kind (0 file, 1 region, 2 talent quadrants), arguments *)
let sources = ref []
let file path fdid = sources := (path, 0, [ fdid ]) :: !sources

let region path r =
  sources := (path, 1, [ r.fdid; r.x; r.y; r.w; r.h ]) :: !sources

let generate ctx b =
  sources := [];
  let man = manifest ctx and atlas = atlas ctx in
  (* Classes: the character-creation class icons, 128 px. *)
  let classes = table ctx "ChrClasses" in
  let ci = Table.int classes and cs = Table.str classes in
  bprintf b "let classes : (int * Schema.image) list = [\n";
  Array.iter
    (fun r ->
      let slug = slugify (cs "Name_lang" r) in
      let member = "classicon-" ^ String.lowercase_ascii (cs "Filename" r) in
      let g = atlas member in
      let path = sprintf "classes/%s.webp" slug in
      region path g;
      bprintf b "  (%d, %s);\n" (ci "ID" r) (image path g.w g.h))
    classes.rows;
  bprintf b "]\n\n";
  (* Races: male and female portraits from character creation. *)
  bprintf b "let races : (int * Schema.image * Schema.image) list = [\n";
  let races = table ctx "ChrRaces" in
  let ri = Table.int races and rs = Table.str races in
  Array.iter
    (fun r ->
      let id = ri "ID" r in
      if List.mem id Roots.playable_races then begin
        let slug =
          match Roots.race_slug id with
          | "" -> slugify (rs "Name_lang" r)
          | x -> x
        in
        let member sex =
          match id with
          | 95 | 96 -> sprintf "raceicon128-skyborne-%s-c60" sex
          | _ ->
              sprintf "raceicon128-%s-%s"
                (String.concat "" (String.split_on_char '-' slug))
                sex
        in
        let one sex =
          let g = atlas (member sex) in
          (* Both Skyborne factions show the same portraits: one file each. *)
          let file = match id with 95 | 96 -> "skyborne" | _ -> slug in
          let path = sprintf "races/%s-%s.webp" file sex in
          if not (List.exists (fun (p, _, _) -> String.equal p path) !sources)
          then region path g;
          image path g.w g.h
        in
        bprintf b "  (%d, %s, %s);\n" id (one "male") (one "female")
      end)
    races.rows;
  bprintf b "]\n\n";
  (* Factions: the emblems of the client's PvP timer. *)
  bprintf b "let factions : (int * Schema.image) list = [\n";
  List.iter
    (fun (id, slug, file) ->
      let path = sprintf "factions/%s.webp" slug in
      sources := (path, 0, [ man "Interface\\Timer\\" file ]) :: !sources;
      bprintf b "  (%d, %s);\n" id (image path 256 256))
    [ (2, "alliance", "Alliance-Logo.blp"); (3, "horde", "Horde-Logo.blp") ];
  bprintf b "]\n\n";
  (* Talent tabs: the tab's background, drawn by the talent frame from four quadrants (top-left
     256 x 256, top-right 64 x 256, bottom-left 256 x 128, bottom-right 64 x 128), and its icon. *)
  let tabs = table ctx "TalentTab" in
  let ti = Table.int tabs and ts = Table.str tabs in
  bprintf b "let talent_tabs : (int * Schema.icon * Schema.image) list = [\n";
  List.iter
    (fun (_, tab) ->
      match Array.find_opt (fun r -> ti "ID" r = tab) tabs.rows with
      | None -> failwith (sprintf "art: no TalentTab %d" tab)
      | Some r ->
          let mask = ti "ClassMask" r in
          let cls =
            match
              Array.find_opt
                (fun c -> mask land (1 lsl (ci "ID" c - 1)) <> 0)
                classes.rows
            with
            | Some c -> slugify (cs "Name_lang" c)
            | None -> failwith (sprintf "art: TalentTab %d has no class" tab)
          in
          let token = ts "BackgroundFile" r in
          let q part =
            man "Interface\\TALENTFRAME\\" (token ^ "-" ^ part ^ ".blp")
          in
          let path =
            sprintf "talents/%s/%s.webp" cls (slugify (ts "Name_lang" r))
          in
          sources :=
            ( path,
              2,
              [ q "TopLeft"; q "TopRight"; q "BottomLeft"; q "BottomRight" ] )
            :: !sources;
          bprintf b "  (%d, %s, %s);\n" tab
            (icon ctx (ti "SpellIconID" r))
            (image path 320 384))
    Roots.talent_tab_lines;
  bprintf b "]\n\n";
  (* Roles: the group finder's role icons, 64 px cells of UI-LFG-ICON-ROLES (layout as the
     client's LFG frame and the Rust core's roles.rs crop it). *)
  let roles = man "Interface\\LFGFRAME\\" "UI-LFG-ICON-ROLES.BLP" in
  bprintf b "let roles : (string * string * Schema.image) list = [\n";
  List.iter
    (fun (slug, name, x, y) ->
      let path = sprintf "roles/%s.webp" slug in
      region path { fdid = roles; x; y; w = 64; h = 64 };
      bprintf b "  (%S, %S, %s);\n" slug name (image path 64 64))
    [
      ("tank", "Tank", 0, 64);
      ("healer", "Healer", 64, 0);
      ("damage", "Damage", 64, 64);
    ];
  bprintf b "]\n\n";
  (* Schools: the character sheet's spell school icons (SpellSchoolIcon2..7, holy to arcane)
     and resistance icons (32 x 29 cells of UI-Character-ResistanceIcons; holy has none). *)
  let res =
    man "Interface\\PaperDollInfoFrame\\" "UI-Character-ResistanceIcons.blp"
  in
  bprintf b
    "let schools : (int * Schema.image * Schema.image option) list = [\n";
  List.iter
    (fun (bit, name, n, y) ->
      let path = sprintf "schools/%s.webp" name in
      file path
        (man "Interface\\PaperDollInfoFrame\\"
           (sprintf "SpellSchoolIcon%d.blp" n));
      let resistance =
        match y with
        | None -> "None"
        | Some y ->
            let p = sprintf "schools/%s-resistance.webp" name in
            region p { fdid = res; x = 0; y; w = 32; h = 29 };
            sprintf "Some %s" (image p 32 29)
      in
      bprintf b "  (%d, %s, %s);\n" bit (image path 16 16) resistance)
    [
      (2, "holy", 2, None);
      (4, "fire", 3, Some 0);
      (8, "nature", 4, Some 29);
      (16, "frost", 5, Some 87);
      (32, "shadow", 6, Some 116);
      (64, "arcane", 7, Some 58);
    ];
  bprintf b "]\n\n";
  bprintf b
    "(* How each file is made from the client: path, kind (0 file, 1 region, 2 \
     talent quadrants),\n\
    \   FileDataIDs and coordinates. Read by tools/assets.exe only. *)\n";
  bprintf b "let sources : (string * int * int array) array = [|\n";
  List.iter
    (fun (p, k, args) ->
      bprintf b "  (%S, %d, [|%s|]);\n" p k
        (String.concat "; " (List.map string_of_int args)))
    (List.rev !sources);
  bprintf b "|]\n"
