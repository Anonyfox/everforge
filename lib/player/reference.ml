(** Reference characters: sensible sample builds per class, role and level band,
    so tools have defaults that mean something. Replaces the per-page preset
    tables of the anonyfox.com guides (about 24 duplicated "sample character by
    level" tables).

    Each preset is the typical real Forever character of its class, spec and
    level band (curation/presets.tsv, from Blizzard's Profile API, 2026-12-13;
    scripts/profiles): the most common talent build of the characters at or up
    to two levels below the band (five where few are listed), and the median of
    their gear totals, as flat stats, moved to meet the median sheet of all of
    them, with the most common kinds of weapon. A preset is still a modelling
    choice, so its source is an [Assumption] that says how it was made. *)

open Basics

type role = Tank | Healer | Melee | Ranged | Caster

type preset = {
  name : string;
  role : role;
  level : int;
  character : Character.t;
  source : Provenance.t;
}

let role_of_string = function
  | "Tank" -> Some Tank
  | "Healer" -> Some Healer
  | "Melee" -> Some Melee
  | "Ranged" -> Some Ranged
  | "Caster" -> Some Caster
  | _ -> None

let role_name = function
  | Tank -> "Tank"
  | Healer -> "Healer"
  | Melee -> "Melee"
  | Ranged -> "Ranged"
  | Caster -> "Caster"

(* Gear totals use the profile fixture's names (scripts/profiles/sheet_fixture.py). *)
let gear_stat k v =
  match k with
  | "str" -> [ (Stat.Primary Strength, v) ]
  | "agi" -> [ (Stat.Primary Agility, v) ]
  | "sta" -> [ (Stat.Primary Stamina, v) ]
  | "int" -> [ (Stat.Primary Intellect, v) ]
  | "spi" -> [ (Stat.Primary Spirit, v) ]
  | "sp" -> [ (Stat.Spell_power, v) ]
  | "spdmg" -> [ (Stat.Spell_damage, v) ]
  | "heal" -> [ (Stat.Spell_healing, v) ]
  | "ap" -> [ (Stat.Attack_power, v) ]
  | "hit" -> [ (Stat.Hit, v) ]
  | "crit" -> [ (Stat.Crit, v) ]
  | "def" -> [ (Stat.Defense_skill, v) ]
  | "armor_bonus" -> [ (Stat.Armor_bonus, v) ]
  | "mp5" -> [ (Stat.Mana_regeneration, v) ]
  | "block_value" -> [ (Stat.Block_value, v) ]
  | "dodge" -> [ (Stat.Dodge, v) ]
  | "parry" -> [ (Stat.Parry, v) ]
  | "block" -> [ (Stat.Block, v) ]
  | "health" -> [ (Stat.Health, v) ]
  | "mana" -> [ (Stat.Mana, v) ]
  | "critpct" | "critpct_melee" ->
      [ (Stat.Crit_melee, v *. 14.); (Stat.Crit_ranged, v *. 14.) ]
  | "critpct_spell" -> [ (Stat.Crit_spell, v *. 14.) ]
  | "hitpct" -> [ (Stat.Hit_melee, v *. 10.); (Stat.Hit_ranged, v *. 10.) ]
  | "hitpct_spell" -> [ (Stat.Hit_spell, v *. 10.) ]
  | "res_fire" -> [ (Stat.Resistance School.Fire, v) ]
  | "res_frost" -> [ (Stat.Resistance School.Frost, v) ]
  | "res_nature" -> [ (Stat.Resistance School.Nature, v) ]
  | "res_shadow" -> [ (Stat.Resistance School.Shadow, v) ]
  | "res_arcane" -> [ (Stat.Resistance School.Arcane, v) ]
  | _ -> []

let split c s = if s = "" then [] else String.split_on_char c s

let by_definition =
  lazy
    (let h = Hashtbl.create 512 in
     Array.iter
       (fun (n : Catalog.Talent.node) -> Hashtbl.replace h n.definition n)
       (Catalog.Talent.nodes ());
     h)

(* A preset's race: the class's first race in the client's order (ChrRaces); the race moves base
   attributes by a few points (Rules), so pick the race you mean with [with_race]. *)
let default_race class_ =
  match Id.Class.to_int class_ with
  | 1 | 2 | 4 | 5 | 8 | 9 -> Id.Race.v 1
  | 3 -> Id.Race.v 3
  | 7 -> Id.Race.v 2
  | 11 -> Id.Race.v 4
  | _ -> Id.Race.v 1

let of_row (c, role, level, builds, gears, talents, gear, armor, worn) =
  match role_of_string role with
  | None -> None
  | Some role ->
      let class_ = Id.Class.v c in
      let t =
        List.fold_left
          (fun t x ->
            match split ':' x with
            | [ d; k ] -> (
                match
                  Hashtbl.find_opt (Lazy.force by_definition) (int_of_string d)
                with
                | Some n -> Talents.assign t n.id (int_of_string k)
                | None -> t)
            | _ -> t)
          (Talents.empty class_) (split ';' talents)
      in
      let extra =
        List.concat_map
          (fun kv ->
            match split '=' kv with
            | [ k; v ] -> gear_stat k (float_of_string v)
            | _ -> [])
          (split ';' gear)
        (* The items' own armor, as flat armor: a preset carries no items to scale. *)
        @ if armor > 0 then [ (Stat.Armor_bonus, float_of_int armor) ] else []
      in
      let character =
        Character.make ~class_ ~race:(default_race class_) ~level ~talents:t
          ~extra
          ~worn:
            (List.filter_map
               (fun x ->
                 match split '/' x with
                 | [ k; s ] -> Some (int_of_string k, int_of_string s)
                 | _ -> None)
               (split ';' worn))
          ()
      in
      Some
        {
          name = Printf.sprintf "%s level %d" (role_name role) level;
          role;
          level;
          character;
          source =
            Provenance.Assumption
              (Printf.sprintf
                 "typical Forever character: most common build of %d \
                  characters, median gear of %d, moved to the median sheet of \
                  all (Blizzard Profile API, 2026-12-13; curation/presets.tsv)"
                 builds gears);
        }

let all = lazy (List.filter_map of_row (Array.to_list Data.Presets_data.rows))

let presets ~class_ =
  List.filter
    (fun p -> Id.Class.equal p.character.class_ class_)
    (Lazy.force all)

let find ~class_ ~role ~level =
  let ps =
    List.filter
      (fun p -> String.equal (role_name p.role) (role_name role))
      (presets ~class_)
  in
  (* The highest band at or below the level, else the lowest. *)
  match List.filter (fun p -> p.level <= level) ps with
  | [] ->
      List.fold_left
        (fun acc p ->
          match acc with Some q when q.level <= p.level -> acc | _ -> Some p)
        None ps
  | l ->
      List.fold_left
        (fun acc p ->
          match acc with Some q when q.level >= p.level -> acc | _ -> Some p)
        None l

let with_race p race = { p with character = { p.character with race } }
