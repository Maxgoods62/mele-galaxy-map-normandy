# Open legs (leg kinds 1, 2, 6, 7, 8): start pose, at most one flyby, end pose; at most one
# inflection; at most 6 candidates in a fixed order (no flyby, then one flyby of each of the 5 biggest bodies near the
# way); the winner is the quickest that meets the caps. Departures from orbit leave along the orbit's tangent with the
# planet to port and turn to starboard first; approaches into orbit come in on a curve that keeps the planet about
# 35 deg to port over their last stretch (a logarithmic spiral round the planet).
# Route rules: a leg from an orbit to a stop (an orbit, or a spot by the star)
# leaves with the goal only DEPART_TURN_STOP deg to starboard (a leg that ends under way, at the edge or the relay,
# keeps DEPART_TURN). The run-out is a variant, not a rule: a leg that starts and ends at rest (from an orbit or a free
# spot) is built both ways, without it and with a first point RUN_OUT units along its start heading, bent RUN_OUT_BEND
# deg to starboard, and the normal winner rule picks. The run-out variant is built only when that point clears the
# star's keep-out and every other body's, and it leaves the race when it bends more often than the way without it.
# Kinds 1, 2, 6 and 8 keep the tight-turn and slow rules (curves.py MIN_TURN_RADIUS, SLOW_*): no turn radius under 15
# units outside the orbit seconds (a candidate that breaks it fails "tight turn"; nothing slows the ship to meet it),
# and a candidate slower than the slow limit at any of its speed profiles is out of the race (it can win only when
# every candidate is). A candidate whose time at any profile is already no quicker than the best that passes is
# skipped (it cannot win). The approach spiral's start is picked for the widest way in from the ship's pose (the
# tightest turn of the Hermite curve from that pose to the spiral start), and the spiral is shortened when the ship
# starts close to its destination (SPIRAL_SHRINK). A free start at rest beside the star or a planet keeps only the room
# it has (geometry.start_keep), and tries the turns last when they did not come first; a leg into an orbit whose winner
# takes over FAIL_LONG is searched a second time with smaller keep-outs (SECOND_SHARE).
import math

import numpy as np

from .curves import (Spline, Path, unit, rot, cross, inflections, sample_time, motion_numbers, turn_radius_numbers,
                     slow_limit, plan_speed, ease_motion, MIN_TURN_RADIUS)
from .geometry import (Leg, candidates, keep_out, orbit_dist, pass_distance, seen_bodies, star_keep, start_keep,
                       start_inside, drawn_bodies, KEEP_IN)
from . import cost as C

MAX_CANDIDATES = 6
DEPART_TURN = 50.0       # deg: from orbit, the goal starts this far to starboard of the nose
DEPART_TURN_STOP = 30.0  # deg: the same for a leg that ends at rest (orbit to orbit): at 50 its turn out of orbit came
                         # while the ship was still slow
RUN_OUT = 15.0           # map units: the run-out variant's first point, this far along the start heading
RUN_OUT_BEND = 5.0       # deg: the run-out point is bent this far to starboard (out of an orbit: away from the planet)
RULE_KINDS = (1, 2, 6, 8)  # the tight-turn and slow rules
APPROACH_PORT = 35.0     # deg: the destination's bearing off the nose (to port) on the approach spiral
APPROACH_ARC = 60.0      # deg of spiral round the planet before the orbit point
SPIRAL_SHRINK = 0.5      # the spiral start is no farther from the planet than this share of the distance from the point
                         # the way in starts at (never under 1.05 orbit radii): a ship that starts near its destination
                         # (a moon next to its planet) comes in on a shorter spiral instead of a loop round a far one
WIDE_SAMPLES = 32        # steps of the Hermite curve that measures a way in's tightest turn
YAW_SLACK = 0.5          # deg/s over the cap still accepted
MAX_INFLECTIONS = 1
OUT_FAILS = 99           # a candidate out of the race for the slow rule counts as this many fails
# Fallback search (see FALLBACKS below the helpers)
FALLBACK_FULL = 6        # at most this many FALLBACKS are built in full (path, speed profiles, checks) for one leg
SCREEN_SAMPLES = 8       # points a spline segment the screen looks at
SCREEN_EDGE = 6.0        # map units at an orbit end where the screen's tight-turn test does not look (the 5 s of the
                         # rule cover 2-5 units there)
GEOMETRY_OUT = True      # the first candidates too leave the race at once on a check of their path alone (it cannot
                         # change a winner that passes; when none passes, see open_leg's end)
SCREEN_FIXED = True      # on: a spline that would need a keep-out fix is screened like any other (its fixes seldom save it)
SWING_RADII = (20.0, 28.0)  # map units: the swings' turn radius, tried in this order
SWING_TRIES = 3          # swings built in full a radius, at most
SWING_LIST = 16          # the shortest swings kept a radius (the clear test then the screen pick among them)
SWING_DEPARTURES = (10.0, 30.0, 50.0, 70.0, 90.0, 110.0)  # deg: the departure turns a swing from an orbit tries
SWING_ARC_STEP = 45.0    # deg of turn between two swing waypoints, at most
SWING_GAP = 4.0          # map units: the closest two swing waypoints may be
SWING_LEAD = 12.0        # map units of straight before W after a last turn to starboard
SWING_BOWS = (0.0, 0.06)  # a same-way swing's straight bowed by this share of its length: tried in this order, the
                         # first the screen keeps is built
SWING_CLEAR_STEP = 2.0   # map units between two points of the swing's clear test
COMPLETE = 2             # when nothing passes, this many first candidates out on their path are run in full again
FAIL_LONG = 120.0        # s: when nothing passes, a winner over this is taken only when every candidate is; a candidate
                         # that passes but takes longer does not end the search
SECOND_SHARE = 0.6       # a leg into an orbit whose winner is over FAIL_LONG is searched again with this share of every
                         # keep-out
TURN_MARGIN = 2.0        # deg: a fallback's path turning less than the leg's minimum by this much leaves the race at once
DEPART_STEPS = (0, 20, -20, 40, -40, 60, -60, 80, -80, 100, -100, 120, -120, 140, -140, 160, -160, 180)
# Turns (for a start at rest off an orbit whose destination lies behind the nose, the relay arrival above
# all): before the first candidates, a turn of radius R one way from the start pose, then one circular arc into the
# approach spiral's start W with W's heading (a bi-arc). The ship swings round in two smooth arcs instead of the
# spline kinking to point at a goal behind it.
TURN_FIRST = 90.0        # deg: the destination at least this far off a free start's nose (either side) tries the turns
TURN_SIDES = (1, -1)     # the first turn's way: starboard, then port
TURN_RADII = (20.0, 30.0)  # map units: the first turn's radius, tried in this order a side
TURN_SCAN = (20.0, 340.0, 5.0)  # deg: the first turn's angle is scanned from, to, by (a root of W's heading between)
TURN_BISECT = 12         # halvings that pin a root
TURN_WIDE = (20.0, 2.5)  # the second arc's radius: at least this many units, at most this many shown orbits
TURN_TRIES = 4           # turns built in full, at most
TURN_ARC_STEP = 30.0     # deg of turn between two waypoints of either arc, at most
TURN_SEG = 40.0          # map units between two waypoints of the second arc, at most
TURN_RELAY_RETRY = 0.5    # when no way passes: the turns refused for the relay once more, at this share of that distance
TURN_RELAY_SHARE = 0.55  # a turn's waypoints stay this share of the relay's hover radius off the relay (relay systems)
TURN_KEEP_IN = 1.6       # widest orbits: the screen's edge for a turn's waypoints (the build pulls the path in to KEEP_IN)


def _ang(v):
    return math.atan2(v[1], v[0])


def _dir(a):
    return np.array([math.cos(a), math.sin(a)])


