(** The client's tooltip template language ([Spell.Description_lang],
    [AuraDescription_lang] and [SpellDescriptionVariables.Variables]), parsed
    once into a tree.

    {2 Grammar}

    Text with [$] tokens:

    - simple tokens [$[spell]<letter>[index]]: [$s1] effect value (absolute),
      [$w1] aura amount, [$m1]/[$M1] signed minimum/maximum ([$S1] = [$M1]),
      [$o1] periodic total, [$t1] period, [$a1] radius, [$d] duration, [$q1]
      misc value, [$x1] chain targets, [$i] max targets, [$n] charges, [$u] max
      stacks, [$b1] points per combo point, [$c] power cost, [$e1] amplitude,
      [$F1] chain amplitude, [$h] proc chance, [$r] range, [$v] max target
      level, [$N] current stacks; [$7922d] reads spell 7922;
    - scaled tokens [$/10;s2] and [$*10;F1];
    - [${expr}] with an optional precision suffix [.1]; expressions use
      [+ - * /], parentheses, numbers, tokens, globals ([$PL], [$SP], [$AP],
      [$SPI], [$apm], ...), [$<name>] variables and calls ([$max(a,b)],
      [$cond(c,a,b)], [$gte(a,b)], ...);
    - conditionals [$?s123[yes][no]] on known spells ([s]), auras ([a]),
      passives ([p]), comparisons ([$w1>0]) and their [|]/[&]/[!] combinations,
      with [?cond[...]] else-if chains;
    - [$lsingular:plural;] and [$gmale:female;] forms;
    - inclusions [$@spelldesc123], [$@spellname123], [$@spellicon123],
      [$@spelltooltip123], [$@spellaura123];
    - [|cAARRGGBB ... |r] colour codes.

    The parser is total: anything it does not recognise stays text, so every
    template of the build parses (the tooltip exam). *)

type spell_ref = Self | Other of Basics.Id.Spell.t

type var =
  | Effect_value of int  (** s, s~ (absolute) *)
  | Aura_amount of int  (** w *)
  | Effect_min of int  (** m *)
  | Effect_max of int  (** M, S *)
  | Periodic_total of int  (** o *)
  | Period of int  (** t, T *)
  | Radius of int  (** a, A *)
  | Misc_value of int  (** q *)
  | Chain_targets of int  (** x *)
  | Points_per_combo of int  (** b *)
  | Amplitude of int  (** e *)
  | Chain_amplitude of int  (** F *)
  | Max_targets  (** i *)
  | Duration  (** d, D *)
  | Charges  (** n *)
  | Max_stacks  (** u *)
  | Power_cost  (** c *)
  | Proc_chance  (** h *)
  | Range  (** r, R *)
  | Max_target_level  (** v *)
  | Current_stacks  (** N *)
  | Unknown of string
      (** A letter this build uses without client data behind it ([$j1g], [$z]);
          renders as missing. *)

type op = Add | Sub | Mul | Div

type expr =
  | Num of float
  | Var of spell_ref * var
  | Global of string
      (** A client global: [PL] (player level), [SP], [SPS], [SPFR], [SPFI],
          [SPH], [AP], [RAP], [SPI], [apm], [mws], [mcrit], [bh], [bc],
          [proccooldown], ... as written. *)
  | Named of string  (** [$<name>]: a description variable. *)
  | Neg of expr
  | Binop of op * expr * expr
  | Call of string * expr list  (** [max], [min], [cond], [gte], ... *)
  | If of cond * expr * expr
      (** A conditional whose branches are single expressions, as in description
          variables ([$?s29192[${1.15}][${1.0}]]). *)

and cond =
  | Known of Basics.Id.Spell.t  (** [s123] *)
  | Aura of Basics.Id.Spell.t  (** [a123] *)
  | Passive of Basics.Id.Spell.t  (** [p123] *)
  | Compare of expr * string * expr  (** [$w1>0]: [>], [<], [>=], [<=], [=] *)
  | Not of cond
  | Any of cond list
  | All of cond list
  | Opaque of string
      (** A condition kind without client data ([j1g], [pc1]). *)

type include_kind = Desc | Aura_desc | Name | Icon | Tooltip

type node =
  | Text of string
  | Value of { expr : expr; precision : int option; bare : bool }
      (** [bare] for a token outside [${...}] ([$s1], [$/10;s2], [$d]), which
          prints like the client: whole numbers, ranges, units on durations. *)
  | Choice of { cond : cond; yes : node list; no : node list }
  | Plural of { singular : string; plural : string }
      (** Chooses by the number printed just before it. *)
  | Gender of { male : string; female : string }
  | Include of { spell : Basics.Id.Spell.t; kind : include_kind }
  | Color of string  (** [|cAARRGGBB] *)
  | Color_end  (** [|r] *)

type t = node list

val parse : string -> (t, string) result
(** Never raises. [Error] only for unbalanced brackets or braces the client
    could not render either; the message names the offset. *)

val variables : string -> ((string * t) list, string) result
(** [SpellDescriptionVariables.Variables]: [$name=value] definitions, in order.
*)

val expr_of : t -> expr option
(** A definition's value as one expression, when it is one ([${...}], a number,
    or a conditional between expressions). *)
