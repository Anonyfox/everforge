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

(** A name for the kind of evidence, stable for APIs and files. *)
let kind = function
  | Client _ -> "client"
  | Official_notes _ -> "official"
  | Measured _ -> "measured"
  | Historical_estimate _ -> "estimate"
  | Assumption _ -> "assumption"

(** The day it was published or observed, [YYYY-MM-DD]. *)
let date = function
  | Official_notes { date; _ } | Measured { date; _ } -> Some date
  | Client _ | Historical_estimate _ | Assumption _ -> None

(** What the source says about itself: a measurement's note, an estimate's
    origin, the assumption; the client build; empty for official notes, whose
    source is their {!url}. *)
let detail = function
  | Client { build } -> build
  | Official_notes _ -> ""
  | Measured { note; _ } -> note
  | Historical_estimate { source } -> source
  | Assumption s -> s

(** The first web address the source names. *)
let url t =
  let s = match t with Official_notes { url; _ } -> url | _ -> detail t in
  let n = String.length s in
  let starts i =
    let at p =
      i + String.length p <= n
      && String.equal (String.sub s i (String.length p)) p
    in
    at "https://" || at "http://"
  in
  let rec first i =
    if i >= n then None else if starts i then Some i else first (i + 1)
  in
  Option.map
    (fun i ->
      let ends = function
        | ' ' | '\n' | '\t' | ')' | '|' | '"' | '>' -> true
        | _ -> false
      in
      let j = ref i in
      while !j < n && not (ends s.[!j]) do
        incr j
      done;
      (* Punctuation of the sentence around it. *)
      while
        match s.[!j - 1] with '.' | ',' | ';' | ':' -> true | _ -> false
      do
        decr j
      done;
      String.sub s i (!j - i))
    (first 0)

let is_verified = function
  | Client _ | Official_notes _ | Measured _ -> true
  | Historical_estimate _ | Assumption _ -> false
