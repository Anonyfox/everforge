(** The client's tooltip template language ([Spell.Description_lang] and
    friends), parsed once into a tree. Covers what this build uses: [$s1] effect
    values, [$o1] periodic totals, [$d] durations, [$t1] periods, [$a1] radii,
    [$x1] chain targets, [$m1]/[$M1] min/max, [$h] proc chance, [$u] stacks,
    [$n] charges, [$r] range, references to other spells ([$7922d]), [$/10;s2]
    division, [${…}] expressions, [$?s123[yes][no]] conditionals, [$l]/[$g]
    plural and gender forms, [$<var>] description variables, [$@spelldesc123]
    inclusions and [|c…|r] colour codes. *)

type spell_ref = Self | Other of Basics.Id.Spell.t

type var =
  | Effect_value of int  (** s *)
  | Effect_min of int  (** m *)
  | Effect_max of int  (** M *)
  | Periodic_total of int  (** o *)
  | Period of int  (** t *)
  | Radius of int  (** a *)
  | Chain_targets of int  (** x *)
  | Duration  (** d *)
  | Proc_chance  (** h *)
  | Max_stacks  (** u *)
  | Charges  (** n *)
  | Range  (** r *)
  | Named of string
      (** Description variable or client global such as [$SP], [$AP]. *)

type expr =
  | Num of float
  | Var of spell_ref * var
  | Binop of char * expr * expr
  | Call of string * expr list  (** floor, ceil, max, min, cond, ... *)

type node =
  | Text of string
  | Value of { expr : expr; divisor : float option }
  | Choice of { cond : expr; yes : node list; no : node list }
  | Plural of { count : expr; singular : string; plural : string }
  | Gender of { male : string; female : string }
  | Include of { spell : Basics.Id.Spell.t; aura : bool }

type t = node list

val parse : string -> (t, string) result
(** Never raises; the error names the offset and token. *)
