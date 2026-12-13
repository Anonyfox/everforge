type t = Basics.Schema.icon = {
  file_data_id : Basics.Id.File_data.t;
  name : string;
}

type cdn = Blizzard | Wowhead | Self_hosted of string
type size = Small | Medium | Large

let url ?(cdn = Blizzard) ?(size = Large) icon =
  if icon.name = "" then None
  else
    Some
      (match cdn with
      | Blizzard ->
          let px =
            match size with Small -> "18" | Medium -> "36" | Large -> "56"
          in
          "https://render.worldofwarcraft.com/classic-us/icons/" ^ px ^ "/"
          ^ icon.name ^ ".jpg"
      | Wowhead ->
          let s =
            match size with
            | Small -> "small"
            | Medium -> "medium"
            | Large -> "large"
          in
          "https://wow.zamimg.com/images/wow/icons/" ^ s ^ "/" ^ icon.name
          ^ ".jpg"
      | Self_hosted base -> base ^ "icons/" ^ icon.name ^ ".webp")

let asset_path icon =
  if icon.name = "" then None else Some ("icons/" ^ icon.name ^ ".webp")

let placeholder =
  {
    file_data_id = Basics.Id.File_data.v 134400;
    name = "inv_misc_questionmark";
  }
