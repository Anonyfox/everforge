type spell_ref = Self | Other of Basics.Id.Spell.t

type var =
  | Effect_value of int
  | Aura_amount of int
  | Effect_min of int
  | Effect_max of int
  | Periodic_total of int
  | Period of int
  | Radius of int
  | Misc_value of int
  | Chain_targets of int
  | Points_per_combo of int
  | Amplitude of int
  | Chain_amplitude of int
  | Max_targets
  | Duration
  | Charges
  | Max_stacks
  | Power_cost
  | Proc_chance
  | Range
  | Max_target_level
  | Current_stacks
  | Unknown of string

type op = Add | Sub | Mul | Div

type expr =
  | Num of float
  | Var of spell_ref * var
  | Global of string
  | Named of string
  | Neg of expr
  | Binop of op * expr * expr
  | Call of string * expr list
  | If of cond * expr * expr

and cond =
  | Known of Basics.Id.Spell.t
  | Aura of Basics.Id.Spell.t
  | Passive of Basics.Id.Spell.t
  | Compare of expr * string * expr
  | Not of cond
  | Any of cond list
  | All of cond list
  | Opaque of string

type include_kind = Desc | Aura_desc | Name | Icon | Tooltip

type node =
  | Text of string
  | Value of { expr : expr; precision : int option; bare : bool }
  | Choice of { cond : cond; yes : node list; no : node list }
  | Plural of { singular : string; plural : string }
  | Gender of { male : string; female : string }
  | Include of { spell : Basics.Id.Spell.t; kind : include_kind }
  | Color of string
  | Color_end

type t = node list

exception Fail of int * string

type st = { s : string; mutable i : int }

let fail st msg = raise (Fail (st.i, msg))
let len st = String.length st.s
let at st k = if st.i + k < len st then Some st.s.[st.i + k] else None
let at_is st k c = match at st k with Some x -> Char.equal x c | None -> false
let is_digit c = c >= '0' && c <= '9'
let is_lower c = c >= 'a' && c <= 'z'
let is_upper c = c >= 'A' && c <= 'Z'
let is_alpha c = is_lower c || is_upper c
let is_hex c = is_digit c || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')

let starts st k prefix =
  let n = String.length prefix in
  st.i + k + n <= len st && String.equal (String.sub st.s (st.i + k) n) prefix

(* Reads digits at st.i + k; returns (value, count). *)
let digits_at st k =
  let j = ref (st.i + k) in
  while !j < len st && is_digit st.s.[!j] do
    incr j
  done;
  let n = !j - (st.i + k) in
  if n = 0 then (None, 0)
  else (int_of_string_opt (String.sub st.s (st.i + k) n), n)

let spell_id n = Basics.Id.Spell.v n

(* Client globals, longest first so [SPI] wins over [SP]. [sk] and [skm]
   take a skill line number ([$sk46]). *)
let globals =
  [
    "proccooldown";
    "mcrit";
    "spfi";
    "SPFR";
    "SPFI";
    "SPI";
    "SPS";
    "SPH";
    "SPN";
    "SPA";
    "RAP";
    "MWS";
    "MWB";
    "rap";
    "apm";
    "mws";
    "mwb";
    "sps";
    "spi";
    "MW";
    "mw";
    "PL";
    "pl";
    "SP";
    "AP";
    "bh";
    "bc";
  ]

let ident_at st k =
  let j = ref (st.i + k) in
  while !j < len st && is_alpha st.s.[!j] do
    incr j
  done;
  String.sub st.s (st.i + k) (!j - (st.i + k))

(* A global at st.i + k ([$] already consumed): the longest known name not
   followed by another letter. Returns (name, length). *)
let global_at st k =
  let word = ident_at st k in
  if String.equal word "skm" || String.equal word "sk" then
    match digits_at st (k + String.length word) with
    | Some n, d -> Some (word ^ string_of_int n, String.length word + d)
    | None, _ -> None
  else if List.exists (String.equal word) globals then
    Some (word, String.length word)
  else None

