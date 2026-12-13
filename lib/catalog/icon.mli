(** Icons: the client's FileDataID and texture name, with links to Blizzard's
    originals.

    {[
    Icon.url hw.icon
    (* Some "https://render.worldofwarcraft.com/classic-us/icons/56/spell_nature_magicimmunity.jpg" *)
    ]}

    The library never downloads anything. Local copies (WebP) ship with the
    package in its [assets/] folder (opam: library [everforge.assets]);
    [asset_path] is the file's path inside it, and [Self_hosted base] links to
    wherever an app serves that folder:

    {[
    Icon.url ~cdn:(Icon.Self_hosted "/everforge/") hw.icon
    (* Some "/everforge/icons/spell_nature_magicimmunity.webp" *)
    ]} *)

type t = Basics.Schema.icon = {
  file_data_id : Basics.Id.File_data.t;
  name : string;
}

type cdn =
  | Blizzard  (** render.worldofwarcraft.com, Blizzard's own render service. *)
  | Wowhead  (** wow.zamimg.com, Wowhead's mirror. *)
  | Self_hosted of string
      (** The package's [assets/] folder served by the app under this base URL
          (ending in ["/"]), as JavaScript's [assetUrl] takes it. One size, the
          client's own 64 px; [size] is ignored. *)

type size = Small  (** 18 px *) | Medium  (** 36 px *) | Large  (** 56 px *)

val url : ?cdn:cdn -> ?size:size -> t -> string option
(** [None] when the client has no file name for the FileDataID. Defaults:
    [Blizzard], [Large]. *)

val asset_path : t -> string option
(** ["icons/<name>.webp"], relative to the package's [assets/] folder
    ({!Art.icon} gives it as an image with its size). *)

val placeholder : t
(** The client's question-mark icon (FileDataID 134400). *)
