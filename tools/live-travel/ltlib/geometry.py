# Keep-outs, flyby distances, the teardrop backbone, the in-system leg builder and the cluster-view FTL arc.
# Ported from the live-travel study (research/curves/lt_plan.py, U8) with the final design's numbers (5.3, 5.9):
# passes no closer than 15 units (U8: 12), FTL arcs at least 10 s.
import math

import numpy as np

from .curves import Spline, Path, plan_speed, ease_motion, unit, rot, cross

ORBIT_END = 9.0          # map units from a destination planet's centre: inside the map's 10.95 "on this planet" radius
PASS_MIN = 15.0          # closest pass of a body (final design 5.3)
PASS_MAX = 45.0
KEEP_IN = 1.4            # widest orbits: the path stays inside this (the edge circle is at 1.5)
HERO_ALPHA = 6.0         # deg, angular radius of the hero at its closest
PASS_ALPHA = 3.0         # deg, angular radius of a passing body
FTL_SPOOL = 4.0          # s
FTL_SPEED = 25.0         # cluster units / s
FTL_MIN = 10.0           # s (final design 5.9)
ARC_TANGENT = 18.0       # deg, the cluster arc's end tangents off its chord
ARC_CLEAR = 25.0         # cluster units kept between an FTL arc and any other system of the cluster
JUMP_TIME = 12.0         # s, a relay jump (final design 5.7)
RELAY_SPEED = 14.0       # map units / s, out of a relay core
GRAB_SPEED = 16.0        # map units / s, the grab into a relay core
EDGE_SPEED = 24.0        # map units / s at the edge circle and the entry circle
# The start rule (start_keep): a ship that starts at rest by the star or a planet cannot keep a distance it does not have.
START_TURN = 20.0        # map units: the turn away from the body the rule counts on when the nose points at it
START_ROOM = 0.7         # the keep-out left: this share of the room that way out has
START_STAR = 0.85        # up to this share of it where the star's drawn surface asks for more
START_GAP = 0.5          # map units off the drawn surface, when the start has that room
STAR_SPOT = 1.6          # star keep-outs: how far out a trip to the star ends


def keep_out(sy, body):
    """Room kept round a body the ship does not fly by."""
    if body.kind in ('belt', 'placeholder') or body.never:
        return 0.0
    if body.kind == 'object':
        return sy.keep_share * 12.0
    if body.kind == 'citadel':
        return sy.keep_share * (body.r + 8.0)
    return sy.keep_share * max(4.0 * body.r, body.r + 8.0)


def star_keep(sy):
    return sy.keep_share * max(2.5 * sy.star_r, 0.12 * sy.shown_orbit, 12.0)


def start_keep(k, c, r, start, h0, star=False):
    """The start rule: what is left of the keep-out k of a body (centre c, drawn radius r; star: the star) for a ship
    that starts at rest at `start` with heading h0, not from an orbit. Its room is its distance from c, or, with its nose
    toward c, how near c a turn of radius START_TURN away from it passes. A room of k or more changes nothing. Less: the
    keep-out is START_ROOM of the room, or more to stay START_GAP off the drawn surface as far as the start allows (the
    star: up to START_STAR of the room; a planet: up to START_ROOM of the distance)."""
    x, y = start[0] - c[0], start[1] - c[1]
    d = math.hypot(x, y)
    h = unit(h0)
    room = d
    if x * h[0] + y * h[1] < 0.0:
        room = math.sqrt(d * d + START_TURN * START_TURN + 2.0 * START_TURN * abs(x * h[1] - y * h[0])) - START_TURN
    if room >= k:
        return k
    return max(START_ROOM * room, min(START_STAR * room if star else START_ROOM * d, r + START_GAP))


def start_inside(sy, start, h0):
    """The start rule lowers a keep-out for this start: the star's or a body's."""
    return (start_keep(star_keep(sy), (0.0, 0.0), sy.star_r, start, h0, True) < star_keep(sy) or
            any(start_keep(keep_out(sy, b), b.pos, b.r, start, h0) < keep_out(sy, b) for b in sy.bodies))


def pass_distance(body, hero, sy=None):
    a = math.radians(HERO_ALPHA if hero else PASS_ALPHA)
    hi = PASS_MAX if sy is None else min(PASS_MAX, max(0.45 * sy.shown_orbit, body.r + 6.0))
    return float(np.clip(body.r / math.sin(a), max(body.r + 5.0, PASS_MIN), hi))


