# Turns the collected profile sheets into test/fixtures/profiles/sheets.tsv: per character the
# class, race, level, talents, gear totals in everforge's stat names, and the API's effective
# numbers. Gear comes from the server's own item stats; enchants, set bonuses and static equip
# effects are read from their texts. A character with any text this does not understand is
# marked uncertain rather than guessed.
import json, re
MAP = {'STRENGTH':'str','AGILITY':'agi','STAMINA':'sta','INTELLECT':'int','SPIRIT':'spi','SPELL_POWER':'sp',
       'ATTACK_POWER':'ap','SPELL_DAMAGE_DONE':'spdmg','SPELL_HEALING_DONE':'heal','HIT_RATING':'hit',
       'CRIT_RATING':'crit','DEFENSE_SKILL_RATING':'def','EXTRA_ARMOR':'armor_bonus','MANA_REGENERATION':'mp5',
       'BLOCK_VALUE':'block_value','DODGE_RATING':'dodge','PARRY_RATING':'parry','BLOCK_RATING':'block',
       'FIRE_RESISTANCE':'res_fire','FROST_RESISTANCE':'res_frost','NATURE_RESISTANCE':'res_nature',
       'SHADOW_RESISTANCE':'res_shadow','ARCANE_RESISTANCE':'res_arcane','HOLY_RESISTANCE':'res_holy',
       'SPELL_PENETRATION':None,'HEALTH_REGEN':None,'EXPERTISE_RATING':None}
NAMES = [(r'Stamina','sta'),(r'Agility','agi'),(r'Strength','str'),(r'Intellect','int'),(r'Spirit','spi'),
         (r'Armor','armor_bonus'),(r'Spell Power','sp'),(r'Healing and Spell Damage','sp'),(r'Spell Damage','spdmg'),
         (r'Healing','heal'),(r'Attack Power','ap'),(r'Defense','def'),(r'Health','health'),(r'Mana','mana'),
         (r'Fire Resistance','res_fire'),(r'Frost Resistance','res_frost'),(r'Nature Resistance','res_nature'),
         (r'Shadow Resistance','res_shadow'),(r'Arcane Resistance','res_arcane'),(r'Dodge','dodge')]
def add(t,k,v): t[k]=t.get(k,0)+v
def parse_bonus(text, t):
    """'Stamina +2 and Armor +16', '+5 Agility', 'All Stats +3', '+8 All Resistances'. True if understood."""
    s = re.sub(r'^(Enchanted|Set|Equip): ?','',text or '').strip().rstrip('.')
    s = s.replace('Healing and Spell Damage', 'Spell Power').replace('Healing Spells', 'Healing').replace('Damage Spells', 'Spell Damage')
    if not s: return True
    ok = False
    for part in re.split(r' and |, ', s):
        part = part.strip()
        m = re.fullmatch(r'\+?(\d+) (.+)|(.+) \+(\d+)', part)
        if not m: return False
        v = int(m.group(1) or m.group(4)); name = (m.group(2) or m.group(3)).strip()
        if name in ('All Stats','to All Stats','All Attributes'):
            for k in ('str','agi','sta','int','spi'): add(t,k,v)
        elif name in ('All Resistances','to All Resistances'):
            for k in ('res_fire','res_frost','res_nature','res_shadow','res_arcane'): add(t,k,v)
        else:
            k = next((k for n,k in NAMES if name == n), None)
            if k is None: return False
            add(t,k,v)
        ok = True
    return ok
STATIC = [
  (r'Improves your chance to get a critical strike by (\d+(?:\.\d+)?)%','critpct'),
  (r'Improves your chance to get a Critical Strike with Melee and Ranged attacks by (\d+(?:\.\d+)?)%','critpct_melee'),
  (r'Improves your chance to hit by (\d+(?:\.\d+)?)%','hitpct'),
  (r'Improves your chance to get a Critical Strike with Spells by (\d+(?:\.\d+)?)%','critpct_spell'),
  (r'Improves your chance to get a critical strike with spells by (\d+(?:\.\d+)?)%','critpct_spell'),
  (r'Improves your chance to hit with spells by (\d+(?:\.\d+)?)%','hitpct_spell'),
  (r'Increases damage and healing done by magical spells and effects by up to (\d+)','sp'),
  (r'Increases healing done by spells and effects by up to (\d+)','heal'),
  (r'Restores (\d+) mana per 5 sec','mp5'),
  (r'Restores (\d+) health per 5 sec',None),
  (r'\+(\d+) Attack Power\.?$','ap'),
  (r'Increases your chance to dodge an attack by (\d+(?:\.\d+)?)%','dodgepct'),
  (r'Increases your chance to parry an attack by (\d+(?:\.\d+)?)%','parrypct'),
  (r'Increases your chance to block attacks with a shield by (\d+(?:\.\d+)?)%','blockpct'),
  (r'Increased Defense \+(\d+)','def'),
  (r'Increases the block value of your shield by (\d+)','block_value'),
]
def parse_static(text, t):
    """Equip/set texts with a fixed bonus. True: applied; None: not a static stat (a proc, a use
    effect, a conditional) and safe to ignore; False: looks static but unknown."""
    s = re.sub(r'^(Set|Equip): ?','',text or '').strip()
    # Effects that depend on where the character stands (tripled in Forests, doubled in Cities)
    # follow the logout spot: unknowable here.
    if re.search(r'(?i)tripled|doubled|twice as|in (cavernous|underground|haunted|forest|grassland|strongholds|cities|volcanic|snowy|wasteland|aquatic)', s):
        return False
    for pat,k in STATIC:
        m = re.search(pat, s)
        if m:
            if k: add(t,k,float(m.group(1)))
            return True
    if parse_bonus(text, t): return True
    if re.search(r'(?i)chance|when struck|when your|every time|sometimes|causes|cooking|fishing|number of charges|increases the damage of|increases the healing of|damage done by|Use:|Chance on hit|mount speed|stealth|Increases (your )?(movement|run)|tripled|in Forest|against|vs\.|Undead|Demon|Beast|Humanoid|Dragonkin|Elemental|Giant|mana cost|threat|duration|reduces|Reduces|cooldown|while|whenever|shapeshift|Shadow damage|Fire damage|Frost damage|Nature damage|Arcane damage|Holy damage|Reflect|immune|resist|skill|Skill', s):
        return None
    return False
