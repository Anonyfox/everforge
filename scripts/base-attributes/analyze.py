import json, collections, statistics as st
f=json.load(open('.cache/profiles/fit.json')); K={tuple(map(int,k.split(','))):v for k,v in f['K'].items()}
O={int(k):v for k,v in f['O'].items()}; cells={tuple(map(int,k.split(','))):v for k,v in f['cells'].items()}
# 1. the off cells: do they match a neighbouring level?
off=[(k,v) for k,v in cells.items() if [v[s]-K[(k[1],k[2])][s]-O[k[0]][s] for s in range(5)]!=[0]*5]
near=0
for (r,c,L),v in off:
    if any((c,L+d) in K and [v[s]-K[(c,L+d)][s]-O[r][s] for s in range(5)]==[0]*5 for d in (-3,-2,-1,1,2,3)): near+=1
print(f'off cells {len(off)}, matching a level within 3: {near}')
# 2. Classic class rows from the mangos table: T - O for races without baked racials.
T={}
for l in open('.cache/profiles/mangos-base-attributes.tsv').read().strip().split('\n')[1:]:
    c=l.split('\t'); T[(int(c[0]),int(c[1]),int(c[2]))]=[int(x) for x in c[3:8]]
KC=collections.defaultdict(list)
for (r,c,L),v in T.items():
    if r in O and not (r==3 and c==7):
        x=[v[s]-O[r][s] for s in range(5)]
        if r==1: x[4]=None
        if r==7: x[3]=None
        KC[(c,L)].append(x)
KCm={k:[st.median([x[s] for x in vs if x[s] is not None]) for s in range(5)] for k,vs in KC.items()}
names={1:'Warrior',2:'Paladin',3:'Hunter',4:'Rogue',5:'Priest',7:'Shaman',8:'Mage',9:'Warlock',11:'Druid'}
for c in sorted(names):
    Ls=sorted(L for (cc,L) in K if cc==c)
    d={L:[K[(c,L)][s]-KCm[(c,L)][s] for s in range(5)] for L in Ls if (c,L) in KCm}
    nz={L:v for L,v in d.items() if any(v)}
    print(f'{names[c]:8} levels seen {len(Ls)} ({Ls[0]}-{Ls[-1]}), missing {sorted(set(range(10,61))-set(Ls))}; differs from Classic at {len(nz)} levels', dict(list(nz.items())[:6]), '...', dict(list(nz.items())[-2:]))
print()
for c in (3,7):
    d60=[K[(c,60)][s]-KCm[(c,60)][s] for s in range(5)]
    print(names[c], 'delta at 60', d60)
    miss=0
    for L in range(10,61):
        d=[K[(c,L)][s]-KCm[(c,L)][s] for s in range(5)]
        # hypotheses for the delta at level L
        lin=[round(x*(L-1)/59) for x in d60]
        if d!=lin: miss+=1
    print('  linear-from-level-1 misses', miss)
    print('  ', ' '.join(f"{L}:{''.join('%+d'%x for x in [K[(c,L)][s]-KCm[(c,L)][s] for s in range(5)])}" for L in range(10,61)))
    print('  Forever K', ' '.join(f"{L}:{K[(c,L)]}" for L in (10,20,30,40,50,60)), ' Classic K', ' '.join(f"{L}:{KCm[(c,L)]}" for L in (1,10,60)))
import math
print()
for c in (3,7):
    for name,fn in (('round',round),('floor',math.floor),('ceil',math.ceil),('trunc',int)):
        hits=tot=0
        for L in range(10,61):
            for s in range(5):
                k1=KCm[(c,1)][s]; kc=KCm[(c,L)][s]; c60=KCm[(c,60)][s]; f60=K[(c,60)][s]
                if c60==k1: pred=kc
                else: pred=k1+fn((kc-k1)*(f60-k1)/(c60-k1)+1e-9)
                tot+=1; hits+= pred==K[(c,L)][s]
        print(names[c], name, f'{hits}/{tot}')
