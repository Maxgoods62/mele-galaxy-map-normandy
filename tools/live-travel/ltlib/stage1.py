# Stage 1's desk check (ai-docs/60-live-travel, the stage plan's gate trips): the in-system legs GalaxyMapNormandyRoute
# should plan in game, from the same rules (openleg.py), split and sampled the way the class does it, so a "Live: pose"
# log line can be held against a line here.
#   - the plan: orbit_departure from the origin planet toward the destination's centre, then open_leg (kind 2, into the
#     destination's orbit, at most 6 candidates, at least 40 deg of turning), as route.py plans a trip inside one system;
#     from a free spot (G2a) open_leg starts at that spot and heading at rest, with no orbit rules at the start;
#   - the split (Route.Finish): at the interior waypoint nearest the approach spiral's first point W, the first sample
#     whose spline parameter reaches that waypoint's knot: leg 0 kind 1 from orbit (kind 2 from a free spot), leg 1
#     kind 6 (the arrival);
#   - the pose (Route.AddLeg and PoseAt): per leg two 256-entry tables (time -> arc length, arc length -> spline
#     parameter) over the winner's samples, read with linear steps, then the spline at that parameter; the yaw is the
#     heading's atan2 in Unreal units (YawOf), shown in degrees 0-360 as the log line shows it.
import math

import numpy as np

from .curves import Pace, unit, rot, YAW_CAP, MIN_TURN_RADIUS, NO_PIVOT_EDGE, SLOW_SPEED, SLOW_GRACE, JERK_SECONDS
from .geometry import ClusterArc, entry
from .data import relay_arrival, relay_spot
from .openleg import orbit_departure, open_leg, DEPART_TURN_STOP, RUN_OUT, RUN_OUT_BEND, SPIRAL_SHRINK
from . import cost as C

# (label, system, origin planet or None for a free spot, destination planet): the gate trips of lead decision D10, G2
# split in two by the route rules (2026-11-26): G2a from a free spot in the Pax system view (ints 13 = 45 = 80100) to
# Veles, G2b from the Veles orbit G2a reaches to Noveria.
TRIPS = [
    ('G1 Earth to Jupiter', 'Sol', 'earth', 'Jupiter'),
    ('G2a Pax system view to Veles', 'Pax', None, 'Veles'),
    ('G2b Veles to Noveria', 'Pax', 'Veles', 'Noveria'),
    ('G3 Pax relay arrival to Veles', 'Pax', 'relay arrival', 'Veles'),
]
# G3 (round 4): from where the director parks the ship after a jump into Pax (data.relay_arrival), to Veles.
# G2a's free spot: where a trip from Fortuna enters Pax (geometry.entry: EntryShare x the widest orbit shown, on the
# side the FTL arc comes from, turned 20 deg toward Veles), at rest with the nose to the star (Live.ResumeTrip's free
# start faces the star the same way). live_travel.py stage1 --g2a-start x,y,yaw_deg replaces it with the spot a game
# run logs ("Live: plan in system 80100 ... from a free spot at (x, y) heading h deg").
G2A_FROM = 'Fortuna'
# The sweep's third set (round 4): the relay arrival, where the director parks the ship after a jump into a relay system
# (data.relay_arrival: ParkSpot and PutShipAt's nose), to every body of that system. RELAY marks its rows' origin.
RELAY = 'relay arrival'


def relay_keep(g, sy, size=1.0):
    """The relay's point and the director's hover radius at relay size `size` (Live's RelaySpotOffset and RelayHover
    from the mailbox): the turns stay openleg.TURN_RELAY_SHARE of it off the relay."""
    spot, _, _ = relay_spot(g, sy)
    return (np.array(spot, float), g.cfg['HoverRadius'] * size)
STEP = 0.5            # s of leg time between two samples
TABLE = 256           # Route's table size per leg
MIN_TURN = 40.0       # route.py: a trip inside one system turns at least this much
YAW_UNITS = 65536.0

# What a game run must match (the class computes in 32-bit floats, this in 64-bit).
TOLERANCE = dict(
    same=('the winning candidate (its flyby or none), the number of legs and their kinds; when one of these differs '
          'the plans took a different discrete choice and nothing below applies'),
    leg_seconds='each leg time within 0.2 s or 1 %, whichever is larger; the trip total the same',
    length='each leg length within 0.2 units or 0.5 %',
    position='at the same leg time, the pose within 0.5 map units of the line here',
    yaw='at the same leg time, the nose yaw within 1.0 deg',
    speed='the path speed (clock 1) within 0.5 u/s',
)


