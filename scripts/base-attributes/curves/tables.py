import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# Builds the per-level sheet curves from Forever profiles: dodge per Agility and spell crit per
# Intellect per class and level (10-60, clean: no trained skill involved), melee crit per Agility
# as dodge per Agility times the class's ratio read at 60, and one base per class for each.
import collections, json, sys
from curves import data, obs
import curves2
def table(kind, c):
    best=None
    for bi in range(0,400):
        b=bi/100; t,tab=curves2.consensus(c,b) if curves2.kind==kind else (None,None)
        if best is None or t>best[0]: best=(t,b,tab)
    return best
out={}
for kind in ('dodge','spell','crit'):
    curves2.kind=kind
    for c in [1,2,3,4,5,7,8,9,11]:
        t,b,tab=table(kind,c); out[(kind,c)]=(b,tab)
json.dump({f'{k}|{c}':[b,{L:v for L,v in tab.items()}] for (k,c),(b,tab) in out.items()}, open('.cache/profiles/tables.json','w'))
for c in [1,2,3,4,5,7,8,9,11]:
    bd,td=out[('dodge',c)]; bc,tc=out[('crit',c)]; bs,ts=out[('spell',c)]
    d60=td.get(60); c60=tc.get(60); s60=ts.get(60)
    print(c,'dodge base',bd,'x60',d60,'| crit base',bc,'x60',c60,'ratio', round(c60[0]/d60[0],3) if d60 and c60 else None,'| spell base',bs,'x60',s60)