class StarSpot:
    """The star as a destination: a trip to it ends as in an orbit of STAR_SPOT star keep-outs."""
    kind = 'star'

    def __init__(self, sy):
        self.name, self.pos, self.x, self.y, self.r = 'star', (0.0, 0.0), 0.0, 0.0, sy.star_r
        self.orbit_r = STAR_SPOT * star_keep(sy)


def orbit_dist(body):
    if body.kind == 'star':
        return body.orbit_r
    return max(ORBIT_END, 1.35 * body.r)


def pass_point(prev, body, nxt, d):
    c = np.array(body.pos)
    u = unit(nxt - prev)
    nl = rot(u, 90)
    turn = cross(c - prev, nxt - c)
    q_right, q_left = c - d * nl, c + d * nl
    sin_turn = turn / max(np.linalg.norm(c - prev) * np.linalg.norm(nxt - c), 1e-9)
    if abs(sin_turn) < 0.15:
        return q_right if np.linalg.norm(q_right) < np.linalg.norm(q_left) else q_left
    return q_right if turn >= 0 else q_left


def drawn_bodies(sy):
    """Bodies the speed rule watches: the star, then spheres, the Citadel and markers the map can show."""
    bl = [(0.0, 0.0, sy.star_r, 1.0)]
    for b in sy.bodies:
        if b.kind in ('sphere', 'citadel', 'object') and b.vis != 'never':
            bl.append((b.x, b.y, b.r, 1.0))
    return bl


def seen_bodies(sy):
    """Bodies the fastest-body number reports: spheres and the Citadel the map can show."""
    return [b for b in sy.bodies if b.kind in ('sphere', 'citadel') and b.vis != 'never']


def candidates(sy, exclude=()):
    """Flyby and hero candidates: always-shown spheres and the Citadel, biggest first, at most 6."""
    c = [b for b in sy.bodies if b.kind in ('sphere', 'citadel') and b.vis == 'always' and b not in exclude]
    c.sort(key=lambda b: (-b.r, b.index))
    return c[:6]


def teardrop(P, w, D, W, sigma, n=18):
    """Petal from the relay P: x = D sin^2(f/2) along w, y = W sin f sin(f/2) across, f 0..2 pi. sigma +1 puts the
    outgoing arm to starboard of w, so the loop turns to port (heading falling); -1 turns to starboard. Returns the
    inner samples and the two end headings."""
    P, w = np.asarray(P, float), unit(w)
    nn = rot(w, 90) * sigma
    pts = []
    for k in range(1, n):
        f = 2 * math.pi * k / n
        pts.append(P + D * math.sin(f / 2) ** 2 * w + W * math.sin(f) * math.sin(f / 2) * nn)
    return pts, unit(D * w + 2 * W * nn), unit(-D * w + 2 * W * nn)


# The lobe (retune 2026-11-26): a closed loop from the relay back into it whose curvature is a smooth bump along the
# arc, kappa(u) proportional to sin(pi u)^q, u = arc length / loop length. It turns 180 + alpha deg in all, alpha
# being the angle at the relay between the way out and the way back in; it is straight at both ends (out of the
# relay, and the run-in to the core) and has no tight tip, so the ship keeps its speed round the turn. q is the one
# value that closes the loop for that alpha (found by bisection); the loop is then scaled so its farthest point is D
# from the relay along the axis. For the same depth and alpha its sharpest bend is 1.5 to 3 times wider than the
# teardrop's tip (alpha 60: kappa_max D = 3.8 against 5.6; alpha 40: 5.1 against 15.1).
LOBE_SAMPLES = 2001
_LOBES = {}


