(** Where a fact comes from. Every curated or estimated value carries one, so a
    consumer can tell captured client data from measurement, official notes,
    history and assumption. *)

type t =
  | Client of { build : string }
      (** Read from the pinned client build's tables. *)
  | Official_notes of { url : string; date : string }
      (** Blizzard-published change. *)
  | Measured of { date : string; note : string }
      (** Observed in game, e.g. combat logs. *)
  | Historical_estimate of { source : string }
      (** Classic-era or private-server behaviour, not yet confirmed for
          Forever. *)
  | Assumption of string
      (** A modelling choice; scenario inputs, not game facts. *)

let is_verified = function
  | Client _ | Official_notes _ | Measured _ -> true
  | Historical_estimate _ | Assumption _ -> false
