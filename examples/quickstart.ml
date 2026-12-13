(* The README's first steps: a character, its sheet, an ability's tooltip as that character
   sees it. Run with `dune exec examples/quickstart.exe`. *)
open Everforge

let () =
  (* A level 60 Troll Shaman: 5 points in Tidal Focus, Hammerbone in both hands. *)
  let talents = Talents.of_string "7...05" |> Result.get_ok in
  let gear =
    Loadout.(equip empty Main_hand (Id.Item.v 270018)) |> Result.get_ok
  in
  let shaman =
    Character.make ~class_:Class.shaman ~race:Race.troll ~level:60 ~talents
      ~gear ()
  in
  (match
     Loadout.check gear ~class_:shaman.class_ ~race:shaman.race
       ~level:shaman.level
   with
  | Ok () -> ()
  | Error es -> List.iter prerr_endline es);
  let sheet = Sheet.of_character shaman in
  Printf.printf "health %.0f, mana %.0f, attack power %.0f, spell crit %.2f%%\n"
    sheet.health sheet.mana sheet.attack_power
    (100. *. sheet.spell_crit.(3));
  (* Healing Wave: its highest rank at 60, and its tooltip for this Shaman. *)
  let hw = Ability.by_slug ~class_:Class.shaman "healing-wave" |> Option.get in
  let rank = Ability.highest_rank hw ~level:60 |> Option.get in
  match Sheet.tooltip sheet (Ability.spell rank) with
  | Ok text ->
      Printf.printf "%s (rank %d): %s\n" hw.family.name rank.number text
  | Error _ -> print_endline "the tooltip needs server-side values"
