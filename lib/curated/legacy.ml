(** Forever's account-wide Legacy perks: Talented, Reagent Economy, Permanence,
    The Quick and the Dead and the others. The perks themselves are client data
    (the Legacy trait trees, generated into [Data.Legacy_data]); what a perk
    does where no client effect says it is recorded here with its source. *)

type perk = Basics.Schema.legacy_perk

let all = Array.to_list Data.Legacy_data.perks
let by_slug s = List.find_opt (fun (p : perk) -> String.equal p.slug s) all

let find node =
  List.find_opt (fun (p : perk) -> Basics.Id.Talent_node.equal p.node node) all

type ranks = (perk * int) list
(** A character's Legacy perks: each perk with the rank taken. *)

let rank (ranks : ranks) slug =
  match
    List.find_opt (fun ((p : perk), _) -> String.equal p.slug slug) ranks
  with
  | Some (_, r) -> r
  | None -> 0

(** "Talented" ranks 1 to 5 move the first class talent point from level 10 to
    levels 9 to 5. Source: trait definitions 141615 and 142131-142134 with
    curves 97563 and 121429-121432 (anonyfox.com legacy.rs, build 1.60.1.70338);
    the curves are not in everforge's snapshot yet. *)
let talented_first_level = [| 10; 9; 8; 7; 6; 5 |]

let talented_source =
  Basics.Provenance.Measured
    {
      date = "2026-10-24";
      note = "anonyfox.com legacy.rs, trait curves of build 1.60.1.70338";
    }
