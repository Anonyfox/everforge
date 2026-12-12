type spell_ref = Self | Other of Basics.Id.Spell.t

type var =
  | Effect_value of int
  | Effect_min of int
  | Effect_max of int
  | Periodic_total of int
  | Period of int
  | Radius of int
  | Chain_targets of int
  | Duration
  | Proc_chance
  | Max_stacks
  | Charges
  | Range
  | Named of string

type expr =
  | Num of float
  | Var of spell_ref * var
  | Binop of char * expr * expr
  | Call of string * expr list

type node =
  | Text of string
  | Value of { expr : expr; divisor : float option }
  | Choice of { cond : expr; yes : node list; no : node list }
  | Plural of { count : expr; singular : string; plural : string }
  | Gender of { male : string; female : string }
  | Include of { spell : Basics.Id.Spell.t; aura : bool }

type t = node list

let parse (_ : string) : (t, string) result =
  Basics.Todo.todo "Template.parse (rung 5.1)"
