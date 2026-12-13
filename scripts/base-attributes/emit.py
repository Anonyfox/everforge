import json, collections, statistics as st
exec(open('scripts/base-attributes/analyze.py').read().split('# 1. the off cells')[0])  # K, O, cells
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
KCm={k:[int(st.median_low([x[s] for x in vs if x[s] is not None])) for s in range(5)] for k,vs in KC.items()}
legal={1:[1,2,3,4,5,8,9],2:[1,3,4,7,8,9],3:[1,2,3,4,5,7],4:[1,3,4,5,11],5:[1,2,4,5,8,9],6:[1,3,7,11],7:[1,4,5,8,9],8:[1,3,4,5,7,8,9],95:[1,3,4,8,11],96:[1,3,4,7,11]}
n=sum(len(v) for v in legal.values()); assert n==56, n
chars=sum(1 for _ in open('.cache/profiles/stats2.jsonl'))
M=f'measured 2026-12-13: Blizzard Profile API (profile-forever-eu statistics, base values), {chars} characters of 210 guilds; class row + race offset, 2,251 of 2,289 observed race/class/level cells exactly, 37 more one profile snapshot at a nearby level'
H='historical: Classic class row (mangoszero player_levelstats less its race offset) + Forever race offset; the API does not index characters below level 10'
out=['race\tclass\tlevel\tstrength\tagility\tstamina\tintellect\tspirit\tsource']
for r in sorted(legal):
    for c in legal[r]:
        for L in range(1,61):
            k = K[(c,L)] if L>=10 else KCm[(c,L)]
            v=[k[s]+O[r][s] for s in range(5)]
            out.append('\t'.join(map(str,[r,c,L]+v+[M if L>=10 else H])))
open('curation/base-attributes.tsv','w').write('\n'.join(out)+'\n')
print(len(out)-1,'rows')
# checks: every observed cell reproduced (except the stale-level ones)
bad=sum(1 for (r,c,L),v in cells.items() if [K[(c,L)][s]+O[r][s] for s in range(5)]!=v)
print('observed cells not reproduced', bad, 'of', len(cells))
print('dwarf shaman 60', [K[(7,60)][s]+O[3][s] for s in range(5)])
