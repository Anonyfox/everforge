# Talent builds of real Forever characters for the rung 6 exam: class, level and per talent the
# client TraitDefinition ID and rank, from the Profile API's specializations endpoint. No names
# are kept. Reads the characters collected by collect2.py.
import sys, os, json, random
sys.path.insert(0, os.path.dirname(__file__))
import bn
from concurrent.futures import ThreadPoolExecutor
rows = [json.loads(l) for l in open('.cache/profiles/stats2.jsonl')]
random.seed(6); sample = random.sample(rows, min(2000, len(rows)))
def one(r):
    try: s = bn.get(f"/profile/wow/character/{r['key']}/specializations")
    except Exception: return None
    if not s: return None
    try: p = bn.get(f"/profile/wow/character/{r['key']}")
    except Exception: return None
    if not p: return None
    groups = s.get('specialization_groups') or []
    active = next((g for g in groups if g.get('is_active')), groups[0] if groups else None)
    if not active: return None
    talents = [[t['talent']['id'], t['talent_rank']] for sp in active.get('specializations', []) for t in sp.get('talents', [])]
    spent = [sp.get('spent_points', 0) for sp in active.get('specializations', [])]
    # The level from the same moment as the talents (a guild roster's level can be stale).
    return {'class': r['class'], 'race': r['race'], 'level': p['level'], 'spent': spent, 'talents': talents}
with ThreadPoolExecutor(4) as ex, open('.cache/profiles/talents.jsonl', 'w') as f:
    for x in ex.map(one, sample):
        if x: f.write(json.dumps(x) + '\n')
