(* Development tool for the tooltip exam: renders every spell of the Rust fixture and of the
   60.tools fixture with everforge, one JSON line each, to stdout. Run from test/. *)
open Everforge

let esc s =
  let b = Buffer.create (String.length s + 2) in
  Buffer.add_char b '"';
  String.iter
    (function
      | '"' -> Buffer.add_string b "\\\""
      | '\\' -> Buffer.add_string b "\\\\"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | '\t' -> Buffer.add_string b "\\t"
      | c when Char.code c < 0x20 ->
          Buffer.add_string b (Printf.sprintf "\\u%04x" (Char.code c))
      | c -> Buffer.add_char b c)
    s;
  Buffer.add_char b '"';
  Buffer.contents b

let out = function
  | Ok s -> "{\"ok\":" ^ esc s ^ "}"
  | Error ms ->
      "{\"err\":"
      ^ esc
          (String.concat "; "
             (List.map
                (fun (m : Tooltip.Render.missing) -> m.var ^ ": " ^ m.why)
                ms))
      ^ "}"

let full level =
  {
    (Tooltip.Render.context ~level ()) with
    attack_power = 1000.;
    ranged_attack_power = 800.;
    spell_power = 300.;
    spirit = 150.;
    healing_power = 300.;
  }

let () =
  let module R = Tooltip.Render in
  let ids = Hashtbl.create 4096 in
  let add id = Hashtbl.replace ids id () in
  let scan path =
    let ic = open_in path in
    In_channel.input_all ic |> String.split_on_char '\n'
    |> List.iter (fun l ->
        match Str.search_forward (Str.regexp "\"spell\":\\([0-9]+\\)") l 0 with
        | _ -> add (int_of_string (Str.matched_group 1 l))
        | exception Not_found -> ());
    close_in ic
  in
  scan "fixtures/rust/tooltips.jsonl";
  scan "fixtures/tooltips/spells.jsonl";
  Hashtbl.to_seq_keys ids |> List.of_seq |> List.sort compare
  |> List.iter (fun id ->
      match Spell.find (Id.Spell.v id) with
      | None -> Printf.printf "{\"spell\":%d,\"gone\":true}\n" id
      | Some s ->
          List.iter
            (fun (text, name) ->
              let src =
                match text with
                | R.Description -> s.description
                | Aura_description -> s.aura_description
              in
              if not (String.equal src "") then
                Printf.printf
                  "{\"spell\":%d,\"text\":\"%s\",\"source\":%s,\"base_level\":%d,\"formula\":%s,\"bare\":%s,\"full\":%s,\"low\":%s,\"at\":{%s}}\n"
                  id name (esc src) s.levels.base
                  (esc (R.formula ~text s))
                  (out (R.values ~text (R.context ()) s))
                  (out (R.values ~text (full 60) s))
                  (out (R.values ~text (full 20) s))
                  (String.concat ","
                     (List.map
                        (fun l ->
                          Printf.sprintf "\"%d\":%s" l
                            (out (R.values ~text (R.context ~level:l ()) s)))
                        (List.sort_uniq compare
                           [ max 1 s.levels.base; max 1 s.levels.spell ]))))
            [
              (R.Description, "description");
              (R.Aura_description, "aura_description");
            ])

(* Talents: every rank's text, at level 60, with only that talent taken. *)
let () =
  let module R = Tooltip.Render in
  Array.iter
    (fun (n : Talent.node) ->
      let texts =
        List.init n.max_ranks (fun i ->
            let rank = i + 1 in
            match Talent.rank_spell n rank with
            | None -> "{\"err\":\"no spell\"}"
            | Some s ->
                (* At the spell's own level, as 60.tools renders. *)
                let level = max 1 s.levels.base in
                out
                  (R.values
                     { (R.context ~level ()) with talents = [ (n.id, rank) ] }
                     s))
      in
      Printf.printf
        "{\"talent_node\":%d,\"spell\":%d,\"class\":%s,\"name\":%s,\"row\":%d,\"column\":%d,\"ranks\":[%s]}\n"
        (Id.Talent_node.to_int n.id)
        (Id.Spell.to_int n.spell)
        (esc (Class.get n.class_).slug)
        (esc n.name) n.row n.column (String.concat "," texts))
    (Talent.nodes ())
