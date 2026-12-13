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
         (r'Healing','heal'),(r'Attack Power','ap'),(r'Defense','def'),(r'Health','health'),(r'HP','health'),(r'Mana','mana'),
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
  (r'^Increases spell damage and healing by up to (\d+)','sp'),
  (r'^Increases healing done by up to (\d+) and damage done by up to (\d+) for all magical spells','heal_dmg'),
  (r'Increases damage done by (Shadow|Frost|Fire|Arcane|Holy|Nature) spells and effects by up to (\d+)','school'),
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
            if k == 'school': add(t, 'spdmg_' + m.group(1).lower(), float(m.group(2)))
            elif k == 'heal_dmg': add(t, 'heal', float(m.group(1))); add(t, 'spdmg', float(m.group(2)))
            elif k: add(t,k,float(m.group(1)))
            return True
    if parse_bonus(text, t): return True
    if re.search(r'(?i)chance|when struck|when your|every time|sometimes|causes|cooking|fishing|number of charges|increases the damage of|increases the healing of|damage done by|Use:|Chance on hit|mount speed|stealth|Increases (your )?(movement|run)|tripled|in Forest|against|vs\.|Undead|Demon|Beast|Humanoid|Dragonkin|Elemental|Giant|mana cost|threat|duration|reduces|Reduces|cooldown|while|whenever|shapeshift|Shadow damage|Fire damage|Frost damage|Nature damage|Arcane damage|Holy damage|Reflect|immune|resist|skill|Skill', s):
        return None
    return False
# {Client data} Equip spells and set bonuses come from the client's own tables (with the hotfix
# cache), not from texts: the API leaves some out (caster weapons' hidden spell power).
import gzip, csv as _csv
D = 'inputs/wowf-1.60.1.71346/'
def table(name, key='ID'):
    rows = {}
    with gzip.open(D + name + '.csv.gz', 'rt') as f:
        for r in _csv.DictReader(f): rows[r[key]] = r
    try:
        with gzip.open(D + 'hotfixes/' + name + '.csv.gz', 'rt') as f:
            for r in _csv.DictReader(f):
                if r.get('HotfixStatus') == '1': rows[r[key]] = r
                elif r[key] in rows: del rows[r[key]]
    except FileNotFoundError: pass
    return rows
ITEM_FX = {}
effects = table('ItemEffect')
for r in table('ItemXItemEffect').values():
    e = effects.get(r['ItemEffectID'])
    if e and e['TriggerType'] == '1': ITEM_FX.setdefault(int(r['ItemID']), []).append(int(e['SpellID']))
ITEM_SET = {int(k): int(r['ItemSet']) for k, r in table('ItemSparse').items() if r.get('ItemSet') not in (None, '', '0')}
# Caster weapons' hidden spell power (ItemSparse Flags_4; lib/rules/item_scaling.ml caster_spell_power).
SPARSE = table('ItemSparse')
RPP = table('RandPropPoints')
def caster_sp(iid):
    r = SPARSE.get(str(iid))
    if not r: return None
    f = int(r.get('Flags_4') or 0); q = int(r['OverallQualityID']); p = RPP.get(r['ItemLevel'])
    if not p: return None
    b = float(p['Epic_0' if q >= 4 else 'Superior_0' if q == 3 else 'Good_0'])
    if f & 0x400: return (int(1.25 * b), int(3.75 * b))
    if f & 0x200: return (2 * b, 2 * b)
    return None
SET_SPELLS = {}
for r in table('ItemSetSpell').values():
    # One row per ChrSpecID: the same bonus may repeat, and counts once.
    x = (int(r['Threshold']), int(r['SpellID'])); l = SET_SPELLS.setdefault(int(r['ItemSetID']), [])
    if x not in l: l.append(x)
# Spells that need a ranged weapon (SpellEquippedItems: class 2, only ranged subclasses).
RANGED_MASK = (1 << 2) | (1 << 3) | (1 << 16) | (1 << 18) | (1 << 19)
RANGED_ONLY = {int(r['SpellID']) for r in table('SpellEquippedItems').values()
               if r['EquippedItemClass'] == '2' and int(r['EquippedItemSubclass']) != 0
               and int(r['EquippedItemSubclass']) & ~RANGED_MASK == 0}
SPELL_FX = {}
for r in table('SpellEffect').values():
    if r['Effect'] in ('6', '35'): SPELL_FX.setdefault(int(r['SpellID']), []).append((int(r['EffectAura']), float(r['EffectBasePointsF']), int(r['EffectMiscValue_0']), int(r['EffectMiscValue_1'])))
