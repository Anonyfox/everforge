open Basics
module T = Template

type context = {
  level : int;
  spell_power : float;
  healing_power : float;
  attack_power : float;
  ranged_attack_power : float;
  spirit : float;
  base_mana : int option;
  home : string option;
  combo_points : int;
  stacks : int;
  female : bool;
  known_spells : Id.Spell.t list;
  active_auras : Id.Spell.t list;
  talents : (Id.Talent_node.t * int) list;
  overrides : (string * float) list;
}

let context ?(level = 60) () =
  {
    level;
    spell_power = 0.;
    healing_power = 0.;
    attack_power = 0.;
    ranged_attack_power = 0.;
    spirit = 0.;
    base_mana = None;
    home = None;
    combo_points = 0;
    stacks = 1;
    female = false;
    known_spells = [];
    active_auras = [];
    talents = [];
    overrides = [];
  }

type text = Description | Aura_description

type segment =
  | Plain of string
  | Number of { value : float; text : string }
  | Spell_link of Id.Spell.t

type missing = { var : string; why : string }

(* {1 Numbers} *)

let trim_zeros s =
  if not (String.contains s '.') then s
  else
    let n = ref (String.length s) in
    while !n > 0 && Char.equal s.[!n - 1] '0' do
      decr n
    done;
    if !n > 0 && Char.equal s.[!n - 1] '.' then decr n;
    String.sub s 0 !n

let format_number v =
  let r = Float.round v in
  if Float.abs (v -. r) < 0.00001 then
    if Float.equal r 0. then "0" else Printf.sprintf "%.0f" r
  else
    let s = trim_zeros (Printf.sprintf "%.6f" v) in
    if String.equal s "-0" then "0" else s

(* Values mode prints at most two decimals, like Forever's tooltips on 60.tools
   (Flametongue Weapon "3.23 to 13.04", Mend Pet "47.5"). *)
let display v =
  (* Halves round away from zero as written: 130.75 + 0.075 is 130.825 and
     prints 130.83, though its double lies just below the half. *)
  let r = Float.round ((v *. 100.) +. Float.copy_sign 1e-7 v) /. 100. in
  let s = trim_zeros (Printf.sprintf "%.2f" r) in
  if String.equal s "-0" then "0" else s

let fixed p v =
  let s = Printf.sprintf "%.*f" p v in
  if
    String.length s > 0
    && Char.equal s.[0] '-'
    && Float.equal (Float.round (v *. (10. ** float_of_int p))) 0.
  then String.sub s 1 (String.length s - 1)
  else s

(* Non-ASCII text as {js|...|js} literals: Melange reads them as Unicode, native
   OCaml as the same UTF-8 bytes. A plain literal reaches JavaScript byte by
   byte. *)
let minus = {js|−|js}
let times = {js|×|js}
let divide = {js|÷|js}

(* {1 Values} A value is exact (a range, equal ends for a plain number) or, in
   formula mode, a talent's exact value at each rank or a printed formula with
   its loosest operator. *)

type prec = Sum | Prod | Atom
type v = N of float * float | Ranks of float list | F of string * prec

let num x = N (x, x)

let ranks = function
  | x :: rest when List.for_all (Float.equal x) rest -> num x
  | xs -> Ranks xs

let is_num x = function
  | N (a, b) -> Float.equal a x && Float.equal b x
  | Ranks _ | F _ -> false

let paren_if p (s, q) =
  let needs =
    match (p, q) with Atom, (Sum | Prod) | Prod, Sum -> true | _ -> false
  in
  if needs then "(" ^ s ^ ")" else s

let show_formula = function
  | N (a, b) when Float.equal a b -> (format_number a, Atom)
  | N (a, b) -> (format_number a ^ " to " ^ format_number b, Sum)
  | Ranks xs -> (String.concat "/" (List.map format_number xs), Atom)
  | F (s, p) -> (s, p)

let corners f (al, ah) (bl, bh) =
  let xs = [ f al bl; f al bh; f ah bl; f ah bh ] in
  ( List.fold_left Float.min Float.infinity xs,
    List.fold_left Float.max Float.neg_infinity xs )

exception Divide_by_zero

let rec arith (op : T.op) a b =
  match (op, a, b) with
  | _, Ranks xs, N (l, h) when Float.equal l h ->
      by_rank op (List.map (fun x -> (num x, b)) xs)
  | _, N (l, h), Ranks ys when Float.equal l h ->
      by_rank op (List.map (fun y -> (a, num y)) ys)
  | _, Ranks xs, Ranks ys when List.compare_lengths xs ys = 0 ->
      by_rank op (List.map2 (fun x y -> (num x, num y)) xs ys)
  | Add, N (al, ah), N (bl, bh) -> N (al +. bl, ah +. bh)
  | Sub, N (al, ah), N (bl, bh) -> N (al -. bh, ah -. bl)
  | Mul, N (al, ah), N (bl, bh) ->
      let l, h = corners ( *. ) (al, ah) (bl, bh) in
      N (l, h)
  | Div, N (_, _), N (bl, bh) when bl <= 0. && bh >= 0. -> raise Divide_by_zero
  | Div, N (al, ah), N (bl, bh) ->
      let l, h = corners ( /. ) (al, ah) (bl, bh) in
      N (l, h)
  | (Add | Sub), x, n when is_num 0. n -> x
  | Add, n, x when is_num 0. n -> x
  | (Mul | Div), x, n when is_num 1. n -> x
  | Mul, n, x when is_num 1. n -> x
  | _ ->
      let l = show_formula a and r = show_formula b in
      let sym, p, lp, rp =
        match op with
        | Add -> (" + ", Sum, Sum, Sum)
        | Sub -> (" " ^ minus ^ " ", Sum, Sum, Prod)
        | Mul -> (" " ^ times ^ " ", Prod, Prod, Prod)
        | Div -> (" " ^ divide ^ " ", Prod, Prod, Atom)
      in
      F (paren_if lp l ^ sym ^ paren_if rp r, p)