def interp_scan(xq, xs, ys, k0, k1):
    """Route.AddLeg's table read: from sample k0, step on while the next x is under xq (never past k1 - 1), then a
    clamped linear step."""
    out = np.zeros(len(xq))
    j = k0
    for i, x in enumerate(xq):
        while j < k1 - 1 and xs[j + 1] < x:
            j += 1
        f = min(max((x - xs[j]) / max(xs[j + 1] - xs[j], 1e-9), 0.0), 1.0)
        out[i] = ys[j] + f * (ys[j + 1] - ys[j])
    return out


class PlannedLeg:
    """motion: the trip's eased motion (curves.Motion; Route.AddLeg's EaseTimeOf and EaseAt): the leg's start and end
    times are its exact times at samples k0 and k1, and the time table is its arc at each entry's time. None: the
    samples' times, read across in straight lines (build-s1c)."""

    def __init__(self, kind, k0, k1, s, tpar, t, motion=None):
        self.kind, self.k0, self.k1 = kind, k0, k1
        t0 = motion.time_of(k0) if motion is not None else float(t[k0])
        t1 = motion.time_of(k1) if motion is not None else float(t[k1])
        self.t0, self.s0 = float(t0), float(s[k0])
        self.T = float(t1 - t0)
        self.length = float(s[k1] - s[k0])
        tq = self.t0 + self.T * np.arange(TABLE) / (TABLE - 1)
        sq = self.s0 + self.length * np.arange(TABLE) / (TABLE - 1)
        self.arcs = motion.at(tq)[0] if motion is not None else interp_scan(tq, t, s, k0, k1)
        self.params = interp_scan(sq, s, tpar, k0, k1)
        self.arcs[0], self.arcs[-1] = self.s0, self.s0 + self.length
        self.params[0], self.params[-1] = tpar[k0], tpar[k1]


def pose_at(spline, L, T):
    """Route.PoseAt: (position, heading in rad, path speed)."""
    x = 0.0 if L.T <= 0 else min(max(T / L.T, 0.0), 1.0) * (TABLE - 1)
    i = min(int(x), TABLE - 2)
    f = x - i
    s = L.arcs[i] + f * (L.arcs[i + 1] - L.arcs[i])
    speed = (L.arcs[i + 1] - L.arcs[i]) * (TABLE - 1) / L.T if L.T > 0 else 0.0
    x = 0.0 if L.length <= 0 else min(max((s - L.s0) / L.length, 0.0), 1.0) * (TABLE - 1)
    i = min(int(x), TABLE - 2)
    f = x - i
    u = L.params[i] + f * (L.params[i + 1] - L.params[i])
    p, d1, _ = spline.evaluate(u)
    return p[0], math.atan2(d1[0, 1], d1[0, 0]), speed


def exact_pose(leg, t_trip):
    """The pose straight from the winner's motion (no tables): the tables' own error."""
    if leg.motion is not None:
        s = float(leg.motion.at(t_trip)[0])
    else:
        s = np.interp(t_trip, leg.t, leg.path.s)
    u = np.interp(s, leg.path.s, leg.path.tpar)
    p, d1, _ = leg.spline.evaluate(u)
    return p[0], math.atan2(d1[0, 1], d1[0, 0])


def yaw_units(h):
    return int(round(h * YAW_UNITS / (2 * math.pi))) & 65535


def yaw_deg(h):
    return round(yaw_units(h) * 3600.0 / YAW_UNITS) / 10.0


def free_spot(g, sy, bd, start=None):
    """G2a's start: (point, heading) from start = (x, y, yaw_deg), else the entry spot from G2A_FROM, nose to the
    star."""
    if start is not None:
        x, y, yd = start
        return np.array([x, y], float), np.array([math.cos(math.radians(yd)), math.sin(math.radians(yd))])
    arc = ClusterArc(g.system(G2A_FROM), sy, Pace(1.0))
    P, _ = entry(sy, arc.h_end, bd.pos, g.cfg)
    return np.array(P, float), unit(-np.array(P, float))


# Live.ResumeTrip's spot for a free-start trip re-planned after a load (nothing of its start is in the save):
# RESUME_SHARE widest orbits out on the destination's bearing turned RESUME_TURN deg (geometry.entry's rule with the
# ship coming from the destination's side), nose to the star.
RESUME_SHARE = 1.25
RESUME_TURN = -20.0


def resume_spot(sy, bd, share=RESUME_SHARE, turn=RESUME_TURN):
    d = unit(np.array(bd.pos, float))
    p = rot(d, turn) * share * sy.shown_orbit
    return p, unit(-p)


