(** everforge's images on disk: every icon and every {!Everforge.Art} image,
    installed with the opam package (library [everforge.assets]), in the same
    layout as the npm package's [assets/] folder.

    {[
    let file = Everforge_assets.file (Everforge.Art.role Tank)
    (* .../share/everforge/assets/roles/tank.webp *)
    ]}

    To serve them on the web, point your static handler at [dir ()] and link
    with the image's [path]. *)

val dir : unit -> string
(** The installed assets folder. *)

val file : Everforge.Art.image -> string
(** An image's file. *)

val icon : Everforge.Icon.t -> string option
(** An icon's file; [None] for an icon without a texture name. *)