(* Every rank's own result: [${$s1/-1000}] over -1000 and -2000 is 1/2. *)
and by_rank op pairs =
  ranks
    (List.filter_map
       (fun (a, b) ->
         match arith op a b with N (x, _) -> Some x | Ranks _ | F _ -> None)
       pairs)

(* {1 State} *)

type mode = Formula | Values of context

type st = {
  mode : mode;
  mutable missing : missing list;
  mutable varies : bool;  (** A rolled effect value was printed (formula). *)
  mods : Mechanics.Spell_mod.Table.t;
      (** Modifiers of the context's talents and active auras (values mode). *)
  mutable no_power : bool;
      (** The expression adds spell or attack power itself ([$m1+($bh*$bc)]), so
          its tokens leave theirs out. *)
  mutable bare : bool;  (** The value is a token of its own ([which]). *)
  mutable in_sum : bool;
      (** The value being read is a term of a sum ([1+$18182m1/100]). *)
  mutable reads : (Id.Spell.t * T.var) list;
      (** Every value the text being rendered reads, with its spell. *)
}

let miss st var why =
  if not (List.exists (fun m -> String.equal m.var var) st.missing) then
    st.missing <- { var; why } :: st.missing

let resolve (self : Schema.spell) (r : T.spell_ref) =
  match r with
  | Self -> Some self
  | Other id -> (
      match Catalog.Spell.find id with
      | Some s -> Some s
      | None -> Option.bind (Curated.Spell_alias.find id) Catalog.Spell.find)

let definitions (s : Schema.spell) =
  match T.variables s.description_variables with Ok d -> d | Error _ -> []

(* Every value a template reads, those of its description variables
   ([$mult=${$20224s1/100+1}]) included, not counting conditions. *)
let values_read (self : Schema.spell) (nodes : T.t) =
  let rec of_expr defs (e : T.expr) =
    match e with
    | Var (Self, x) -> [ (self.id, x) ]
    | Var (Other id, x) -> [ (id, x) ]
    | Neg a -> of_expr defs a
    | Binop (_, a, b) | If (_, a, b) -> of_expr defs a @ of_expr defs b
    | Call (_, xs) -> List.concat_map (of_expr defs) xs
    | Named n -> (
        (* A variable only reads others, never itself: drop it on the way in. *)
        match Option.bind (List.assoc_opt n defs) T.expr_of with
        | Some e ->
            of_expr (List.filter (fun (m, _) -> not (String.equal m n)) defs) e
        | None -> [])
    | Num _ | Global _ -> []
  in
  let defs = lazy (definitions self) in
  let rec of_nodes ns =
    List.concat_map
      (function
        | T.Value { expr = Var (Self, x); _ } -> [ (self.id, x) ]
        | T.Value { expr = Var (Other id, x); _ } -> [ (id, x) ]
        | T.Value { expr; _ } -> of_expr (Lazy.force defs) expr
        | Choice { yes; no; _ } -> of_nodes yes @ of_nodes no
        | _ -> [])
      ns
  in
  of_nodes nodes

let spell_name id =
  match Catalog.Spell.find id with
  | Some s -> s.name
  | None -> "spell " ^ string_of_int (Id.Spell.to_int id)

(* {1 Effect values} *)

let physical_only (s : Schema.spell) = not (School.Mask.is_magic s.school)

(* Level growth as [Mechanics.Effect.growth_levels] counts it, from the base
   level: "(min(character level, 5) − 1)". *)
let level_text (s : Schema.spell) =
  let c = "character level" in
  let c =
    if s.levels.max > 0 then Printf.sprintf "min(%s, %d)" c s.levels.max else c
  in
  if s.levels.base > 0 then
    "(" ^ c ^ " " ^ minus ^ " " ^ string_of_int s.levels.base ^ ")"
  else c

(* What a token reads of an amount. [$s1] standing alone prints its [Size], as does
   [$w1], the strength of the buff at hand (Eclipse's [${$w1/$w2/1000}] over -500
   reads 0.5). [$s1] inside an expression is signed, and the template does the
   rest: Improved Fire Blast's [${$s1/-1000}] over -2000 reads 2. Wowhead's
   Forever tooltips agree on all three. *)
type which = Size | Value | Min | Max

(* Effects whose amount grows with spell power and attack power: damage, heals,
   leeches, absorbs and damage shields, direct or through an aura. Others carry
   coefficients the server reads for other purposes (Tranquilizing Shot's 1). *)
let scales_with_power (e : Schema.spell_effect) =
  let aura = function
    | Mechanics.Aura.Periodic_damage | Periodic_heal | Periodic_leech
    | School_absorb _ | Damage_shield | Proc_trigger_damage ->
        true
    | _ -> false
  in
  match Mechanics.Effect.decode e with
  | School_damage | Dummy | Health_leech | Heal -> true
  | Apply_aura a
  | Persistent_area_aura a
  | Apply_area_aura_party a
  | Apply_area_aura_raid a
  | Apply_area_aura_pet a
  | Apply_area_aura_owner a ->
      aura a
  | _ -> false

(* A number in a correction's JSON parameters ([{"coefficient":0.06}]). *)
let json_number params key =
  let k = "\"" ^ key ^ "\":" in
  let n = String.length k and len = String.length params in
  let rec find i =
    if i + n > len then None
    else if String.equal (String.sub params i n) k then (
      let j = ref (i + n) in
      while
        !j < len
        && match params.[!j] with '0' .. '9' | '.' | '-' -> true | _ -> false
      do
        incr j
      done;
      float_of_string_opt (String.sub params (i + n) (!j - i - n)))
    else find (i + 1)
  in
  find 0

(* Coefficients Blizzard announced for the server that the client lacks
   (Curated.Correction, official notes): Swipe's 3% of attack power, Thorns'
   and Retribution Aura's 6% of spell power. A rule recorded on one rank holds
   for the whole family. Only announced ones: shares measured from logs
   (Eviscerate's, Rend's) are server behaviour the game's tooltip never
   shows, and the simulation reads them from Correction directly. *)
let corrected_coefficients (s : Schema.spell) (e : Schema.spell_effect) =
  let rules spell =
    List.filter_map
      (fun (c : Curated.Correction.t) ->
        match (c.field, c.source) with
        | Rule r, Basics.Provenance.Official_notes _ -> Some (r, c.params)
        | _ -> None)
      (Curated.Correction.of_spell spell)
  in
  let own = rules s.id in
  let all =
    if not (List.is_empty own) then own
    else
      match Catalog.Ability.of_spell s.id with
      | Some (a, _) ->
          List.concat_map
            (fun (r : Catalog.Ability.rank) -> rules r.spell)
            (Array.to_list a.family.ranks)
      | None -> []
  in
  let damage_shield =
    match Mechanics.Effect.decode e with
    | Apply_aura Damage_shield
    | Apply_area_aura_party Damage_shield
    | Apply_area_aura_raid Damage_shield ->
        true
    | _ -> false
  in
  List.fold_left
    (fun (sp, ap) (rule, params) ->
      match rule with
      | "attack_power_coefficient"
        when match json_number params "effect" with
             | Some i -> Int.equal (Float.to_int i) e.index
             | None -> false ->
          (sp, json_number params "coefficient")
      | "damage_shield_spell_power" when damage_shield ->
          (json_number params "coefficient", ap)
      | "thorns_caster_spell_power_damage" when damage_shield ->
          (json_number params "spell_power_coefficient", ap)
      | _ -> (sp, ap))
    (None, None) all

(* A value after the context's spell modifiers ([Improved Fire Ward] adds its
   reflect chance to Fire Ward's second effect), as the game's tooltip shows
   it. *)
let modded st (s : Schema.spell) op x =
  match st.mode with
  | Formula -> x
  | Values _ -> Mechanics.Spell_mod.Table.apply st.mods s op x

let effect_op i : Mechanics.Spell_mod.op =
  match i with
  | 0 -> Effect1
  | 1 -> Effect2
  | 2 -> Effect3
  | 3 -> Effect4
  | _ -> Effect5

(* A talent node's spell carries every rank; its value per rank is the curve
   ([Catalog.Talent.effect_value]). Values mode reads the rank from
   [context.talents], formula mode prints every rank ("10/20"). *)
let talent_values st (s : Schema.spell) (e : Schema.spell_effect) =
  match Catalog.Talent.of_spell s.id with
  | Some (n, _) when Id.Spell.equal n.spell s.id && n.max_ranks > 1 -> (
      let at rank = Catalog.Talent.effect_value n ~effect_index:e.index ~rank in
      match st.mode with
      | Formula ->
          Some (List.filter_map at (List.init n.max_ranks (fun i -> i + 1)))
      | Values c -> (
          match
            List.find_opt
              (fun (id, _) -> Id.Talent_node.equal id n.id)
              c.talents
          with
          | Some (_, r) when r > 0 -> Option.map (fun v -> [ v ]) (at r)
          | _
            when st.in_sum
                 && not
                      (List.exists (Id.Spell.equal s.id)
                         (c.known_spells @ c.active_auras)) ->
              (* A talent not taken adds nothing to the sum it is a term of:
                 Life Tap's [(1+$18182m1/100)] without Improved Life Tap. *)
              Some [ 0. ]
          | _ ->
              miss st ("talent " ^ n.name) "its rank (pass it in talents)";
              Option.map (fun v -> [ v ]) (at 1)))
  | _ -> None

let effect_amount st (s : Schema.spell) (e : Schema.spell_effect) which =
  let abs_ = match which with Size -> Float.abs | _ -> Fun.id in
  match talent_values st s e with
  | Some (_ :: _ as xs) -> ranks (List.map abs_ xs)
  | Some [] | None -> (
      let scales = scales_with_power e && not st.no_power in
      let sp_fix, ap_fix = corrected_coefficients s e in
      let sp_coef =
        match sp_fix with
        | Some c -> c
        | None ->
            if physical_only s || not scales then 0. else e.bonus_coefficient
      in
      let ap_coef =
        match ap_fix with
        | Some c -> c
        | None -> if scales then e.bonus_coefficient_from_ap else 0.
      in
      let half = e.variance /. 2. in
      match st.mode with
      | Formula ->
          let base =
            match which with
            | Size | Value -> e.base_points
            | Min -> e.base_points *. (1. -. half)
            | Max -> e.base_points *. (1. +. half)
          in
          (match which with
          | (Size | Value) when not (Float.equal e.variance 0.) ->
              st.varies <- true
          | _ -> ());
          let terms =
            (if Float.equal e.real_points_per_level 0. then []
             else
               [
                 level_text s ^ " " ^ times ^ " "
                 ^ format_number (abs_ e.real_points_per_level);
               ])
            @ (if Float.equal ap_coef 0. then []
               else
                 [
                   "attack power " ^ times ^ " " ^ format_number (abs_ ap_coef);
                 ])
            @
            if Float.equal sp_coef 0. then []
            else [ "spell power " ^ times ^ " " ^ format_number (abs_ sp_coef) ]
          in
          if List.is_empty terms then num (abs_ base)
          else F (String.concat " + " (format_number (abs_ base) :: terms), Sum)
      | Values c ->
          let a =
            Mechanics.Effect.base_amount s e ~level:c.level
              ~combo_points:c.combo_points
          in
          let lo, hi =
            match which with
            | Size | Value -> (a.min, a.max)
            | Min -> (a.min, a.min)
            | Max -> (a.max, a.max)
          in
          let m x =
            modded st s (effect_op e.index) (modded st s All_effects x)
          in
          let lo = m lo and hi = m hi in
          let bonus =
            (ap_coef *. c.attack_power)
            +. sp_coef *. c.spell_power
               *. Rules.Spell_scaling.effect_downrank_multiplier s e
                    ~caster_level:c.level
          in
          let f x =
            match which with
            | Size | Value ->
                abs_ (Float.copy_sign (Float.abs x +. Float.abs bonus) x)
            | Min | Max -> x +. bonus
          in
          let l = f lo and h = f hi in
          N (Float.min l h, Float.max l h))

(* A strike's flat weapon damage is scaled by its weapon percent, in the game
   and in the tooltip: Holy Strike rank 1 (flat 12 ± 1.5, 25%) reads "2 to 4" in
   game (wowsims/forever EV-0101), and Ambush's template writes its flat 28 at
   250% as "plus 70". The scaled ends are floored and ceiled, the one rule that
   gives both of EV-0101's readings. *)
let weapon_damage_opcodes = [ 17; 58; 121 ]

let weapon_scaled st (s : Schema.spell) (e : Schema.spell_effect) v =
  if not (List.exists (Int.equal e.opcode) weapon_damage_opcodes) then v
  else
    match
      Array.find_opt
        (fun (x : Schema.spell_effect) -> Int.equal x.opcode 31)
        s.effects
    with
    | None -> v
    | Some p -> (
        let f = p.base_points /. 100. in
        match (st.mode, v) with
        | Values _, N (lo, hi) when Float.abs (hi -. lo) > 1e-9 ->
            N (Float.floor (lo *. f), Float.ceil (hi *. f))
        | _ -> arith Mul v (num f))

(* {1 Evaluation} *)

let duration_seconds (s : Schema.spell) =
  match s.duration with
  | Some d when d.base_ms > 0 -> Some (float_of_int d.base_ms /. 1000.)
  | _ -> None

(* What a token asks of an effect: its amount, radius, period, ... *)
let quantity (x : T.var) =
  match x with
  | Effect_value i
  | Aura_amount i
  | Effect_min i
  | Effect_max i
  | Periodic_total i ->
      Some (0, i)
  | Period i -> Some (1, i)
  | Radius i -> Some (2, i)
  | Misc_value i -> Some (3, i)
  | Chain_targets i -> Some (4, i)
  | Points_per_combo i -> Some (5, i)
  | Amplitude i -> Some (6, i)
  | Chain_amplitude i -> Some (7, i)
  | Max_targets | Duration | Charges | Max_stacks | Power_cost | Proc_chance
  | Range | Max_target_level | Current_stacks | Unknown _ ->
      None

(* The effect a token names. Some templates still count effects their spell no
   longer has: Piercing Howl's one effect is read as [$s1] and [$a2], Contingency
   Plan's shield as [$1277463s2]. Where the spell has a single effect, that is
   the one meant, unless the text reads the same quantity of it by its own
   number: Savage Rend's [$1265065o1] is its bleed, so [$1265065s2%] is an
   effect that is gone. *)
let effect_named st (s : Schema.spell) (x : T.var) i =
  match Catalog.Spell.effect_at s (i - 1) with
  | Some e -> Some e
  | None when Array.length s.effects = 1 ->
      let own (id, y) =
        Id.Spell.equal id s.id
        &&
        match (quantity x, quantity y) with
        | Some (q, _), Some (p, j) ->
            Int.equal p q && Option.is_some (Catalog.Spell.effect_at s (j - 1))
        | _ -> false
      in
      if List.exists own st.reads then None else Some s.effects.(0)
  | None -> None

let rec var st (self : Schema.spell) (r : T.spell_ref) (x : T.var) : v =
  let name = var_name r x in
  match resolve self r with
  | None ->
      (* Spells the client does not ship and no alias resolves
         (Curated.Spell_alias). *)
      miss st name "the spell is not in this build";
      F ((match st.mode with Formula -> "?" | Values _ -> name), Atom)
  | Some s -> (
      let eff i = effect_named st s x i in
      let need what = function
        | Some v -> v
        | None ->
            miss st name what;
            F (name, Atom)
      in
      match x with
      | Effect_value i | Aura_amount i ->
          let which =
            match x with Effect_value _ when not st.bare -> Value | _ -> Size
          in
          need "no such effect"
            (Option.map
               (fun e -> weapon_scaled st s e (effect_amount st s e which))
               (eff i))
      | Effect_min i ->
          need "no such effect"
            (Option.map (fun e -> effect_amount st s e Min) (eff i))
      | Effect_max i ->
          need "no such effect"
            (Option.map (fun e -> effect_amount st s e Max) (eff i))
      | Periodic_total i -> (
          match (eff i, duration_seconds s) with
          | Some e, Some d when e.aura_period_ms > 0 ->
              let ticks =
                Float.of_int
                  (Float.to_int (d *. 1000. /. float_of_int e.aura_period_ms))
              in
              arith Mul (effect_amount st s e Size) (num ticks)
          | _ -> need "not periodic, or no duration" None)
      | Period i ->
          need "not periodic"
            (match eff i with
            | Some e when e.aura_period_ms > 0 ->
                Some (num (float_of_int e.aura_period_ms /. 1000.))
            | _ -> None)
      | Radius i ->
          need "no radius"
            (match eff i with
            | Some { radius_yards = r0, r1; _ } ->
                let r = if r0 > 0. then r0 else r1 in
                if r > 0. then Some (num (modded st s Radius r)) else None
            | None -> None)
      | Misc_value i ->
          need "no such effect"
            (Option.map
               (fun (e : Schema.spell_effect) ->
                 num (float_of_int (fst e.misc)))
               (eff i))
      | Chain_targets i ->
          need "no chain targets"
            (match eff i with
            | Some e when e.chain_targets > 0 ->
                Some
                  (num
                     (modded st s Chain_targets (float_of_int e.chain_targets)))
            | _ -> None)
      | Points_per_combo i ->
          need "no such effect"
            (Option.map
               (fun (e : Schema.spell_effect) -> num e.points_per_combo_point)
               (eff i))
      | Amplitude i ->
          need "no such effect"
            (Option.map
               (fun (e : Schema.spell_effect) -> num e.amplitude)
               (eff i))
      | Chain_amplitude i ->
          need "no such effect"
            (Option.map
               (fun (e : Schema.spell_effect) -> num e.chain_amplitude)
               (eff i))
      | Max_targets ->
          need "no target limit"
            (if s.max_targets > 0 then Some (num (float_of_int s.max_targets))
             else
               match eff 1 with
               | Some e when e.chain_targets > 0 ->
                   Some (num (float_of_int e.chain_targets))
               | _ -> None)
      | Duration ->
          need "no duration"
            (Option.map
               (fun d -> num (modded st s Duration (d *. 1000.) /. 1000.))
               (duration_seconds s))
      | Charges ->
          need "no charges"
            (match s.aura_options with
            | Some o when o.proc_charges > 0 ->
                Some (num (modded st s Charges (float_of_int o.proc_charges)))
            | _ -> None)
      | Max_stacks ->
          need "no stacks"
            (match s.aura_options with
            | Some o when o.max_stacks > 0 ->
                Some (num (modded st s Doses (float_of_int o.max_stacks)))
            | _ -> None)
      | Power_cost -> (
          match s.costs with
          | c :: _ when c.flat > 0 || Float.equal c.percent_of_base 0. ->
              num (float_of_int c.flat)
          | c :: _ -> (
              (* A percent of the class's base mana, cut to whole points. *)
              match st.mode with
              | Formula ->
                  F (format_number c.percent_of_base ^ "% of base mana", Atom)
              | Values { base_mana = Some m; _ } ->
                  num
                    (Float.trunc (float_of_int m *. c.percent_of_base /. 100.))
              | Values _ ->
                  miss st name
                    "a percent of base mana; pass the class's in base_mana";
                  F (name, Atom))
          | [] -> need "no cost" None)
      | Proc_chance ->
          need "no proc chance"
            (match s.aura_options with
            | Some o when o.proc_chance > 0 ->
                Some
                  (num
                     (Float.min 100.
                        (modded st s Proc_chance
                           (float_of_int (min 100 o.proc_chance)))))
            | _ -> None)
      | Range ->
          need "no range"
            (if s.range.max_yards > 0. then
               Some (num (modded st s Range s.range.max_yards))
             else None)
      | Max_target_level ->
          need "no level limit"
            (if s.max_target_level > 0 then
               Some (num (float_of_int s.max_target_level))
             else None)
      | Current_stacks -> (
          match st.mode with
          | Formula -> F ("current stacks", Atom)
          | Values c -> num (float_of_int c.stacks))
      | Unknown u -> (
          let label =
            if String.equal u "z" then "hearthstone destination"
            else if String.length u > 0 && Char.equal u.[0] 'j' then
              "mount speed"
            else name
          in
          match (st.mode, u) with
          | Values { home = Some place; _ }, "z" -> F (place, Atom)
          | Values c, _ when List.mem_assoc u c.overrides ->
              num (List.assoc u c.overrides)
          | _ ->
              miss st name
                (if String.equal u "z" then
                   "where the character's hearthstone is set; pass it in home"
                 else "a value the client fills in; pass it in overrides");
              F (label, Atom)))

and var_name r x =
  let prefix =
    match r with T.Self -> "" | Other id -> string_of_int (Id.Spell.to_int id)
  in
  let tok =
    match x with
    | T.Effect_value i -> "s" ^ string_of_int i
    | Aura_amount i -> "w" ^ string_of_int i
    | Effect_min i -> "m" ^ string_of_int i
    | Effect_max i -> "M" ^ string_of_int i
    | Periodic_total i -> "o" ^ string_of_int i
    | Period i -> "t" ^ string_of_int i
    | Radius i -> "a" ^ string_of_int i
    | Misc_value i -> "q" ^ string_of_int i
    | Chain_targets i -> "x" ^ string_of_int i
    | Points_per_combo i -> "b" ^ string_of_int i
    | Amplitude i -> "e" ^ string_of_int i
    | Chain_amplitude i -> "F" ^ string_of_int i
    | Max_targets -> "i"
    | Duration -> "d"
    | Charges -> "n"
    | Max_stacks -> "u"
    | Power_cost -> "c"
    | Proc_chance -> "h"
    | Range -> "r"
    | Max_target_level -> "v"
    | Current_stacks -> "N"
    | Unknown u -> u
  in
  "$" ^ prefix ^ tok

(* Formula-mode names of the multipliers that stack several talents (the Rust
   core's wording); every other variable prints what it computes. *)
let variable_label = function
  | "mult" -> Some "effect multiplier"
  | "frostdamage" -> Some "Frost damage multiplier"
  | _ -> None

let global_formula = function
  | "PL" | "pl" -> Some "character level"
  | "SP" | "SPS" | "SPFR" | "SPFI" | "SPH" | "SPN" | "SPA" | "sps" | "spfi" ->
      Some "spell power"
  | "AP" | "apm" -> Some "attack power"
  | "mws" | "MWS" -> Some "main-hand weapon speed"
  | "mcrit" -> Some "melee critical strike chance"
  | "RAP" | "rap" -> Some "ranged attack power"
  | "SPI" | "spi" -> Some "spirit"
  | "bh" -> Some "bonus healing"
  | _ -> None

let rec expr st (self : Schema.spell) (e : T.expr) : v =
  match e with
  | Num f -> num f
  | Var (r, x) -> var st self r x
  | Global g -> global st self g
  | Named n -> named st self n
  | Neg a -> (
      match expr st self a with
      | N (l, h) -> N (-.h, -.l)
      | Ranks xs -> Ranks (List.map Float.neg xs)
      | F (s, p) -> F (minus ^ paren_if Atom (s, p), Prod))
  | Binop (op, a, b) -> (
      let outer = st.in_sum in
      (match op with Add | Sub -> st.in_sum <- true | Mul | Div -> ());
      let a = expr st self a and b = expr st self b in
      st.in_sum <- outer;
      try arith op a b
      with Divide_by_zero ->
        miss st "division" "division by zero";
        F ("?", Atom))
  | Call (f, args) -> call st self f (List.map (expr st self) args)
  | If (c, a, b) -> (
      match cond st self c with
      | Some true -> expr st self a
      | Some false -> expr st self b
      | None ->
          let a = expr st self a and b = expr st self b in
          let sa = fst (show_formula a) and sb = fst (show_formula b) in
          if String.equal sa sb then a
          else
            F
              ( Printf.sprintf "(if %s: %s; otherwise: %s)" (cond_label c) sa sb,
                Atom ))

and global st (self : Schema.spell) g =
  let override =
    match st.mode with
    | Values c -> List.assoc_opt g c.overrides
    | Formula -> None
  in
  match (override, st.mode, g) with
  | Some v, _, _ -> num v
  | _, _, "bc" -> (
      match Catalog.Spell.effect_at self 0 with
      | Some e -> num e.bonus_coefficient
      | None ->
          miss st "$bc" "no effect";
          F ("bc", Atom))
  | _, _, "proccooldown" -> (
      match self.aura_options with
      | Some o when o.proc_cooldown_ms > 0 ->
          num (float_of_int o.proc_cooldown_ms /. 1000.)
      | _ ->
          miss st "$proccooldown" "no proc cooldown";
          F ("proc cooldown", Atom))
  | _, Formula, g -> (
      match global_formula g with Some t -> F (t, Atom) | None -> F (g, Atom))
  | _, Values c, ("PL" | "pl") -> num (float_of_int c.level)
  | ( _,
      Values c,
      ("SP" | "SPS" | "SPFR" | "SPFI" | "SPH" | "SPN" | "SPA" | "sps" | "spfi")
    ) ->
      num c.spell_power
  (* [$apm] is melee attack power: Death Mark's cap is "increased by Attack
     Power" through [0.04*$apm]; Wowhead's Forever tooltips read it so too. *)
  | _, Values c, ("AP" | "apm") -> num c.attack_power
  | _, Values c, ("RAP" | "rap") -> num c.ranged_attack_power
  | _, Values c, ("SPI" | "spi") -> num c.spirit
  | _, Values c, "bh" -> num c.healing_power
  | _, Values _, g ->
      miss st ("$" ^ g) "a server-side value; pass it in overrides";
      F (g, Atom)

and named st (self : Schema.spell) n =
  let override =
    match st.mode with
    | Values c -> List.assoc_opt n c.overrides
    | Formula -> None
  in
  match override with
  | Some v -> num v
  | None -> (
      match List.assoc_opt n (definitions self) with
      | Some nodes -> (
          match T.expr_of nodes with
          | Some e -> (
              st.bare <- false;
              match (st.mode, expr st self e) with
              | Formula, ((Ranks _ | F _) as v) -> (
                  match variable_label n with
                  | Some l -> F (l, Atom)
                  | None -> v)
              | _, v -> v)
          | None ->
              miss st ("$<" ^ n ^ ">") "variable is not a number";
              F (n, Atom))
      | None ->
          (match st.mode with
          | Values _ ->
              miss st
                ("$<" ^ n ^ ">")
                "a server-side value; pass it in overrides"
          | Formula -> ());
          F (Option.value (variable_label n) ~default:n, Atom))

and call st _self f args =
  let bool b = num (if b then 1. else 0.) in
  match (f, args) with
  | "max", [ N (a, _); N (b, _) ] -> num (Float.max a b)
  | "min", [ N (a, _); N (b, _) ] -> num (Float.min a b)
  | "floor", [ N (a, _) ] ->
      num (Float.of_int (Float.to_int (Float.round (a -. 0.5 +. 1e-9))))
  | "ceil", [ N (a, _) ] -> num (Float.ceil a)
  | "abs", [ N (a, _) ] -> num (Float.abs a)
  | "gte", [ N (a, _); N (b, _) ] -> bool (a >= b)
  | "gt", [ N (a, _); N (b, _) ] -> bool (a > b)
  | "lte", [ N (a, _); N (b, _) ] -> bool (a <= b)
  | "lt", [ N (a, _); N (b, _) ] -> bool (a < b)
  | "eq", [ N (a, _); N (b, _) ] -> bool (Float.equal a b)
  | "cond", [ N (c, _); a; b ] -> if Float.equal c 0. then b else a
  | _ -> (
      match st.mode with
      | Values _ ->
          miss st ("$" ^ f) "unsupported function or arguments";
          F (f, Atom)
      | Formula ->
          F
            ( f ^ "("
              ^ String.concat ", "
                  (List.map (fun a -> fst (show_formula a)) args)
              ^ ")",
              Atom ))

(* [None]: undecidable (formula mode, or an opaque condition). *)
and cond st self (c : T.cond) : bool option =
  let mem id l = List.exists (Id.Spell.equal id) l in
  match (st.mode, c) with
  | Formula, (Known _ | Aura _ | Passive _ | Opaque _) -> None
  | Values ctx, (Known id | Aura id | Passive id) ->
      (* A taken talent is known and, being passive, an active aura. *)
      let talented =
        match Catalog.Talent.of_spell id with
        | Some (n, r) ->
            List.exists
              (fun (t, k) -> Id.Talent_node.equal t n.id && k >= r)
              ctx.talents
        | None -> false
      in
      Some
        (talented
        ||
        match c with
        | Known _ -> mem id ctx.known_spells
        | Aura _ -> mem id ctx.active_auras
        | _ -> mem id ctx.known_spells || mem id ctx.active_auras)
  | Values _, Opaque o ->
      miss st ("$?" ^ o) "a condition without client data";
      None
  | _, Not c -> Option.map not (cond st self c)
  | _, Any cs ->
      let rs = List.map (cond st self) cs in
      if List.exists (function Some true -> true | _ -> false) rs then Some true
      else if List.for_all Option.is_some rs then Some false
      else None
  | _, All cs ->
      let rs = List.map (cond st self) cs in
      if List.exists (function Some false -> true | _ -> false) rs then
        Some false
      else if List.for_all Option.is_some rs then Some true
      else None
  | _, Compare (a, op, b) -> (
      match (expr st self a, expr st self b) with
      | N (x, _), N (y, _) ->
          Some
            (match op with
            | ">" -> x > y
            | "<" -> x < y
            | ">=" -> x >= y
            | "<=" -> x <= y
            | "!=" -> not (Float.equal x y)
            | _ -> Float.equal x y)
      | _ -> None)

and cond_label (c : T.cond) =
  match c with
  | Known id -> spell_name id ^ " is known"
  | Aura id | Passive id -> spell_name id ^ " is active"
  | Opaque o -> o
  | Not c -> "not (" ^ cond_label c ^ ")"
  | Any cs -> String.concat " or " (List.map cond_label cs)
  | All cs -> String.concat " and " (List.map cond_label cs)
  | Compare (a, op, b) ->
      let side = function
        | T.Var (_, Aura_amount i) | Var (_, Effect_value i) ->
            Printf.sprintf "effect %d value" i
        | Var (_, Charges) -> "remaining charges"
        | Global ("PL" | "pl") -> "character level"
        | Num f -> format_number f
        | Global g -> g
        | Named n -> n
        | _ -> "value"
      in
      Printf.sprintf "%s %s %s" (side a) op (side b)

(* {1 Text} *)

let strip_cr s =
  let b = Buffer.create (String.length s) in
  String.iteri
    (fun i c ->
      if
        not
          (Char.equal c '\r'
          && i + 1 < String.length s
          && Char.equal s.[i + 1] '\n')
      then Buffer.add_char b c)
    s;
  Buffer.contents b

let starts_with ~prefix s =
  String.length s >= String.length prefix
  && String.equal (String.sub s 0 (String.length prefix)) prefix

let is_effect_token = function
  | T.Var
      ( _,
        ( Effect_value _ | Aura_amount _ | Effect_min _ | Effect_max _
        | Periodic_total _ ) ) ->
      true
  | _ -> false

(* Does the expression add a power stat itself, directly or through one of its
   variables ([$1h=${0.0765*$SPH}])? *)
let rec adds_power defs (e : T.expr) =
  match e with
  | Global
      ( "SP" | "SPS" | "SPFR" | "SPFI" | "SPH" | "SPN" | "SPA" | "sps" | "spfi"
      | "AP" | "RAP" | "rap" | "apm" | "bh" | "mws" ) ->
      true
  | Named n -> (
      match String.lowercase_ascii n with
      | "maxap" | "aprratio" | "apratio" | "attackp" -> true
      | _ -> (
          match Option.bind (List.assoc_opt n defs) T.expr_of with
          | Some e ->
              adds_power
                (List.filter (fun (m, _) -> not (String.equal m n)) defs)
                e
          | None -> false))
  | Neg a -> adds_power defs a
  | Binop (_, a, b) -> adds_power defs a || adds_power defs b
  | Call (_, args) -> List.exists (adds_power defs) args
  | If (_, a, b) -> adds_power defs a || adds_power defs b
  | Num _ | Var _ | Global _ -> false

(* The client's word for a duration without an end ("Lasts $d."). *)
let until_canceled (self : Schema.spell) (e : T.expr) =
  match e with
  | Var (r, Duration) -> (
      match resolve self r with
      | Some { duration = Some d; _ } -> d.base_ms < 0
      | _ -> false)
  | _ -> false

let rec render_nodes st (self : Schema.spell) depth (nodes : T.t) : segment list
    =
  let defs = lazy (definitions self) in
  let out = ref [] in
  let emit s = out := s :: !out in
  let last = ref None in
  let rec go = function
    | [] -> ()
    | (T.Value _ as v) :: T.Text "-" :: (T.Value _ :: _ as rest)
      when match st.mode with Formula -> true | Values _ -> false ->
        (* A range: between two formulas a hyphen would read as a minus. *)
        go (v :: T.Text " to " :: rest)
    | node :: rest ->
        let next_text = match rest with T.Text t :: _ -> t | _ -> "" in
        (* [$t3 $lsecond:seconds;] brings its own unit. *)
        let unit_follows =
          match rest with
          | T.Text t :: T.Plural _ :: _ when String.equal (String.trim t) "" ->
              true
          | T.Plural _ :: _ -> true
          | _ -> false
        in
        (match node with
        | T.Text t -> emit (Plain t)
        | Color _ | Color_end -> ()
        | Value { expr = e; bare = true; _ } when until_canceled self e ->
            last := None;
            emit (Plain "until canceled")
        | Value { expr = e; precision; bare } -> (
            st.bare <- bare;
            let v =
              if (not bare) && adds_power (Lazy.force defs) e then (
                st.no_power <- true;
                let v = expr st self e in
                st.no_power <- false;
                v)
              else
                match e with
                | Binop (op, (Var _ as t), Num f) when bare && is_effect_token t
                  -> (
                    (* A scaled token ([$/2;20467s1]) scales the roll's midpoint:
                       Seal of Command's 93 to 101 halves to 48.5 (60.tools). *)
                    match expr st self t with
                    | N (lo, hi) -> (
                        try arith op (num ((lo +. hi) /. 2.)) (num f)
                        with Divide_by_zero -> num 0.)
                    | v -> arith op v (num f))
                | _ -> expr st self e
            in
            st.bare <- false;
            (* A bare token prints its size; the sign is for expressions. Forever's
               templates rely on both: Benediction's "by $m1%" holds -2 and reads
               2%, Improved Slam's "${$m1/-1000}.2 sec" divides -250 by -1000. *)
            let v =
              match v with
              | N (lo, hi) when bare ->
                  N
                    ( Float.min (Float.abs lo) (Float.abs hi),
                      Float.max (Float.abs lo) (Float.abs hi) )
              | Ranks xs when bare -> Ranks (List.map Float.abs xs)
              | v -> v
            in
            let unit_ () =
              match e with
              | Var (_, Duration) when bare -> `Duration
              | Var (_, Period _) when bare -> `Period
              | _ -> `None
            in
            match v with
            | Ranks xs ->
                let shown =
                  match precision with
                  | Some p -> fixed p
                  | None -> format_number
                in
                last := None;
                emit (Plain (String.concat "/" (List.map shown xs)))
            | F (s, _) ->
                (* "$c Mana": the label already ends with the word. *)
                let s =
                  match e with
                  | Var (_, Power_cost)
                    when starts_with ~prefix:" Mana" next_text
                         && String.ends_with ~suffix:" mana" s ->
                      String.sub s 0 (String.length s - 5)
                  | _ -> s
                in
                last := None;
                emit (Plain s)
            | N (lo, hi) -> (
                let values_mode =
                  match st.mode with Values _ -> true | Formula -> false
                in
                (* A roll prints its ends as whole numbers ([Mechanics.Effect.round_even]). *)
                let round =
                  bare && is_effect_token e && values_mode
                  && Float.abs (hi -. lo) > 1e-9
                in
                let lo, hi =
                  if round then
                    ( Mechanics.Effect.round_even lo,
                      Mechanics.Effect.round_even hi )
                  else (lo, hi)
                in
                let shown x =
                  match precision with
                  | Some p -> fixed p x
                  | None -> if values_mode then display x else format_number x
                in
                let number x = Number { value = x; text = shown x } in
                match unit_ () with
                | `Duration ->
                    let secs = lo in
                    if starts_with ~prefix:" min" next_text then (
                      last := Some (secs /. 60.);
                      emit (number (secs /. 60.)))
                    else if
                      starts_with ~prefix:" sec" next_text
                      || starts_with ~prefix:" second" next_text
                    then (
                      last := Some secs;
                      emit (number secs))
                    else if
                      secs >= 3600. && Float.equal (Float.rem secs 3600.) 0.
                    then (
                      let h = secs /. 3600. in
                      last := Some h;
                      emit (number h);
                      emit
                        (Plain (if Float.equal h 1. then " hour" else " hours")))
                    else if secs >= 60. && Float.equal (Float.rem secs 60.) 0.
                    then (
                      last := Some (secs /. 60.);
                      emit (number (secs /. 60.));
                      emit (Plain " min"))
                    else (
                      last := Some secs;
                      emit (number secs);
                      emit (Plain " sec"))
                | `Period ->
                    last := Some lo;
                    emit (number lo);
                    if
                      not
                        (unit_follows
                        || starts_with ~prefix:" sec" next_text
                        || starts_with ~prefix:" second" next_text)
                    then emit (Plain " sec")
                | `None ->
                    if Float.abs (lo -. hi) < 1e-9 then (
                      last := Some lo;
                      emit (number lo))
                    else (
                      last := None;
                      emit (number lo);
                      emit (Plain " to ");
                      emit (number hi))))
        | Choice { cond = c; yes; no } -> (
            match cond st self c with
            | Some b ->
                let segs = render_nodes st self depth (if b then yes else no) in
                last := numeric segs;
                List.iter emit segs
            | None ->
                let y = to_string (render_nodes st self depth yes)
                and n = to_string (render_nodes st self depth no) in
                (* Whitespace around a branch belongs to the sentence: "Fire
                   damage[ and grants ...]" reads "Fire damage if ...: and grants". *)
                let lead s =
                  if String.length s > 0 && Char.equal s.[0] ' ' then " "
                  else ""
                in
                let s =
                  if (not (String.equal n "")) && String.equal y n then y
                  else if String.equal n "" then
                    Printf.sprintf "%sif %s: %s" (lead y) (cond_label c)
                      (String.trim y)
                  else
                    Printf.sprintf "if %s: %s; otherwise: %s" (cond_label c) y n
                in
                last := float_of_string_opt s;
                emit (Plain s))
        | Plural { singular; plural } ->
            emit
              (Plain
                 (match !last with
                 | Some x when Float.equal x 1. -> singular
                 | _ -> plural))
        | Gender { male; female } -> (
            match st.mode with
            | Values c -> emit (Plain (if c.female then female else male))
            | Formula -> emit (Plain (male ^ "/" ^ female)))
        | Include { spell; kind } -> (
            match Catalog.Spell.find spell with
            | None ->
                miss st
                  ("$@" ^ string_of_int (Id.Spell.to_int spell))
                  "spell not in the catalog"
            | Some s -> (
                match kind with
                | Name -> emit (Spell_link spell)
                | Icon -> ()
                | Desc | Tooltip | Aura_desc -> (
                    let src =
                      match kind with
                      | Aura_desc -> s.aura_description
                      | _ -> s.description
                    in
                    if depth < 4 then
                      match T.parse src with
                      | Ok nodes ->
                          let outer = st.reads in
                          st.reads <- values_read s nodes;
                          let segs = render_nodes st s (depth + 1) nodes in
                          st.reads <- outer;
                          List.iter emit segs
                      | Error _ ->
                          miss st
                            ("$@" ^ string_of_int (Id.Spell.to_int spell))
                            "unparsable"))));
        go rest
  in
  go nodes;
  List.rev !out

and numeric segs =
  match
    List.filter
      (function Plain t -> not (String.equal (String.trim t) "") | _ -> true)
      segs
  with
  | [ Number { value; _ } ] -> Some value
  | _ -> None

and to_string segs =
  String.concat ""
    (List.map
       (function
         | Plain t -> t
         | Number { text; _ } -> text
         | Spell_link id -> spell_name id)
       segs)

let source (s : Schema.spell) = function
  | Description -> s.description
  | Aura_description -> s.aura_description

let run mode ?(text = Description) (s : Schema.spell) =
  let template = T.parse (source s text) in
  let reads = match template with Ok n -> values_read s n | Error _ -> [] in
  (* A template that reads a talent's effect applies it itself: Power Word:
     Shield's [${$s1*(1+$14748s1/100)}]. The talent's other effects still modify
     the spell: Frost Ward reads Frost Warding's third effect, and gets its
     chance to negate damage from the second. *)
  let applied_by_text spell index =
    List.exists
      (fun (id, x) ->
        Id.Spell.equal id spell
        &&
        match quantity x with
        | Some (0, i) -> Int.equal i (index + 1)
        | _ -> false)
      reads
  in
  let mods =
    match mode with
    | Formula -> Mechanics.Spell_mod.Table.empty
    | Values c ->
        let talent_mods =
          List.concat_map
            (fun (id, rank) ->
              match Catalog.Talent.find id with
              | Some n when rank > 0 ->
                  Mechanics.Spell_mod.of_talent n ~rank
                    ~except:(applied_by_text n.spell)
              | _ -> [])
            c.talents
        in
        let aura_mods =
          List.concat_map
            (fun id ->
              match Catalog.Spell.find id with
              | Some a -> Mechanics.Spell_mod.of_spell a
              | None -> [])
            c.active_auras
        in
        Mechanics.Spell_mod.Table.of_list (talent_mods @ aura_mods)
  in
  let st =
    {
      mode;
      missing = [];
      varies = false;
      no_power = false;
      bare = false;
      in_sum = false;
      reads;
      mods;
    }
  in
  let segs =
    match template with
    | Ok nodes -> render_nodes st s 0 nodes
    | Error e ->
        miss st "template" e;
        [ Plain (source s text) ]
  in
  (st, segs)

let formula ?text s =
  let st, segs = run Formula ?text s in
  let t = strip_cr (to_string segs) in
  if st.varies then t ^ " Actual amount varies." else t

let segments ?text ctx s =
  let st, segs = run (Values ctx) ?text s in
  match st.missing with
  | [] -> Ok (List.map (function Plain t -> Plain (strip_cr t) | x -> x) segs)
  | m -> Error (List.rev m)

let values ?text ctx s =
  Result.map (fun segs -> to_string segs) (segments ?text ctx s)
