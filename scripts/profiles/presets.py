# Reference presets from Forever profiles: per class, role and level band, the most
# common talent build of real characters in that spec and band (the medoid when none repeats) and
# the median of their gear, with attack power, spell damage and healing set to the median totals. Writes curation/presets.tsv.
import json, collections, statistics as st, sys, os
sys.path.insert(0, os.path.dirname(__file__))
import importlib.util
spec = importlib.util.spec_from_file_location('fx', os.path.join(os.path.dirname(__file__), 'sheet_fixture.py'))
TABS = {}
for l in open('.cache/profiles/talent_tabs.tsv'):
    d, c, pos, name, row, mx = l.rstrip('\n').split('\t'); TABS[int(d)] = (int(pos), name)
ROLE = {(1,'Arms'):'Melee',(1,'Fury'):'Melee',(1,'Protection'):'Tank',(2,'Holy'):'Healer',(2,'Protection'):'Tank',
        (2,'Retribution'):'Melee',(4,None):'Melee',(3,None):'Ranged',(5,'Discipline'):'Healer',(5,'Holy'):'Healer',
        (5,'Shadow'):'Caster',(7,'Elemental'):'Caster',(7,'Enhancement'):'Melee',(7,'Restoration'):'Healer',
        (8,None):'Caster',(9,None):'Caster',(11,'Balance'):'Caster',(11,'Feral Combat'):'Melee',(11,'Restoration'):'Healer'}
def role(c, talents):
    pts = collections.Counter()
    for d, k in talents:
        if d in TABS: pts[TABS[d][1]] += k
    if not pts: return None
    spec_ = pts.most_common(1)[0][0]
    return ROLE.get((c, spec_)) or ROLE.get((c, None))
sheets = [json.loads(l) for l in open('.cache/profiles/sheets.jsonl')]
talents_only = [json.loads(l) for l in open('.cache/profiles/stats_talents.jsonl')]
# gear totals as the exam fixture reads them
import subprocess
fx = {}
for l in list(open('test/fixtures/profiles/sheets.tsv'))[1:]:
    f = l.rstrip('\n').split('\t')
    key = (int(f[0]), int(f[1]), int(f[2]), f[6])
    fx.setdefault(key, []).append((dict(x.split('=') for x in f[7].split(';') if '=' in x), float(f[4]), f[3] == '1'))
# The median of a sum is not the sum of the medians. What counts on a character is the total (healing is
# sp + heal, shadow damage is sp + spdmg + spdmg_shadow), so the parts are set to meet the median totals.
def totals(gear, gears):
    med = lambda *ks: st.median(sum(float(g.get(k, 0)) for k in ks) for g, _, _ in gears)
    dmg, heal = med('sp', 'spdmg'), med('sp', 'heal')
    sp = min(gear.get('sp', 0), dmg, heal)
    gear.update(sp=sp, heal=heal - sp, spdmg=dmg - sp)
    for k in [k for k in gear if k.startswith('spdmg_')]: gear[k] = max(0, med('sp', 'spdmg', k) - dmg)
    gear['ap'] = max(0, med('ap', 'ap_melee') - gear.get('ap_melee', 0))
    return dict(sorted(gear.items()))
rows = ['class\trole\tlevel\tbuilds\tgear_sources\ttalents\tgear\titem_armor']
missing = []
for c in [1,2,3,4,5,7,8,9,11]:
    roles = sorted({r for r in ROLE.values() if any(k[0] == c and v == r for k, v in ROLE.items())})
    for rl in roles:
        for L in (10, 20, 30, 40, 50, 60):
            lo = L if L == 60 else L - 2
            # Builds legal at the band's level without Legacy perks: Talented moves points earlier.
            fits = lambda r: sum(k for _, k in r['talents']) <= max(0, min(51, L - 9))
            pick = lambda lo: [r for r in sheets + talents_only if r['class'] == c and lo <= r['level'] <= L and r['talents'] and fits(r) and role(c, r['talents']) == rl]
            cand = pick(lo)
            if len(cand) < 3: cand = pick(L - 5)  # a wider band where few characters are listed
            if len(cand) < 3: missing.append((c, rl, L, len(cand))); continue
            builds = collections.Counter(';'.join(f'{d}:{k}' for d, k in sorted(r['talents'])) for r in cand)
            best, n = builds.most_common(1)[0]
            if n == 1:  # medoid
                vecs = [dict(map(int, x.split(':')) for x in b.split(';')) for b in builds]
                def dist(a, b): return sum(abs(a.get(k, 0) - b.get(k, 0)) for k in set(a) | set(b))
                i = min(range(len(vecs)), key=lambda i: sum(dist(vecs[i], v) for v in vecs))
                best = list(builds)[i]
            # each fixture row once: characters that share race, level and talents are not counted twice
            keyed = dict.fromkeys((r['class'], r['race'], r['level'], ';'.join(f'{d}:{k}' for d, k in r['talents'])) for r in cand)
            gears = [g for key in keyed for g in fx.get(key, []) if g[2]]
            keys = sorted({k for g, _, _ in gears for k in g})
            gear = {k: st.median([float(g.get(k, 0)) for g, _, _ in gears]) for k in keys} if gears else {}
            if gears: gear = totals(gear, gears)
            gear = {k: round(v) for k, v in gear.items() if round(v) != 0}
            armor = round(st.median([a for _, a, _ in gears])) if gears else 0
            rows.append('\t'.join([str(c), rl, str(L), str(len(cand)), str(len(gears)), best,
                                   ';'.join(f'{k}={v}' for k, v in gear.items()), str(armor)]))
open('curation/presets.tsv', 'w').write('\n'.join(rows) + '\n')
print(len(rows) - 1, 'presets; missing', missing)