out = []
for l in open('.cache/profiles/sheets.jsonl'):
    r = json.loads(l); st = r['stats']; t = {}; unsure = []
    armor = 0; shield = False
    seen_set = set()  # every piece lists its set's bonuses: count each once
    for it in r['items']:
        if it['slot'] in ('SHIRT','TABARD'): continue
        armor += it.get('armor') or 0
        if it.get('class') == 4 and it.get('subclass') == 6: shield = True
        for typ, v, equip, neg, disp in it['stats']:
            if neg or typ is None or v is None: continue
            k = MAP.get(typ, 'unknown')
            if k == 'unknown':
                if typ.startswith('BONUS_STAT_'): continue
                unsure.append(typ); continue
            if k: add(t, k, v)
        for _, text, slot in it['enchants']:
            # Armor from an enchant is base armor on the server (a percent armor talent scales it).
            m = re.search(r'Armor \+(\d+)|\+(\d+) Armor', text or '')
            if m:
                armor += int(m.group(1) or m.group(2))
                text = re.sub(r'(?: and )?Armor \+\d+|(?: and )?\+\d+ Armor', '', text or '')
            if not parse_bonus(text, t) and not re.search(r'Sharpened|Weighted|Spellstone|Firestone|Spike|Spurs|Insight|Recovery|Lesser Flame|Crusader|Fiery|Speed|Revelation|Scope|Lifestealing|Icy|Demonslaying|Unholy|Poison|Frost|Fire|Mongoose|Weapon|Oil|Stone|Totem|Imbue|Proc|Windfury|Rockbiter|Flametongue|Frostbrand', text or ''):
                unsure.append('enchant:' + (text or ''))
        for text, active in it['set']:
            if not active or text in seen_set: continue
            seen_set.add(text)
            if parse_static(text, t) is False: unsure.append('set:' + (text or ''))
        for text in it['spells']:
            if (text or '').startswith('Equip:') and parse_static(text, t) is False: unsure.append('equip:' + text)
    def e(k): v = st.get(k); return v.get('effective') if isinstance(v, dict) else v
    expect = {'str': e('strength'), 'agi': e('agility'), 'sta': e('stamina'), 'int': e('intellect'), 'spi': e('spirit'),
              'health': st.get('health'), 'mana': st.get('power') if st.get('power_type',{}).get('id') == 0 else None,
              'armor': e('armor'), 'ap': st.get('attack_power'), 'rap': st.get('ranged_attack_power'),
              'melee_crit': (st.get('melee_crit') or {}).get('value'), 'spell_crit': (st.get('spell_crit') or {}).get('value'),
              'dodge': (st.get('dodge') or {}).get('value'), 'parry': (st.get('parry') or {}).get('value'),
              'block': (st.get('block') or {}).get('value'), 'defense': e('defense'),
              'spell_power': st.get('spell_power'), 'healing': st.get('spell_healing')}
    worn = [f"{it.get('class')}/{it.get('subclass')}" for it in r['items'] if it['slot'] not in ('SHIRT','TABARD') and it.get('class') is not None]
    out.append({'worn': worn, 'class': r['class'], 'race': r['race'], 'level': r['level'], 'talents': r['talents'],
                'gear': t, 'item_armor': armor, 'shield': shield, 'unsure': unsure, 'expect': expect})
with open('test/fixtures/profiles/sheets.jsonl', 'w') as f:
    for o in out: f.write(json.dumps(o, separators=(',', ':')) + '\n')
import collections
u = collections.Counter(x for o in out for x in o['unsure'])
print(len(out), 'sheets;', sum(1 for o in out if not o['unsure']), 'certain'); print(u.most_common(30))
def kv(d): return ';'.join(f'{k}={v}' for k, v in d.items() if v is not None)
with open('test/fixtures/profiles/sheets.tsv', 'w') as f:
    f.write('class\trace\tlevel\tcertain\titem_armor\tshield\ttalents\tgear\texpect\tworn\n')
    for o in out:
        f.write('\t'.join([str(o['class']), str(o['race']), str(o['level']), '0' if o['unsure'] else '1',
            str(o['item_armor']), '1' if o['shield'] else '0',
            ';'.join(f'{d}:{k}' for d, k in o['talents']), kv(o['gear']), kv(o['expect']), ';'.join(o['worn'])]) + '\n')
