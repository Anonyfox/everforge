import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# Per class: one base, and per level x = attribute's percent per point, as the mode of
# (value - base) / attribute over the level's characters (unbuffed ones agree to 4 decimals).
from curves import data, obs
import collections, sys
kind=sys.argv[1] if __name__=='__main__' else 'crit'
classes=[int(c) for c in sys.argv[2].split(',')] if __name__=='__main__' and len(sys.argv)>2 else [1,2,3,4,5,7,8,9,11]
def consensus(c, b):
    per=collections.defaultdict(collections.Counter); total=0
    for r in data:
        if r['class']!=c: continue
        x,y=obs(kind,r)
        if x is None or y is None or x<=0: continue
        per[r['level']][round((y-b)/x,4)]+=1
    tab={}
    for L,cnt in per.items():
        # cluster neighbours (±0.0001) around the mode
        best=max(cnt, key=lambda v: cnt[v]+cnt.get(round(v+0.0001,4),0)+cnt.get(round(v-0.0001,4),0))
        n=cnt[best]+cnt.get(round(best+0.0001,4),0)+cnt.get(round(best-0.0001,4),0)
        tab[L]=(best,n,sum(cnt.values())); total+=n
    return total, tab
if __name__=='__main__':
  for c in classes:
      best=None
      for bi in range(0,400,1):
          b=bi/100
          t,tab=consensus(c,b)
          if best is None or t>best[0]: best=(t,b,tab)
      t,b,tab=best
      print(f'{kind} class {c} base {b} agreeing {t}')
      print('   ', ' '.join(f"{L}:{x}({n}/{N})" for L,(x,n,N) in sorted(tab.items())))
  