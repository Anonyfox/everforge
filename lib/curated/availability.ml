(** Is an ability actually learnable in Forever? A client spell, tooltip or
    skill-line row alone never proves it. This is the evidence ledger, ported
    from anonyfox.com's [ABILITY_AVAILABILITY.json] (134 verified, 2
    quarantined, 1 removed as of 2026-10-20).

    Keys are the family's first-rank spell ID. *)

type evidence = { date : string; source : Basics.Provenance.t; note : string }

type status =
  | Verified of evidence  (** A current learning path was confirmed. *)
  | Unverified  (** Present in the client; nobody has confirmed it yet. *)
  | Quarantined of evidence  (** Excluded until a learning path is shown. *)
  | Removed of evidence  (** Confirmed absent; kept only as a tombstone. *)

let ledger : (int * status) list = []
(* PLAN rung 2.6: generated from curated/availability.tsv. *)

let status (first_rank : Basics.Id.Spell.t) =
  match List.assoc_opt (Basics.Id.Spell.to_int first_rank) ledger with
  | Some s -> s
  | None -> Unverified
