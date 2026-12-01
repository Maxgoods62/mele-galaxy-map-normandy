# The relay-system crossing (leg kind 5, final design 5.4): out of the arrival relay, one wide turn among the planets,
# cut on the return arm where the relay is 0-35 deg to the inside and 55-95 units away; the grab flies the rest.
# Retune 2026-11-26 (user: cap 12 deg/s, a whole stay of 30-40 s, no "rotating the ship"): plain crossings fly the
# lobe of geometry.lobe (curvature spread over the turn, straight out of the relay and straight into the core)
# instead of the teardrop, whose tip pivoted the ship at 1-3 u/s; the grab is the lobe's own straight run-in; the
# shape is chosen on the whole stay (the leg from the jump's exit to the grab's end), not the loop alone.
# Ported from the final design's run calm_loop2.py with the rules of 5.4.4 (port first, hero only if its loop fits
# 30 s, no ringed or undrawn hero) and the speed rules of curves.py (cockpit-frame body rate from 1.5 deg, yaw
# acceleration cap). Fixed candidate order, no random: the same input gives the same loop.
import math

import numpy as np

from .curves import Spline, Path, plan_speed, unit, rot, inflections, sample_time, motion_numbers, gs, YAW_CAP
from .data import relay_spot
from .geometry import (teardrop, lobe, candidates, keep_out, star_keep, pass_distance, drawn_bodies, seen_bodies,
                       KEEP_IN, RELAY_SPEED, GRAB_SPEED)

GRAB_BRG = 35.0
GRAB_MIN, GRAB_MAX = 55.0, 95.0
HIDE_START = 2.0            # s of the crossing's start under the jump exit's tunnel
KEEP_GAP = 3.0              # map units: backbone points this close before the cut are dropped (the study's 6 samples)
N_BACKBONE = 18
LOOP_MAX = 30.0             # s: a hero loop is kept only up to this (5.4.4)
HEROES = False              # Batch A (2026-11-26): hero loops stay off until they get pass lines of their own
PORT, STARBOARD = 1, -1     # teardrop sigma

# Retune 2026-11-26
FAMILY = 'lobe'             # plain crossings: 'lobe' (the retune) or 'teardrop' (M0)
STAY_CAP = YAW_CAP          # deg/s: the cap the user chose (curves.py); the whole-stay window applies at this cap
STAY_MIN, STAY_MAX, STAY_AIM = 30.0, 40.0, 35.0     # s, the whole stay (user, 2026-11-26)
LOBE_AXES = (0, -15, 15, -30, 30, -45, 45, -60, 60, -75, 75)     # deg off the direction to the star
LOBE_DEPTHS = (0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2)  # x |P|
LOBE_ALPHAS = (20, 25, 30, 40, 50, 60)                  # deg, the corner at the relay
LOBE_N = 24                 # backbone samples of a lobe
PIVOT_SHARE = 0.2           # turning faster than 2 deg/s on a radius under 0.2 x the shown orbit is a pivot: the
                            # ship spins more than it travels (M0's teardrop tips: 0.05-0.1)
CRUISES = (50.0, 65.0, 80.0)    # lobes: the cruise cap's percentile of the leg's own limit, taken from the first
                                # profile; the next one only when no lobe of the system fits the stay with the last
GRAB_AIM = 5.0              # s: a lobe's grab (the cockpit's grab phase) starts this long before the core
_CPACE = {}


def crossing_pace(pace, cruise):
    """The speed rules a lobe is flown with: pace's, with the cruise cap kept from the first profile
    (Pace.flatten_first) at the cruise percentile."""
    key = (id(pace), cruise)
    if key not in _CPACE:
        from .curves import Pace
        cp = Pace(pace.p)
        cp.__dict__.update(pace.__dict__)
        cp.flatten, cp.flatten_first = cruise, True
        _CPACE[key] = (pace, cp)
    return _CPACE[key][1]


class Shape:
    def __init__(self, axis_deg, D, WD, sigma, hero=None, family='teardrop', alpha=None, cruise=None):
        self.axis_deg, self.D, self.WD, self.sigma, self.hero = axis_deg, D, WD, sigma, hero
        self.family, self.alpha, self.cruise = family, alpha, cruise

    def describe(self):
        d = dict(family=self.family, axis_deg=round(self.axis_deg, 4), D=round(self.D, 4), WD=self.WD,
                 turn='port' if self.sigma == PORT else 'starboard', sigma=self.sigma,
                 hero=self.hero.name if self.hero else None, hero_row=self.hero.row if self.hero else -1)
        if self.family == 'lobe':
            d['alpha'] = self.alpha
            d['cruise'] = self.cruise
            d['WD'] = None
        return d


