(** The icon files of every icon everforge references, as lossless WebP named by
    client texture, installed with the opam package [everforge-assets].

    {[
    (* Serve them yourself, and link to them: *)
    let base =
      "/static/icons/" (* where your server maps Everforge_assets.dir () *)

    let url =
      Everforge.Icon.url ~cdn:(Self_hosted base)
        (Everforge.Class.get Everforge.Class.druid).icon
    ]} *)

val dir : unit -> string
(** The installed icon folder. *)

val icon_path : Everforge.Icon.t -> string option
(** One icon's file; [None] when the client gives the icon no texture name. *)