def lobe_unit(alpha):
    """The unit lobe for a corner of alpha degrees: (u, x, y, heading rad, q, length / depth), turning to starboard
    (heading growing), its farthest point at (1, 0). Cached; a fixed sample count, so the same alpha gives the same
    bytes."""
    key = round(float(alpha), 6)
    if key in _LOBES:
        return _LOBES[key]
    th = math.radians(180.0 + alpha)
    u = np.linspace(0.0, 1.0, LOBE_SAMPLES)
    du = 1.0 / (LOBE_SAMPLES - 1)

    def heading(q):
        g = np.sin(np.pi * u) ** q
        G = np.concatenate([[0.0], np.cumsum(0.5 * (g[1:] + g[:-1]))])
        return th * G / G[-1]

    def closure(q):
        c = np.cos(heading(q) - th / 2)
        return float(np.sum(0.5 * (c[1:] + c[:-1])))

    lo, hi = 0.05, 400.0
    flo = closure(lo)
    for _ in range(90):
        m = math.sqrt(lo * hi)
        fm = closure(m)
        if (fm > 0) == (flo > 0):
            lo, flo = m, fm
        else:
            hi = m
    q = math.sqrt(lo * hi)
    psi = heading(q)
    x = np.concatenate([[0.0], np.cumsum(0.5 * (np.cos(psi[1:]) + np.cos(psi[:-1])) * du)])
    y = np.concatenate([[0.0], np.cumsum(0.5 * (np.sin(psi[1:]) + np.sin(psi[:-1])) * du)])
    x -= u * x[-1]                      # the closure residual (about 1e-12) spread along the loop
    y -= u * y[-1]
    i = int(np.argmax(np.hypot(x, y)))
    a = math.atan2(y[i], x[i])
    k = 1.0 / math.hypot(x[i], y[i])
    ca, sa = math.cos(-a), math.sin(-a)
    xr, yr = (ca * x - sa * y) * k, (sa * x + ca * y) * k
    out = (u, xr, yr, psi - a, q, k)
    _LOBES[key] = out
    return out


def lobe(P, w, D, alpha, sigma, n=18):
    """The lobe from the relay P along the axis w (toward its farthest point, D away), corner alpha deg. sigma +1 turns
    to port (heading falling), as the teardrop's sigma: the way out leaves alpha / 2 to the starboard side of w.
    Returns the inner samples (uniform in arc length) and the two end headings."""
    P, w = np.asarray(P, float), unit(w)
    u, x, y, psi, _, _ = lobe_unit(alpha)
    s = -sigma                         # the unit lobe turns to starboard: mirrored for a port turn
    nn = rot(w, 90)
    pts = []
    for kk in range(1, n):
        j = int(round(kk * (len(u) - 1) / n))
        pts.append(P + D * x[j] * w + D * s * y[j] * nn)
    h0 = rot(w, math.degrees(s * psi[0]))
    h1 = rot(w, math.degrees(s * psi[-1]))
    return pts, h0, h1