(* A description variable's name: letters and digits in any order ([$mult2],
   Seal of Righteousness' [$1h] and [$2h]). *)
let variable_name_at st k =
  let j = ref (st.i + k) in
  while !j < len st && (is_alpha st.s.[!j] || is_digit st.s.[!j]) do
    incr j
  done;
  String.sub st.s (st.i + k) (!j - (st.i + k))

let var_of_letter c index =
  match c with
  | 's' -> Some (Effect_value index)
  | 'w' -> Some (Aura_amount index)
  | 'm' -> Some (Effect_min index)
  | 'M' | 'S' -> Some (Effect_max index)
  | 'o' -> Some (Periodic_total index)
  | 't' | 'T' -> Some (Period index)
  | 'a' | 'A' -> Some (Radius index)
  | 'q' -> Some (Misc_value index)
  | 'x' -> Some (Chain_targets index)
  | 'b' -> Some (Points_per_combo index)
  | 'e' -> Some (Amplitude index)
  | 'F' -> Some (Chain_amplitude index)
  | 'i' -> Some Max_targets
  | 'd' | 'D' -> Some Duration
  | 'n' -> Some Charges
  | 'u' -> Some Max_stacks
  | 'c' -> Some Power_cost
  | 'h' -> Some Proc_chance
  | 'r' | 'R' -> Some Range
  | 'v' -> Some Max_target_level
  | 'N' -> Some Current_stacks
  | _ -> None

(* A simple token at st.i + k: [spell]letter[~][index]. Consumes it. *)
let simple_token st k =
  let spell, sd = digits_at st k in
  match at st (k + sd) with
  | Some 'j' ->
      (* [$j1g]: a mount speed the client fills in; no data behind it. *)
      let _, d = digits_at st (k + sd + 1) in
      let extra =
        match at st (k + sd + 1 + d) with Some c when is_lower c -> 1 | _ -> 0
      in
      let n = sd + 1 + d + extra in
      let text = String.sub st.s (st.i + k) n in
      st.i <- st.i + k + n;
      Some (Var (Self, Unknown text))
  | Some 'z' when sd = 0 ->
      st.i <- st.i + k + 1;
      Some (Var (Self, Unknown "z"))
  | Some c -> (
      let approx = at_is st (k + sd + 1) '~' in
      let after = k + sd + 1 + if approx then 1 else 0 in
      let index, idx = digits_at st after in
      match var_of_letter c (Option.value index ~default:1) with
      | None -> None
      | Some v ->
          let r =
            match spell with Some n -> Other (spell_id n) | None -> Self
          in
          st.i <- st.i + after + idx;
          Some (Var (r, v)))
  | None -> None

let skip_space st =
  while
    st.i < len st && (Char.equal st.s.[st.i] ' ' || Char.equal st.s.[st.i] '\t')
  do
    st.i <- st.i + 1
  done

let eat st c =
  skip_space st;
  if at_is st 0 c then (
    st.i <- st.i + 1;
    true)
  else false

let number st =
  let j = ref st.i in
  while !j < len st && (is_digit st.s.[!j] || Char.equal st.s.[!j] '.') do
    incr j
  done;
  (* A trailing '.' is punctuation, not part of the number. *)
  let j = if !j > st.i && Char.equal st.s.[!j - 1] '.' then !j - 1 else !j in
  match float_of_string_opt (String.sub st.s st.i (j - st.i)) with
  | Some f ->
      st.i <- j;
      Num f
  | None -> fail st "bad number"

(* {1 Expressions} *)

let rec sum st =
  let v = ref (product st) in
  let continue = ref true in
  while !continue do
    if eat st '+' then v := Binop (Add, !v, product st)
    else if eat st '-' then v := Binop (Sub, !v, product st)
    else continue := false
  done;
  !v

and product st =
  let v = ref (unary st) in
  let continue = ref true in
  while !continue do
    skip_space st;
    (* [$*] is a typo for [*] in a few templates ([${$m2$*$<frostdamage>}]). *)
    if at_is st 0 '$' && at_is st 1 '*' && not (scaled_ahead st 1) then (
      st.i <- st.i + 2;
      v := Binop (Mul, !v, unary st))
    else if eat st '*' then v := Binop (Mul, !v, unary st)
    else if eat st '/' then v := Binop (Div, !v, unary st)
    else continue := false
  done;
  !v

and unary st =
  if eat st '-' then Neg (unary st)
  else if eat st '+' then unary st
  else atom st

and atom st =
  skip_space st;
  match at st 0 with
  | Some c when is_digit c || Char.equal c '.' -> number st
  | Some '(' ->
      st.i <- st.i + 1;
      let v = sum st in
      if not (eat st ')') then fail st "expected )";
      v
  | Some '$' -> (
      st.i <- st.i + 1;
      match dollar_expr st with Some e -> e | None -> fail st "bad token")
  | _ -> fail st "expected a value"

(* [$/10;] or [$*10;] at st.i + k (k points at the operator). *)
and scaled_ahead st k =
  match at st k with
  | Some ('/' | '*') ->
      let k' = if at_is st (k + 1) '-' then k + 2 else k + 1 in
      let _, d = digits_at st k' in
      d > 0
      &&
      let j = ref (k' + d) in
      if at_is st !j '.' then (
        incr j;
        while match at st !j with Some c -> is_digit c | None -> false do
          incr j
        done);
      at_is st !j ';'
  | _ -> false

and scaled st =
  (* At the operator after '$'. *)
  let op = if at_is st 0 '/' then Div else Mul in
  st.i <- st.i + 1;
  let start = st.i in
  while st.i < len st && not (Char.equal st.s.[st.i] ';') do
    st.i <- st.i + 1
  done;
  let factor =
    match float_of_string_opt (String.sub st.s start (st.i - start)) with
    | Some f -> f
    | None -> fail st "bad factor"
  in
  st.i <- st.i + 1;
  let inner =
    match simple_token st 0 with
    | Some e -> e
    | None -> fail st "expected a token after the factor"
  in
  Binop (op, inner, Num factor)

(* An expression token after '$' (consumed). *)
and dollar_expr st =
  match at st 0 with
  | Some '{' ->
      st.i <- st.i + 1;
      let e = sum st in
      skip_closers st;
      if not (eat st '}') then fail st "expected }";
      Some e
  | Some '<' ->
      let j = String.index_from_opt st.s st.i '>' in
      Option.map
        (fun j ->
          let name = String.sub st.s (st.i + 1) (j - st.i - 1) in
          st.i <- j + 1;
          Named name)
        j
  | Some '?' ->
      st.i <- st.i + 1;
      let c = condition st in
      let yes = branch_expr st in
      let no = if at_is st 0 '[' then branch_expr st else Num 0. in
      Some (If (c, yes, no))
  | Some ('/' | '*') when scaled_ahead st 0 -> Some (scaled st)
  | Some c when is_alpha c -> (
      let word = ident_at st 0 in
      let wl = String.length word in
      if at_is st wl '(' && wl > 1 then (
        st.i <- st.i + wl + 1;
        let args = ref [ sum st ] in
        while eat st ',' do
          args := sum st :: !args
        done;
        if not (eat st ')') then fail st "expected ) after arguments";
        Some (Call (word, List.rev !args)))
      else
        match global_at st 0 with
        | Some (g, n) ->
            st.i <- st.i + n;
            Some (Global g)
        | None -> simple_token st 0)
  | Some c when is_digit c -> simple_token st 0
  | _ -> None

(* A stray ')' before '}' ([${$1225132m1/100+1)}]) is a typo the client
   ignores. *)
and skip_closers st =
  skip_space st;
  while at_is st 0 ')' do
    st.i <- st.i + 1;
    skip_space st
  done

and branch_expr st =
  (* [[${expr}]] or [[number]] or [[$s1]] as one expression. *)
  if not (at_is st 0 '[') then fail st "expected [";
  st.i <- st.i + 1;
  let nodes = nodes st `Bracket in
  if not (at_is st 0 ']') then fail st "expected ]";
  st.i <- st.i + 1;
  match expr_of nodes with
  | Some e -> e
  | None -> fail st "branch is not an expression"

(* {1 Conditions} *)

and condition st =
  let c = disjunction st in
  skip_space st;
  c

and disjunction st =
  let first = conjunction st in
  let rest = ref [] in
  while at_is st 0 '|' do
    st.i <- st.i + 1;
    rest := conjunction st :: !rest
  done;
  if List.is_empty !rest then first else Any (first :: List.rev !rest)

and conjunction st =
  let first = cond_unary st in
  let rest = ref [] in
  while at_is st 0 '&' do
    st.i <- st.i + 1;
    rest := cond_unary st :: !rest
  done;
  if List.is_empty !rest then first else All (first :: List.rev !rest)

and cond_unary st =
  match at st 0 with
  | Some '!' ->
      st.i <- st.i + 1;
      Not (cond_unary st)
  | Some '(' ->
      st.i <- st.i + 1;
      let c = disjunction st in
      if at_is st 0 ')' then st.i <- st.i + 1;
      c
  | _ -> cond_atom st

and cond_atom st =
  let start = st.i in
  if at_is st 0 '$' then st.i <- st.i + 1;
  let kind = ident_at st 0 in
  let kl = String.length kind in
  let id, d = digits_at st kl in
  let comparison_follows k =
    match at st k with Some ('>' | '<' | '=' | '!') -> true | _ -> false
  in
  match (kind, id) with
  | ("s" | "a" | "p"), Some n when not (comparison_follows (kl + d)) ->
      st.i <- st.i + kl + d;
      let n = spell_id n in
      if String.equal kind "s" then Known n
      else if String.equal kind "a" then Aura n
      else Passive n
  | ("pc" | "j"), _ ->
      (* Opaque kinds: read up to the next delimiter. *)
      let j = ref st.i in
      while
        !j < len st
        && not (List.exists (Char.equal st.s.[!j]) [ '['; '|'; '&'; ')' ])
      do
        incr j
      done;
      let text = String.sub st.s start (!j - start) in
      st.i <- !j;
      Opaque text
  | _ -> (
      st.i <- start;
      if at_is st 0 '$' then st.i <- st.i + 1;
      let lhs =
        match dollar_expr st with Some e -> e | None -> opaque_rest st start
      in
      match lhs with
      | Global "__opaque" -> Opaque (String.sub st.s start (st.i - start))
      | _ -> (
          let op =
            List.find_opt
              (fun o -> starts st 0 o)
              [ ">="; "<="; "!="; ">"; "<"; "=" ]
          in
          match op with
          | None -> Opaque (String.sub st.s start (st.i - start))
          | Some o -> (
              st.i <- st.i + String.length o;
              let save = st.i in
              match sum st with
              | rhs ->
                  skip_space st;
                  if at_is st 0 '[' then Compare (lhs, o, rhs)
                  else (
                    ignore save;
                    Opaque
                      (String.sub st.s start (st.i - start) ^ opaque_tail st))
              | exception Fail _ ->
                  st.i <- save;
                  Opaque (String.sub st.s start (st.i - start) ^ opaque_tail st)
              )))

and opaque_tail st =
  let j = ref st.i in
  while !j < len st && not (Char.equal st.s.[!j] '[') do
    incr j
  done;
  let t = String.sub st.s st.i (!j - st.i) in
  st.i <- !j;
  t

and opaque_rest st _start =
  ignore (opaque_tail st);
  Global "__opaque"

(* {1 Text} *)

(* [mode]: [`Top] runs to the end; [`Bracket] stops at the unmatched ']';
   [`Def] stops at the next [$name=] definition. *)