def arc_end(p0, h0, p1):
    """Heading at p1 of the circle tangent to h0 at p0 through p1 (a single-sense curve, no inflection)."""
    c = np.asarray(p1, float) - np.asarray(p0, float)
    return _dir(2 * _ang(c) - _ang(h0))


def arc_start(p0, p1, h1):
    """Heading at p0 of the circle through p0 that reaches p1 with heading h1."""
    c = np.asarray(p1, float) - np.asarray(p0, float)
    return _dir(2 * _ang(c) - _ang(h1))


def _turn(a, b):
    return abs(math.degrees((_ang(b) - _ang(a) + math.pi) % (2 * math.pi) - math.pi))


def orbit_departure(sy, body, goal, turn=None):
    """Start pose in orbit of body: on the orbit circle (radius orbit_dist), heading along the tangent with the planet
    to port, placed so that the goal is `turn` deg (default DEPART_TURN; DEPART_TURN_STOP for a leg that ends at rest)
    to starboard of the nose. Turned by 20 deg steps (up to 80) when that spot is inside another body's keep-out."""
    if turn is None:
        turn = DEPART_TURN
    c = np.array(body.pos, float)
    ro = orbit_dist(body)
    gamma = math.degrees(math.atan2(goal[1] - c[1], goal[0] - c[0]))
    best = None
    for step in (0, 20, -20, 40, -40, 60, -60, 80, -80):
        phi = gamma - turn + 90.0 + step
        q = c + ro * np.array([math.cos(math.radians(phi)), math.sin(math.radians(phi))])
        h = rot(np.array([math.cos(math.radians(phi)), math.sin(math.radians(phi))]), -90.0)
        clear = min([np.linalg.norm(np.array(b.pos) - q) - keep_out(sy, b) for b in sy.bodies
                     if b is not body and keep_out(sy, b) > 0] or [1e9])
        if best is None or (clear > 0 >= best[0]):
            best = (clear, q, h, step)
        if clear > 0:
            break
    return best[1], best[2]


def orbit_departure_clear(sy, body, goal, turn):
    """A fallback's start in orbit of body: orbit_departure's spot and heading for `turn`, turned in 20 deg steps (up to
    180, either way) until the spot is clear of every other body's keep-out and of the star's (by 0.5 units, the
    checks' slack); the clearest spot when none is."""
    c = np.array(body.pos, float)
    ro = orbit_dist(body)
    gamma = math.degrees(math.atan2(goal[1] - c[1], goal[0] - c[0]))
    best = None
    for step in DEPART_STEPS:
        phi = gamma - turn + 90.0 + step
        q = c + ro * np.array([math.cos(math.radians(phi)), math.sin(math.radians(phi))])
        h = rot(np.array([math.cos(math.radians(phi)), math.sin(math.radians(phi))]), -90.0)
        clear = math.hypot(q[0], q[1]) - star_keep(sy) + 0.5
        for b in sy.bodies:
            k = keep_out(sy, b)
            if b is not body and k > 0:
                clear = min(clear, math.hypot(b.pos[0] - q[0], b.pos[1] - q[1]) - k)
        if best is None or clear > best[0]:
            best = (clear, q, h)
        if clear > 0:
            break
    return best[1], best[2]


def way_in_tightest(p0, h0, p1, h1, n=WIDE_SAMPLES):
    """The largest |curvature| of the cubic Hermite curve from p0 (heading h0) to p1 (heading h1), with tangents of the
    chord's length (a two-point clamped spline), at n + 1 evenly spaced parameters: how tight the way in is."""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    d = max(float(math.hypot(p1[0] - p0[0], p1[1] - p0[1])), 1e-3)
    m0, m1 = unit(h0) * d, unit(h1) * d
    kmax = 0.0
    for i in range(n + 1):
        u = i / n
        d1 = 6 * (u * u - u) * p0 + (3 * u * u - 4 * u + 1) * m0 + 6 * (u - u * u) * p1 + (3 * u * u - 2 * u) * m1
        d2 = (12 * u - 6) * p0 + (6 * u - 4) * m0 + (6 - 12 * u) * p1 + (6 * u - 2) * m1
        sp = max(math.hypot(d1[0], d1[1]), 1e-9)
        kmax = max(kmax, abs(d1[0] * d2[1] - d1[1] * d2[0]) / (sp * sp * sp))
    return kmax


def approach_spiral(body, prev, prev_heading=None, port=APPROACH_PORT, arc=APPROACH_ARC, shrink=SPIRAL_SHRINK, sy=None):
    """End pose in orbit of body and one waypoint on the spiral before it: on a logarithmic spiral round the planet
    whose tangent keeps the planet `port` deg to port, ending at orbit_dist. The spiral starts `arc` deg before the end,
    or nearer when prev is close: never farther from the planet than SPIRAL_SHRINK of prev's distance (at least 1.05
    orbit radii). Of the 24 spiral starts (15 deg steps), the one kept is, with prev_heading (the ship's heading at
    prev), the one whose way in from (prev, prev_heading) is wide enough (way_in_tightest under 1 / MIN_TURN_RADIUS),
    else the least tight, then the one whose tangent best faces the ship coming from prev; without prev_heading (after a
    flyby, out of a relay), the one that best faces it. Returns (end point, end heading, spiral waypoint, tangent at
    the waypoint). shrink: SPIRAL_SHRINK unless a fallback gives its own. sy (fallbacks): a start whose end point B or
    first point W is inside the star's keep-out (by more than 0.5 units) is kept only when every start is."""
    c = np.array(body.pos, float)
    ro = orbit_dist(body)
    cot = 1.0 / math.tan(math.radians(port))
    rw = ro * math.exp(cot * math.radians(arc))
    near = shrink * math.hypot(prev[0] - c[0], prev[1] - c[1])
    if near < rw:
        rw = max(1.05 * ro, near)
        arc = math.degrees(math.log(rw / ro) / cot)
    best = None
    for k in range(24):
        thB = math.radians(15.0 * k)
        # the ship circles the planet with the planet to port: its bearing round the planet falls (yaw sense), so
        # the spiral point `arc` before the end sits `arc` further on in angle
        thW = thB + math.radians(arc)
        W = c + rw * np.array([math.cos(thW), math.sin(thW)])
        B = c + ro * np.array([math.cos(thB), math.sin(thB)])
        hW = rot(unit(c - W), port)              # planet `port` deg to port of the nose
        hB = rot(unit(c - B), port)
        face = _turn(unit(W - np.asarray(prev)), hW)
        inside = 0
        if sy is not None:
            sk = star_keep(sy) - 0.5
            inside = int(math.hypot(B[0], B[1]) < sk) + int(math.hypot(W[0], W[1]) < sk)
        if prev_heading is not None:
            km = way_in_tightest(prev, prev_heading, W, hW)
            tight = km * MIN_TURN_RADIUS > 1.0
            miss = (inside, tight, km if tight else 0.0, face)
        else:
            miss = (inside, False, 0.0, face)
        if best is None or miss < best[0]:
            best = (miss, B, hB, W, hW)
    return best[1], best[2], best[3], best[4]


