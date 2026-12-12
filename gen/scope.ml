(* curation/scope/*.tsv (D10): what ships beyond the automatic player-spell closure. Every line
   is validated against the snapshot; errors name the file and line. *)

open Printf
open Ctx

type item = { id : int; slug : string; group : string }
type set = { set_id : int; set_slug : string }

let int_of where s =
  match int_of_string_opt (String.trim s) with
  | Some n -> n
  | None -> failwith (sprintf "%s: %S is not a client ID" where s)

let kebab where s =
  let ok =
    s <> ""
    && String.for_all
         (function 'a' .. 'z' | '0' .. '9' | '-' -> true | _ -> false)
         s
    && s.[0] <> '-'
  in
  if not ok then
    failwith (sprintf "%s: slug %S must be lower-case kebab" where s);
  s

let unique what items key =
  let h = Hashtbl.create 64 in
  List.iter
    (fun (where, x) ->
      let k = key x in
      match Hashtbl.find_opt h k with
      | Some w ->
          failwith (sprintf "%s: duplicate %s %s (also %s)" where what k w)
      | None -> Hashtbl.replace h k where)
    items

let memo = ref None

(* Items of any scope file (the shipped scope, or the test-only reference sample). *)
let items_of_file ctx file =
  let sparse = Table.index (table ctx "ItemSparse") "ID" in
  let item_rows = Table.index (table ctx "Item") "ID" in
  let items =
    Curation.rows ctx file
    |> List.map (function
      | where, id :: slug :: group :: _ ->
          let id = int_of where id in
          if not (Hashtbl.mem sparse id && Hashtbl.mem item_rows id) then
            failwith
              (sprintf "%s: item %d is not in Item and ItemSparse" where id);
          (where, { id; slug = kebab where slug; group = kebab where group })
      | where, _ -> failwith (where ^ ": expected id, slug, group, note"))
  in
  unique "item" items (fun i -> string_of_int i.id);
  List.map snd items

let load ctx =
  match !memo with
  | Some r -> r
  | None ->
      let sparse = Table.index (table ctx "ItemSparse") "ID" in
      let item_rows = Table.index (table ctx "Item") "ID" in
      let items =
        Curation.rows ctx "scope/items.tsv"
        |> List.map (function
          | where, id :: slug :: group :: _ ->
              let id = int_of where id in
              if not (Hashtbl.mem sparse id && Hashtbl.mem item_rows id) then
                failwith
                  (sprintf "%s: item %d is not in Item and ItemSparse" where id);
              (where, { id; slug = kebab where slug; group = kebab where group })
          | where, _ -> failwith (where ^ ": expected id, slug, group, note"))
      in
      unique "item" items (fun i -> string_of_int i.id);
      unique "slug" items (fun i -> i.slug);
      let sets_t = Table.index (table ctx "ItemSet") "ID" in
      let sets =
        Curation.rows ctx "scope/item-sets.tsv"
        |> List.map (function
          | where, id :: slug :: _ ->
              let id = int_of where id in
              if not (Hashtbl.mem sets_t id) then
                failwith (sprintf "%s: no ItemSet %d" where id);
              (where, { set_id = id; set_slug = kebab where slug })
          | where, _ -> failwith (where ^ ": expected id, slug, note"))
      in
      unique "set" sets (fun s -> string_of_int s.set_id);
      let enchants =
        Curation.rows ctx "scope/enchants.tsv"
        |> List.map (function
          | where, id :: _ -> int_of where id
          | where, _ -> failwith (where ^ ": expected id, slug, note"))
      in
      let spells =
        Curation.rows ctx "scope/spells.tsv"
        |> List.map (function
          | where, id :: _ -> int_of where id
          | where, _ -> failwith (where ^ ": expected id, slug, group, note"))
      in
      let r = (List.map snd items, List.map snd sets, enchants, spells) in
      memo := Some r;
      r

(* Items of the scoped sets join the item list; a set item already listed keeps its line. *)
let set_items ctx s =
  let t = table ctx "ItemSet" in
  let r = Hashtbl.find (Table.index t "ID") s.set_id in
  List.init 17 (fun i -> Table.int t (sprintf "ItemID_%d" i) r)
  |> List.filter (fun i -> i > 0)

(* Spells the scope brings into the closure: item effects, set bonuses, extra spells. *)
let spell_roots ctx =
  let items, sets, _, spells = load ctx in
  let ids =
    List.map (fun i -> i.id) items @ List.concat_map (set_items ctx) sets
  in
  let xe = table ctx "ItemXItemEffect" in
  let by_item = Table.group xe "ItemID" in
  let effects = Table.index (table ctx "ItemEffect") "ID" in
  let et = table ctx "ItemEffect" in
  let item_spells =
    List.concat_map
      (fun id ->
        Option.value ~default:[] (Hashtbl.find_opt by_item id)
        |> List.filter_map (fun x ->
            match Hashtbl.find_opt effects (Table.int xe "ItemEffectID" x) with
            | Some e -> Some (Table.int et "SpellID" e)
            | None -> None))
      ids
  in
  let iss = table ctx "ItemSetSpell" in
  let set_spells =
    Array.to_list iss.rows
    |> List.filter_map (fun r ->
        if List.exists (fun s -> s.set_id = Table.int iss "ItemSetID" r) sets
        then Some (Table.int iss "SpellID" r)
        else None)
  in
  item_spells @ set_spells @ spells