STATS5 = ['str', 'agi', 'sta', 'int', 'spi']
SCHOOLS = {2: 'holy', 4: 'fire', 8: 'nature', 16: 'frost', 32: 'shadow', 64: 'arcane'}
RES = {2: 'res_holy', 4: 'res_fire', 8: 'res_nature', 16: 'res_frost', 32: 'res_shadow', 64: 'res_arcane'}
IGNORED_AURAS = {4, 42, 10, 107, 108, 23, 226, 44, 112, 79, 216}  # dummies, procs, threat, modifiers, conditional damage
def apply_spell(sid, t):
    """An equip or set spell's standing stats. False: a stat-like aura this does not map."""
    ok = True
    for aura, v, m0, m1 in SPELL_FX.get(sid, []):
        if aura == 29: [add(t, STATS5[i], v) for i in (range(5) if m0 == -1 else [m0] if 0 <= m0 <= 4 else [])]
        elif aura == 13:
            if m0 & 126 == 126: add(t, 'spdmg', v)
            else: [add(t, 'spdmg_' + n, v) for b, n in SCHOOLS.items() if m0 & b]
        elif aura == 135: add(t, 'heal', v)
        elif aura == 99: add(t, 'ap_melee', v)
        elif aura == 124: add(t, 'rap', v)
        elif aura == 52: add(t, 'critpct_ranged' if sid in RANGED_ONLY else 'critpct_melee', v)
        elif aura in (57, 71): add(t, 'critpct_spell', v)
        elif aura == 54: add(t, 'hitpct_ranged' if sid in RANGED_ONLY else 'hitpct', v)
        elif aura == 55: add(t, 'hitpct_spell', v)
        elif aura == 85 and m0 == 0: add(t, 'mp5', v)
        elif aura == 49: add(t, 'dodgepct', v)
        elif aura == 47: add(t, 'parrypct', v)
        elif aura == 51: add(t, 'blockpct', v)
        elif aura == 30 and m0 == 95: add(t, 'def', v)
        elif aura == 22:
            if m0 & 1: add(t, 'armor_bonus', v)
            [add(t, n, v) for b, n in RES.items() if m0 & b]
        elif aura == 158: add(t, 'block_value', v)
        elif aura == 34: add(t, 'health', v)
        elif aura == 35 and m0 == 0: add(t, 'mana', v)
        elif aura in IGNORED_AURAS: pass
        elif aura in (132, 133, 137, 80, 166, 167, 178, 290, 189, 123): ok = False
    return ok