# Round 4: the resume's spots, tried in order (Live's ResumeSpotShare and ResumeSpotTurnDeg) until a re-plan is long
# enough to hold the saved time to go within RESUME_SLACK s: the entry spot, the same ray out near the system edge
# (EdgeShare 1.5), then the ray across the star, near and far. None long enough: the longest is flown from its start
# and the log says how many seconds short it is. The ship is never slowed to make up the time.
RESUME_SPOTS = ((1.25, -20.0), (1.45, -20.0), (1.25, 160.0), (1.45, 160.0))
RESUME_SLACK = 2.0
# Live's 2.5 s ease-in at the resumed time: the clock goes 0 to 1 over it, so the trip takes about half of it longer
EASE_IN = 2.5


def saved_to_go(r, leg, fraction):
    """What the contract holds of a trip's time to go at (leg, fraction): the rest of the leg (776, 777: the leg in
    tenths), plus the seconds after it in whole seconds (779 bits 24-30, round 4)."""
    legs = r['legs']
    T = round(legs[leg]['seconds'] * 10.0) / 10.0
    f = round(fraction * 10000.0) / 10000.0
    after = min(127, max(0, round(sum(L['seconds'] for L in legs[leg + 1:]))))
    exact = (1.0 - fraction) * legs[leg]['seconds'] + sum(L['seconds'] for L in legs[leg + 1:])
    return (1.0 - f) * T + after, exact


def resume_match(g, sysname, dest, togo):
    """Live.ApplyResume's re-plans for a free-start trip after a load. The plan seconds wanted: togo less half the
    ease-in (the clock's smoothstep from 0 to 1 over EASE_IN s moves the plan half as far), so the time on the wall
    clock is togo. The first spot of RESUME_SPOTS whose plan is at least that less RESUME_SLACK s is gone on at its
    total less what is wanted (0 at least); else the longest, from its start."""
    want = togo - 0.5 * EASE_IN
    sy = g.system(sysname)
    bd = sy.body_named(dest)
    tries, best = [], None
    for i, (share, turn) in enumerate(RESUME_SPOTS):
        P, h = resume_spot(sy, bd, share, turn)
        r = plan(g, f'resume to {dest}', sysname, None, dest, start=(P, h))
        tries.append(dict(spot=i, share=share, turn=turn, start=r['start'], total_s=r['total_s'],
                          fails=r['winner']['fails'], ticks=r['cost']['ticks']))
        if best is None or r['total_s'] > best[1]['total_s']:
            best = (i, r)
        if r['total_s'] >= want - RESUME_SLACK:
            seek = min(max(r['total_s'] - want, 0.0), r['total_s'])
            return dict(tries=tries, spot=i, total_s=r['total_s'], seek=round(seek, 2),
                        left=round(r['total_s'] - seek, 2), matched=True, why='')
    i, r = best
    return dict(tries=tries, spot=i, total_s=r['total_s'], seek=0.0, left=r['total_s'], matched=False,
                why=f"the longest re-plan (spot {i}) is {r['total_s']} s, the saved trip had {togo:.1f} s to go: "
                    f"{want - r['total_s']:.1f} s short")


def resume_checks(g, trips, extra=()):
    """The round-4 desk check: each free-start trip saved at 10, 50 and 90 % of each leg, loaded, resumed. extra:
    more (label, system, dest, plan) to check (a logged trip)."""
    out = []
    cases = [(r['label'], r['system'], r['dest'], r) for r in trips if not r['orbit_start']] + list(extra)
    for label, sysname, dest, r in cases:
        for leg in range(len(r['legs'])):
            for fr in (0.1, 0.5, 0.9):
                togo, exact = saved_to_go(r, leg, fr)
                m = resume_match(g, sysname, dest, togo)
                wall = m['left'] + 0.5 * EASE_IN
                out.append(dict(trip=label, leg=leg, fraction=fr, exact_to_go=round(exact, 2), saved_to_go=round(togo, 2),
                                spot=m['spot'], replan_s=m['total_s'], seek=m['seek'], left=m['left'],
                                wall_left=round(wall, 2), off=round(wall - exact, 2), matched=m['matched'], why=m['why'],
                                tries=m['tries']))
    return out


