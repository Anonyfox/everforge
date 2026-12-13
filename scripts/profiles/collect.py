import sys, json, os
sys.path.insert(0, __import__('os').path.dirname(__file__))
import bn
from concurrent.futures import ThreadPoolExecutor
out='.cache/profiles/stats2.jsonl'
seen=set()
if os.path.exists(out):
    for l in open(out): seen.add(json.loads(l)['key'])
todo={}
for g,_ in json.load(open('.cache/profiles/guilds.json')):
    r=bn.get(f'/data/wow/guild/{g}/roster')
    for m in (r or {}).get('members',[]):
        c=m['character']; k=c['key']['href'].split('/character/')[1].split('?')[0]
        if c['level']>=10 and k not in seen: todo[k]=(c['level'],c['playable_race']['id'],c['playable_class']['id'])
print('todo',len(todo),file=sys.stderr,flush=True)
def one(item):
    k,(lvl,race,cls)=item
    try: s=bn.get(f'/profile/wow/character/{k}/statistics')
    except Exception: return None
    if not s or 'strength' not in s: return None
    return {'key':k,'level':lvl,'race':race,'class':cls,
            'base':[s[a]['base'] for a in ('strength','agility','stamina','intellect','spirit')]}
n=0
with ThreadPoolExecutor(4) as ex, open(out,'a') as f:
    for r in ex.map(one, todo.items()):
        n+=1
        if r: f.write(json.dumps(r)+'\n')
        if n%1000==0: print(n,file=sys.stderr,flush=True); f.flush()
print('done',file=sys.stderr)