and nodes st mode =
  let out = ref [] in
  let buf = Buffer.create 64 in
  let flush () =
    if Buffer.length buf > 0 then (
      out := Text (Buffer.contents buf) :: !out;
      Buffer.clear buf)
  in
  let push n =
    flush ();
    out := n :: !out
  in
  let depth = ref 0 in
  let stop = ref false in
  while (not !stop) && st.i < len st do
    let c = st.s.[st.i] in
    let bracket_mode = match mode with `Bracket -> true | _ -> false in
    let def_mode = match mode with `Def -> true | _ -> false in
    if Char.equal c ']' && bracket_mode && !depth = 0 then stop := true
    else if Char.equal c '$' && def_mode && definition_ahead st then
      stop := true
    else if Char.equal c '[' && bracket_mode then (
      incr depth;
      Buffer.add_char buf c;
      st.i <- st.i + 1)
    else if Char.equal c ']' && bracket_mode then (
      decr depth;
      Buffer.add_char buf c;
      st.i <- st.i + 1)
    else if
      Char.equal c '|'
      && (at_is st 1 'c' || at_is st 1 'C')
      && List.for_all
           (fun k -> match at st k with Some h -> is_hex h | None -> false)
           [ 2; 3; 4; 5; 6; 7; 8; 9 ]
    then (
      push (Color (String.sub st.s (st.i + 2) 8));
      st.i <- st.i + 10)
    else if Char.equal c '|' && (at_is st 1 'r' || at_is st 1 'R') then (
      push Color_end;
      st.i <- st.i + 2)
    else if Char.equal c '$' && at_is st 1 '$' then
      (* [$$444681s2] (Molten Lava, 444682) is a typo for one '$'. *)
      st.i <- st.i + 1
    else if Char.equal c '$' then (
      let save = st.i in
      st.i <- st.i + 1;
      match text_token st with
      | Some n -> push n
      | None ->
          st.i <- save + 1;
          Buffer.add_char buf '$'
      | exception (Fail _ as e) -> (
          (* A malformed [${...}] is an error; any other unknown token is
             text. *)
          match st.s.[save + 1] with
          | '{' | '?' -> raise e
          | _ ->
              st.i <- save + 1;
              Buffer.add_char buf '$'))
    else (
      Buffer.add_char buf c;
      st.i <- st.i + 1)
  done;
  flush ();
  List.rev !out