def star_detour(sy, a, b, sense=-1):
    """A waypoint round the star when the chord a-b passes inside 1.2 star keep-outs: on a circle of 1.35 keep-outs,
    on the side that keeps the star on the turn's inside (sense -1: port, the approach spiral's sense). None when the
    chord is clear."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    u = unit(b - a)
    t = float(np.clip(np.dot(-a, u), 0, np.linalg.norm(b - a)))
    if np.linalg.norm(a + t * u) >= 1.2 * star_keep(sy):
        return None
    side = rot(u, 90.0) if sense < 0 else rot(u, -90.0)
    return side * 1.35 * star_keep(sy)


def corridor_bodies(sy, start, end, exclude=()):
    """Bodies worth one flyby: always-shown spheres and the Citadel near the way (the corridor test)."""
    seg = np.array(end, float) - np.array(start, float)
    L0 = float(np.linalg.norm(seg))
    out = []
    for b in candidates(sy, exclude):
        w = np.array(b.pos) - np.array(start)
        along = float(np.dot(w, seg)) / max(L0, 1e-6)
        off = abs(cross(unit(seg), w))
        if -0.15 * L0 <= along <= 1.15 * L0 and off <= max(0.55 * L0, 40):
            out.append(b)
    return out[:MAX_CANDIDATES - 1]


def end_heading_into(prev, end, mix=0.5):
    """Toward a relay: from the last waypoint, bent outward."""
    return unit(unit(np.asarray(end) - np.asarray(prev)) + mix * unit(end))


def run_out_point(sy, start, heading, origin=None, free_rest=False):
    """The run-out variant's first point: RUN_OUT along heading, bent RUN_OUT_BEND deg to starboard; None when it is
    inside the star's keep-out or another body's (origin: the planet the leg leaves, not counted; free_rest: the
    keep-outs the start rule leaves)."""
    q = np.asarray(start, float) + RUN_OUT * rot(unit(heading), RUN_OUT_BEND)
    k = star_keep(sy)
    if math.hypot(q[0], q[1]) < (start_keep(k, (0.0, 0.0), sy.star_r, start, heading, True) if free_rest else k):
        return None
    for b in sy.bodies:
        k = keep_out(sy, b)
        if b is origin or k <= 0:
            continue
        if free_rest:
            k = start_keep(k, b.pos, b.r, start, heading)
        if math.hypot(b.pos[0] - q[0], b.pos[1] - q[1]) < k:
            return None
    return q


def _first_sign(path):
    """openleg's first-turn test: the curvature's sign 4 units along the path (0 on a path of 20 samples or fewer)."""
    return float(np.sign(path.kappa[int(4 / path.ds)])) if len(path.kappa) > 20 else 0.0


def _evaluate(sy, leg, info, pace, rules, orbit_start, orbit_end, min_turn, best_pass, v0, v1, geometry_out=False):
    """A built candidate through the class's tests in its order: the slow and skip tests profile by profile, then the
    checks. geometry_out (fallbacks): a check of the path alone (keep-out, inflections, first turn, turning) fails it
    before its speed profile, and the tight-turn rule after its first profile (a tight point outside the orbit seconds
    there stays outside them when later rounds slow the ship); it leaves the race ('geometry'). Returns the profile it
    stopped at (None: it ran to its checks; -1: before any profile), for cost.py."""
    infl = info['infl']
    if geometry_out:
        why = []
        if leg.violations:
            why.append('keep-out ' + ','.join(n for n, _, _ in leg.violations))
        if infl > MAX_INFLECTIONS:
            why.append(f'{infl} inflections')
        if orbit_start and _first_sign(leg.path) < 0:
            why.append('first turn to port')
        turning = float(np.degrees(np.sum(np.abs(np.diff(np.unwrap(leg.path.heading))))))
        if turning < min_turn - TURN_MARGIN:
            why.append(f'turns {turning:.0f} < {min_turn:.0f}')
        if why:
            info.update(out='geometry', T=None, fails=why)
            return -1
    limit = slow_limit(leg.path.length, pace) if rules else float('inf')
    stop = None
    for j, tj in enumerate(leg.profile_times):
        if best_pass is not None and tj >= best_pass[0].time:
            info.update(out='skipped', T=round(tj, 2), fails=[f'{tj:.1f} s at profile {j}, no quicker than '
                                                               f'{best_pass[0].time:.1f} s'])
            return j
        if tj > limit:
            # its numbers become those of that profile (the class stops there)
            leg.v, leg.lim, leg.t, leg.speed_rounds = plan_speed(leg.path, drawn_bodies(sy), pace, v0=v0, v1=v1,
                                                                 rounds=j)
            leg.motion = ease_motion(leg.path, leg.v, leg.t, v0, v1, pace)
            info.update(out='slow', T=round(leg.time, 2),
                        fails=[f'slow {tj:.1f} s at profile {j} (limit {limit:.1f} s)'])
            return j
        if j == 0 and geometry_out and rules:
            v_, l_, t0, _ = plan_speed(leg.path, drawn_bodies(sy), pace, v0=v0, v1=v1, rounds=0)
            rad0, rad0_t = turn_radius_numbers(leg.path, t0, orbit_start, orbit_end)
            if rad0 < MIN_TURN_RADIUS:
                info.update(out='geometry', T=round(float(t0[-1]), 2),
                            fails=[f'tight turn {rad0:.1f} u at {rad0_t:.1f} s (profile 0)'])
                return 0
    tg, px, py, hd, vt = sample_time(leg.path, leg.v, leg.t)
    m = motion_numbers(tg, px, py, hd, seen_bodies(sy), hide_start=0.0)
    top = float(leg.v.max())
    rad, rad_t = turn_radius_numbers(leg.path, leg.t, orbit_start, orbit_end)
    first = _first_sign(leg.path)
    fails = []
    if leg.violations:
        fails.append('keep-out ' + ','.join(n for n, _, _ in leg.violations))
    if infl > MAX_INFLECTIONS:
        fails.append(f'{infl} inflections')
    if m['yaw_peak'] > pace.yaw_max + YAW_SLACK:
        fails.append(f"yaw {m['yaw_peak']:.1f}")
    if pace.yaw_acc_max and m['ang_acc_peak'] > pace.yaw_acc_max + 0.05:
        fails.append(f"yaw acc {m['ang_acc_peak']:.2f}")
    if abs(m['abs']) < min_turn:
        fails.append(f"turns {m['abs']:.0f} < {min_turn:.0f}")
    if orbit_start and first < 0:
        fails.append('first turn to port')
    if rules and rad < MIN_TURN_RADIUS:
        fails.append(f'tight turn {rad:.1f} u at {rad_t:.1f} s')
    info.update(T=round(leg.time, 2), yaw_peak=round(m['yaw_peak'], 2), ang_acc_peak=round(m['ang_acc_peak'], 2),
                abs=round(m['abs'], 1), first_turn='starboard' if first > 0 else ('port' if first < 0 else 'straight'),
                fastest_body=[round(m['fastest_body'][0], 1), m['fastest_body'][1],
                              round(m['fastest_body'][2], 1)],
                top_speed=round(top, 2), min_radius=None if rad == float('inf') else round(rad, 1),
                min_radius_t=None if rad_t is None else round(rad_t, 1), speed_rounds=leg.speed_rounds,
                fails=fails)
    return None


def best_pass_of(tried):
    """The quickest candidate that passes so far, or None."""
    return min([(leg, i) for leg, i in tried if i['out'] is None and not i['fails']], key=lambda x: x[0].time,
               default=None)


def pass_in_time(best):
    """The search is over: the quickest candidate that passes flies in FAIL_LONG or less."""
    return best is not None and best[0].time <= FAIL_LONG


def open_leg(sy, kind, start, h0, end_mode, end, v0, v1, pace, exclude=(), end_heading=None, min_turn=0.0,
             free_start=False, orbit_start=None, fallbacks=None, relay=None, first=None):
    """end_mode 'pose' (end point, end_heading), 'relay' (the relay spot), 'planet' (end is a Body: into its orbit).
    free_start: the start heading is the leg's to choose (out of a relay jump): the heading of the circle that reaches
    the first target with its heading, h0 is then only the fallback. orbit_start: the leg leaves an orbit (default:
    kind 1 or 2 from rest, as route.py plans them); a free spot at rest passes False. fallbacks: the fallback list
    (default FALLBACKS; () for none), tried only for a leg into an orbit that starts and ends at rest when no candidate
    passes. relay: (the relay's point, its hover radius) in a relay system: the turns stay TURN_RELAY_SHARE of that
    radius off it (turn_clear); when nothing passes, the turns that rule refused are tried at TURN_RELAY_RETRY of it. first: the second search's own (the first search's candidates and steps).
    Returns (winner Leg, [summary per candidate]); the winner carries its spiral point (W, or None) and, in
    plan_steps, the class's steps for the whole plan (cost.py). A candidate out of the race has 'out' set: 'skipped'
    (no quicker than one that passes), 'slow' (counts as OUT_FAILS fails; its numbers are those of the profile that
    broke the slow limit), 'bends' (a run-out variant with more inflections than the way without it), 'screened' (a
    fallback dropped by its screen, unbuilt) or 'geometry' (a fallback that fails a check of its path alone)."""
    start = np.array(start, float)
    if orbit_start is None:
        orbit_start = kind in (1, 2) and v0 == 0.0
    orbit_end = end_mode == 'planet'
    rules = kind in RULE_KINDS
    target = np.array(end.pos, float) if end_mode == 'planet' else np.array(end, float)
    ex = tuple(exclude) + ((end,) if end_mode == 'planet' else ())
    origin = exclude[0] if (orbit_start and exclude) else None
    free_rest = v0 == 0.0 and not orbit_start and not free_start
    options = [None] + corridor_bodies(sy, start, target, ex)
    variants = []
    for fb in options[:MAX_CANDIDATES]:
        variants.append((fb, None))
        if fb is None and v0 == 0.0 and v1 == 0.0 and not free_start and RUN_OUT > 0:
            q = run_out_point(sy, start, h0, origin, free_rest)
            if q is not None:
                variants.append((None, q))
    tried, steps = first or ([], [])      # the candidates; cost.py: the class's steps, candidate by candidate
    n0 = len(tried)
    nbodies = len(sy.bodies)
    refused = []            # the turns refused for the relay (turn_clear)
    if fallbacks != () and turn_first(start, h0, end_mode, end, v0, v1, orbit_start, free_start):
        r = _turn_search(sy, kind, start, h0, end, pace, rules, min_turn, tried, steps, nbodies, relay, refused)
        if r is not None:
            r[1]['winner'] = True
            r[0].plan_steps = steps + C.winner_finish_steps(r[0])
            return r[0], [i for _, i in tried]
    best_pass = best_pass_of(tried)
    plain_infl = None
    for fb, ro in variants:
        flybys = [(fb, False)] if fb is not None else []
        hs = unit(h0)
        prev, prev_h = start, (None if free_start else hs)
        pre = []
        if ro is not None:
            pre = [ro]
            prev, prev_h = ro, rot(hs, RUN_OUT_BEND)
        if fb is not None:
            prev, prev_h = np.array(fb.pos, float), None
            if free_start:
                hs = unit(prev - start)
        mids = []
        W = None
        if end_mode == 'planet':
            B, hB, W, hW = approach_spiral(end, prev, prev_h)
            mids = [W]
            e, he = B, hB
            if free_start and fb is None:
                det = star_detour(sy, start, W)
                if det is not None:
                    mids = [det, W]
                    hs = arc_start(start, det, rot(unit(W - det), 0))
                else:
                    hs = arc_start(start, W, hW)
        elif end_mode == 'relay':
            if prev_h is not None:
                he = arc_end(prev, prev_h, target)
            else:
                he = end_heading_into(prev, target)
            e = target
        else:
            e, he = target, unit(end_heading)
            if free_start and fb is None:
                hs = arc_start(start, e, he)
        leg = Leg(sy, kind, start, hs, e, he, flybys, v0, v1, pace, mids=mids, pre=pre, free_rest=free_rest)
        leg.W = W
        infl = inflections(leg.path.kappa)
        info = dict(flyby=fb.name if fb else None, run_out=ro is not None, infl=infl, fixes=leg.fixes,
                    waypoints=len(leg.pts), out=None)
        if fb is None and ro is None:
            plain_infl = infl
        nobs = len(leg.obstacles())
        # out of the race before the checks, as the class decides it: a run-out variant that bends more often than the
        # way without it; then, profile by profile, one no quicker than the quickest that passes, or slow
        if ro is not None and plain_infl is not None and infl > plain_infl:
            info.update(out='bends', T=None, fails=[f'{infl} inflections, the way without the run-out {plain_infl}'])
            tried.append((leg, info))
            steps += C.candidate_steps(leg, nobs, nbodies, end_mode == 'planet', out='bends')
            continue
        geo = GEOMETRY_OUT and rules
        stop = _evaluate(sy, leg, info, pace, rules, orbit_start, orbit_end, min_turn, best_pass, v0, v1,
                         geometry_out=geo)
        steps += C.candidate_steps(leg, nobs, nbodies, end_mode == 'planet', stop=stop, geo=geo)
        if end_mode == 'planet' and info['out'] is None:
            info['dest_port_last8s'] = port_bearing_last(leg, end, 8.0)
        if info['out'] is None and not info['fails'] and (best_pass is None or leg.time < best_pass[0].time):
            best_pass = (leg, info)
        tried.append((leg, info))
    steps += C.tier_end_step(end_mode == 'planet')     # the class's RP_Candidate that finds none left
    if fallbacks is None:
        fallbacks = FALLBACKS
    rest_to_orbit = fallbacks and end_mode == 'planet' and v0 == 0.0 and v1 == 0.0 and not free_start
    if rest_to_orbit and not pass_in_time(best_pass):
        r = _fallback_search(sy, kind, start, h0, end, pace, origin, orbit_start, rules, min_turn, fallbacks, tried,
                             steps, nbodies)
        if (r is None and free_rest and TURN_RADII and start_inside(sy, start, h0) and
                not turn_first(start, h0, end_mode, end, v0, v1, orbit_start, free_start)):
            _turn_search(sy, kind, start, h0, end, pace, rules, min_turn, tried, steps, nbodies, relay, refused)
        if refused and best_pass_of(tried) is None:
            _turn_search(sy, kind, start, h0, end, pace, rules, min_turn, tried, steps, nbodies, relay, retry=True)
    ok = [(leg, i) for leg, i in tried if i['out'] is None and not i['fails']]
    if not ok:
        # nothing passes: of the first candidates that left the race on a check of their path alone, the COMPLETE best
        # (the fewest such fails, then the fewest inflections, then the shortest path; first of equals) are built again
        # and run in full, so they can be flown (cost: each again, in full)
        geo = [(leg, i) for leg, i in tried[n0:] if i['out'] == 'geometry' and not i.get('fallback')]
        geo = sorted(geo, key=lambda x: (len(x[1]['fails']), x[1]['infl'], float(x[0].path.length)))[:COMPLETE]
        nd = len(DEPART_STEPS)
        for leg, old in geo:
            info = dict(flyby=old['flyby'], run_out=old['run_out'], infl=old['infl'], fixes=leg.fixes,
                        waypoints=len(leg.pts), out=None, completed=True)
            stop = _evaluate(sy, leg, info, pace, rules, orbit_start, orbit_end, min_turn, None, v0, v1)
            if end_mode == 'planet' and info['out'] is None:
                info['dest_port_last8s'] = port_bearing_last(leg, end, 8.0)
            steps += C.complete_step(nbodies, nd)
            steps += C.candidate_steps(leg, len(leg.obstacles()), nbodies, end_mode == 'planet', stop=stop,
                                       first=False)
            tried.append((leg, info))
        steps += C.complete_step(nbodies, nd)    # the RP_Complete that ends this group (and sets up the next's first)
        if not any(i['out'] in (None, 'slow') and leg.time <= FAIL_LONG for leg, i in tried):
            # and when none of those flies in FAIL_LONG s or less, the COMPLETE fallbacks that left the race on their
            # path alone with the fewest such fails, then the shortest path, are run in full too
            geo = [(leg, i) for leg, i in tried[n0:] if i['out'] == 'geometry' and i.get('fallback') and
                   not i.get('turn')]
            geo = sorted(geo, key=lambda x: (len(x[1]['fails']), float(x[0].path.length)))[:COMPLETE]
            for gi, (leg, old) in enumerate(geo):
                info = dict(flyby=None, run_out=old['run_out'], fallback=old['fallback'], infl=old['infl'],
                            fixes=leg.fixes, waypoints=len(leg.pts), out=None, completed=True)
                stop = _evaluate(sy, leg, info, pace, rules, orbit_start, True, min_turn, None, 0.0, 0.0)
                if info['out'] is None:
                    info['dest_port_last8s'] = port_bearing_last(leg, end, 8.0)
                if gi > 0:
                    steps += C.complete_step(nbodies, nd)
                steps += C.candidate_steps(leg, len(leg.obstacles()), nbodies, True, stop=stop, first=False)
                tried.append((leg, info))
            if geo:
                steps += C.complete_step(nbodies, nd)
    race = [(leg, i) for leg, i in tried if i['out'] in (None, 'slow')]
    if ok:
        win = min(ok, key=lambda x: x[0].time)
    else:
        # the fewest fails (out of the race: OUT_FAILS), then the fewest inflections, then the quickest; one over
        # FAIL_LONG s only when every one is
        win = min(race, key=lambda x: (x[0].time > FAIL_LONG, OUT_FAILS if x[1]['out'] else len(x[1]['fails']),
                                       x[1]['infl'], x[0].time))
    if win[0].time > FAIL_LONG and rest_to_orbit and first is None:
        sy.keep_share = SECOND_SHARE
        try:
            return open_leg(sy, kind, start, h0, end_mode, end, v0, v1, pace, exclude, end_heading, min_turn, free_start,
                            orbit_start, fallbacks, relay, first=(tried, steps))
        finally:
            sy.keep_share = 1.0
    win[1]['winner'] = True
    win[0].plan_steps = steps + C.winner_finish_steps(win[0])
    return win[0], [i for _, i in tried]


def fallback_waypoints(sy, start, h0, end, origin, fb):
    """A fallback's start pose and waypoints (start, run-out, via point, spiral start W, orbit point B) and its end
    heading: (start, start heading, points, end heading, W)."""
    dep, ro_len, ro_bend, via_dist, via_ang, arc, shrink = fb
    if origin is not None and dep is not None:
        start, h0 = orbit_departure_clear(sy, origin, end.pos, dep)
    hs = unit(h0)
    pts = [np.array(start, float)]
    prev, prev_h = pts[0], hs
    if ro_len > 0:
        q = pts[0] + ro_len * rot(hs, ro_bend)
        pts.append(q)
        prev, prev_h = q, rot(hs, ro_bend)
    if via_dist > 0:
        c = np.array(end.pos, float)
        V = 0.5 * (prev + c) + via_dist * rot(unit(c - prev), via_ang)
        pts.append(V)
        prev, prev_h = V, None
    B, hB, W, hW = approach_spiral(end, prev, prev_h, arc=arc, shrink=shrink, sy=sy)
    pts += [W, B]
    return pts[0], hs, pts, hB, W


def screen_candidate(sy, pts, h0, h1, orbit_start, orbit_end, obstacles, n=None):
    """A fallback's quick look before it is built: the clamped spline through its waypoints (curves.Spline, the same
    solve the build makes), its curvature and position at n points a segment (default SCREEN_SAMPLES; the last
    segment's end point too). Returns (why it is dropped, or '' to build it; the number of samples). With SCREEN_FIXED
    off, a spline that would need a keep-out fix (a sample inside a keep-out by more than 0.25 units, not counting its
    two ends) is never dropped, as the fixes change it; with it on (the default) keep-outs are not looked at and every
    spline is screened. It is dropped when it bends more than once (the checks' inflection count on
    these samples), from an orbit turns to port first (the sign at the first sample 4 units or more along), or turns
    tighter than MIN_TURN_RADIUS outside SCREEN_EDGE units of an orbit end."""
    n = n or SCREEN_SAMPLES
    sp = Spline(pts, h0, h1)
    ks, ss, px, py = [], [], [], []
    s = 0.0
    last = None
    nseg = len(sp.coef)
    for j, (A, B_, C_, D_, h) in enumerate(sp.coef):
        for i in range(n + (1 if j == nseg - 1 else 0)):
            u = h * i / n
            p = A + u * (B_ + u * (C_ + u * D_))
            d1 = B_ + u * (2 * C_ + 3 * u * D_)
            d2 = 2 * C_ + 6 * u * D_
            spd = max(math.hypot(d1[0], d1[1]), 1e-9)
            if last is not None:
                s += math.hypot(p[0] - last[0], p[1] - last[1])
            last = p
            ks.append((d1[0] * d2[1] - d1[1] * d2[0]) / spd ** 3)
            ss.append(s)
            px.append(p[0])
            py.append(p[1])
    m = len(ks)
    if not SCREEN_FIXED:
        for c, k, name in obstacles:
            for i in range(1, m - 1):
                if math.hypot(px[i] - c[0], py[i] - c[1]) < k - 0.25:
                    return '', m
    if inflections(np.array(ks)) > MAX_INFLECTIONS:
        return 'bends', m
    if orbit_start:
        i = 0
        while i < m - 1 and ss[i] < 4.0:
            i += 1
        if ks[i] < -2e-4:
            return 'first turn to port', m
    for i in range(m):
        if orbit_start and ss[i] < SCREEN_EDGE:
            continue
        if orbit_end and ss[i] > s - SCREEN_EDGE:
            continue
        if abs(ks[i]) * MIN_TURN_RADIUS > 1.0:
            return 'tight', m
    return '', m


def _fallback_search(sy, kind, start, h0, end, pace, origin, orbit_start, rules, min_turn, fallbacks, tried, steps,
                     nbodies):
    """The fallbacks in order until one passes (returned as (leg, info)): FALLBACKS, at most FALLBACK_FULL of them
    built in full, then the swings (swing_shortlist) of each radius in SWING_RADII, at most SWING_TRIES built in full a
    radius."""
    built = 0
    nd = len(DEPART_STEPS)
    for fb in fallbacks:
        if built >= FALLBACK_FULL:
            break
        steps += C.fallback_step(nbodies, nd)
        A, hs, pts, hB, W = fallback_waypoints(sy, start, h0, end, origin, fb)
        r = _try_fallback(sy, kind, A, hs, pts, hB, W, end, pace, orbit_start, rules, min_turn, fallback_name(fb),
                          fb[1] > 0, tried, steps, nbodies)
        if r == 'screened':
            continue
        built += 1
        if r is not None:
            return r
    steps += C.fallback_end_step()
    for R in (SWING_RADII if fallbacks else ()):
        short = swing_shortlist(sy, start, h0, end, origin, orbit_start, R)
        steps += C.swing_list_steps(len(SWING_DEPARTURES) if orbit_start else 1, orbit_start, nbodies, nd)
        built = 0
        for length, A, hs, W, hW, B, hB, sol, lead in short:
            if built >= SWING_TRIES:
                break
            obs = Leg.obstacle_list(sy, A, B, [], None if orbit_start else hs)
            for bow in SWING_BOWS:
                steps += C.swing_next_step(nbodies)
                mids = swing_points(A, hs, sol, R, lead, bow)
                pts = [A] + mids + [W, B]
                ok, nq = swing_clear(pts, obs)
                steps += C.clear_steps(swing_clear_points(pts), len(obs))
                if not ok:
                    continue
                r = _try_fallback(sy, kind, A, hs, pts, hB, W, end, pace, orbit_start, rules, min_turn,
                                  f'swing: radius {R:g}, {length:.0f} units' + (f', lead {lead:g}' if lead else '') +
                                  (f', bow {bow:g}' if bow else ''), False, tried, steps, nbodies)
                if r == 'screened':
                    continue
                built += 1
                if r is not None:
                    return r
                break
        steps += C.swing_next_step(nbodies)      # the class's RP_SwingNext that ends this radius
    return None


def _try_fallback(sy, kind, A, hs, pts, hB, W, end, pace, orbit_start, rules, min_turn, name, run_out, tried, steps,
                  nbodies, turn=False):
    """One fallback: its screen, then (when kept) its build and checks. Returns 'screened', (leg, info) when it ends the
    search (it passes in FAIL_LONG or less), else None. turn: a turn (turn_list), marked so in its summary (the
    completion leaves turns out)."""
    obs = Leg.obstacle_list(sy, A, pts[-1], [], None if orbit_start else hs)
    why, m = screen_candidate(sy, pts, hs, hB, orbit_start, True, obs)
    steps += C.screen_steps(len(pts))
    if why:
        tried.append((None, dict(flyby=None, run_out=run_out, fallback=name, infl=None, fixes=0, waypoints=len(pts),
                                 out='screened', T=None, fails=[why], turn=turn)))
        return 'screened'
    leg = Leg(sy, kind, A, hs, pts[-1], hB, [], 0.0, 0.0, pace, mids=pts[1:-1], free_rest=not orbit_start)
    leg.W = W
    infl = inflections(leg.path.kappa)
    info = dict(flyby=None, run_out=run_out, fallback=name, infl=infl, fixes=leg.fixes, waypoints=len(leg.pts),
                out=None, turn=turn)
    stop = _evaluate(sy, leg, info, pace, rules, orbit_start, True, min_turn, best_pass_of(tried), 0.0, 0.0,
                     geometry_out=True)
    steps += C.candidate_steps(leg, len(leg.obstacles()), nbodies, True, stop=stop, geo=True, first=False)
    if info['out'] is None:
        info['dest_port_last8s'] = port_bearing_last(leg, end, 8.0)
    tried.append((leg, info))
    if info['out'] is None and not info['fails'] and pass_in_time((leg, info)):
        return leg, info
    return None


def turn_first(start, h0, end_mode, end, v0, v1, orbit_start, free_start):
    """A leg into an orbit from a free spot at rest (not an orbit, not a free heading) whose destination lies
    TURN_FIRST deg or more off the nose: it tries the turns before its first candidates."""
    if end_mode != 'planet' or orbit_start or free_start or v0 != 0.0 or v1 != 0.0 or not TURN_RADII:
        return False
    d = np.array(end.pos, float) - np.asarray(start, float)
    if math.hypot(d[0], d[1]) < 1e-6:
        return False
    return _turn(unit(h0), d) >= TURN_FIRST


def spiral_starts(sy, A, end):
    """The approach spiral's 24 starts from A (swing_shortlist's): (W, W's heading, B, B's heading) each, those whose B
    or W is inside the star's keep-out by more than 0.5 units left out."""
    c = np.array(end.pos, float)
    ro = orbit_dist(end)
    cot = 1.0 / math.tan(math.radians(APPROACH_PORT))
    sk = star_keep(sy) - 0.5
    rw = ro * math.exp(cot * math.radians(APPROACH_ARC))
    arc = APPROACH_ARC
    near = SPIRAL_SHRINK * math.hypot(A[0] - c[0], A[1] - c[1])
    if near < rw:
        rw = max(1.05 * ro, near)
        arc = math.degrees(math.log(rw / ro) / cot)
    out = []
    for kk in range(24):
        thB = math.radians(15.0 * kk)
        thW = thB + math.radians(arc)
        W = c + rw * np.array([math.cos(thW), math.sin(thW)])
        B = c + ro * np.array([math.cos(thB), math.sin(thB)])
        if math.hypot(B[0], B[1]) < sk or math.hypot(W[0], W[1]) < sk:
            continue
        out.append((W, rot(unit(c - W), APPROACH_PORT), B, rot(unit(c - B), APPROACH_PORT)))
    return out