class Leg:
    """An in-system leg: waypoints (start, pass points, end), keep-out fixes, the never-straight bow, a speed profile
    and its timing. flybys: list of (body, hero)."""

    def __init__(self, sy, kind, start, h0, end, h1, flybys, v0, v1, pace, note='', mids=None, pre=None,
                 free_rest=False):
        """pre: waypoints right after the start, before any pass point (an open leg's run-out). free_rest: the ship
        starts at rest off an orbit (the start rule)."""
        self.sy, self.kind, self.note = sy, kind, note
        self.start, self.h0 = np.array(start, float), unit(h0)
        self.end, self.h1 = np.array(end, float), unit(h1)
        self.flybys = flybys
        self.mids = [np.array(m, float) for m in (mids or [])]
        self.pre = [np.array(m, float) for m in (pre or [])]
        self.v0, self.v1, self.pace = v0, v1, pace
        self.free_rest = free_rest
        self.build()

    def waypoints(self):
        head = [self.start] + self.pre
        pts = head + [np.array(b.pos, float) for b, _ in self.flybys] + self.mids + [self.end]
        if not self.flybys:
            return head + self.mids + [self.end]
        n0 = len(head)
        for _ in range(3):
            q = pts[:n0]
            for i, (b, hero) in enumerate(self.flybys):
                q.append(pass_point(q[-1], b, pts[n0 + i + 1], pass_distance(b, hero, self.sy)))
            q += pts[n0 + len(self.flybys):]
            pts = q
        return pts

    def obstacles(self):
        return Leg.obstacle_list(self.sy, self.start, self.end, self.flybys, self.h0 if self.free_rest else None)

    @staticmethod
    def obstacle_list(sy, start, end, flybys, h0=None):
        """The keep-outs of a leg from start to end with these flybys: the star, and every body with a keep-out (a
        flyby's is 0.8 of its pass; a body within 15 of the start (not a flyby) or of the end keeps at most 0.7 of
        that distance). h0: the heading of a free start at rest (the start rule, start_keep), else None."""
        start, end = np.asarray(start, float), np.asarray(end, float)
        fly = {id(b) for b, _ in flybys}
        k = star_keep(sy)
        obs = [(np.zeros(2), k if h0 is None else start_keep(k, (0.0, 0.0), sy.star_r, start, h0, True), 'star')]
        for b in sy.bodies:
            k = keep_out(sy, b)
            if k <= 0:
                continue
            if id(b) in fly:
                hero = [h for bb, h in flybys if bb is b][0]
                k = 0.8 * pass_distance(b, hero, sy)
            elif h0 is not None:
                k = start_keep(k, b.pos, b.r, start, h0)
            if np.linalg.norm(np.array(b.pos) - start) < 15 and id(b) not in fly:
                k = min(k, 0.7 * np.linalg.norm(np.array(b.pos) - start))
            if np.linalg.norm(np.array(b.pos) - end) < 15:
                k = min(k, 0.7 * np.linalg.norm(np.array(b.pos) - end))
            obs.append((np.array(b.pos, float), k, b.name))
        return obs

    def build(self):
        pts = self.waypoints()
        self.fixes = 0
        # cost.py: each path built, as (step, waypoints, spline parameter length, samples), in the class's order
        self.builds = []
        for _ in range(8):
            sp = Spline(pts, self.h0, self.h1)
            path = Path(sp, ds=0.5)
            self.builds.append(('fix', len(pts), float(sp.length_param), len(path.s)))
            worst = None
            for (c, k, name) in self.obstacles():
                d = np.hypot(path.p[:, 0] - c[0], path.p[:, 1] - c[1])
                i = int(d.argmin())
                if d[i] < k - 0.25 and 0 < i < len(d) - 1:
                    if worst is None or (k - d[i]) > worst[0]:
                        worst = (k - d[i], i, c, k, name)
            keep_in = KEEP_IN * self.sy.shown_orbit
            rr = np.hypot(path.p[:, 0], path.p[:, 1])
            near_end = (np.hypot(*(path.p - self.end).T) < 0.35 * self.sy.shown_orbit) | \
                       (np.hypot(*(path.p - self.start).T) < 0.35 * self.sy.shown_orbit)
            over = np.where(near_end, 0.0, rr - keep_in)
            io = int(over.argmax())
            if over[io] > 0.25 and (worst is None or over[io] > worst[0]):
                worst = (over[io], io, np.zeros(2), 0.0, 'edge')
            if worst is None:
                break
            _, i, c, k, name = worst
            x = path.p[i]
            tpar = path.tpar[i]
            near = min(range(1, len(pts) - 1), key=lambda q: abs(sp.t[q] - tpar)) if len(pts) > 2 else None
            seg = np.median(np.diff(sp.t))
            if name == 'edge':
                delta = -unit(x) * (np.linalg.norm(x) - keep_in) * 1.3
                newp = x + delta
            else:
                off = x - c
                if np.linalg.norm(off) < 1e-6:
                    off = rot(unit(path.p[min(i + 1, len(path.p) - 1)] - path.p[i]), 90)
                newp = c + unit(off) * k * 1.25
                delta = newp - x
            if near is not None and abs(sp.t[near] - tpar) < 0.35 * seg:
                pts[near] = pts[near] + delta
            else:
                j = int(np.searchsorted(sp.t, tpar))
                pts = pts[:j] + [newp] + pts[j:]
            self.fixes += 1
        # never straight: a run longer than 0.45 R whose curvature radius stays above 2.5 R gets a waypoint pushed
        # sideways (away from the star)
        for _ in range(4):
            sp = Spline(pts, self.h0, self.h1)
            path = Path(sp, ds=0.5)
            self.builds.append(('straight', len(pts), float(sp.length_param), len(path.s)))
            rc = 1.0 / np.maximum(np.abs(path.kappa), 1e-9)
            straight = rc > 2.5 * self.sy.shown_orbit
            best, run, start = (0, 0), 0, 0
            for k_, flag in enumerate(straight):
                if flag:
                    if run == 0:
                        start = k_
                    run += 1
                    if run > best[0]:
                        best = (run, start)
                else:
                    run = 0
            if best[0] * path.ds < 0.45 * self.sy.shown_orbit:
                break
            mid = best[1] + best[0] // 2
            x = path.p[mid]
            n = rot(unit(np.array([math.cos(path.heading[mid]), math.sin(path.heading[mid])])), 90)
            if np.dot(n, x) < 0:
                n = -n
            j = int(np.searchsorted(sp.t, path.tpar[mid]))
            pts = pts[:j] + [x + n * 0.06 * best[0] * path.ds] + pts[j:]
            self.fixes += 1
        self.pts = pts
        self.spline = Spline(pts, self.h0, self.h1)
        self.path = Path(self.spline, ds=0.5)
        self.builds.append(('final', len(pts), float(self.spline.length_param), len(self.path.s)))
        self.v, self.lim, self.t, self.speed_rounds = plan_speed(self.path, drawn_bodies(self.sy), self.pace,
                                                                 v0=self.v0, v1=self.v1)
        self.profile_times = list(plan_speed.times)
        # the motion the ship flies on a leg from rest to rest (curves.ease_motion), or None: it flies v and t
        self.motion = ease_motion(self.path, self.v, self.t, self.v0, self.v1, self.pace)
        self.clear = []
        for (c, k, name) in self.obstacles():
            d = np.hypot(self.path.p[:, 0] - c[0], self.path.p[:, 1] - c[1]).min()
            self.clear.append((name, float(d), float(k)))
        self.violations = [(n, d, k) for (n, d, k) in self.clear if d < k - 0.5]

    @property
    def time(self):
        """The profile's own time: the search's (the quickest wins, the slow rule)."""
        return float(self.t[-1])

    @property
    def flown_time(self):
        """The time the ship takes: the eased motion's end (the profile's time and JERK_SECONDS), else the profile's."""
        return self.motion.end if self.motion is not None else float(self.t[-1])


