# Statistics and active talents of every collected character (no names), for fitting the sheet's
# per-level curves (crit and dodge per Agility, spell crit per Intellect, base avoidance).
import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
import bn
from concurrent.futures import ThreadPoolExecutor
rows = [json.loads(l) for l in open('.cache/profiles/stats2.jsonl')]
def one(r):
    k = r['key']
    try:
        p = bn.get(f'/profile/wow/character/{k}')
        s = bn.get(f'/profile/wow/character/{k}/statistics')
        t = bn.get(f'/profile/wow/character/{k}/specializations')
    except Exception:
        return None
    if not (p and s): return None
    groups = (t or {}).get('specialization_groups') or []
    active = next((g for g in groups if g.get('is_active')), groups[0] if groups else None)
    talents = [[x['talent']['id'], x['talent_rank']] for sp in (active or {}).get('specializations', []) for x in sp.get('talents', [])]
    s = {a: b for a, b in s.items() if a not in ('_links', 'character', 'power_type')}
    return {'class': p['character_class']['id'], 'race': p['race']['id'], 'level': p['level'], 'stats': s, 'talents': talents}
with ThreadPoolExecutor(4) as ex, open('.cache/profiles/stats_talents.jsonl', 'w') as f:
    for x in ex.map(one, rows):
        if x: f.write(json.dumps(x) + '\n')
