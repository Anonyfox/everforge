import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import json, collections
E='.cache/profiles/'
rows=[json.loads(l) for l in open(E+'sheets.jsonl')]
R={}
for l in open(E+'sheet_rules.tsv'):
    c,L,hp,mp,aps,apa,rapa,apc,apd,ipc=l.rstrip('\n').split('\t')
    R[(int(c),int(L))]=dict(hp=int(hp),mp=int(mp),aps=float(aps),apa=float(apa),rapa=float(rapa),apc=float(apc),apd=float(apd),ipc=float(ipc) if ipc else None)
TA=collections.defaultdict(list)
for l in open(E+'talent_auras.tsv'):
    d,c,aura,m0,m1,vals,equip,flags=l.rstrip('\n').split('\t')
    if int(flags)!=0: continue   # active spells and form-only talents are not standing bonuses
    TA[int(d)].append((int(aura),int(m0),int(m1),[float(v) for v in vals.split(',')]))
def talent_sum(r, aura, pred=lambda m0,m1: True):
    t=0.0
    for d,rank in r['talents']:
        for a,m0,m1,vals in TA.get(d,[]):
            if a==aura and pred(m0,m1) and rank>=1: t+=vals[min(rank,len(vals))-1]
    return t
def eff(r,k): v=r['stats'].get(k); return v['effective'] if isinstance(v,dict) and 'effective' in v else v
def gear(r, kind):
    return sum(st[1] or 0 for it in r['items'] for st in it['stats'] if st[0]==kind and not st[3])
import re
def text_ap(r):
    t=0
    for it in r['items']:
        for e in it['enchants']:
            m=re.search(r'Attack Power \+(\d+)|\+(\d+) Attack Power', e[1] or '')
            if m and 'Ranged' not in (e[1] or ''): t+=int(m.group(1) or m.group(2))
        for s,act in it['set']:
            m=re.match(r'Set: \+(\d+) Attack Power\.', s or '')
            if act and m: t+=int(m.group(1))
        for sp in it['spells']:
            m=re.match(r'Equip: \+(\d+) Attack Power\.', sp or '')
            if m: t+=int(m.group(1))
    return t