def _turn_at(A, hA, R, d, a):
    """The pose a radians round the first turn (radius R, way d) from (A, hA)."""
    c = A + R * rot(hA, 90.0 * d)
    return c + rot(A - c, math.degrees(d * a)), rot(hA, math.degrees(d * a))


def _turn_miss(A, hA, R, d, a, W, hW):
    """How far W's heading is from the heading the one arc from the pose a radians round the turn reaches W with
    (that arc's end heading is twice the chord's angle less its start heading), in (-pi, pi]."""
    p, h = _turn_at(A, hA, R, d, a)
    return (_ang(hW) - (2.0 * _ang(W - p) - _ang(h)) + math.pi) % TWO_PI - math.pi


def turn_list(sy, start, h0, end, R, d):
    """The turns of radius R, way d (+1 starboard, -1 port) from (start, h0) into the approach spiral's starts, shortest
    first (first of equals kept). The first turn's angle is scanned over TURN_SCAN; between two scan angles where W's
    heading miss changes sign (not by a wrap) TURN_BISECT halvings pin the angle; the arc from there to W is kept when
    its radius is within TURN_WIDE and it is at least SWING_GAP long. Each entry: (length, angle 1, joint, joint's
    heading, centre 2, way 2, angle 2, W, W's heading, B, B's heading)."""
    A, hA = np.asarray(start, float), unit(h0)
    lo_deg, hi_deg, by = TURN_SCAN
    n = int(round((hi_deg - lo_deg) / by))
    scan = [math.radians(lo_deg + by * i) for i in range(n + 1)]
    out = []
    for W, hW, B, hB in spiral_starts(sy, A, end):
        prev_a, prev_m = None, None
        for a in scan:
            m = _turn_miss(A, hA, R, d, a, W, hW)
            if prev_m is not None and (prev_m < 0.0) != (m < 0.0) and abs(prev_m - m) < math.pi:
                lo, hi, mlo = prev_a, a, prev_m
                for _ in range(TURN_BISECT):
                    mid = 0.5 * (lo + hi)
                    mm = _turn_miss(A, hA, R, d, mid, W, hW)
                    if (mm < 0.0) == (mlo < 0.0):
                        lo, mlo = mid, mm
                    else:
                        hi = mid
                a1 = 0.5 * (lo + hi)
                p, h = _turn_at(A, hA, R, d, a1)
                ch = W - p
                dist = math.hypot(ch[0], ch[1])
                delta = (_ang(ch) - _ang(h) + math.pi) % TWO_PI - math.pi
                if abs(math.sin(delta)) > 1e-6:
                    R2 = dist / (2.0 * abs(math.sin(delta)))
                    d2 = 1 if delta > 0.0 else -1
                    a2 = 2.0 * abs(delta)
                    if TURN_WIDE[0] <= R2 <= TURN_WIDE[1] * sy.shown_orbit and R2 * a2 >= SWING_GAP:
                        c2 = p + R2 * rot(h, 90.0 * d2)
                        length = R * a1 + R2 * a2
                        j = len(out)
                        while j > 0 and out[j - 1][0] > length:
                            j -= 1
                        out.insert(j, (length, a1, p, h, c2, d2, a2, W, hW, B, hB))
            prev_a, prev_m = a, m
    return out