out = []
for l in open('.cache/profiles/sheets.jsonl'):
    r = json.loads(l); st = r['stats']; t = {}; unsure = []
    armor = 0; shield = False
    set_count = {}
    for it in r['items']:
        if it['slot'] in ('SHIRT','TABARD'): continue
        armor += it.get('armor') or 0
        if it.get('class') == 4 and it.get('subclass') == 6: shield = True
        for typ, v, equip, neg, disp in it['stats']:
            if neg or typ is None or v is None: continue
            k = MAP.get(typ, 'unknown')
            if k == 'unknown':
                m = re.fullmatch(r'BONUS_STAT_(SHADOW|FROST|FIRE|ARCANE|HOLY|NATURE)_DAMAGE_DONE', typ)
                if m: add(t, 'spdmg_' + m.group(1).lower(), v); continue
                if typ.startswith('BONUS_STAT_'): continue
                unsure.append(typ); continue
            if k: add(t, k, v)
        for _, text, slot in it['enchants']:
            # Armor from an enchant is base armor on the server (a percent armor talent scales it).
            m = re.search(r'Armor \+(\d+)|\+(\d+) Armor', text or '')
            if m:
                armor += int(m.group(1) or m.group(2))
                text = re.sub(r'(?: and )?Armor \+\d+|(?: and )?\+\d+ Armor', '', text or '')
            if not parse_bonus(text, t) and not re.search(r'Haste|Absorption|slaying|Skinning|Herbalism|Mining|Fishing|Sharpened|Weighted|Spellstone|Firestone|Spike|Spurs|Insight|Recovery|Lesser Flame|Crusader|Fiery|Speed|Revelation|Scope|Lifestealing|Icy|Demonslaying|Unholy|Poison|Frost|Fire|Mongoose|Weapon|Oil|Stone|Totem|Imbue|Proc|Windfury|Rockbiter|Flametongue|Frostbrand', text or ''):
                unsure.append('enchant:' + (text or ''))
        c = caster_sp(it['id'])
        if c: add(t, 'spdmg', c[0]); add(t, 'heal', c[1])
        for sid in ITEM_FX.get(it['id'], []):
            if not apply_spell(sid, t): unsure.append(f'equip-spell:{sid}')
        if it['id'] in ITEM_SET:
            set_count[ITEM_SET[it['id']]] = set_count.get(ITEM_SET[it['id']], 0) + 1
        for text in it['spells']:
            # Effects that depend on where the character stands follow the logout spot.
            # (A proc's or a creature type's bonus does not reach the sheet.)
            if ((text or '').startswith('Equip:') and re.search(r'(?i)\bareas?\b|in or on water|strongholds and cities', text)
                    and not re.search(r'(?i)chance|sometimes|against', text)):
                unsure.append('area:' + text)
    # A set spell applies once, even when two sets grant it.
    set_spells = {sid for sid_set, n in set_count.items() for threshold, sid in SET_SPELLS.get(sid_set, []) if n >= threshold}
    for sid in sorted(set_spells):
        if not apply_spell(sid, t): unsure.append(f'set-spell:{sid}')
    def e(k): v = st.get(k); return v.get('effective') if isinstance(v, dict) else v
    expect = {'str': e('strength'), 'agi': e('agility'), 'sta': e('stamina'), 'int': e('intellect'), 'spi': e('spirit'),
              'health': st.get('health'), 'mana': st.get('power') if st.get('power_type',{}).get('id') == 0 else None,
              'armor': e('armor'), 'ap': st.get('attack_power'), 'rap': st.get('ranged_attack_power'),
              'melee_crit': (st.get('melee_crit') or {}).get('value'), 'spell_crit': (st.get('spell_crit') or {}).get('value'),
              'dodge': (st.get('dodge') or {}).get('value'), 'parry': (st.get('parry') or {}).get('value'),
              'block': (st.get('block') or {}).get('value'), 'defense': e('defense'),
              'defense_base': (st.get('defense') or {}).get('base') if isinstance(st.get('defense'), dict) else None,
              'spell_power': st.get('spell_power'), 'healing': st.get('spell_healing'),
              'melee_hit': (st.get('melee_hit') or {}).get('value'), 'spell_hit': (st.get('spell_hit') or {}).get('value'),
              'mp5_combat': st.get('mana_regen_combat'), 'mp5_rest': st.get('mana_regen'),
              'res_fire': e('fire_resistance'), 'res_frost': e('frost_resistance'), 'res_nature': e('nature_resistance'),
              'res_shadow': e('shadow_resistance'), 'res_arcane': e('arcane_resistance')}
    worn = [f"{it.get('class')}/{it.get('subclass')}" for it in r['items'] if it['slot'] not in ('SHIRT','TABARD') and it.get('class') is not None]
    temp = [str(e[0]) for it in r['items'] for e in it['enchants'] if e[2] == 'TEMPORARY' and e[0]]
    out.append({'temp': temp, 'worn': worn, 'class': r['class'], 'race': r['race'], 'level': r['level'], 'talents': r['talents'],
                'gear': t, 'item_armor': armor, 'shield': shield, 'unsure': unsure, 'expect': expect})
with open('test/fixtures/profiles/sheets.jsonl', 'w') as f:
    for o in out: f.write(json.dumps(o, separators=(',', ':')) + '\n')
import collections
u = collections.Counter(x for o in out for x in o['unsure'])
print(len(out), 'sheets;', sum(1 for o in out if not o['unsure']), 'certain'); print(u.most_common(30))
def kv(d): return ';'.join(f'{k}={v}' for k, v in d.items() if v is not None)
with open('test/fixtures/profiles/sheets.tsv', 'w') as f:
    f.write('class\trace\tlevel\tcertain\titem_armor\tshield\ttalents\tgear\texpect\tworn\ttemp\n')
    for o in out:
        f.write('\t'.join([str(o['class']), str(o['race']), str(o['level']), '0' if o['unsure'] else '1',
            str(o['item_armor']), '1' if o['shield'] else '0',
            ';'.join(f'{d}:{k}' for d, k in o['talents']), kv(o['gear']), kv(o['expect']), ';'.join(o['worn']), ';'.join(o['temp'])]) + '\n')