class ClusterArc:
    """Circular arc between two systems in the cluster view, end tangents 18 deg off the chord, bulging away from the
    cluster's middle; the other side or a flatter arc when it would pass within 25 units of another system."""

    def __init__(self, a, b, pace, tangent=ARC_TANGENT):
        A, B = np.array(a.layout), np.array(b.layout)
        self.A, self.B = A, B
        ch = B - A
        self.chord = float(np.linalg.norm(ch))
        mid = (A + B) / 2
        n = rot(unit(ch), 90)
        tau = 1.0 if np.dot(n, mid) >= 0 else -1.0
        others = [np.array(s.layout) for s in a.cluster.systems if s is not a and s is not b]
        best = None
        for tg, tt in ((tangent, tau), (tangent, -tau), (tangent / 2, tau), (tangent / 2, -tau)):
            self._setup(A, B, tg, tt)
            pts = self.points(60)
            clr = min([float(np.min(np.hypot(*(pts - o).T))) for o in others] or [1e9])
            if best is None or clr > best[0] + 1e-6:
                best = (clr, tg, tt)
            if clr >= ARC_CLEAR:
                best = (clr, tg, tt)
                break
        self.clearance, tangent, tau = best
        self.tau, self.tangent = tau, tangent
        self._setup(A, B, tangent, tau)
        self.time = max(FTL_MIN, FTL_SPOOL + self.length / (FTL_SPEED * pace.p))

    def _setup(self, A, B, tangent, tau):
        ch = B - A
        mid = (A + B) / 2
        n = rot(unit(ch), 90)
        al = math.radians(tangent)
        self.h_start = rot(unit(ch), tau * tangent)
        self.h_end = rot(unit(ch), -tau * tangent)
        self.radius = self.chord / (2 * math.sin(al))
        self.length = self.chord * al / math.sin(al)
        self.centre = mid - n * tau * self.radius * math.cos(al)

    def points(self, n=100):
        a0 = math.atan2(self.A[1] - self.centre[1], self.A[0] - self.centre[0])
        a1 = math.atan2(self.B[1] - self.centre[1], self.B[0] - self.centre[0])
        da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        aa = a0 + np.linspace(0, 1, n) * da
        return np.stack([self.centre[0] + self.radius * np.cos(aa), self.centre[1] + self.radius * np.sin(aa)], 1)


def edge_exit(sy, heading, cfg):
    h = unit(heading)
    return h * cfg['EdgeShare'] * sy.shown_orbit, h


def entry(sy, heading, toward, cfg):
    """Entry spot EntryShare out, on the side the ship comes from, turned 20 deg toward the destination's side."""
    h = unit(heading)
    opts = []
    for side in (20, -20):
        p = rot(-h, side) * cfg['EntryShare'] * sy.shown_orbit
        opts.append((np.linalg.norm(p - np.array(toward)), side, p))
    p = min(opts, key=lambda o: (o[0], o[1]))[2]
    return p, h