def _arc_points(c, d, p, a, R, seg=None):
    """Points along an arc round c (way d, a radians from p, radius R), its end included: every TURN_ARC_STEP deg or
    less, and every seg units or less when seg is given."""
    n = max(1, int(math.ceil(math.degrees(a) / TURN_ARC_STEP)))
    if seg:
        n = max(n, int(math.ceil(R * a / seg)))
    th0 = _ang(p - c)
    return [c + R * np.array([math.cos(th0 + d * a * i / n), math.sin(th0 + d * a * i / n)]) for i in range(1, n + 1)]


def turn_points(start, h0, R, d, entry):
    """A turn's waypoints: the start, the first turn's points (the joint last), the second arc's points but its end,
    W and B."""
    length, a1, p, h, c2, d2, a2, W, hW, B, hB = entry
    A, hA = np.asarray(start, float), unit(h0)
    c1 = A + R * rot(hA, 90.0 * d)
    R2 = math.hypot(*(p - c2))
    return [A] + _arc_points(c1, d, A, a1, R) + _arc_points(c2, d2, p, a2, R2, TURN_SEG)[:-1] + [W, B]


def turn_clear(sy, pts, obstacles, relay=None, refused=None, retry=False):
    """swing_clear, and no point past TURN_KEEP_IN shown orbits farther than 0.35 shown orbits from both ends (looser
    than Leg.build's keep-in rule, which pulls the path in to KEEP_IN: a small system such as Widow has room for a turn
    only past it), nor within TURN_RELAY_SHARE of the relay's hover radius of its point (relay:
    (point, hover radius)); from a start inside the hover radius (a berth beside the relay), of the start's own
    distance from it. A turn refused for the relay goes into refused (a list). retry: only the turns that rule refuses,
    at TURN_RELAY_RETRY of the distance.
    Returns (clear, points looked at)."""
    A, B = pts[0], pts[-1]
    if relay is not None:
        gap = math.hypot(A[0] - relay[0][0], A[1] - relay[0][1])
        relay = (relay[0], TURN_RELAY_SHARE * min(relay[1], gap))
    keep_in = TURN_KEEP_IN * sy.shown_orbit
    near = 0.35 * sy.shown_orbit
    near_relay = False
    ok, n_all = swing_clear(pts, obstacles)
    if not ok:
        return False, n_all
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / SWING_CLEAR_STEP))
        for j in range(n + 1):
            q = a + (b - a) * (j / n)
            if math.hypot(q[0], q[1]) > keep_in and math.hypot(q[0] - A[0], q[1] - A[1]) > near and \
                    math.hypot(q[0] - B[0], q[1] - B[1]) > near:
                return False, n_all
            off = math.hypot(q[0] - relay[0][0], q[1] - relay[0][1]) if relay is not None else None
            if off is not None and off < relay[1]:
                if refused is not None:
                    refused.append(1)
                if not retry or off < TURN_RELAY_RETRY * relay[1]:
                    return False, n_all
                near_relay = True
    return near_relay or not retry, n_all


