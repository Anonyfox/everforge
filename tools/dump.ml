(* dump spells: every shipped spell as one JSON line, for scripts/parity-*.mjs and audits. *)

open Everforge

let js s =
  let b = Buffer.create (String.length s + 2) in
  Buffer.add_char b '"';
  String.iter
    (function
      | '"' -> Buffer.add_string b "\\\""
      | '\\' -> Buffer.add_string b "\\\\"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | '\t' -> Buffer.add_string b "\\t"
      | c when Char.code c < 0x20 -> Printf.bprintf b "\\u%04x" (Char.code c)
      | c -> Buffer.add_char b c)
    s;
  Buffer.add_char b '"';
  Buffer.contents b

let num f =
  if Float.is_integer f then Printf.sprintf "%.0f" f
  else Printf.sprintf "%.9g" f

let opt_spell = function
  | Some s -> string_of_int (Id.Spell.to_int s)
  | None -> "null"

let effect_json (e : Schema.spell_effect) =
  Printf.sprintf
    "{\"index\":%d,\"id\":%d,\"opcode\":%d,\"aura\":%d,\"base_points\":%s,\"per_level\":%s,\"per_combo\":%s,\"variance\":%s,\"period_ms\":%d,\"sp\":%s,\"ap\":%s,\"chain_targets\":%d,\"chain_amplitude\":%s,\"misc\":%d,\"trigger\":%s,\"targets\":[%d,%d],\"radius\":%s}"
    e.index e.effect_id e.opcode e.aura (num e.base_points)
    (num e.real_points_per_level)
    (num e.points_per_combo_point)
    (num e.variance) e.aura_period_ms (num e.bonus_coefficient)
    (num e.bonus_coefficient_from_ap)
    e.chain_targets (num e.chain_amplitude) (fst e.misc)
    (opt_spell e.trigger_spell)
    (fst e.implicit_target) (snd e.implicit_target)
    (num (fst e.radius_yards))

let cost (c : Schema.cost) =
  Printf.sprintf
    "{\"power\":%s,\"flat\":%d,\"per_level\":%d,\"per_second\":%d,\"pct\":%s}"
    (js (Power.name c.power))
    c.flat c.per_level c.per_second (num c.percent_of_base)

let spell (s : Spell.t) =
  Printf.printf
    "{\"id\":%d,\"name\":%s,\"rank\":%s,\"description\":%s,\"aura_description\":%s,\"icon\":%d,\"school\":%d,\"levels\":[%d,%d,%d],\"cast_ms\":%d,\"duration_ms\":%s,\"range\":[%s,%s,%s],\"recovery_ms\":%d,\"category_recovery_ms\":%d,\"gcd_ms\":%d,\"gcd_category\":%d,\"category\":%d,\"costs\":[%s],\"effects\":[%s]}\n"
    (Id.Spell.to_int s.id) (js s.name) (js s.rank_text) (js s.description)
    (js s.aura_description)
    (Id.File_data.to_int s.icon.file_data_id)
    s.school s.levels.base s.levels.spell s.levels.max s.cast_time_ms
    (match s.duration with Some d -> string_of_int d.base_ms | None -> "null")
    (num s.range.min_yards) (num s.range.max_yards)
    (num s.range.friendly_max_yards)
    s.cooldowns.recovery_ms s.cooldowns.category_recovery_ms s.cooldowns.gcd_ms
    s.cooldowns.gcd_category s.cooldowns.category
    (String.concat "," (List.map cost s.costs))
    (String.concat "," (Array.to_list (Array.map effect_json s.effects)))

let ability (a : Ability.t) =
  let f = a.family in
  let owner =
    match f.owner with
    | Class_tab { class_; skill_line; tab } ->
        Printf.sprintf "class-tab:%d:%d:%d" (Id.Class.to_int class_)
          (Id.Skill_line.to_int skill_line)
          tab
    | Class_utility { class_; skill_line } ->
        Printf.sprintf "class-utility:%d:%d" (Id.Class.to_int class_)
          (Id.Skill_line.to_int skill_line)
    | Racial { skill_line } ->
        Printf.sprintf "racial:%d" (Id.Skill_line.to_int skill_line)
    | Hunter_pet fs ->
        "hunter-pet:"
        ^ String.concat ","
            (List.map (fun f -> string_of_int (Id.Creature_family.to_int f)) fs)
    | Demon l -> Printf.sprintf "demon:%d" (Id.Skill_line.to_int l)
    | General l -> Printf.sprintf "general:%d" (Id.Skill_line.to_int l)
  in
  Printf.printf
    "{\"path\":%s,\"slug\":%s,\"name\":%s,\"owner\":%s,\"classes\":[%s],\"races\":[%s],\"talent\":%s,\"ranks\":[%s]}\n"
    (js f.path) (js f.slug) (js f.name) (js owner)
    (String.concat ","
       (List.map (fun c -> string_of_int (Id.Class.to_int c)) f.classes))
    (String.concat ","
       (List.map (fun r -> string_of_int (Id.Race.to_int r)) f.races))
    (match f.talent with
    | Some t -> string_of_int (Id.Talent_node.to_int t)
    | None -> "null")
    (String.concat ","
       (Array.to_list
          (Array.map
             (fun (r : Ability.rank) ->
               Printf.sprintf
                 "{\"number\":%d,\"spell\":%d,\"learned_at\":%d,\"unlock\":%d,\"sla\":%d}"
                 r.number (Id.Spell.to_int r.spell) r.learned_at
                 (Ability.unlock_level a r) r.skill_line_ability)
             f.ranks)))