def plan(g, label, sysname, origin, dest, start=None, relay=None):
    """relay: the relay keep for the turns (relay_keep); None in a relay's system gives that system's, as Live's
    GiveRelay does for every plan in the Normandy's system at system view."""
    sy = g.system(sysname)
    if relay is None and sy in set(g.host(c) for c in g.relay_clusters()):
        relay = relay_keep(g, sy)
    ba = sy.body_named(origin) if origin else None
    bd = sy.body_named(dest)
    pace = Pace(1.0)
    if ba is not None:
        A, hA = orbit_departure(sy, ba, bd.pos, DEPART_TURN_STOP)
        leg, info = open_leg(sy, 2, A, hA, 'planet', bd, 0.0, 0.0, pace, exclude=(ba,), min_turn=MIN_TURN)
    else:
        if isinstance(start, tuple) and len(start) == 2:
            A, hA = np.asarray(start[0], float), unit(start[1])
        else:
            A, hA = free_spot(g, sy, bd, start)
        leg, info = open_leg(sy, 2, A, hA, 'planet', bd, 0.0, 0.0, pace, min_turn=MIN_TURN, orbit_start=False,
                             relay=relay)
    win = [i for i in info if i.get('winner')][0]
    A, hA = leg.start, leg.h0          # a fallback may leave its orbit from another spot
    nticks, peak, ops = C.ticks(leg.plan_steps)
    W = leg.W
    pts = leg.pts
    knots = leg.spline.t
    s, tpar, t = leg.path.s, leg.path.tpar, leg.t
    n = len(s)
    ksplit = -1
    if len(pts) > 2:
        d = [float(np.hypot(*(np.asarray(pts[i]) - W))) for i in range(1, len(pts) - 1)]
        split = 1 + int(np.argmin(d))
        tw = knots[split]
        hit = np.nonzero(tpar >= tw)[0]
        ksplit = int(hit[0]) if len(hit) else -1
        if ksplit <= 0 or ksplit >= n - 1:
            ksplit = -1
    k0 = 1 if ba is not None else 2
    if ksplit > 0:
        legs = [PlannedLeg(k0, 0, ksplit, s, tpar, t, leg.motion), PlannedLeg(6, ksplit, n - 1, s, tpar, t, leg.motion)]
    else:
        legs = [PlannedLeg(k0, 0, n - 1, s, tpar, t, leg.motion)]
    rows, worst = [], [0.0, 0.0]
    for li, L in enumerate(legs):
        times = list(np.arange(0.0, L.T, STEP)) + [L.T]
        for T in times:
            p, h, v = pose_at(leg.spline, L, T)
            pe, he = exact_pose(leg, L.t0 + T)
            worst[0] = max(worst[0], float(np.hypot(*(p - pe))))
            worst[1] = max(worst[1], abs(math.degrees((h - he + math.pi) % (2 * math.pi) - math.pi)))
            rows.append(dict(leg=li, kind=L.kind, leg_time=round(float(T), 2), trip_time=round(L.t0 + float(T), 2),
                             x=round(float(p[0]), 2), y=round(float(p[1]), 2), yaw_deg=yaw_deg(h),
                             yaw_units=yaw_units(h), speed=round(float(v), 2)))
    return dict(label=label, system=sy.name, system_code=sy.code, origin=ba.name if ba else 'a free spot',
                origin_code=ba.world if ba else sy.code, orbit_start=ba is not None,
                dest=dest, dest_code=bd.world, start=[round(float(A[0]), 3), round(float(A[1]), 3)],
                start_yaw_deg=yaw_deg(math.atan2(hA[1], hA[0])), W=[round(float(W[0]), 3), round(float(W[1]), 3)],
                waypoints=[[round(float(q[0]), 3), round(float(q[1]), 3)] for q in pts], fixes=leg.fixes,
                total_s=round(leg.flown_time, 2), profile_s=round(leg.time, 2),
                jerk_seconds=leg.motion.tau if leg.motion is not None else 0.0,
                length=round(float(leg.path.length), 2), samples=n,
                candidates=info, winner=win,
                legs=[dict(kind=L.kind, k0=L.k0, k1=L.k1, start_s=round(L.t0, 2), seconds=round(L.T, 2),
                           length=round(L.length, 2)) for L in legs],
                table_error=dict(position=round(worst[0], 4), yaw_deg=round(worst[1], 4)),
                cost=dict(ticks=nticks, peak_tick_ops=peak, ops=ops, steps=len(leg.plan_steps)), poses=rows,
                shown_orbit=round(sy.shown_orbit, 3), star_r=round(sy.star_r, 3), rows=len(sy.bodies))


