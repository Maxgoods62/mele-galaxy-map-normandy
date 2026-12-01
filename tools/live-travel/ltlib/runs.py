# The M0 runs: crossings at three caps (plain and hero), S1 checks, fallbacks, a pace check, open legs and trip
# totals, poses for BNC, and the bake. Everything is computed from data/ and the director's defaults; the same input
# gives the same bytes.
import hashlib
import json
import math
import os

import numpy as np

from .data import Galaxy, read_director, relay_spot
from .curves import Pace, sample_time
from .geometry import RELAY_SPEED
from . import crossing as X
from . import bake as B
from . import route as R
from . import openleg as O

CAPS = (8.0, 10.0, 12.0)
TRIP_CAP = X.STAY_CAP       # the user's cap (2026-11-26): trips, the bake and the fallback check fly at it
CRAB_FIVE = ('Acheron', 'Caspian', 'Hydra', 'Knossos', 'Sol')
PACES = (0.75, 1.0, 1.5, 2.0)
ROUTES = [
    ('S1 Sol: Earth to Saturn', 'Sol', 'earth', 'Sol', 'Saturn'),
    ('S2 Pax: Noveria to Maganlis', 'Pax', 'Noveria', 'Fortuna', 'Maganlis'),
    ('S3 Citadel to Eden Prime', 'Widow', 'Citadel', 'Utopia', 'Eden Prime'),
    ('S4 Citadel to Noveria', 'Widow', 'Citadel', 'Pax', 'Noveria'),
    ('S5 Citadel to Feros', 'Widow', 'Citadel', 'Theseus', 'Feros'),
    ('S6 Citadel to Virmire', 'Widow', 'Citadel', 'Hoc', 'Virmire'),
    ('S7 Hades Gamma: Dis to Farinata', 'Dis', 'Raysha', 'Farinata', 'Tunshagon'),
    ('S8 Arcturus Station to Ilos', 'Arcturus', 'Arcturus Station', 'Refuge', 'Ilos'),
]


