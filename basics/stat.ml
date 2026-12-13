(** Character statistics. [Primary] stats are the five attributes; [Item] stats
    are the [ITEM_MOD_*] codes of [ItemSparse.StatModifier_bonusStat_N] and
    enchant effects. *)

type primary = Strength | Agility | Stamina | Intellect | Spirit

let primaries = [ Strength; Agility; Stamina; Intellect; Spirit ]

let primary_name = function
  | Strength -> "Strength"
  | Agility -> "Agility"
  | Stamina -> "Stamina"
  | Intellect -> "Intellect"
  | Spirit -> "Spirit"

(** Item stat codes used by this client. Unknown codes are preserved, never
    dropped. *)
type item =
  | Mana
  | Health
  | Primary of primary
  | Defense_skill
  | Dodge
  | Parry
  | Block
  | Hit_melee
  | Hit_ranged
  | Hit_spell
  | Crit_melee
  | Crit_ranged
  | Crit_spell
  | Hit
  | Crit
  | Haste
  | Attack_power
  | Ranged_attack_power
  | Spell_healing
  | Spell_damage
  | Mana_regeneration
  | Spell_power
  | Health_regeneration
  | Spell_penetration
  | Block_value
  | Resistance of School.t
      (** Codes 51 to 56: fire, frost, holy, shadow, nature, arcane. *)
  | Armor_bonus  (** Code 50: armor added on top of the item's base armor. *)
  | Other of int

let item_of_client = function
  | 0 -> Mana
  | 1 -> Health
  | 3 -> Primary Agility
  | 4 -> Primary Strength
  | 5 -> Primary Intellect
  | 6 -> Primary Spirit
  | 7 -> Primary Stamina
  | 12 -> Defense_skill
  | 13 -> Dodge
  | 14 -> Parry
  | 15 -> Block
  | 16 -> Hit_melee
  | 17 -> Hit_ranged
  | 18 -> Hit_spell
  | 19 -> Crit_melee
  | 20 -> Crit_ranged
  | 21 -> Crit_spell
  | 31 -> Hit
  | 32 -> Crit
  | 36 -> Haste
  | 38 -> Attack_power
  | 39 -> Ranged_attack_power
  | 41 -> Spell_healing
  | 42 -> Spell_damage
  | 43 -> Mana_regeneration
  | 45 -> Spell_power
  | 46 -> Health_regeneration
  | 47 -> Spell_penetration
  | 48 -> Block_value
  | 50 -> Armor_bonus
  | 51 -> Resistance School.Fire
  | 52 -> Resistance School.Frost
  | 53 -> Resistance School.Holy
  | 54 -> Resistance School.Shadow
  | 55 -> Resistance School.Nature
  | 56 -> Resistance School.Arcane
  | n -> Other n
(* Codes follow the client's ITEM_MOD enum. Thunderfury (19019) carries 3, 7, 51 and 55:
   Agility, Stamina, fire and nature resistance, as its tooltip shows. *)

(** Stable lower-camel names for item stats, shared by the JavaScript API and
    presets: ["strength"], ["hitRating"], ["fireResistance"], ["bonusArmor"].
    [Other n] is ["stat<n>"]. *)
let key = function
  | Mana -> "mana"
  | Health -> "health"
  | Primary Strength -> "strength"
  | Primary Agility -> "agility"
  | Primary Stamina -> "stamina"
  | Primary Intellect -> "intellect"
  | Primary Spirit -> "spirit"
  | Defense_skill -> "defenseRating"
  | Dodge -> "dodgeRating"
  | Parry -> "parryRating"
  | Block -> "blockRating"
  | Hit_melee -> "meleeHitRating"
  | Hit_ranged -> "rangedHitRating"
  | Hit_spell -> "spellHitRating"
  | Crit_melee -> "meleeCritRating"
  | Crit_ranged -> "rangedCritRating"
  | Crit_spell -> "spellCritRating"
  | Hit -> "hitRating"
  | Crit -> "critRating"
  | Haste -> "hasteRating"
  | Attack_power -> "attackPower"
  | Ranged_attack_power -> "rangedAttackPower"
  | Spell_healing -> "healing"
  | Spell_damage -> "spellDamage"
  | Mana_regeneration -> "mp5"
  | Spell_power -> "spellPower"
  | Health_regeneration -> "hp5"
  | Spell_penetration -> "spellPenetration"
  | Block_value -> "blockValue"
  | Resistance School.Physical -> "armorResistance"
  | Resistance School.Holy -> "holyResistance"
  | Resistance School.Fire -> "fireResistance"
  | Resistance School.Nature -> "natureResistance"
  | Resistance School.Frost -> "frostResistance"
  | Resistance School.Shadow -> "shadowResistance"
  | Resistance School.Arcane -> "arcaneResistance"
  | Armor_bonus -> "bonusArmor"
  | Other n -> "stat" ^ string_of_int n

let known_items =
  [
    Mana;
    Health;
    Primary Strength;
    Primary Agility;
    Primary Stamina;
    Primary Intellect;
    Primary Spirit;
    Defense_skill;
    Dodge;
    Parry;
    Block;
    Hit_melee;
    Hit_ranged;
    Hit_spell;
    Crit_melee;
    Crit_ranged;
    Crit_spell;
    Hit;
    Crit;
    Haste;
    Attack_power;
    Ranged_attack_power;
    Spell_healing;
    Spell_damage;
    Mana_regeneration;
    Spell_power;
    Health_regeneration;
    Spell_penetration;
    Block_value;
    Resistance School.Holy;
    Resistance School.Fire;
    Resistance School.Nature;
    Resistance School.Frost;
    Resistance School.Shadow;
    Resistance School.Arcane;
    Armor_bonus;
  ]

(** The stat a {!key} names. *)
let of_key k = List.find_opt (fun s -> String.equal (key s) k) known_items