and definition_ahead st =
  (* [$name=] *)
  let n = String.length (variable_name_at st 1) in
  n > 0 && at_is st (1 + n) '='

(* A token at text level ('$' consumed). [None]: not a token, print '$'. *)
and text_token st =
  match at st 0 with
  | Some '?' ->
      st.i <- st.i + 1;
      let cond = condition st in
      if not (at_is st 0 '[') then fail st "expected [ after condition";
      let yes = bracket st in
      let no = if at_is st 0 '[' then bracket st else [] in
      Some (Choice { cond; yes; no })
  | Some '{' ->
      let e = Option.get (dollar_expr st) in
      let precision =
        if at_is st 0 '.' then
          match digits_at st 1 with
          | Some p, d when p <= 10 ->
              st.i <- st.i + 1 + d;
              Some p
          | _ -> None
        else None
      in
      Some (Value { expr = e; precision; bare = false })
  | Some ('/' | '*') when scaled_ahead st 0 ->
      Some (Value { expr = scaled st; precision = None; bare = true })
  | Some '@' -> (
      let word = ident_at st 1 in
      let kind =
        match word with
        | "spelldesc" -> Some Desc
        | "spellaura" -> Some Aura_desc
        | "spellname" -> Some Name
        | "spellicon" -> Some Icon
        | "spelltooltip" -> Some Tooltip
        | _ -> None
      in
      match (kind, digits_at st (1 + String.length word)) with
      | Some kind, (Some n, d) ->
          st.i <- st.i + 1 + String.length word + d;
          Some (Include { spell = spell_id n; kind })
      | _ -> None)
  | Some '<' -> (
      match dollar_expr st with
      | Some e -> Some (Value { expr = e; precision = None; bare = false })
      | None -> None)
  | Some (('l' | 'L' | 'g' | 'G') as c) when form_ahead st -> (
      let semi = String.index_from st.s st.i ';' in
      let body = String.sub st.s (st.i + 1) (semi - st.i - 1) in
      st.i <- semi + 1;
      match String.index_opt body ':' with
      | Some k ->
          let a = String.sub body 0 k
          and b = String.sub body (k + 1) (String.length body - k - 1) in
          if Char.equal c 'l' || Char.equal c 'L' then
            Some (Plural { singular = a; plural = b })
          else Some (Gender { male = a; female = b })
      | None -> None)
  | Some c when is_alpha c || is_digit c -> (
      match dollar_expr st with
      | Some e -> Some (Value { expr = e; precision = None; bare = true })
      | None -> None)
  | _ -> None

