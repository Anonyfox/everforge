# Character sheets of real Forever characters for the rung 6.4 exam and fits: the full statistics,
# the equipped items with their stats, enchants and set bonuses as the server shows them, and the
# active talents. Names are dropped. Reads the characters collected by collect2.py.
import sys, os, json, random
sys.path.insert(0, os.path.dirname(__file__))
import bn
from concurrent.futures import ThreadPoolExecutor
rows = [json.loads(l) for l in open('.cache/profiles/stats2.jsonl')]
random.seed(64); sample = random.sample(rows, min(3000, len(rows)))
def items(eq):
    out = []
    for it in (eq or {}).get('equipped_items', []):
        out.append({
            'slot': it['slot']['type'], 'id': it['item']['id'],
            'class': it.get('item_class', {}).get('id'), 'subclass': it.get('item_subclass', {}).get('id'),
            'inv': it.get('inventory_type', {}).get('type'),
            'armor': (it.get('armor') or {}).get('value'),
            'stats': [[(s.get('type') or {}).get('type'), s.get('value'), bool(s.get('is_equip_bonus')), bool(s.get('is_negated')), (s.get('display') or {}).get('display_string')] for s in it.get('stats', [])],
            'spells': [s.get('description') for s in it.get('spells', [])],
            'enchants': [[e.get('enchantment_id'), e.get('display_string'), (e.get('enchantment_slot') or {}).get('type')] for e in it.get('enchantments', [])],
            'set': [[x.get('display_string'), bool(x.get('is_active'))] for x in ((it.get('set') or {}).get('effects') or [])],
            'weapon': {k: it['weapon'][k] for k in ('damage', 'attack_speed') if k in it['weapon']} if it.get('weapon') else None,
        })
    return out
def one(r):
    k = r['key']
    try:
        p = bn.get(f'/profile/wow/character/{k}')
        s = bn.get(f'/profile/wow/character/{k}/statistics')
        e = bn.get(f'/profile/wow/character/{k}/equipment')
        t = bn.get(f'/profile/wow/character/{k}/specializations')
    except Exception:
        return None
    if not (p and s and e): return None
    groups = (t or {}).get('specialization_groups') or []
    active = next((g for g in groups if g.get('is_active')), groups[0] if groups else None)
    talents = [[x['talent']['id'], x['talent_rank']] for sp in (active or {}).get('specializations', []) for x in sp.get('talents', [])]
    s = {a: b for a, b in s.items() if a not in ('_links', 'character')}
    try: its = items(e)
    except Exception: return None
    return {'class': p['character_class']['id'], 'race': p['race']['id'], 'level': p['level'],
            'gender': (p.get('gender') or {}).get('type'), 'stats': s, 'items': its, 'talents': talents}
with ThreadPoolExecutor(4) as ex, open('.cache/profiles/sheets.jsonl', 'w') as f:
    for x in ex.map(one, sample):
        if x: f.write(json.dumps(x) + '\n')