let talent (n : Talent.node) =
  Printf.printf
    "{\"node\":%d,\"tree\":%d,\"class\":%d,\"tab\":%d,\"line\":%d,\"path\":%s,\"slug\":%s,\"name\":%s,\"row\":%d,\"column\":%d,\"x\":%d,\"y\":%d,\"max_ranks\":%d,\"entry\":%d,\"definition\":%d,\"spell\":%d,\"rank_spells\":[%s],\"prerequisites\":[%s]}\n"
    (Id.Talent_node.to_int n.id)
    (Id.Talent_tree.to_int n.tree)
    (Id.Class.to_int n.class_) n.tab
    (Id.Skill_line.to_int n.skill_line)
    (js n.path) (js n.slug) (js n.name) n.row n.column n.x n.y n.max_ranks
    n.entry n.definition (Id.Spell.to_int n.spell)
    (String.concat ","
       (Array.to_list
          (Array.map (fun s -> string_of_int (Id.Spell.to_int s)) n.rank_spells)))
    (String.concat ","
       (List.map
          (fun (Schema.Requires { node; ranks; edge; _ }) ->
            Printf.sprintf "[%d,%d,%d]" (Id.Talent_node.to_int node) ranks edge)
          n.edges))

let item (i : Item.t) =
  let dmg =
    match Rules.Item_scaling.weapon_damage i with
    | Some (lo, hi) -> Printf.sprintf "[%.0f,%.0f,%d]" lo hi i.delay_ms
    | None -> "null"
  in
  Printf.printf
    "{\"id\":%d,\"slug\":%s,\"group\":%s,\"name\":%s,\"icon\":%d,\"quality\":%d,\"item_level\":%d,\"required_level\":%d,\"class\":%d,\"subclass\":%d,\"inventory_type\":%d,\"weapon\":%s,\"set\":%s,\"effects\":[%s]}\n"
    (Id.Item.to_int i.id) (js i.slug) (js i.group) (js i.name)
    (Id.File_data.to_int i.icon.file_data_id)
    i.quality i.item_level i.required_level i.class_id i.subclass_id
    i.inventory_type dmg
    (match i.item_set with
    | Some s -> string_of_int (Id.Item_set.to_int s)
    | None -> "null")
    (String.concat ","
       (List.map
          (fun (e : Schema.item_effect) ->
            Printf.sprintf
              "{\"trigger\":%d,\"spell\":%d,\"charges\":%d,\"cooldown_ms\":%d,\"category_cooldown_ms\":%d,\"category\":%d}"
              e.trigger (Id.Spell.to_int e.spell) e.charges
              (Item.effect_cooldown_ms e)
              e.category_cooldown_ms e.category)
          i.effects))

let pet (f : Creature_family.t) =
  Printf.printf
    "{\"id\":%d,\"slug\":%s,\"name\":%s,\"icon\":%d,\"demon\":%b,\"diet\":%d,\"skill_lines\":[%s]}\n"
    (Id.Creature_family.to_int f.id)
    (js f.slug) (js f.name)
    (Id.File_data.to_int f.icon.file_data_id)
    f.demon f.diet_mask
    (String.concat ","
       (List.map
          (fun l -> string_of_int (Id.Skill_line.to_int l))
          f.skill_lines))

let demon (d : Creature_family.Demon.t) =
  Printf.printf "{\"slug\":%s,\"name\":%s,\"skill_line\":%d,\"summons\":[%s]}\n"
    (js d.slug) (js d.name)
    (Id.Skill_line.to_int d.skill_line)
    (String.concat ","
       (List.map
          (fun (s, c) -> Printf.sprintf "[%d,%d]" (Id.Spell.to_int s) c)
          d.summons))

let () =
  match Sys.argv with
  | [| _; "items" |] -> Item.iter item
  | [| _; "pets" |] ->
      List.iter pet Creature_family.all;
      List.iter demon Creature_family.Demon.all
  | [| _; "talents" |] -> Array.iter talent (Talent.nodes ())
  | [| _; "spells" |] -> Spell.iter spell
  | [| _; "abilities" |] -> List.iter ability (Ability.all ())
  | _ ->
      prerr_endline "usage: dump spells|abilities|talents|items|pets";
      exit 2