(* [$lsingular:plural;]: a ':' then a ';' before any '$' or line end. *)
and form_ahead st =
  let rec go j colon =
    if j >= len st then false
    else
      match st.s.[j] with
      | ':' -> go (j + 1) true
      | ';' -> colon
      | '$' | '\n' | '\r' -> false
      | _ -> go (j + 1) colon
  in
  go (st.i + 1) false

and bracket st =
  st.i <- st.i + 1;
  let n = nodes st `Bracket in
  if not (at_is st 0 ']') then fail st "unclosed [";
  st.i <- st.i + 1;
  n

and expr_of (t : node list) =
  match
    List.filter
      (function Text s -> not (String.equal (String.trim s) "") | _ -> true)
      t
  with
  | [ Value { expr; _ } ] -> Some expr
  | [ Text s ] -> (
      match float_of_string_opt (String.trim s) with
      | Some f -> Some (Num f)
      | None -> None)
  | [ Choice { cond; yes; no } ] -> (
      match
        (expr_of yes, if List.is_empty no then Some (Num 0.) else expr_of no)
      with
      | Some a, Some b -> Some (If (cond, a, b))
      | _ -> None)
  | _ -> None

let run f s =
  let st = { s; i = 0 } in
  match f st with
  | v -> Ok v
  | exception Fail (i, msg) -> Error (Printf.sprintf "offset %d: %s" i msg)
  | exception Not_found -> Error "unexpected end"
  | exception Invalid_argument m -> Error m

let parse s =
  run
    (fun st ->
      let n = nodes st `Top in
      n)
    s

let variables s =
  run
    (fun st ->
      let defs = ref [] in
      while st.i < len st do
        if at_is st 0 '$' && definition_ahead st then (
          let name = variable_name_at st 1 in
          st.i <- st.i + 1 + String.length name + 1;
          let value = nodes st `Def in
          let value =
            List.filter
              (function
                | Text s -> not (String.equal (String.trim s) "") | _ -> true)
              value
          in
          defs := (name, value) :: !defs)
        else st.i <- st.i + 1
      done;
      List.rev !defs)
    s