def _turn_search(sy, kind, start, h0, end, pace, rules, min_turn, tried, steps, nbodies, relay=None, refused=None,
                 retry=False):
    """The turns in order until one passes (returned as (leg, info)), else None: the lists (turn_list) of each way in
    TURN_SIDES and radius in TURN_RADII merged, shortest first (first of equals kept: the side, then the radius, in
    that order), each entry's clear test (turn_clear), screen and build, at most TURN_TRIES built in all.
    refused, retry: turn_clear's."""
    merged = []
    for d in TURN_SIDES:
        for R in TURN_RADII:
            steps += C.turn_list_steps(int(round((TURN_SCAN[1] - TURN_SCAN[0]) / TURN_SCAN[2])) + 1, TURN_BISECT,
                                       nbodies, len(merged))
            for entry in turn_list(sy, start, h0, end, R, d):
                j = len(merged)
                while j > 0 and merged[j - 1][0][0] > entry[0]:
                    j -= 1
                merged.insert(j, (entry, R, d))
    built = 0
    for entry, R, d in merged:
        if built >= TURN_TRIES:
            break
        steps += C.swing_next_step(nbodies)
        pts = turn_points(start, h0, R, d, entry)
        B, hB, W = entry[9], entry[10], entry[7]
        obs = Leg.obstacle_list(sy, pts[0], B, [], h0)
        ok, nq = turn_clear(sy, pts, obs, relay, refused, retry)
        steps += C.clear_steps(swing_clear_points(pts), len(obs))
        if not ok:
            continue
        name = (f'turn: {"starboard" if d > 0 else "port"} radius {R:g} for {math.degrees(entry[1]):.0f} deg, '
                f'then radius {math.hypot(*(entry[2] - entry[4])):.0f} {"starboard" if entry[5] > 0 else "port"}'
                f', {entry[0]:.0f} units')
        r = _try_fallback(sy, kind, pts[0], unit(h0), pts, hB, W, end, pace, False, rules, min_turn, name,
                          False, tried, steps, nbodies, turn=True)
        if r == 'screened':
            continue
        built += 1
        if r is not None:
            return r
    steps += C.swing_next_step(nbodies)      # the class's RP_TurnNext that finds the list done
    return None