def run(ctx, g2a_start=None):
    g = ctx.gs['sem']
    out = []
    for (label, sysname, a, b) in TRIPS:
        if a == RELAY:
            P, nose, _, _ = relay_arrival(g, g.system(sysname))
            r = plan(g, label, sysname, None, b, start=(np.array(P, float), np.array(
                [math.cos(math.radians(nose)), math.sin(math.radians(nose))])), relay=relay_keep(g, g.system(sysname)))
            r['origin'] = 'the relay arrival'
        else:
            r = plan(g, label, sysname, a, b, start=g2a_start if a is None else None)
        w = r['winner']
        ctx.log(f"stage1 {label}: {len(r['legs'])} legs, {r['total_s']} s, fails {', '.join(w['fails']) or 'none'}")
        out.append(r)
    resumes = []
    seen = set()
    for (label, sysname, a, b) in TRIPS:
        if (sysname, b) in seen:
            continue
        seen.add((sysname, b))
        sy = g.system(sysname)
        bd = sy.body_named(b)
        P, h = resume_spot(sy, bd)
        r = plan(g, f'resume to {b}', sysname, None, b, start=(P, h))
        w = r['winner']
        resumes.append(dict(dest=b, dest_code=bd.world, start=r['start'], start_yaw_deg=r['start_yaw_deg'],
                            total_s=r['total_s'], legs=r['legs'], fails=w['fails'], flyby=w['flyby'],
                            run_out=w['run_out']))
    # the S20 retest's save (retest/logs/g2b-save.log): a free start from the park at (-110.39, -65.95), nose -8.4 deg,
    # to Veles, saved about 6 s into its first leg
    logged = plan(g, 'S20 save: park to Veles', 'Pax', None, 'Veles',
                  start=(np.array([-110.39, -65.95]), np.array([math.cos(math.radians(-8.4)), math.sin(math.radians(-8.4))])))
    checks = resume_checks(g, out, extra=[('S20 save: park to Veles', 'Pax', 'Veles', logged)])
    return dict(tolerance=TOLERANCE, layout='sem (the installed tables: LE1CP, Spectre Expansion Mod, Pinnacle Station)',
                director=ctx.director_name, trips=out, resumes=resumes, resume_checks=checks,
                logged=dict(label=logged['label'], total_s=logged['total_s'], legs=logged['legs'],
                            winner=logged['winner'].get('fallback') or logged['winner'].get('flyby') or 'plain'))


def cand_text(c):
    """One candidate as the class's log line gives it."""
    name = c.get('fallback') or ((c['flyby'] or 'no flyby') + (', run-out' if c.get('run_out') else ''))
    if c.get('completed'):
        name += ' (run again in full)'
    if c.get('out'):
        t = '' if c['T'] is None else f"{c['T']} s, "
        infl = f"infl {c['infl']}, " if c['out'] == 'slow' else ''
        return f"{name}: out ({c['out']}): {t}{infl}{'; '.join(c['fails'])}"
    r = 'none' if c['min_radius'] is None else f"{c['min_radius']} u at {c['min_radius_t']} s"
    return (f"{name}: {c['T']} s, infl {c['infl']}, yaw {c['yaw_peak']}, acc {c['ang_acc_peak']}, turns {c['abs']}, "
            f"first {c['first_turn']}, tightest turn {r}, top {c['top_speed']}, speed rounds {c['speed_rounds']}, "
            f"fails {', '.join(c['fails']) or 'none'}")


def sweep(ctx):
    """Every trip Stage 1 can plan in the sem layout: each orbit to each other orbit of a system (spheres and the
    Citadel the map can show), and a free start at the resume spot to each of them. Pass counts, the reasons, and the
    time percentiles, so a change of the rules is judged on all trips, not three."""
    g = ctx.gs['sem']
    rows = []
    hosts = set(g.host(c) for c in g.relay_clusters())
    for sy in g.systems:
        bodies, names = [], set()
        for b in sy.bodies:
            # plan() finds a body by its name: a name two rows share is planned once
            if b.kind in ('sphere', 'citadel') and not b.never and b.name not in names:
                bodies.append(b)
                names.add(b.name)
        arrival = None
        if sy in hosts:
            P, nose, _, _ = relay_arrival(g, sy)
            arrival = (np.array(P, float), np.array([math.cos(math.radians(nose)), math.sin(math.radians(nose))]))
            keep = relay_keep(g, sy)
        for b in bodies:
            for a in [None] + bodies + ([RELAY] if arrival is not None else []):
                if a is b:
                    continue
                if a is None:
                    P, h = resume_spot(sy, b)
                    r = plan(g, '', sy.name, None, b.name, start=(P, h))
                elif a is RELAY:
                    r = plan(g, '', sy.name, None, b.name, start=arrival, relay=keep)
                else:
                    r = plan(g, '', sy.name, a.name, b.name)
                w = r['winner']
                rows.append(dict(system=sy.name, origin=a if a is RELAY else (a.name if a else None), dest=b.name,
                                 T=r['total_s'],
                                 length=r['length'], fails=w['fails'], out=w.get('out'), run_out=w['run_out'],
                                 flyby=w['flyby'], fallback=w.get('fallback'), turn=bool(w.get('turn')),
                                 min_radius=w.get('min_radius'),
                                 candidates=len(r['candidates']),
                                 built=sum(1 for c in r['candidates'] if c.get('out') != 'screened'),
                                 ticks=r['cost']['ticks'], ops=r['cost']['ops'], peak=r['cost']['peak_tick_ops']))
    return dict(layout='sem', rows=rows)