def sha16(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()[:16]


class Context:
    def __init__(self, data_dir, director, log=print):
        self.cfg, self.director_name = read_director(director)
        self.director_hash = sha16(director) if director else 'built-in'
        self.gs = {k: Galaxy(data_dir, k, self.cfg) for k in ('sem', 'vanilla')}
        self.log = log
        self.cache = {}

    def entries(self):
        """The 27 SEM relay systems, then each vanilla relay system whose signature differs from SEM's."""
        sem, van = self.gs['sem'], self.gs['vanilla']
        out, seen = [], {}
        for c in sem.relay_clusters():
            sy = sem.host(c)
            out.append(dict(layout='sem', g=sem, sy=sy))
            seen[sy.code] = B.signature(sem, sy)
        for c in van.relay_clusters():
            sy = van.host(c)
            if seen.get(sy.code) != B.signature(van, sy):
                out.append(dict(layout='vanilla', g=van, sy=sy))
        return out

    def crossing(self, e, cap, mode, only=None):
        key = (e['layout'], e['sy'].code, cap, mode, only)
        if key not in self.cache:
            pace = Pace(1.0, yaw_max=cap)
            L, n_ok, sigma = X.search(e['g'], e['sy'], pace, mode, only=only)
            G = X.build_leg(L, pace) if L is not None else None
            self.cache[key] = (L, G, n_ok)
        return self.cache[key]

    def chosen(self, e, cap=TRIP_CAP):
        """5.4.4: the hero loop when it fits 30 s, else the plain loop; the fallback when there is no plain loop."""
        P, GP, _ = self.crossing(e, cap, 'plain')
        H, GH, _ = self.crossing(e, cap, 'hero')
        L = X.choose(P, H)
        if L is None:
            L, _ = X.fallback(e['g'], e['sy'], Pace(1.0, yaw_max=cap))
            return L, (X.build_leg(L, Pace(1.0, yaw_max=cap)) if L is not None else None)
        return L, (GH if L is H else GP)


def r2(x, n=2):
    return None if x is None else round(float(x), n)


def run_crossings(ctx):
    rows = []
    for e in ctx.entries():
        sy = e['sy']
        row = dict(system=sy.name, layout=e['layout'], cluster=sy.cluster.num, code=sy.code,
                   signature=list(B.signature(e['g'], sy)), relay=[r2(v) for v in relay_spot(e['g'], sy)[0]],
                   shown_orbit=r2(sy.shown_orbit), runs={})
        for cap in CAPS:
            for mode in ('plain', 'hero'):
                L, G, n_ok = ctx.crossing(e, cap, mode)
                row['runs'][f'{mode}_{int(cap)}'] = dict(valid_shapes=n_ok, loop=X.summary(L),
                                                         leg=X.leg_summary(G) if G is not None else None)
        L, G = ctx.chosen(e)
        row[f'chosen_{int(TRIP_CAP)}'] = dict(hero=L.shape.hero.name if L.shape.hero else None, loop_T=r2(L.T),
                                              leg_T=r2(G.T), shape=L.shape.describe(), stay_fails=G.fails)
        ctx.log(f"crossings {e['layout']:7s} {sy.name:9s} " + ' '.join(
            f"{k}:{(v['loop'] or {}).get('T')}" for k, v in row['runs'].items()))
        rows.append(row)
    return rows


def crossings_text(rows):
    out = ['Relay-system crossings, final design 5.4 with 5.4.5 (cockpit-frame body rate from 1.5 deg) and the yaw',
           'acceleration cap. loop = relay to the cut (as table_27 counts it), vis = visible turning (deg), acc = yaw',
           'acceleration peak (deg/s2), leg = loop + grab into the relay core (quintic, G2 at the cut). fails: S1.',
           f'Plain crossings are {X.FAMILY}s (retune 2026-11-26). stay = the whole stay at cap {int(TRIP_CAP)}: the leg',
           'from the jump exit\'s end to the grab\'s end at the core; vis = its visible turning; piv = pivot seconds',
           '(turning > 2 deg/s on a radius under 0.2 x the shown orbit); stay fails: S1\'s leg lines + 30-40 s.',
           '']
    hdr = (f"{'system':9s} {'layout':7s} cl | {'cap 8 loop vis acc':20s}| {'cap 10 loop vis acc':20s}| "
           f"{'cap 12 loop vis acc':20s}| {'leg10 grab':11s}| {'stay12 grab vis acc piv':26s}| "
           f"hero 10 (loop, fails)          | hero 12 | S1 fails (plain loop) | stay fails")
    out.append(hdr)
    for r in rows:
        cells = []
        fails = []
        for cap in (8, 10, 12):
            lp = r['runs'][f'plain_{cap}']['loop']
            if lp is None:
                cells.append(f"{'none':20s}")
                fails.append(f'{cap}: no shape')
                continue
            cells.append(f"{lp['T']:6.2f} {lp['visible_turn']:6.1f} {lp['ang_acc_peak']:5.2f} ")
            if lp['s1_fails']:
                fails.append(f"{cap}: " + ', '.join(lp['s1_fails']))
        lg = r['runs']['plain_10']['leg']
        legc = f"{lg['T']:5.1f} {lg['grab_time']:4.1f}" if lg else 'none'
        st = r['runs'][f'plain_{int(TRIP_CAP)}']['leg']
        stc = (f"{st['T']:5.1f} {st['grab_time']:4.1f} {st['stay']['visible_turn']:5.1f} {st['ang_acc_peak']:4.2f} "
               f"{st['stay']['pivot_s']:4.1f}") if st else 'none'
        hs = []
        for cap in (10, 12):
            h = r['runs'][f'hero_{cap}']['loop']
            hs.append(f"{h['shape']['hero']} {h['T']:.1f} {','.join(h['s1_fails']) or 'pass'}" if h else 'none')
        out.append(f"{r['system']:9s} {r['layout']:7s} {r['cluster']:2d} | " + '| '.join(cells) +
                   f"| {legc:11s}| {stc:26s}| {hs[0][:31]:31s} | {hs[1]} | {'; '.join(fails) or 'pass'} | "
                   f"{(', '.join(st['stay_fails']) or 'pass') if st else 'none'}")
    return '\n'.join(out) + '\n'


def run_checks(ctx, rows):
    """S1 counts, the five systems crab_check.py could not match, the fallback and the pace check."""
    res = dict(criteria='0 inflections, visible turning <= 180, yaw peak <= cap+0.5, yaw accel <= 2 deg/s2, crab '
                        '<= 20, end error <= 5 deg, loop 15-30 s at the 10 deg/s cap',
               stay_criteria=f'the whole stay (leg kind 5): 0 inflections, yaw peak <= cap+0.5, yaw accel <= 2 deg/s2, '
                             f'crab <= 20, end error <= 5 deg, {X.STAY_MIN:g}-{X.STAY_MAX:g} s at the '
                             f'{X.STAY_CAP:g} deg/s cap; visible turning reported, not a line (180 + the corner)')
    for cap in (8, 10, 12):
        for mode in ('plain', 'hero'):
            k = f'{mode}_{cap}'
            loops = [r['runs'][k]['loop'] for r in rows]
            legs = [r['runs'][k]['leg'] for r in rows]
            res[k] = dict(entries=len(rows), built=sum(1 for x in loops if x),
                          loops_pass=sum(1 for x in loops if x and not x['s1_fails']),
                          legs_pass=sum(1 for x in legs if x and not x['s1_fails_leg']),
                          loop_T=[min(x['T'] for x in loops if x), max(x['T'] for x in loops if x)],
                          leg_T=[min(x['T'] for x in legs if x), max(x['T'] for x in legs if x)],
                          visible=[min(x['visible_turn'] for x in loops if x),
                                   max(x['visible_turn'] for x in loops if x)],
                          yaw_peak_max=max(x['yaw_peak'] for x in loops if x),
                          acc_max=max(x['ang_acc_peak'] for x in loops if x),
                          leg_acc_max=max(x['ang_acc_peak'] for x in legs if x),
                          crab_max=max(x['crab_max'] for x in legs if x),
                          end_error_max=max(x['crab_end'] for x in legs if x),
                          loop_fails={f"{r['system']}/{r['layout']}": r['runs'][k]['loop']['s1_fails']
                                      for r in rows if r['runs'][k]['loop'] and r['runs'][k]['loop']['s1_fails']},
                          leg_fails={f"{r['system']}/{r['layout']}": r['runs'][k]['leg']['s1_fails_leg']
                                     for r in rows if r['runs'][k]['leg'] and r['runs'][k]['leg']['s1_fails_leg']},
                          stays_pass=sum(1 for x in legs if x and not x['stay_fails']),
                          stay_visible=[min(x['stay']['visible_turn'] for x in legs if x),
                                        max(x['stay']['visible_turn'] for x in legs if x)],
                          stay_pivot_max=max(x['stay']['pivot_s'] for x in legs if x),
                          stay_v_min_turning=min(x['stay']['v_min_turning'] for x in legs if x),
                          stay_grab=[min(x['grab_time'] for x in legs if x), max(x['grab_time'] for x in legs if x)],
                          stay_fails={f"{r['system']}/{r['layout']}": r['runs'][k]['leg']['stay_fails']
                                      for r in rows if r['runs'][k]['leg'] and r['runs'][k]['leg']['stay_fails']})
    five = {}
    for r in rows:
        if r['system'] in CRAB_FIVE:
            lp, lg = r['runs'][f'plain_{int(TRIP_CAP)}']['loop'], r['runs'][f'plain_{int(TRIP_CAP)}']['leg']
            five[f"{r['system']}/{r['layout']}"] = dict(shape=lp['shape'], loop_T=lp['T'], visible=lp['visible_turn'],
                                                       crab_max=lp['crab_max'], crab_end=lp['crab_end'],
                                                       leg_crab_max=lg['crab_max'], leg_crab_end=lg['crab_end'],
                                                       s1_fails=lp['s1_fails'])
    res['crab_five'] = five
    fb, pc = {}, {}
    for e in ctx.entries():
        pace = Pace(1.0, yaw_max=TRIP_CAP)
        L, a = X.fallback(e['g'], e['sy'], pace)
        G = getattr(L, 'leg', None) if L is not None else None
        fb[f"{e['sy'].name}/{e['layout']}"] = (dict(axis_turn=a, loop=X.summary(L),
                                                    leg=X.leg_summary(G) if G is not None else None)
                                               if L is not None else None)
        P, _, _ = ctx.crossing(e, TRIP_CAP, 'plain')
        if P is None:
            continue
        ts = {}
        for p in PACES:
            pp = Pace(p, yaw_max=TRIP_CAP)
            Lp = X.build_loop(e['sy'], P.P, P.shape, pp)
            ts[str(p)] = r2(X.build_leg(Lp, pp).T) if Lp is not None else None
        pc[f"{e['sy'].name}/{e['layout']}"] = ts
    legs_fb = [v['leg'] for v in fb.values() if v and v.get('leg')]
    res['fallback'] = dict(built=sum(1 for v in fb.values() if v),
                           pass_s1=sum(1 for v in fb.values() if v and not v['loop']['s1_fails']),
                           pass_stay=sum(1 for x in legs_fb if not x['stay_fails']),
                           loop_T=[min(v['loop']['T'] for v in fb.values() if v),
                                   max(v['loop']['T'] for v in fb.values() if v)],
                           stay_T=[min(x['T'] for x in legs_fb), max(x['T'] for x in legs_fb)] if legs_fb else None,
                           per_system=fb)
    ratios = {p: [v[str(p)] / v['1.0'] for v in pc.values() if v.get(str(p)) and v.get('1.0')] for p in PACES}
    res['pace'] = dict(note=f'the cap-{int(TRIP_CAP)} plain shape re-timed at pace p (v_max and a_max scale with p, '
                            'the caps do not): whole stay (leg T) relative to p = 1',
                       ratio_min_max={str(p): [r2(min(v), 3), r2(max(v), 3)] for p, v in ratios.items() if v},
                       per_system=pc)
    return res


def run_openlegs(ctx, compare=None):
    g = ctx.gs['sem']
    pace = Pace(1.0, yaw_max=TRIP_CAP)
    cache, rows = {}, []
    ref = {}
    if compare:
        for r in json.load(open(compare)):
            ref[r['label']] = r
    for (label, sa, ba, sb, bd) in ROUTES:
        stages, route = R.plan_route(g, sa, ba, sb, bd, pace, cache)
        tot = sum(s.time for s in stages)
        row = dict(label=label, clusters=[g.clusters[c].name for c in route], total_s=r2(tot, 1), mmss=R.fmt(tot),
                   total_design_s=r2(sum(s.design_time for s in stages), 1),
                   stages=[s.row() for s in stages])
        if label in ref:
            row['study'] = dict(total_s=ref[label]['total_s'], mmss=ref[label]['mmss'])
        rows.append(row)
        ctx.log(f'openlegs {label}: {row["mmss"]}')
    return rows


def openlegs_text(rows):
    out = [f'Trips at the {TRIP_CAP:g} deg/s cap (body 12, pace 1). Open legs per 5.5 (at most 6 candidates: no flyby, '
           'then one',
           'flyby of each body near the way; at most one inflection; departures from orbit turn to starboard first;',
           'approaches keep the destination about 35 deg to port; the shortest that meets the caps wins, else the one',
           'with the fewest fails). Crossings: the chosen loop + its grab into the core. Jumps 12 s. FTL 4 + L/25.',
           '"loop+d/16": the crossing timed as the study did (loop + grab distance / 16 u/s).', '']
    for r in rows:
        st = r.get('study')
        out.append(f"{r['label']}: {r['mmss']} ({r['total_s']} s; loop+d/16 {r['total_design_s']} s)"
                   + (f"; study totals_final {st['mmss']} ({st['total_s']} s)" if st else ''))
        for s in r['stages']:
            line = f"    {s['kind_name']:8s} {s['time']:6.1f}  {s['what']}"
            if 'time_loop_plus_dist_over_16' in s:
                line += f"  [loop+d/16 {s['time_loop_plus_dist_over_16']}]"
            if s.get('candidates'):
                w = [c for c in s['candidates'] if c.get('winner')][0]
                line += (f"  win: {w['flyby'] or 'no flyby'} infl {w['infl']} first {w['first_turn']}"
                         + (f" port8s {w['dest_port_last8s']}" if 'dest_port_last8s' in w else '')
                         + (f" FAILS {', '.join(w['fails'])}" if w['fails'] else '')
                         + f"; {len(s['candidates'])} candidates")
            out.append(line)
    return '\n'.join(out) + '\n'


# poses ---------------------------------------------------------------------------------------------------------------

POSE_HZ = 20.0
YAW_UNITS = 65536.0


def pose_samples(path, v, t, hz=POSE_HZ, motion=None):
    tg, px, py, hd, vt = sample_time(path, v, t, hz, motion=motion)
    T = float(t[-1])
    if tg[-1] < T - 1e-9:
        if T - tg[-1] < 0.5 / hz:          # the grid's last sample is next to the end: the end replaces it
            tg, px, py, hd, vt = tg[:-1], px[:-1], py[:-1], hd[:-1], vt[:-1]
        tg = np.append(tg, T)
        px = np.append(px, path.p[-1, 0])
        py = np.append(py, path.p[-1, 1])
        hd = np.append(hd, hd[-1] + ((path.heading[-1] - hd[-1] + np.pi) % (2 * np.pi) - np.pi))
        vt = np.append(vt, v[-1])
    hd1 = np.interp(np.minimum(tg + 1.0, T), tg, hd)
    out = []
    for i in range(len(tg)):
        yu = hd[i] * YAW_UNITS / (2 * np.pi)
        yaw = int(math.floor(yu + 0.5)) % 65536
        d1 = int(math.floor((hd1[i] - hd[i]) * YAW_UNITS / (2 * np.pi) + 0.5))
        out.append([round(float(tg[i]), 3) + 0.0, round(float(px[i]), 3) + 0.0, round(float(py[i]), 3) + 0.0, yaw,
                    round(float(vt[i]), 3) + 0.0, yaw + d1])
    return out


def write_pose(folder, name, meta, path, v, t, motion=None):
    samples = pose_samples(path, v, t, motion=motion)
    doc = dict(meta)
    doc.update(hz=POSE_HZ, duration=round(float(t[-1] if motion is None else motion.end), 3), count=len(samples),
               fields=['t', 'x', 'y', 'yaw', 'v', 'yaw1'],
               units=dict(t='s', x='map units from the star (320 X - 165)', y='map units from the star (320 Y - 165)',
                          yaw='Unreal yaw of the nose, 0-65535, atan2(y, x) (BNC: yaw + 16384 is the starboard)',
                          v='map units / s', yaw1='the nose yaw 1 s later (at the end: the last yaw), unwrapped '
                                                   'against yaw (yaw1 - yaw is the turn in that second)'),
               samples=samples)
    with open(os.path.join(folder, name), 'w', newline='\n') as f:
        json.dump(doc, f, separators=(',', ':'))
        f.write('\n')
    return dict(file=name, system=meta['system'], code=meta['code'], cap=meta['cap'], kind=meta['kind'],
                hero=meta.get('hero'), duration=doc['duration'], samples=len(samples))


def run_poses(ctx, folder):
    os.makedirs(folder, exist_ok=True)
    g = ctx.gs['sem']
    index = []
    byname = {e['sy'].name: e for e in ctx.entries() if e['layout'] == 'sem'}

    def crossing_pose(e, cap, mode, only=None, kind='crossing'):
        if mode == 'calm':
            pace = Pace(1.0, yaw_max=cap)
            L, _, _ = X.search(e['g'], e['sy'], pace, 'plain')
            G = X.build_leg(L, pace)
        else:
            L, G, _ = ctx.crossing(e, cap, mode, only=only)
        if G is None:
            ctx.log(f'poses: no {mode} crossing in {e["sy"].name} at {cap}')
            return
        sy = e['sy']
        hero = L.shape.hero.name if L.shape.hero else None
        meta = dict(system=sy.name, code=sy.code, layout=e['layout'], cap=cap, kind=kind, hero=hero,
                    shape=L.shape.describe(), loop_T=round(L.T, 3), t_cut=round(G.t_cut, 3),
                    relay=[round(float(x), 3) for x in L.P], s1_loop_fails=X.loop_fails(L),
                    note='relay exit to relay core: the loop to the cut, then the grab')
        name = f"{sy.name}-{kind}" + (f"-{hero}" if hero else '') + f"-cap{int(cap)}.json"
        index.append(write_pose(folder, name, meta, G.path, G.v, G.t))

    for sname in ('Sol', 'Antaeus', 'Hydra', 'Widow'):
        for cap in CAPS:
            crossing_pose(byname[sname], cap, 'plain')
    for cap in (10.0, 12.0):
        crossing_pose(byname['Pranas'], cap, 'hero', only='Saradril', kind='crossing-hero')
    crossing_pose(byname['Pax'], 4.0, 'calm', kind='crossing-calm')
    sy = g.system('Pax')
    body = sy.body_named('Noveria')
    Pr = np.array(relay_spot(g, sy)[0])
    pace = Pace(1.0, yaw_max=TRIP_CAP)
    A, hA = O.orbit_departure(sy, body, Pr)
    leg, info = O.open_leg(sy, 1, A, hA, 'relay', Pr, 0.0, RELAY_SPEED, pace, exclude=(body,))
    w = [c for c in info if c.get('winner')][0]
    meta = dict(system=sy.name, code=sy.code, layout='sem', cap=TRIP_CAP, kind='depart', hero=None,
                start='Noveria orbit', end='relay spot', relay=[round(float(x), 3) for x in Pr], candidate=w,
                note='orbit to the relay spot (the grab of 5.6 not added)')
    index.append(write_pose(folder, f'Pax-depart-Noveria-cap{int(TRIP_CAP)}.json', meta, leg.path, leg.v, leg.t,
                            leg.motion))
    with open(os.path.join(folder, 'index.json'), 'w', newline='\n') as f:
        json.dump(index, f, indent=1)
        f.write('\n')
    return index


# bake ----------------------------------------------------------------------------------------------------------------

def bake_entries(ctx):
    out = []
    for e in ctx.entries():
        L, G = ctx.chosen(e, TRIP_CAP)
        out.append(dict(g=e['g'], layout=e['layout'], L=L, G=G))
    return out


def bake_header(ctx):
    h = []
    for k in ('sem', 'vanilla'):
        h.append('data ' + ', '.join(f'{n} {v}' for n, v in sorted(ctx.gs[k].files.items())))
    h.append(f'director {ctx.director_name} sha256 {ctx.director_hash}')
    h.append(f'pace 1: yaw cap {TRIP_CAP:g} deg/s, yaw accel 2 deg/s2, body 12 deg/s from 1.5 deg (cockpit frame), '
             'v 45, a 8')
    h.append(f'plain crossings: {X.FAMILY}s, chosen on the whole stay ({X.STAY_MIN:g}-{X.STAY_MAX:g} s); heroes '
             + ('on' if X.HEROES else 'off'))
    h.append('entries: the 27 SEM relay systems, then the vanilla ones whose signature differs')
    return h


def run_bake(ctx, uc_path, compact_path=None):
    ents = bake_entries(ctx)
    text, counts = B.write_uc(ents, bake_header(ctx))
    with open(uc_path, 'w', newline='\n') as f:
        f.write(text)
    res = dict(file=uc_path, bytes=len(text.encode()), counts=counts,
               entries=[dict(system=e['L'].sy.name, layout=e['layout'], code=e['L'].sy.code,
                             sig=list(B.signature(e['g'], e['L'].sy)),
                             hero=e['L'].shape.hero.name if e['L'].shape.hero else None,
                             segments=len(e['L'].pts) - 1) for e in ents])
    errs = {}
    for n in (256, 64, 32):
        pe = [B.table_error(e['G'], n) for e in ents]
        errs[str(n)] = dict(pos_max=r2(max(p for p, _ in pe), 3), yaw_deg_max=r2(max(h for _, h in pe), 3))
    res['table_error'] = errs
    if compact_path:
        ctext, ccounts = B.write_uc(ents, bake_header(ctx), compact=True)
        with open(compact_path, 'w', newline='\n') as f:
            f.write(ctext)
        res['compact'] = dict(file=compact_path, bytes=len(ctext.encode()), counts=ccounts)
    return res
