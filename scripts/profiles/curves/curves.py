import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# Fits base + attribute/k per class and level for melee crit (Agility), dodge (Agility) and spell
# crit (Intellect) from Forever profiles: per level, the line through the most characters
# (buffed ones fall off it), then one base per class and k per level.
from common import *
import itertools, statistics as stt
E2='.cache/profiles/stats_talents.jsonl'
data=rows+[json.loads(l) for l in open(E2)]
NE_QUICK=1.0  # Night Elf Quickness, +1% dodge (racial passive)
# Human Ruthless (racial passive), +1% to every crit. Left out, the Humans of a level agree with each
# other on a rate that is too high, and where they are the majority they win the vote (Paladin 18,
# Warlock 45).
HUMAN_RUTHLESS=1.0
def human_crit(r): return HUMAN_RUTHLESS if r['race']==1 else 0
def obs(kind, r):
    st=r['stats']; c,L=r['class'],r['level']
    if kind=='crit':
        m=st['melee_crit']; x=eff(r,'agility'); y=m['value']-m['rating_bonus']-talent_sum(r,52)-talent_sum(r,290)-human_crit(r)
    elif kind=='dodge':
        m=st['dodge']; x=eff(r,'agility'); d=st.get('defense')
        if not isinstance(d,dict): return None, None
        dd=(d['effective']-5*L)*0.04
        y=m['value']-m['rating_bonus']-talent_sum(r,49)-dd-(NE_QUICK if r['race']==4 else 0)
    else:
        m=st['spell_crit']; x=eff(r,'intellect'); y=m['value']-m['rating_bonus']-talent_sum(r,57)-talent_sum(r,290)-human_crit(r)
    return x,y
def fit(kind, classes):
    out={}
    for c in classes:
        lines={}
        for L in range(10,61):
            P=[obs(kind,r) for r in data if r['class']==c and r['level']==L]
            P=[(x,y) for x,y in P if x and x>0]
            if len(P)<3: continue
            best=None
            for (x1,y1),(x2,y2) in itertools.combinations(P[:80],2):
                if abs(x1-x2)<8: continue
                s=(y1-y2)/(x1-x2); b=y1-s*x1
                inl=[(x,y) for x,y in P if abs(b+s*x-y)<0.011]
                if best is None or len(inl)>len(best[2]): best=(b,s,inl)
            if best and len(best[2])>=3: lines[L]=best
        bs=[round(v[0],2) for v in lines.values()]
        bc=collections.Counter(bs).most_common(3)
        b=bc[0][0] if bc else 0
        ks={}
        for L,(bb,s,inl) in lines.items():
            if abs(bb-b)<0.02 and s>0: ks[L]=(round(1/s,4),len(inl))
        out[c]=(b,bc,ks)
        print(kind,'class',c,'base',b,bc,'levels',len(ks))
        print('   ', ' '.join(f"{L}:{k}({n})" for L,(k,n) in sorted(ks.items())))
    return out
if __name__=='__main__':
    import sys
    kind=sys.argv[1]
    fit(kind,[1,2,3,4,5,7,8,9,11])
