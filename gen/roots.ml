(* Curated roots the generator cannot read from the client: which records are playable in
   Forever. Each list cites its evidence; change only with new evidence. *)

(* The eight original races plus the two Skyborne factions (distinct official race IDs 95 and
   96). Evidence: anonyfox.com forever crate, races.rs, checked against build 1.60.1.70009 and
   the Forever character creation screen (owner, 2026-09). *)
let playable_races = [ 1; 2; 3; 4; 5; 6; 7; 8; 95; 96 ]

let race_slug = function
  | 95 -> "high-order-skyborne"
  | 96 -> "windshaper-skyborne"
  | _ -> ""

(* Class skill lines that are talent tabs: SkillLine.ID -> TalentTab.ID. The client does not
   link the two tables; names match except Elemental <-> "Elemental Combat" and
   Shadow <-> "Shadow Magic". Evidence: TalentTab and SkillLine rows of build 1.60.1.71346, each
   pair has the same class (TalentTab.ClassMask = SkillRaceClassInfo.ClassMask). *)
let talent_tab_lines =
  [
    (237, 81);
    (8, 41);
    (6, 61);
    (26, 161);
    (256, 164);
    (257, 163);
    (253, 182);
    (38, 181);
    (39, 183);
    (613, 201);
    (56, 202);
    (78, 203);
    (375, 261);
    (373, 263);
    (374, 262);
    (574, 283);
    (134, 281);
    (573, 282);
    (355, 302);
    (354, 303);
    (593, 301);
    (50, 361);
    (163, 363);
    (51, 362);
    (594, 382);
    (267, 383);
    (184, 381);
  ]

(* Skill lines never rooted: cosmetic companions, and the client's internal "GENERIC (DND)" line
   (object interactions such as Opening and Closing). *)
let excluded_lines = [ 778 (* Companions *); 183 (* GENERIC (DND) *) ]

(* Warlock demon families (CreatureFamily.ID); every other pet family with a "Pet - " line is a
   Hunter pet. *)
let demon_families = [ 15; 16; 17; 19; 23; 302; 310 ]

(* Warlock demons: slug, name, the demon's "Pet - " skill line, its creature family if the
   client has one, and how the Warlock summons it: (player spell, spell whose SUMMON effect
   creates the demon). The two differ when a game object or a server script stands between them:
   Ritual of Doom (18540) places a portal whose spell 18541 summons, and Curse of Doom (603,
   renamed Bane of Doom) ends in 18662. Demons are not creature families: the Infernal has none,
   and the Sayaad line (205) serves the Succubus (17) and the Incubus (302). Evidence:
   anonyfox.com warlock/model.rs (WARLOCK_PETS, source effect 696031 for Ritual of Doom) and the
   SpellEffect rows of build 1.60.1.71346. The Felguard is the rune demon the client carries. *)
let demons =
  [
    ("imp", "Imp", 188, Some 23, [ (688, 688) ]);
    ("voidwalker", "Voidwalker", 204, Some 16, [ (697, 697) ]);
    ("sayaad", "Sayaad", 205, Some 17, [ (712, 712); (713, 713) ]);
    ("felhunter", "Felhunter", 189, Some 15, [ (691, 691) ]);
    ("infernal", "Infernal", 206, None, [ (1122, 1122) ]);
    ("doomguard", "Doomguard", 207, Some 19, [ (18540, 18541); (603, 18662) ]);
    ("felguard", "Felguard", 2887, Some 310, [ (427733, 427733) ]);
  ]

let demon_lines = List.map (fun (_, _, l, _, _) -> l) demons
