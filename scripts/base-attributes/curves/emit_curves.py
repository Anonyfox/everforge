import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# Writes everforge curation/sheet-curves.tsv: per class and level, percent of dodge and melee crit
# per Agility and spell crit per Intellect, with the class bases, from Forever profiles.
import json, collections, statistics as st
from curves import data, obs
import curves2
T=json.load(open('.cache/profiles/tables.json'))
RATIO={1:1,2:1,3:0.5,4:0.5,5:1,7:1,8:1,9:1,11:1}
CLASSIC_L1={  # agility per 1% at level 1 (everforge's previous curve, CMaNGOS), for levels 1-9
  1:(3.9,3.9),2:(4.6,4.6),3:(3.5,1.8),4:(2.2,1.1),5:(11.0,11.0),7:(4.6,4.6),8:(12.9,12.9),9:(8.4,8.4),11:(4.6,4.6)}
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
        if len(inl)>=3: out[L]=(st.median(inl),len(inl),len(vals))
    return out
rows=['class\tlevel\tdodge_per_agility\tcrit_per_agility\tspell_crit_per_intellect\tbase_dodge\tbase_crit\tbase_spell_crit\tsource']
for c in [1,2,3,4,5,7,8,9,11]:
    bd=T[f'dodge|{c}'][0]; bs=T[f'spell|{c}'][0]
    d=precise('dodge',c,bd); s=precise('spell',c,bs) if c not in (1,4) else {}
    def interp(tab, L):
        if L in tab: return tab[L][0], 'measured'
        lo=max((l for l in tab if l<L), default=None); hi=min((l for l in tab if l>L), default=None)
        if lo and hi:  # linear in points per 1% (the client tables' shape)
            k=1/tab[lo][0]+(1/tab[hi][0]-1/tab[lo][0])*(L-lo)/(hi-lo); return 1/k, 'interpolated'
        return None, None
    for L in range(1,61):
        R1={}
        for l in open('.cache/profiles/sheet_rules.tsv'):
            f=l.rstrip('\n').split('\t')
            if f[1]=='1': R1[int(f[0])]=(float(f[8]), float(f[9]) if f[9] else None)  # dodge k, spell k at level 1
        def extrap(tab, L, which):
            # Below the first measured level (the API lists no character under 10): points per 1%
            # run linearly from Classic's level 1 value (CMaNGOS, everforge's earlier curve) to the
            # first measured level.
            first=min(tab); kf=1/tab[first][0]; k1=R1[c][which]
            if k1 is None: return tab[first][0]
            return 1/(k1+(kf-k1)*(L-1)/(first-1))
        dv,src=interp(d,L)
        if dv is None: dv,src=extrap(d,L,0),'historical-interpolated'
        sv,ssrc=(interp(s,L) if s else (0.0,'measured'))
        if sv is None: sv,ssrc=extrap(s,L,1),'historical-interpolated'
        # Measured rates are the client tables' own values, which carry four decimals (Rogue crit
        # 0.0345 a point, dodge 0.0690); melee crit is dodge times the class ratio, rounded alike.
        from decimal import Decimal, ROUND_HALF_UP
        q=lambda v: float(Decimal(repr(v)).quantize(Decimal('0.0001'), rounding=ROUND_HALF_UP))
        if src=='measured': dv=q(dv)
        cv=q(dv*RATIO[c]) if src=='measured' else dv*RATIO[c]
        if ssrc=='measured': sv=q(sv)
        rows.append('\t'.join([str(c),str(L),f'{dv:.6f}',f'{cv:.6f}',f'{sv:.6f}',str(bd),str(bd),str(bs),
            f'dodge {src}, spell crit {ssrc}']))
open('curation/sheet-curves.tsv','w').write('\n'.join(rows)+'\n')
print(len(rows)-1)
