import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# Writes everforge curation/sheet-curves.tsv: per class and level, percent of dodge and melee crit
# per Agility and spell crit per Intellect, with the class bases.
#   crit    the client's own rates (client_rates.mjs), every level
#   dodge   measured on Forever profiles, levels 10-60; below (the API lists no such character) the
#           client's crit rate times the class ratio, which every measured level confirms
#   bases   measured on Forever profiles (tables.py)
# The profiles measure spell crit too: every level where they and the client differ is printed.
import json, collections, statistics as st
from decimal import Decimal, ROUND_HALF_UP
from curves import data, obs
T=json.load(open('.cache/profiles/tables.json'))
DODGE_PER_CRIT={1:1,2:1,3:2,4:2,5:1,7:1,8:1,9:1,11:1}
CLIENT={}
for l in open('.cache/profiles/client_rates.tsv'):
    if l.startswith('#'): continue
    c,L,crit,spell=l.split('\t'); CLIENT[(int(c),int(L))]=(float(crit),float(spell))
def precise(kind, c, b):
    per=collections.defaultdict(list)
    for r in data:
        if r['class']!=c: continue
        x,y=obs(kind,r)
        if x is None or y is None or x<=0: continue
        per[r['level']].append((y-b)/x)
    out={}
    for L,vals in per.items():
        mode=collections.Counter(round(v,4) for v in vals).most_common(1)[0][0]
        inl=[v for v in vals if abs(v-mode)<=0.00015]
        if len(inl)>=3: out[L]=st.median(inl)
    return out
# The client's rates carry four decimals (Rogue crit 0.0345 a point); so do the measured ones.
q=lambda v: float(Decimal(repr(v)).quantize(Decimal('0.0001'), rounding=ROUND_HALF_UP))
rows=['class\tlevel\tdodge_per_agility\tcrit_per_agility\tspell_crit_per_intellect\tbase_dodge\tbase_crit\tbase_spell_crit\tsource']
compared=0
for c in [1,2,3,4,5,7,8,9,11]:
    bd=T[f'dodge|{c}'][0]; bs=T[f'spell|{c}'][0]
    d=precise('dodge',c,bd); s=precise('spell',c,bs) if c not in (1,4) else {}
    for L in range(1,61):
        crit,spell=CLIENT[(c,L)]; by_ratio=q(crit*DODGE_PER_CRIT[c])
        if L in d: dv,src=q(d[L]),'dodge measured'
        elif L<10: dv,src=by_ratio,'dodge from crit by the class ratio'
        else: raise SystemExit(f'class {c} level {L}: no measured dodge')
        # Two roundings can part a measured rate from the ratio by one in the last place.
        for what,ours,theirs in ([('dodge',dv,by_ratio)] if L in d else [])+([('spell crit',q(s[L]),spell)] if L in s else []):
            compared+=1
            if abs(ours-theirs)>0.00011: print(f'class {c} level {L} {what}: profiles {ours}, client {theirs}')
        rows.append('\t'.join([str(c),str(L),f'{dv:.4f}',f'{crit:.4f}',f'{spell:.4f}',str(bd),str(bd),str(bs),
            f'crit client, {src}']))
open('curation/sheet-curves.tsv','w').write('\n'.join(rows)+'\n')
print(len(rows)-1,'rows;',compared,'rates compared with the client')
