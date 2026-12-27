(* The item exam: everforge's item numbers against Forever tooltips for the reference sample
   (curation/scope/test-items.tsv; tooltips in test/fixtures/tooltips/items.jsonl, fetched by
   scripts/fetch-tooltips.mjs). Every armor value, damage range, speed, primary stat,
   resistance and rating percentage on a tooltip must match exactly. *)

open Everforge

(* The two PvP ranged weapons whose Stamina share build 71619 raised (Premier High Warlord's Recurve,
   Premier Grand Marshal's Repeater: 6 on the tooltip of 71346, 10 now). *)
let stamina_raised = [ 272594; 272842 ]

let fixture = "fixtures/tooltips/items.jsonl"

(* The fixture's lines: [["left","right"],...] per item. *)
let parse_line l =
  let id = Scanf.sscanf l "{\"id\":%d" Fun.id in
  let lines = ref [] in
  let re =
    Str.regexp
      "\\[\"\\(\\([^\"\\\\]\\|\\\\.\\)*\\)\",\"\\(\\([^\"\\\\]\\|\\\\.\\)*\\)\"\\]"
  in
  let rec go pos =
    match Str.search_forward re l pos with
    | exception Not_found -> ()
    | _ ->
        lines := (Str.matched_group 1 l, Str.matched_group 3 l) :: !lines;
        go (Str.match_end ())
  in
  go 0;
  (id, List.rev !lines)

let stat_name = function
  | Stat.Primary p -> Some (Stat.primary_name p)
  | Stat.Resistance s -> Some (School.name s ^ " Resistance")
  | Stat.Armor_bonus -> Some "Armor"
  | _ -> None

let () =
  let ic = open_in fixture in
  let items =
    In_channel.input_all ic |> String.split_on_char '\n'
    |> List.filter (( <> ) "")
    |> List.map parse_line
  in
  close_in ic;
  let table = Test_items_data.items in
  let find id =
    Array.find_opt (fun (i : Schema.item) -> Id.Item.to_int i.id = id) table
  in
  let checked = ref 0 and failed = ref [] in
  let fail id what expected got =
    failed :=
      Printf.sprintf "%d %s: tooltip %s, everforge %s" id what expected got
      :: !failed
  in
  List.iter
    (fun (id, lines) ->
      match find id with
      | None -> ()
      | Some item ->
          (* Later builds raise items (71619: PvP sets from 65 to 68 and 70); the exam is of the
             scaling rules, so each item is read at the level its tooltip shows. *)
          let item =
            match
              List.find_map
                (fun (left, _) ->
                  Scanf.sscanf_opt left "Item Level %d%!" Fun.id)
                lines
            with
            | Some item_level -> { item with Schema.item_level }
            | None -> item
          in
          List.iter
            (fun (left, right) ->
              (* "30 Armor" *)
              (match
                 if String.length left > 0 && left.[0] = '+' then None
                 else Scanf.sscanf_opt left "%d Armor%!" Fun.id
               with
              | Some a ->
                  incr checked;
                  let got = Rules.Item_scaling.armor item in
                  if got <> a then
                    fail id "armor" (string_of_int a) (string_of_int got)
              | None -> ());
              (* "7 - 13 Damage" / "Speed 2.60" *)
              (match
                 Scanf.sscanf_opt left "%d - %d Damage%!" (fun a b -> (a, b))
               with
              | Some (lo, hi) -> (
                  incr checked;
                  match Rules.Item_scaling.weapon_damage item with
                  | Some (l, h) when int_of_float l = lo && int_of_float h = hi
                    -> (
                      match Scanf.sscanf_opt right "Speed %f%!" Fun.id with
                      | Some sp
                        when Float.abs
                               ((sp *. 1000.) -. float_of_int item.delay_ms)
                             > 0.5 ->
                          fail id "speed" right (string_of_int item.delay_ms)
                      | _ -> ())
                  | Some (l, h) ->
                      fail id "damage"
                        (Printf.sprintf "%d-%d" lo hi)
                        (Printf.sprintf "%.0f-%.0f" l h)
                  | None ->
                      fail id "damage" (Printf.sprintf "%d-%d" lo hi) "none")
              | None -> ());
              (* "+5 Agility", "+8 Fire Resistance" *)
              (match
                 Scanf.sscanf_opt left "+%d %[A-Za-z ]%!" (fun v n ->
                     (v, String.trim n))
               with
              | Some (v, name) -> (
                  incr checked;
                  let stats = Rules.Item_scaling.stats item in
                  match
                    List.find_opt (fun (s, _) -> stat_name s = Some name) stats
                  with
                  | Some (_, got) when got = v -> ()
                  | Some (_, 10)
                    when v = 6
                         && String.equal name "Stamina"
                         && List.mem id stamina_raised ->
                      ()
                  | Some (_, got) ->
                      fail id name (string_of_int v) (string_of_int got)
                  | None -> fail id name (string_of_int v) "absent")
              | None -> ());
              (* "Equip: Improves your chance to hit by 2%." / "... critical strike by 1%." *)
              let pct kind stat =
                let prefix =
                  "Equip: Improves your chance to " ^ kind ^ " by "
                in
                let n = String.length prefix in
                match
                  if
                    String.length left > n
                    && String.equal (String.sub left 0 n) prefix
                  then
                    Scanf.sscanf_opt
                      (String.sub left n (String.length left - n))
                      "%d%%.%!" Fun.id
                  else None
                with
                | Some v -> (
                    incr checked;
                    let stats = Rules.Item_scaling.stats item in
                    match List.find_opt (fun (s, _) -> s = stat) stats with
                    | Some (_, rating) -> (
                        match
                          Rules.Item_scaling.percent stat rating ~level:60
                        with
                        | Some p when Float.abs (p -. float_of_int v) < 0.05 ->
                            ()
                        | Some p ->
                            fail id (kind ^ " %") (string_of_int v)
                              (Printf.sprintf "%.2f" p)
                        | None ->
                            fail id (kind ^ " %") (string_of_int v) "no rating")
                    | None -> fail id (kind ^ " %") (string_of_int v) "absent")
                | None -> ()
              in
              pct "hit" Stat.Hit;
              pct "get a critical strike" Stat.Crit)
            lines)
    items;
  Printf.printf "tooltip exam: %d values checked, %d mismatches\n" !checked
    (List.length !failed);
  List.iter print_endline (List.rev !failed);
  if !failed <> [] then exit 1
