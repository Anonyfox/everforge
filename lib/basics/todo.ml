(** Stubs. Every unimplemented function raises
    [Not_implemented "<Module.function> (PLAN rung)"], so a missing piece fails
    loudly and names where it is planned. [npm run plan:stubs] lists the
    remaining ones. *)

exception Not_implemented of string

let todo what = raise (Not_implemented what)