def axis_of(shape):
    a = math.radians(shape.axis_deg)
    return np.array([math.cos(a), math.sin(a)])


class Loop:
    """A built crossing: the spline from the relay to the cut, its speed profile and timing, and its numbers."""
    pass


GRAB_RULE = 'design'         # where the loop is cut for the grab, among the samples of its return half where the
                            # relay is 0-35 deg inside and 55-95 units away: 'design' the first one (final design
                            # 5.4.1); 'match' the one where the grab's circle bends as much as the loop (no yaw-rate
                            # step at the cut); 'reach' the first one a circle at 16 u/s can turn at the yaw cap


def grab_bearing_max(d, pace, rule):
    if rule == 'reach':
        x = d * math.radians(pace.yaw_max) / (2 * GRAB_SPEED)
        return min(GRAB_BRG, math.degrees(math.asin(min(1.0, x))))
    return GRAB_BRG


def build_loop(sy, P, shape, pace, hero=None, rule=None, cut_at=None):
    """Builds the crossing of one shape (the loop from the relay to the cut, as the final design measures it); None
    when it breaks a keep-out or finds no cut point. cut_at (lobes): the sample of the closed shape to cut at (recut
    gives the one GRAB_AIM s before the core), instead of the first one within GRAB_MAX of the relay."""
    rule = rule or GRAB_RULE
    if shape.family == 'lobe':
        bb, h0, h1 = lobe(P, axis_of(shape), shape.D, shape.alpha, shape.sigma, n=LOBE_N)
        rule = 'lobe'
    else:
        bb, h0, h1 = teardrop(P, axis_of(shape), shape.D, shape.WD * shape.D, shape.sigma, n=N_BACKBONE)
    inside = -shape.sigma          # -1: the turn's inside is to port
    full = Path(Spline([P] + bb + [P], h0, h1), ds=0.5)
    n = len(full.s)
    cut, best = None, None
    if rule == 'lobe':
        # the grab starts on the lobe's run-in: past its farthest point, the first sample within GRAB_MAX of the
        # relay with the relay at most GRAB_BRG off the nose (the run-in is nearly straight, the relay ahead)
        far_i = int(np.argmax(np.hypot(*(full.p - P).T)))
        for i in (range(far_i, n) if cut_at is None else [cut_at]):
            d = float(np.hypot(*(P - full.p[i])))
            if d > GRAB_MAX and cut_at is None:
                continue
            brg = math.degrees(math.atan2(P[1] - full.p[i][1], P[0] - full.p[i][0]) - full.heading[i])
            brg = ((brg + 180) % 360 - 180) * inside
            if -5.0 <= brg <= GRAB_BRG:
                cut = i
                break
        if cut is None:
            return None
    for i in (range(n // 2, n) if rule != 'lobe' else ()):
        d = float(np.hypot(*(P - full.p[i])))
        if d < GRAB_MIN or d > GRAB_MAX:
            continue
        brg = math.degrees(math.atan2(P[1] - full.p[i][1], P[0] - full.p[i][0]) - full.heading[i])
        brg = ((brg + 180) % 360 - 180) * inside
        if 0 <= brg <= grab_bearing_max(d, pace, rule):
            if rule != 'match':
                cut = i
                break
            # 'match': the sample of the window where the grab's circle bends as much as the loop does there
            miss = abs(2 * math.sin(math.radians(brg)) / d - abs(full.kappa[i]))
            if best is None or miss < best - 1e-12:
                best, cut = miss, i
    if cut is None:
        return None
    E2 = full.p[cut]
    h_end = np.array([math.cos(full.heading[cut]), math.sin(full.heading[cut])])
    # backbone points before the cut, none closer to it than KEEP_GAP units along the path: the study's rule (6
    # samples, 3 units) left a short last segment that curled the spline to a 6-unit radius at the cut, where the ship
    # crawled at about 1 u/s
    gap = int(round(KEEP_GAP / full.ds))
    keep = [q for q in bb if int(np.argmin(np.hypot(*(full.p - q).T))) < cut - gap]
    pts = [np.asarray(P, float)] + keep + [E2]
    spline = Spline(pts, h0, h_end)
    path = Path(spline, ds=0.5)
    # a lobe's run-in after the cut is checked too: it is the lobe's own (the grab follows it)
    chk = np.concatenate([path.p, full.p[cut:]]) if rule == 'lobe' else path.p
    rr = np.hypot(chk[:, 0], chk[:, 1])
    if (rr < star_keep(sy) - 0.25).any():
        return None
    far = np.hypot(*(chk - P).T) > 0.35 * sy.shown_orbit
    if (np.where(far, rr, 0) > KEEP_IN * sy.shown_orbit + 0.25).any():
        return None
    for b in sy.bodies:
        ko = keep_out(sy, b)
        if b is hero:
            ko = pass_distance(b, True, sy)
        if ko <= 0:
            continue
        if np.linalg.norm(np.array(b.pos) - P) < 15:
            ko = min(ko, 0.7 * np.linalg.norm(np.array(b.pos) - P))
        d = np.hypot(chk[:, 0] - b.x, chk[:, 1] - b.y)
        if (d < ko - 0.25).any():
            return None
    sp = crossing_pace(pace, shape.cruise or CRUISES[0]) if rule == 'lobe' else pace
    v, lim, t, _ = plan_speed(path, drawn_bodies(sy), sp, v0=RELAY_SPEED, v1=GRAB_SPEED)
    L = Loop()
    L.sy, L.P, L.shape, L.pace = sy, np.asarray(P, float), shape, pace
    L.pts, L.h0, L.h_end, L.spline, L.path, L.v, L.t = pts, h0, h_end, spline, path, v, t
    L.cut_point, L.grab_dist = E2, float(np.hypot(*(P - E2)))
    L.keep, L.rule = keep, rule
    L.inside = inside
    L.h_core = h1                      # the closed shape's heading into the core (the lobe's grab ends on it)
    L.run_in = float(full.length - full.s[cut])     # arc from the cut to the core along the closed shape
    L.full, L.cut_i = full, cut
    L.infl = inflections(path.kappa)
    tg, px, py, hd, vt = sample_time(path, v, t)
    m = motion_numbers(tg, px, py, hd, seen_bodies(sy), hide_start=HIDE_START)
    L.m = m
    L.T = float(t[-1])
    L.hero_look = hero_numbers(hero, tg, px, py, hd, inside) if hero is not None else None
    L.view = view_numbers(tg, hd)
    return L


class Leg5:
    """The whole crossing leg as GMN flies it: the loop to the cut, then the grab into the relay core."""
    pass


class Quintic:
    """The grab: a degree-7 Hermite curve from the cut (position and first three derivatives of the loop's end, so
    heading, curvature and its slope carry on) to the relay core (heading h1, straight, no curvature slope: the yaw
    rate dies away smoothly), parameter u = u0 + L tau, tau in [0, 1]. Power form c0 + c1 tau + ... + c7 tau^7 per
    axis (16 floats). (Named for the quintic it replaced, whose end curvature fell to 0 in the last second.)"""

    M = np.array([[1, 1, 1, 1], [4, 5, 6, 7], [12, 20, 30, 42], [24, 60, 120, 210]], float)

    def __init__(self, u0, p0, d1, d2, p1, t1, L, d3=None):
        self.u0, self.L = u0, L
        p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
        v0, a0 = np.asarray(d1) * L, np.asarray(d2) * L * L
        j0 = np.asarray(d3 if d3 is not None else np.zeros(2)) * L ** 3
        v1, a1, j1 = unit(t1) * L, np.zeros(2), np.zeros(2)
        c0, c1, c2, c3 = p0, v0, a0 / 2, j0 / 6
        rhs = np.array([p1 - (c0 + c1 + c2 + c3),
                        v1 - (c1 + 2 * c2 + 3 * c3),
                        a1 - (2 * c2 + 6 * c3),
                        j1 - 6 * c3])
        c4, c5, c6, c7 = np.linalg.solve(self.M, rhs)
        self.c = [c0, c1, c2, c3, c4, c5, c6, c7]

    def evaluate(self, uq):
        tau = np.clip((np.atleast_1d(uq) - self.u0) / self.L, 0, 1)[:, None]
        c = self.c
        p = np.zeros((len(tau), 2))
        d1 = np.zeros_like(p)
        d2 = np.zeros_like(p)
        for k in range(7, -1, -1):
            p = p * tau + c[k]
            if k >= 1:
                d1 = d1 * tau + k * c[k]
            if k >= 2:
                d2 = d2 * tau + k * (k - 1) * c[k]
        return p, d1 / self.L, d2 / (self.L * self.L)


class Pieces:
    """The loop's cubic spline, then the grab's quintic, as one curve in one parameter."""

    def __init__(self, spline, quintic):
        self.spline, self.quintic = spline, quintic
        self.length_param = spline.length_param + quintic.L

    def evaluate(self, tq):
        tq = np.atleast_1d(tq)
        p, d1, d2 = self.spline.evaluate(np.minimum(tq, self.spline.length_param))
        m = tq > self.spline.length_param
        if m.any():
            q, e1, e2 = self.quintic.evaluate(tq[m])
            p[m], d1[m], d2[m] = q, e1, e2
        return p, d1, d2


GRAB_TURNS = (2.0, 1.75, 1.5, 1.25)     # the grab's heading change into the core, in relay bearings off the nose


def build_leg(L, pace, hz=30.0):
    """The crossing leg as GMN flies it: the loop to the cut, then the grab into the core, as one G2 curve (the
    grab's degree-7 curve starts with the loop's end tangent, curvature and curvature slope, and ends straight). The speed rules hold over the
    whole leg. The grab's heading change is tried at 2, 1.75, 1.5 and 1.25 times the relay's bearing off the nose
    (2 is the circle through the core); the quickest leg that meets S1's leg criteria is kept, else the quickest
    with the fewest fails."""
    if getattr(L, 'leg', None) is not None and L.leg.loop.pace is pace:
        return L.leg
    P, E2 = L.P, L.cut_point
    d = P - E2
    dist = float(np.hypot(*d))
    beta = (math.atan2(d[1], d[0]) - math.atan2(L.h_end[1], L.h_end[0]) + math.pi) % (2 * math.pi) - math.pi
    u0 = L.spline.length_param
    _, d1, d2 = L.spline.evaluate([u0])
    d3 = 6 * np.asarray(L.spline.coef[-1][3])
    best = None
    if L.rule == 'lobe':
        # the lobe's run-in: one grab, onto the lobe's own heading into the core, over the lobe's own arc
        hc = L.h_core
        turn_c = (math.atan2(hc[1], hc[0]) - math.atan2(L.h_end[1], L.h_end[0]) + math.pi) % (2 * math.pi) - math.pi
        grabs = [(turn_c / beta if abs(beta) > 1e-9 else 0.0, hc, L.run_in)]
    else:
        grabs = []
        for k in GRAB_TURNS:
            turn = k * beta
            h1 = rot(L.h_end, math.degrees(turn))
            arc = dist * abs(turn / 2) / math.sin(abs(turn) / 2) if abs(turn) > 1e-4 else dist
            grabs.append((k, h1, arc))
    for k, h1, arc in grabs:
        q = Quintic(u0, E2, d1[0], d2[0], P, h1, arc, d3)
        pieces = Pieces(L.spline, q)
        path = Path(pieces, ds=0.5)
        sp = crossing_pace(pace, L.shape.cruise or CRUISES[0]) if L.rule == 'lobe' else pace
        v, lim, t, rounds = plan_speed(path, drawn_bodies(L.sy), sp, v0=RELAY_SPEED, v1=GRAB_SPEED)
        tg, px, py, hd, vt = sample_time(path, v, t, hz)
        mm = motion_numbers(tg, px, py, hd, seen_bodies(L.sy), hide_start=HIDE_START)
        nf = len(s1_fails(mm, inflections(path.kappa), view_numbers(tg, hd), pace, loop=False))
        key = (nf, float(t[-1]))
        if best is None or key < best[0]:
            best = (key, k, q, pieces, path, v, t)
    _, k, q, pieces, path, v, t = best
    G = Leg5()
    G.loop, G.quintic, G.pieces, G.path, G.v, G.t = L, q, pieces, path, v, t
    G.beta_deg, G.turn_k = math.degrees(beta), k
    G.sweep = k * beta
    G.s_cut = float(np.interp(u0, path.tpar, path.s))
    G.t_cut = float(np.interp(G.s_cut, path.s, t))
    G.T = float(t[-1])
    G.grab_time = G.T - G.t_cut
    G.infl = inflections(path.kappa)
    tg, px, py, hd, vt = sample_time(path, v, t, hz)
    G.m = motion_numbers(tg, px, py, hd, seen_bodies(L.sy), hide_start=HIDE_START)
    G.view = view_numbers(tg, hd)
    gi = tg >= G.t_cut
    yr = G.m['_yr']
    G.grab_yaw_peak = float(np.abs(yr[gi]).max()) if gi.any() else 0.0
    G.grab_v_min = float(vt[gi].min()) if gi.any() else GRAB_SPEED
    li = ~gi
    G.loop_yaw_peak = float(np.abs(yr[li]).max())
    G.loop_visible = float(np.degrees(np.sum(np.abs(np.diff(hd[li]))))) - G.m['hidden_start']
    G.loop_view = view_numbers(tg[li], hd[li])
    G.loop_ang_acc = float(np.abs(np.gradient(gs(yr), tg))[li].max())
    G.arc_len = float(path.length - G.s_cut)
    G.stay = stay_numbers(tg, hd, vt, yr, HIDE_START, hz, L.sy.shown_orbit)
    G.fails = stay_fails(G)
    return G


def stay_numbers(tg, hd, vt, yr, hide_start, hz, orbit):
    """The whole stay's feel: total and visible turning, the slowest speed while turning, the tightest turn radius
    (also as a share of the shown orbit), and the pivot seconds (in view, turning faster than 2 deg/s on a radius under
    PIVOT_SHARE x the shown orbit: the ship spins more than it travels)."""
    vis = tg >= hide_start
    turning = np.abs(yr) > 2.0
    radius = vt / np.maximum(np.radians(np.abs(yr)), 1e-9)
    n2 = min(int(hide_start * hz), len(hd) - 1)
    total = float(np.degrees(np.sum(np.abs(np.diff(hd)))))
    hidden = float(np.degrees(abs(hd[n2] - hd[0])))
    tv = turning & vis
    return dict(total_turn=total, visible_turn=total - hidden,
                v_min_turning=float(vt[tv].min()) if tv.any() else float(vt.min()),
                radius_min=float(radius[tv].min()) if tv.any() else float('inf'),
                radius_min_share=float(radius[tv].min() / orbit) if tv.any() else float('inf'),
                pivot_s=float(((radius < PIVOT_SHARE * orbit) & tv).sum() / hz),
                v_mean=float(np.mean(vt)), yaw_mean_visible=float(np.mean(np.abs(yr[vis]))) if vis.any() else 0.0)


def stay_fails(G):
    """S1's lines on the whole stay (the leg kind 5): no inflection, yaw peak <= cap + 0.5, yaw acceleration <= 2
    deg/s2, crab <= 20 and end error <= 5 deg, and 30-40 s at the 12 deg/s cap. Visible turning is not a line here:
    a loop out of and back into one relay with no S-bend turns 180 deg plus its corner at the relay, so the whole stay
    is over 180 by about the corner (stay_numbers reports it)."""
    pace = G.loop.pace
    f = s1_fails(G.m, G.infl, G.view, pace, loop=False)
    if abs(pace.yaw_max - STAY_CAP) < 1e-9 and not (STAY_MIN <= G.T <= STAY_MAX):
        f.append(f'stay {G.T:.1f} s')
    return f


def stay_score(G):
    """Lower wins: 4 per second outside 30-40 s, 0.3 per second off 35, 30 per inflection, 0.1 per degree of visible
    turning, 0.5 per pivot second, 20 per unit of the tightest radius's share of the shown orbit under 0.3."""
    T, st = G.T, G.stay
    sc = 0.0
    if T < STAY_MIN:
        sc += 4 * (STAY_MIN - T)
    if T > STAY_MAX:
        sc += 4 * (T - STAY_MAX)
    sc += 0.3 * abs(T - STAY_AIM) + 30 * G.infl + 0.1 * st['visible_turn'] + 0.5 * st['pivot_s']
    sc += 20 * max(0.0, 0.3 - st['radius_min_share'])
    return sc


def cut_for(G, seconds):
    """The full-shape sample where the leg G is `seconds` before the core: the run-in sample nearest that point."""
    L = G.loop
    t0 = max(0.0, G.T - seconds)
    p = np.array([np.interp(t0, G.t, G.path.p[:, 0]), np.interp(t0, G.t, G.path.p[:, 1])])
    far_i = int(np.argmax(np.hypot(*(L.full.p - L.P).T)))
    d = np.hypot(*(L.full.p[far_i:] - p).T)
    return far_i + int(np.argmin(d))


def recut(G, pace):
    """A lobe's leg with its grab starting GRAB_AIM s before the core (the cockpit's grab phase), when the relay is
    then within GRAB_BRG of the nose and the leg still passes; else G as it was."""
    L = G.loop
    i = cut_for(G, GRAB_AIM)
    if i == L.cut_i:
        return G
    L2 = build_loop(L.sy, L.P, L.shape, pace, cut_at=i)
    if L2 is None:
        return G
    G2 = build_leg(L2, pace)
    if G2.fails and not G.fails:
        return G
    L2.score, L2.fails, L2.leg = stay_score(G2), loop_fails(L2), G2
    L2.n_pass = getattr(L, 'n_pass', None)
    return G2


def _leg_sample(G, hz):
    return sample_time(G.path, G.v, G.t, hz)


Leg5.sample = _leg_sample


def leg_summary(G):
    m = G.m
    return dict(T=round(G.T, 2), loop_T=round(G.t_cut, 2), grab_time=round(G.grab_time, 2),
                s1_fails_leg=s1_fails(m, G.infl, G.view, G.loop.pace, loop=False),
                grab_turn_deg=round(math.degrees(G.sweep), 1), grab_turn_k=G.turn_k,
                grab_yaw_peak=round(G.grab_yaw_peak, 2), grab_v_min=round(G.grab_v_min, 2), infl=G.infl,
                loop_yaw_peak=round(G.loop_yaw_peak, 2), loop_ang_acc_peak=round(G.loop_ang_acc, 2),
                loop_visible_turn=round(G.loop_visible, 1),
                loop_crab_max=round(G.loop_view['crab_max'], 2), loop_crab_end=round(G.loop_view['crab_end'], 2),
                yaw_peak=round(m['yaw_peak'], 2), ang_acc_peak=round(m['ang_acc_peak'], 2),
                abs=round(m['abs'], 1), visible_turn=round(m['visible_turn'], 1),
                fastest_body=[round(m['fastest_body'][0], 1), m['fastest_body'][1], round(m['fastest_body'][2], 1)],
                crab_max=round(G.view['crab_max'], 2), crab_end=round(G.view['crab_end'], 2),
                segments=len(G.loop.pts) - 1, length=round(float(G.path.length), 2),
                stay={k: round(v, 2) for k, v in G.stay.items()}, stay_fails=G.fails,
                shape=G.loop.shape.describe())


def view_numbers(tg, hd, t_end=None):
    """BNC's view filter offline on a heading series: crab (view minus heading) after the first 2 s and at the end."""
    from .curves import view_filter
    hdd = np.degrees(hd)
    if len(tg) < 70:
        return dict(crab_max=0.0, crab_end=0.0, view_rate_max=0.0)
    vf = view_filter(tg, hdd, 12.0, 3.0, 1.0)
    crab = np.abs(vf - hdd)
    return dict(crab_max=float(crab[60:].max()), crab_end=float(crab[-1]),
                view_rate_max=float(np.abs(np.gradient(vf, tg)).max()))


def hero_numbers(b, tg, px, py, hd, inside):
    dx, dy = b.x - px, b.y - py
    d = np.hypot(dx, dy)
    alpha = np.degrees(np.arcsin(np.clip(b.r / np.maximum(d, b.r), 0, 1)))
    rel = np.unwrap(np.arctan2(dy, dx) - hd)
    rate = np.degrees(np.gradient(rel, tg))
    rel_d = np.degrees((rel + np.pi) % (2 * np.pi) - np.pi) * inside
    st = (rel_d >= 15) & (rel_d <= 60) & (alpha >= 1.5)
    return dict(name=b.name, row=b.row, alpha_max=float(alpha.max()), d_min=float(d.min()),
                stage_s=float(st.sum() / 30), stage_rate_max=float(np.abs(rate[st]).max()) if st.any() else None,
                stage_alpha_max=float(alpha[st].max()) if st.any() else None)


def score(L):
    T = L.T + L.grab_dist / GRAB_SPEED
    s = 0.0
    if T < 15:
        s += 4 * (15 - T)
    if T > 30:
        s += 4 * (T - 30)
    s += 0.3 * abs(T - 25) + 30 * L.infl
    h = L.hero_look
    if h:
        s -= 1.0 * min(h['stage_s'], 10)
        if h['stage_rate_max'] is not None:
            s += 0.4 * max(0, h['stage_rate_max'] - 6)
        s -= 0.5 * min(h['stage_alpha_max'] or 0, 10)
    s += 0.05 * L.m['visible_turn']
    return s


S1_LOOP_MIN, S1_LOOP_MAX = 15.0, 30.0     # s, at the S1_LOOP_CAP cap
S1_LOOP_CAP = 10.0         # deg/s: M0's S1 loop window was set for the cap of that time, and only applies there
S1_CRAB_MAX, S1_END_MAX = 20.0, 5.0      # deg


def s1_fails(m, infl, view, pace, T=None, loop=True):
    """S1's offline pass criteria (final design, S1 SP-MOTION) on a loop (loop=True) or a whole leg: no inflection,
    visible turning <= 180 deg (loops), yaw peak <= cap + 0.5, yaw acceleration <= 2 deg/s2, crab <= 20 deg and end
    error <= 5 deg (BNC's view filter), loop 15-30 s at the 10 deg/s cap. Returns the list of what fails."""
    f = []
    if infl:
        f.append(f'{infl} inflection(s)')
    if loop and m['visible_turn'] > 180.0 + 1e-6:
        f.append(f"visible turn {m['visible_turn']:.1f}")
    if m['yaw_peak'] > pace.yaw_max + 0.5 + 1e-6:
        f.append(f"yaw peak {m['yaw_peak']:.2f}")
    if pace.yaw_acc_max and m['ang_acc_peak'] > pace.yaw_acc_max + 0.005:
        f.append(f"yaw acc {m['ang_acc_peak']:.2f}")
    if view['crab_max'] > S1_CRAB_MAX:
        f.append(f"crab {view['crab_max']:.1f}")
    if view['crab_end'] > S1_END_MAX:
        f.append(f"end error {view['crab_end']:.1f}")
    if loop and T is not None and abs(pace.yaw_max - S1_LOOP_CAP) < 1e-9 and not (S1_LOOP_MIN <= T <= S1_LOOP_MAX):
        f.append(f'loop {T:.1f} s')
    return f


def loop_fails(L):
    return s1_fails(L.m, L.infl, L.view, L.pace, T=L.T)


def heroes(sy):
    """5.4.2 and 5.4.4: the first four candidates that are spheres or the Citadel, never a ringed body (BNC draws no
    rings yet) and never a body BNC does not draw."""
    return [h for h in candidates(sy) if h.kind in ('sphere', 'citadel') and not h.ringed][:4]


def shapes_for(P, H, sy):
    """The candidate shapes in their fixed order (axes, depths, widths; senses are looped by the caller)."""
    out = []
    if H is not None:
        ch = np.array(H.pos, float)
        dp = pass_distance(H, True, sy)
        for dl in (-20, -10, 0, 10, 20):
            w = rot(unit(ch - P), dl)
            for k in (0.4, 0.9, 1.5, 2.2):
                out.append((w, float(np.dot(ch - P, w)) + k * dp))
    else:
        for a in (-40, -20, 0, 20, 40):
            w = rot(unit(-P), a)
            for f in (0.5, 0.7, 0.9, 1.1):
                out.append((w, f * float(np.linalg.norm(P))))
    return out


def lobe_shapes(P):
    """The lobe candidates in their fixed order: axes off the direction to the star, depths, corners."""
    out = []
    for a in LOBE_AXES:
        w = rot(unit(-P), a)
        axis = math.degrees(math.atan2(w[1], w[0]))
        for f in LOBE_DEPTHS:
            for al in LOBE_ALPHAS:
                out.append((axis, f * float(np.linalg.norm(P)), al))
    return out


def search_lobe(g, sy, pace):
    """Plain crossings as lobes, chosen on the whole stay (the leg): port first, starboard only when no port lobe is
    valid. In a sense, the lobes are flown at the first cruise percentile; among the valid ones the best stay_score
    among those that pass stay_fails wins; when none passes, the same shapes are flown at the next cruise percentile
    (the keep-outs do not depend on it); when none passes at any, the best score at the first. The winner's grab is
    then re-cut to start GRAB_AIM s before the core (recut)."""
    P = np.array(relay_spot(g, sy)[0])
    for sigma in (PORT, STARBOARD):
        shapes, first, n_ok = lobe_shapes(P), None, 0
        for cruise in CRUISES:
            best, best_pass, n_pass, kept = None, None, 0, []
            for axis, D, al in shapes:
                shape = Shape(axis, D, None, sigma, None, family='lobe', alpha=al, cruise=cruise)
                L = build_loop(sy, P, shape, pace)
                if L is None:
                    continue
                kept.append((axis, D, al))
                G = build_leg(L, pace)
                sc = stay_score(G)
                L.score, L.fails, L.leg = sc, loop_fails(L), G
                if best is None or sc < best[0] - 1e-12:
                    best = (sc, L)
                if not G.fails:
                    n_pass += 1
                    if best_pass is None or sc < best_pass[0] - 1e-12:
                        best_pass = (sc, L)
            if first is None:
                first, n_ok, shapes = best, len(kept), kept
            if best is None:
                break
            if best_pass is not None:
                return _won(best_pass[1], pace, n_pass), n_ok, sigma
        if first is not None:
            return _won(first[1], pace, 0), n_ok, sigma
    return None, 0, None


def _won(L, pace, n_pass):
    G = recut(L.leg, pace)
    G.loop.leg = G
    G.loop.n_pass = n_pass
    return G.loop


def search(g, sy, pace, mode, rule=None, only=None):
    """mode 'plain' (no hero) or 'hero' (the four hero candidates; only: one hero by name, any drawn sphere). Port
    first; starboard only when no port candidate is valid. Returns (best Loop or None, valid count, sense used).
    Plain crossings are lobes (search_lobe) unless FAMILY is 'teardrop'."""
    if mode == 'plain' and only is None and FAMILY == 'lobe' and rule is None:
        return search_lobe(g, sy, pace)
    P = np.array(relay_spot(g, sy)[0])
    if only is not None:
        hs = [h for h in candidates(sy) if h.name.lower() == only.lower()][:1]
    else:
        hs = heroes(sy) if mode == 'hero' else [None]
    for sigma in (PORT, STARBOARD):
        best, n_ok, best_pass, n_pass = None, 0, None, 0
        for H in hs:
            for (w, D) in shapes_for(P, H, sy):
                if D < 60:
                    continue
                axis = math.degrees(math.atan2(w[1], w[0]))
                for WD in (0.15, 0.22, 0.3, 0.4, 0.5):
                    shape = Shape(axis, D, WD, sigma, H)
                    L = build_loop(sy, P, shape, pace, hero=H, rule=rule)
                    if L is None:
                        continue
                    n_ok += 1
                    sc = score(L)
                    L.score, L.fails = sc, loop_fails(L)
                    if best is None or sc < best[0] - 1e-12:
                        best = (sc, L)
                    if not L.fails:
                        n_pass += 1
                        if best_pass is None or sc < best_pass[0] - 1e-12:
                            best_pass = (sc, L)
        # S1's criteria first (a loop that meets them), then calm_loop2's score among them; a sense with valid loops
        # but none that meets them still wins over the other sense (port first, 5.4.4)
        pick = best_pass or best
        if pick is not None:
            pick[1].n_pass = n_pass
            return pick[1], n_ok, sigma
    return None, 0, None


# the run-time fallback's lobes (D x |P|, axis deg off the star, corner deg), the search's most frequent winners first
FALLBACK_LOBES = ((1.2, 60, 30), (1.2, -60, 30), (1.0, 60, 40), (1.0, -60, 40), (1.2, 45, 30), (1.2, -45, 30),
                  (0.8, 75, 40), (0.8, -75, 40), (1.4, 45, 30), (1.4, -45, 30))


def fallback(g, sy, pace):
    """The run-time fallback of 5.4.6. Lobes (FAMILY 'lobe'): port, FALLBACK_LOBES in order, each at the cruise
    percentiles in order; the first leg that passes stay_fails wins, else the valid one with the best stay_score
    (L.leg holds the leg; the grab is not re-cut). At most 30 speed plans. Teardrops: axis toward the star,
    D = 0.7 |P|, WD 0.22, port, then axes +-20 and +-40."""
    P = np.array(relay_spot(g, sy)[0])
    if FAMILY == 'lobe':
        best = None
        for Df, a, al in FALLBACK_LOBES:
            w = rot(unit(-P), a)
            for cruise in CRUISES:
                shape = Shape(math.degrees(math.atan2(w[1], w[0])), Df * float(np.linalg.norm(P)), None, PORT,
                              family='lobe', alpha=al, cruise=cruise)
                L = build_loop(sy, P, shape, pace)
                if L is None:
                    break
                G = build_leg(L, pace)
                L.leg = G
                if not G.fails:
                    return L, a
                sc = stay_score(G)
                if best is None or sc < best[0] - 1e-12:
                    best = (sc, L, a)
        return (best[1], best[2]) if best else (None, None)
    for a in (0, 20, -20, 40, -40):
        w = rot(unit(-P), a)
        shape = Shape(math.degrees(math.atan2(w[1], w[0])), 0.7 * float(np.linalg.norm(P)), 0.22, PORT)
        L = build_loop(sy, P, shape, pace)
        if L is not None:
            return L, a
    return None, None


def choose(plain, hero):
    """5.4.4: the hero loop only when it fits 30 s, else the plain loop; never while HEROES is off."""
    if HEROES and hero is not None and hero.T <= LOOP_MAX:
        return hero
    return plain


def summary(L):
    if L is None:
        return None
    m = L.m
    return dict(T=round(L.T, 2), grab_dist=round(L.grab_dist, 2), grab_s_at_16=round(L.grab_dist / GRAB_SPEED, 2),
                total=round(L.T + L.grab_dist / GRAB_SPEED, 2), net=round(m['net'], 1), abs=round(m['abs'], 1),
                visible_turn=round(m['visible_turn'], 1), hidden_start=round(m['hidden_start'], 1),
                infl=L.infl, yaw_peak=round(m['yaw_peak'], 2), ang_acc_peak=round(m['ang_acc_peak'], 2),
                s_over_6=round(m['s_over_6'], 1),
                fastest_body=[round(m['fastest_body'][0], 1), m['fastest_body'][1], round(m['fastest_body'][2], 1)],
                hero=({k: (round(v, 2) if isinstance(v, float) else v) for k, v in L.hero_look.items()}
                      if L.hero_look else None),
                crab_max=round(L.view['crab_max'], 2), crab_end=round(L.view['crab_end'], 2),
                view_rate_max=round(L.view['view_rate_max'], 2),
                shape=L.shape.describe(), segments=len(L.pts) - 1, length=round(float(L.path.length), 2),
                score=round(getattr(L, 'score', float('nan')), 3), s1_fails=loop_fails(L),
                n_pass=getattr(L, 'n_pass', None))
