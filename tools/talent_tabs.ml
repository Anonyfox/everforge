(* Development: talent definition -> class, tab position (0-2) and tab name. *)
open Everforge

let () =
  Array.iter
    (fun (n : Talent.node) ->
      let tree = Talent.tree n.class_ in
      let pos = ref (-1) and name = ref "" in
      List.iteri
        (fun i (tab, _, nm) ->
          if tab = n.tab then (
            pos := i;
            name := nm))
        tree.tabs;
      Printf.printf "%d\t%d\t%d\t%s\t%d\t%d\n" n.definition
        (Id.Class.to_int n.class_) !pos !name n.row n.max_ranks)
    (Talent.nodes ())
