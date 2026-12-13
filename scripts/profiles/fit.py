# Fit base(race, class, level) = K(class, level) + O(race), per stat, from Forever profiles;
# report offsets, exactness, and K against Classic's class rows.
import json, sys, collections, statistics as st
src = sys.argv[1] if len(sys.argv) > 1 else '.cache/profiles/stats2.jsonl'
rows = [json.loads(l) for l in open(src)]
# Two snapshots can disagree (roster level vs the statistics' logout): keep the rest, report.
obs = collections.defaultdict(list)          # (r,c,L) -> list of base vectors
for r in rows: obs[(r['race'], r['class'], r['level'])].append(tuple(r['base']))
# A cell's value is its most common reading; disagreement counted.
cell = {}; noisy = 0
for k, vs in obs.items():
    cnt = collections.Counter(vs); v, n = cnt.most_common(1)[0]; cell[k] = v
    noisy += len(vs) - n
races = sorted({k[0] for k in cell}); classes = sorted({k[1] for k in cell})
# Race offsets relative to Human (str, agi, sta, int, spi): Classic's, as wowsims/forever's
# sim/core/base_stats.go RaceOffsets (Skyborne from EV-0093). Checked below, not assumed.
O0 = {1:[0,0,0,0,0], 2:[3,-3,2,-3,3], 3:[2,-4,3,-1,-1], 4:[-3,5,-1,0,0], 5:[-1,-2,1,-2,5],
      6:[5,-5,2,-5,2], 7:[-5,3,-1,3,0], 8:[1,2,1,-4,1], 95:[-3,4,-1,4,-3], 96:[-4,3,0,-1,3]}
O = {r: O0[r] for r in races}
groups = collections.defaultdict(list)
for (r, c, L), v in cell.items(): groups[(c, L)].append((r, v))
K = {(c, L): [round(st.median([v[s] - O[r][s] for r, v in lst])) for s in range(5)] for (c, L), lst in groups.items()}
# Offsets as the data has them: per race, the residual against K from cells shared with other races.
emp = {}
for r in races:
    d = [[v[s] - K[(c, L)][s] for s in range(5)] for (rr, c, L), v in cell.items() if rr == r and len(groups[(c, L)]) > 1]
    if d: emp[r] = [round(st.median([x[s] for x in d]), 1) for s in range(5)]
print('offsets the data shows (cells with another race):', emp)
res = [(k, [v[s] - K[(k[1], k[2])][s] - O[k[0]][s] for s in range(5)]) for k, v in cell.items()]
bad = [(k, d) for k, d in res if any(d)]
print(f'characters {len(rows)}, cells {len(cell)}, conflicting readings {noisy}')
print('race offsets (Dwarf = 0):', {r: O[r] for r in races})
print(f'cells off the additive model: {len(bad)} of {len(cell)}')
by = collections.Counter((k[0], k[1]) for k, d in bad)
print('  by race/class:', dict(by.most_common(20)))
for k, d in sorted(bad)[:25]: print('  ', k, d)
json.dump({'K': {f'{c},{L}': v for (c, L), v in K.items()}, 'O': O, 'cells': {f'{r},{c},{L}': v for (r, c, L), v in cell.items()}}, open('.cache/profiles/fit.json', 'w'))