# Swings (the last fallbacks): waypoints along a Dubins path of radius R (a turn, a straight, a turn: the shortest way
# between two poses that never turns tighter than R) from the departure to the approach spiral's start, so the ship
# sweeps round in one wide turn (or two, one each way) where the spline alone would kink: a moon next to its planet,
# two planets a few orbits apart, a body by the star.
TWO_PI = 2.0 * math.pi


def _csc(p0, h0, d1, p1, h1, d2, R):
    """The Dubins path from (p0, h0) to (p1, h1): a turn of radius R (d1 +1 starboard, -1 port), the straight tangent,
    a turn d2. Returns (length, (centre 1, d1, angle 1, tangent point 1, tangent point 2, centre 2, d2, angle 2)), or
    None (opposite turns whose circles overlap)."""
    c1 = p0 + R * rot(h0, 90.0 * d1)
    c2 = p1 + R * rot(h1, 90.0 * d2)
    D = math.hypot(c2[0] - c1[0], c2[1] - c1[1])
    if D < 1e-6:
        return None
    v = (c2 - c1) / D
    if d1 == d2:
        u = v
    else:
        if D < 2.0 * R:
            return None
        u = rot(v, math.degrees(d1 * math.asin(2.0 * R / D)))
    t1 = c1 + R * rot(u, -90.0 * d1)
    t2 = c2 + R * rot(u, -90.0 * d2)
    a1 = ((_ang(u) - _ang(h0)) * d1) % TWO_PI
    a2 = ((_ang(h1) - _ang(u)) * d2) % TWO_PI
    return R * (a1 + a2) + math.hypot(t2[0] - t1[0], t2[1] - t1[1]), (c1, d1, a1, t1, t2, c2, d2, a2)


class Shortlist(list):
    evaluated = 0