def sweep_text(res):
    from collections import Counter
    o = ['Stage 1 sweep (live travel): every in-system trip of the sem layout planned with the route rules of',
         f'openleg.py (tight turn under {MIN_TURN_RADIUS:g} units, slow limit {SLOW_GRACE:g} s + length / '
         f'{SLOW_SPEED:g} u/s, run-out variant {RUN_OUT:g} units bent {RUN_OUT_BEND:g} deg, spiral shrink '
         f'{SPIRAL_SHRINK:g}).', '']
    for kind, sel in (('orbit to orbit', lambda r: r['origin'] not in (None, RELAY)),
                      ('free start at the resume spot', lambda r: r['origin'] is None),
                      ('relay arrival (the spot and nose the director parks the ship at after a jump)',
                       lambda r: r['origin'] == RELAY)):
        rs = [r for r in res['rows'] if sel(r)]
        if not rs:
            continue
        T = np.array([r['T'] for r in rs])
        ok = [r for r in rs if not r['fails']]
        why = Counter()
        for r in rs:
            for f in r['fails']:
                why[f.split(' ')[0] if not f[0].isdigit() else 'inflections'] += 1
        o.append(f'{kind}: {len(rs)} trips, {len(ok)} pass; winners by run-out {sum(1 for r in rs if r["run_out"])}, '
                 f'by flyby {sum(1 for r in rs if r["flyby"])}, by a fallback '
                 f'{sum(1 for r in rs if r.get("fallback") and not r.get("turn"))}, by a turn '
                 f'{sum(1 for r in rs if r.get("turn"))}, out of the race (slow) {sum(1 for r in rs if r["out"])}')
        o.append('  time s: ' + ', '.join(f'p{q} {np.percentile(T, q):.1f}' for q in (10, 50, 90, 99)) +
                 f', max {T.max():.1f}; over 120 s {(T > 120).sum()}, over 300 s {(T > 300).sum()}')
        if ok:
            To = np.array([r['T'] for r in ok])
            o.append('  passing trips, time s: ' + ', '.join(f'p{q} {np.percentile(To, q):.1f}' for q in (50, 90, 99))
                     + f', max {To.max():.1f}')
        o.append('  fails among the winners: ' + ', '.join(f'{k} {v}' for k, v in why.most_common()))
        if all('ticks' in r for r in rs):
            tk = np.array([r['ticks'] for r in rs], float)
            ops = np.array([r['ops'] for r in rs], float)
            pk = max(r['peak'] for r in rs)
            o.append('  planner cost in game (cost.py, the class\'s StepCost and Step): ticks at ' +
                     f'{C.STEP_BUDGET} ops a tick p50 {np.percentile(tk, 50):.0f}, p90 {np.percentile(tk, 90):.0f}, '
                     f'max {tk.max():.0f} ({tk.max() / C.FPS:.1f} s at {C.FPS:g} fps); operations p50 '
                     f'{np.percentile(ops, 50) / 1e6:.2f} M, p90 {np.percentile(ops, 90) / 1e6:.2f} M, max '
                     f'{ops.max() / 1e6:.2f} M (CPU {ops.max() / C.OPS_PER_MS / 1000:.2f} s at S7\'s rate); peak a '
                     f'tick {pk}; candidates built p50 {np.percentile([r["built"] for r in rs], 50):.0f}, max '
                     f'{max(r["built"] for r in rs)}')
            dear = sorted(rs, key=lambda r: -r['ops'])[:5]
            o.append('  the dearest plans: ' + '; '.join(f"{r['system']} {r['origin'] or 'free'} to {r['dest']} "
                                                       f"{r['ticks']} ticks {r['ops'] / 1e6:.1f} M" for r in dear))
        worst = sorted(rs, key=lambda r: -r['T'])[:8]
        o.append('  the slowest: ' + '; '.join(f"{r['system']} {r['origin'] or 'free'} to {r['dest']} {r['T']} s"
                                               for r in worst))
        o.append('')
    if res.get('resume_checks'):
        o.append('Resume time check (round 4): each free-start trip saved at 10, 50 and 90 % of each leg, then loaded. The')
        o.append('contract keeps the rest of the saved leg (776, 777 in tenths) and the seconds after it (779 bits 24-30,')
        o.append('whole seconds); Live re-plans from the resume spots in turn (RESUME_SPOTS: share of the widest orbit,')
        o.append(f'turn off the destination\'s bearing) until a plan is at least the saved time to go less {RESUME_SLACK:g} s,')
        o.append(f'and goes on that far from its end, less half the {EASE_IN:g} s ease-in (the clock\'s smoothstep moves the')
        o.append('plan half as far as the wall clock). "wall" is the plan seconds left plus that half; "off" is wall less')
        o.append('the exact time the saved trip had left.')
        if res.get('logged'):
            lg = res['logged']
            o.append(f"  {lg['label']}: planned {lg['total_s']} s ({lg['winner']}), legs "
                     + ', '.join(f"kind {L['kind']} {L['seconds']} s" for L in lg['legs']))
        for c in res['resume_checks']:
            o.append(f"  {c['trip']}, leg {c['leg']} at {c['fraction']:.0%}: exact {c['exact_to_go']} s, saved "
                     f"{c['saved_to_go']} s; spot {c['spot']} re-plan {c['replan_s']} s, on at {c['seek']} s, left "
                     f"{c['left']} s, wall {c['wall_left']} s, off {c['off']:+} s"
                     + ('' if c['matched'] else f"; NOT MATCHED: {c['why']}"))
        o.append('')
    return '\n'.join(o) + '\n'