def swing_shortlist(sy, start, h0, end, origin, orbit_start, R, k=None):
    """The k (default SWING_LIST) shortest swings of radius R, shortest first (first of equals kept): from each start
    (an orbit start: orbit_departure_clear at each of SWING_DEPARTURES; a free spot: its own pose) to each of the
    approach spiral's 24 starts (APPROACH_ARC, shrunk to SPIRAL_SHRINK of the start's distance; a start whose B or W is
    inside the star's keep-out by more than 0.5 units left out), with the words a leg may fly: starboard-straight-
    starboard and starboard-straight-port (the spiral after them turns to port: one inflection in all), and from a free
    spot also port-straight-port. Each entry: (length, A, A's heading, W, W's heading, B, B's heading, the path)."""
    k = k or SWING_LIST
    out = Shortlist()
    c = np.array(end.pos, float)
    ro = orbit_dist(end)
    cot = 1.0 / math.tan(math.radians(APPROACH_PORT))
    sk = star_keep(sy) - 0.5
    if orbit_start and origin is not None:
        starts = [orbit_departure_clear(sy, origin, end.pos, dep) for dep in SWING_DEPARTURES]
        words = ((1, 1), (1, -1))
    else:
        starts = [(np.array(start, float), unit(h0))]
        words = ((1, 1), (1, -1), (-1, -1))
    for A, hA in starts:
        A, hA = np.array(A, float), unit(hA)
        rw = ro * math.exp(cot * math.radians(APPROACH_ARC))
        arc = APPROACH_ARC
        near = SPIRAL_SHRINK * math.hypot(A[0] - c[0], A[1] - c[1])
        if near < rw:
            rw = max(1.05 * ro, near)
            arc = math.degrees(math.log(rw / ro) / cot)
        for kk in range(24):
            thB = math.radians(15.0 * kk)
            thW = thB + math.radians(arc)
            W = c + rw * np.array([math.cos(thW), math.sin(thW)])
            B = c + ro * np.array([math.cos(thB), math.sin(thB)])
            if math.hypot(B[0], B[1]) < sk or math.hypot(W[0], W[1]) < sk:
                continue
            hW = rot(unit(c - W), APPROACH_PORT)
            hB = rot(unit(c - B), APPROACH_PORT)
            for d1, d2 in words:
                # a last turn to starboard also ends SWING_LEAD units before W on W's heading: the spiral after it
                # turns to port, and the straight between gives the yaw rate time to turn round
                for lead in ((0.0, SWING_LEAD) if d2 > 0 else (0.0,)):
                    r = _csc(A, hA, d1, W - lead * hW, hW, d2, R)
                    out.evaluated += 1
                    if r is None:
                        continue
                    length = r[0] + lead
                    if len(out) == k and length >= out[-1][0]:
                        continue
                    j = len(out)
                    while j > 0 and out[j - 1][0] > length:
                        j -= 1
                    out.insert(j, (length, A, hA, W, hW, B, hB, r[1], lead))
                    if len(out) > k:
                        out.pop()
    return out


def swing_points(p0, h0, sol, R, lead=0.0, bow=0.0):
    """A swing's waypoints between its start and W: along each turn every SWING_ARC_STEP deg or less (none for a turn
    under 10 deg), the second tangent point, and the straight's middle when it is longer than 3 R; a point closer than
    SWING_GAP to the one before it is left out. W itself is not among them (a last turn to starboard ends SWING_LEAD
    before it: that end is). A straight between two turns the same way
    gets its middle point moved outward instead (bow, a share of its length), so the spline turns that way along it."""
    c1, d1, a1, t1, t2, c2, d2, a2 = sol
    pts = []

    def turn(c, d, p, a):
        q = []
        if math.degrees(a) < 10.0:
            return q
        n = int(math.ceil(math.degrees(a) / SWING_ARC_STEP))
        th0 = _ang(p - c)
        for i in range(1, n + 1):
            th = th0 + d * a * i / n
            q.append(c + R * np.array([math.cos(th), math.sin(th)]))
        return q

    pts += turn(c1, d1, p0, a1)
    run = math.hypot(t2[0] - t1[0], t2[1] - t1[1])
    if bow > 0 and d1 == d2 and run > 2.0 * SWING_GAP:
        # a straight between two turns the same way: its middle moved SWING_BOW of its length outward (to port of the
        # straight for two starboard turns: an arc that turns to starboard lies to port of its chord), so the spline
        # keeps turning that way instead of wavering about the straight
        u = (t2 - t1) / run
        pts.append(0.5 * (t1 + t2) + bow * run * rot(u, -90.0 * d1))
    elif run > 3.0 * R:
        pts.append(0.5 * (t1 + t2))
    if not pts or math.hypot(pts[-1][0] - t2[0], pts[-1][1] - t2[1]) > SWING_GAP:
        pts.append(t2)
    end2 = turn(c2, d2, t2, a2)
    pts += end2 if lead > 0 else end2[:-1]
    out = []
    last = np.asarray(p0, float)
    for q in pts:
        if math.hypot(q[0] - last[0], q[1] - last[1]) >= SWING_GAP:
            out.append(q)
            last = q
    return out


def swing_clear_points(pts):
    """The points swing_clear looks at when none is inside a keep-out (the class's NClear, its RP_SwingClear cost)."""
    return sum(max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / SWING_CLEAR_STEP)) + 1 for a, b in zip(pts, pts[1:]))


def swing_clear(pts, obstacles):
    """The swing's waypoint polyline, at SWING_CLEAR_STEP units or less, clear of every keep-out (0.25 units of slack;
    points within 1 unit of its two ends do not count). Returns (clear, points looked at)."""
    A, B = pts[0], pts[-1]
    n_all = 0
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / SWING_CLEAR_STEP))
        for j in range(n + 1):
            q = a + (b - a) * (j / n)
            n_all += 1
            if math.hypot(q[0] - A[0], q[1] - A[1]) < 1.0 or math.hypot(q[0] - B[0], q[1] - B[1]) < 1.0:
                continue
            for cc, k, name in obstacles:
                if math.hypot(q[0] - cc[0], q[1] - cc[1]) < k - 0.25:
                    return False, n_all
    return True, n_all


def fallback_name(fb):
    dep, ro_len, ro_bend, via_dist, via_ang, arc, shrink = fb
    parts = [f'fallback: departure {dep:g}' if dep is not None else 'fallback: departure kept']
    if ro_len > 0:
        parts.append(f'run-out {ro_len:g} bent {ro_bend:g}')
    if via_dist > 0:
        parts.append(f'via {via_dist:g} at {via_ang:g}')
    parts.append(f'spiral {arc:g} shrink {shrink:g}')
    return ', '.join(parts)


def port_bearing_last(leg, body, secs):
    """The destination's bearing to port (deg) over the leg's last `secs` seconds: [min, max]."""
    tg, px, py, hd, vt = sample_time(leg.path, leg.v, leg.t, motion=leg.motion)
    m = tg >= tg[-1] - secs
    rel = np.degrees((np.arctan2(body.y - py[m], body.x - px[m]) - hd[m] + np.pi) % (2 * np.pi) - np.pi)
    port = -rel
    return [round(float(port.min()), 1), round(float(port.max()), 1)]


# The fallbacks, in the order they are tried: (departure turn deg (None: the leg's own start), run-out length, run-out
# bend deg, via distance, via angle deg, spiral arc deg, spiral shrink). Empty: no fallback search.
FALLBACKS = (
    (10.0, 0.0, 0.0, 0.0, 0.0, 100.0, 0.5),
    (30.0, 25.0, 10.0, 0.0, 0.0, 100.0, 0.5),
    (70.0, 25.0, 10.0, 0.0, 0.0, 60.0, 0.5),
    (30.0, 0.0, 0.0, 0.0, 0.0, 90.0, 100.0),
    (70.0, 15.0, 5.0, 50.0, 270.0, 60.0, 0.5),
    (10.0, 0.0, 0.0, 0.0, 0.0, 90.0, 100.0),
    (30.0, 15.0, 5.0, 20.0, 45.0, 100.0, 0.5),
    (30.0, 40.0, 15.0, 35.0, 90.0, 60.0, 1.0),
    (70.0, 0.0, 0.0, 0.0, 0.0, 60.0, 1.0),
    (70.0, 40.0, 15.0, 0.0, 0.0, 60.0, 1.0),
    (10.0, 15.0, 5.0, 0.0, 0.0, 90.0, 100.0),
    (10.0, 0.0, 0.0, 0.0, 0.0, 60.0, 1.0),
    (70.0, 25.0, 10.0, 50.0, 270.0, 60.0, 0.5),
    (30.0, 25.0, 10.0, 50.0, 90.0, 60.0, 1.0),
    (110.0, 0.0, 0.0, 0.0, 0.0, 60.0, 1.0),
    (110.0, 40.0, 15.0, 0.0, 0.0, 100.0, 0.5),
    (70.0, 40.0, 15.0, 0.0, 0.0, 100.0, 0.5),
    (30.0, 25.0, 10.0, 0.0, 0.0, 60.0, 1.0),
)