def text(res):
    o = ['Stage 1 reference legs (live travel, ai-docs/60-live-travel): what GalaxyMapNormandyRoute should plan in game',
         'for the two gate trips (D10), from tools/live-travel (openleg.py rules, Route.Finish split, Route.PoseAt tables).',
         f"Layout: {res['layout']}. Director settings: {res['director']}. Pace 100 %, yaw cap {YAW_CAP:g} deg/s, "
         'body cap 12,',
         'yaw acceleration cap 2 deg/s2, v 45, a 8.',
         f'Jerk limit (spike S20, R6): the ship flies each trip\'s speed profile averaged over the last '
         f'{JERK_SECONDS:g} s (curves.Motion, the',
         'class\'s EaseAt): every change of acceleration spread over that time, the speed and the acceleration 0 '
         'together at the start and the stop,',
         f'the trip {JERK_SECONDS:g} s longer. The candidates\' times are their profiles\' own (the search\'s, as '
         'before); the total, the legs and',
         'the poses below are the flown motion\'s.',
         f'Tight-turn rule (open legs): no turn radius under {MIN_TURN_RADIUS:g} map units, but in the first and last '
         f'{NO_PIVOT_EDGE:g} s at an orbit; "tightest turn"',
         'is the smallest radius outside those seconds and when it comes. Slow rule: a candidate whose time at any '
         f'speed profile passes {SLOW_GRACE:g} s + length / {SLOW_SPEED:g} u/s',
         'is out of the race. A candidate no quicker at any profile than the best that passes is skipped (out: '
         'skipped). The run-out is a variant',
         f'of the no-flyby candidate ({RUN_OUT:g} units along the start heading, bent {RUN_OUT_BEND:g} deg to '
         'starboard), out when it bends more often than the way without it.',
         '',
         'Tolerance (a game run against these lines; the class computes in 32-bit floats, this in 64-bit):']
    for k, v in res['tolerance'].items():
        o.append(f'  {k}: {v}')
    o += ['',
          'How to compare: live_call LiveDebugPlan(<dest code>) at the origin, then LiveDebugStatus (or the "Live: plan"',
          'lines in the log) for the candidates, legs and times; LiveDebugGo, then each "Live: pose leg i/n kind k t/T s',
          '(f) at (x, y) yaw d deg, speed v" line against the row here with the nearest leg time. The game\'s clock eases',
          'in over the first 2 s, so match by leg time, never by wall time.', '']
    for r in res['trips']:
        w = r['winner']
        o.append(f"{r['label']} ({r['system']} {r['system_code']}): {r['origin']} {r['origin_code']} -> {r['dest']} "
                 f"{r['dest_code']}")
        o.append(f"  system: {r['rows']} rows, star radius {r['star_r']}, widest orbit shown {r['shown_orbit']}")
        o.append(f"  start {'in orbit' if r['orbit_start'] else 'at a free spot, at rest,'} at ({r['start'][0]}, "
                 f"{r['start'][1]}) yaw {r['start_yaw_deg']} deg; spiral point W ({r['W'][0]}, {r['W'][1]})")
        o.append(f"  winner: {cand_text(w)}")
        for i, c in enumerate(r['candidates']):
            o.append(f"    candidate {i}: {cand_text(c)}" + ('  <- winner' if c.get('winner') else ''))
        o.append(f"  waypoints ({len(r['waypoints'])}): " + ' '.join(f'({x}, {y})' for x, y in r['waypoints']))
        o.append(f"  total {r['total_s']} s (the profile {r['profile_s']} s, eased over {r['jerk_seconds']:g} s), "
                 f"{r['length']} units, {r['samples']} samples")
        for i, L in enumerate(r['legs']):
            o.append(f"  leg {i}: kind {L['kind']}, from {L['start_s']} s, {L['seconds']} s, {L['length']} units "
                     f"(samples {L['k0']}-{L['k1']})")
        te = r['table_error']
        o.append(f"  table error (256 entries vs the samples): {te['position']} units, {te['yaw_deg']} deg")
        o.append('  leg kind  leg_t  trip_t        x        y    yaw   speed')
        for p in r['poses']:
            o.append(f"  {p['leg']:3d} {p['kind']:4d} {p['leg_time']:6.2f} {p['trip_time']:7.2f} {p['x']:8.2f} "
                     f"{p['y']:8.2f} {p['yaw_deg']:6.1f} {p['speed']:7.2f}")
        o.append('')
    if res.get('resumes'):
        o.append('Resume after a load (Live.ResumeTrip, a free-start trip: nothing of its start is in the save): the '
                 'trip is planned again')
        o.append(f'from the resume spot, {RESUME_SHARE:g} widest orbits out on the destination\'s bearing turned '
                 f'{RESUME_TURN:g} deg, nose to the star. The ship goes on')
        o.append('that far from the end of this plan that the saved time to go is left (HOWTO-live.txt, RESUME).')
        for r in res['resumes']:
            o.append(f"  to {r['dest']} {r['dest_code']}: from ({r['start'][0]}, {r['start'][1]}) yaw "
                     f"{r['start_yaw_deg']} deg: {r['total_s']} s, legs "
                     + ', '.join(f"kind {L['kind']} {L['seconds']} s" for L in r['legs'])
                     + f"; {(r['flyby'] or 'no flyby') + (', run-out' if r['run_out'] else '')}, fails "
                     f"{', '.join(r['fails']) or 'none'}")
        o.append('')
    if res.get('resume_checks'):
        o.append('Resume time check (round 4): each free-start trip saved at 10, 50 and 90 % of each leg, then loaded. The')
        o.append('contract keeps the rest of the saved leg (776, 777 in tenths) and the seconds after it (779 bits 24-30,')
        o.append('whole seconds); Live re-plans from the resume spots in turn (RESUME_SPOTS: share of the widest orbit,')
        o.append(f'turn off the destination\'s bearing) until a plan is at least the saved time to go less {RESUME_SLACK:g} s,')
        o.append(f'and goes on that far from its end, less half the {EASE_IN:g} s ease-in (the clock\'s smoothstep moves the')
        o.append('plan half as far as the wall clock). "wall" is the plan seconds left plus that half; "off" is wall less')
        o.append('the exact time the saved trip had left.')
        if res.get('logged'):
            lg = res['logged']
            o.append(f"  {lg['label']}: planned {lg['total_s']} s ({lg['winner']}), legs "
                     + ', '.join(f"kind {L['kind']} {L['seconds']} s" for L in lg['legs']))
        for c in res['resume_checks']:
            o.append(f"  {c['trip']}, leg {c['leg']} at {c['fraction']:.0%}: exact {c['exact_to_go']} s, saved "
                     f"{c['saved_to_go']} s; spot {c['spot']} re-plan {c['replan_s']} s, on at {c['seek']} s, left "
                     f"{c['left']} s, wall {c['wall_left']} s, off {c['off']:+} s"
                     + ('' if c['matched'] else f"; NOT MATCHED: {c['why']}"))
        o.append('')
    return '\n'.join(o) + '\n'
