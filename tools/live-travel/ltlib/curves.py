# Curves, arc length, speed profile and comfort numbers. Ported from the live-travel study (research/curves/
# lt_curves.py, U8) with the rule changes of the final design (5.4.5, 5.8):
#   - the body-rate rule measures a body's bearing in the cockpit frame (bearing minus heading), and a body counts
#     from 1.5 deg across (full weight from 3 deg);
#   - a yaw-acceleration cap (2 deg/s2) on the smoothed yaw-rate curve (plan_speed), applied only where it is passed;
#   - open legs only (kinds 1, 2, 6, 8): the tight-turn rule (turn_radius_numbers) and the slow rule (slow_limit).
# A path is a clamped C2 cubic spline through waypoints, chord-length parametrised, with the end headings given.
# Map frame: x, y are system-view map units from the star; a heading is atan2(dy, dx) in degrees or radians, the
# Unreal yaw of the same vector (BNC: map yaw + 16384 is the cockpit's starboard). So a heading that grows is a turn
# to starboard (kappa > 0) and one that falls is a turn to port (kappa < 0).
import math

import numpy as np

YAW_CAP = 12.0          # deg/s: the yaw cap (D5), the user's call; Pace, the trips, the bake and stage 1 all read it here

# The tight-turn rule (open legs, kinds 1, 2, 6, 8; fix pass 2026-11-26, it replaces the no-pivot rule and its glide
# rounds): the ship's turn radius (speed / turn rate, the same as 1 / |curvature| for a ship that follows its path) is
# never under MIN_TURN_RADIUS map units, except in the first and last NO_PIVOT_EDGE seconds at an orbit. What the user
# objects to is a turn on the spot, and a turn's radius does not change with speed: slowing the ship down (the glide
# rounds did that) only made the same turn slower. A candidate that breaks the rule fails ("tight turn"); the cure is a
# wider path (openleg.py: the run-out variants, the spiral start picked for the widest way in, the shorter spiral when
# the ship starts near its destination).
MIN_TURN_RADIUS = 15.0  # map units: the approach spiral's own end is 1 / sin(35 deg) x 9 = 15.7
NO_PIVOT_EDGE = 5.0     # s at an orbit, at the start and at the end, where the rule does not apply
# The slow rule: a candidate whose time at any of its speed profiles passes SLOW_GRACE + length / (SLOW_SPEED x pace)
# is out of the race (openleg.py: it can win only when every candidate is out), so a crawl never wins quietly. The
# slowest passing trip of the 2026-11-26 sweep (live_travel.py sweep) took 55 % of its limit.
SLOW_SPEED = 0.8        # map units / s at pace 100 %: the slowest average speed a trip may keep
SLOW_GRACE = 20.0       # s: the start from rest and the stop
# The jerk limit (spike S20, plan feel2 R6, 2026-11-26): the profile below changes its acceleration at once wherever
# the passes meet a limit or their smoothing is clipped, and the ship flew it with a constant speed between two samples,
# so the speed went in steps (G1 0.27 then 0.63 u/s at 1.9 s) and a leg ended at a flat 0.2 u/s and a dead stop. A leg
# that starts and ends at rest now flies the profile's own motion (constant acceleration between two samples, the rule
# timing() already counts with) averaged over the last JERK_SECONDS (Motion, ease_motion): every change of acceleration
# is spread over that time, so the jerk is at most the change over it divided by it; the speed and the acceleration
# start from 0 and reach 0 together at the stop; the distance is the same and the leg takes exactly JERK_SECONDS longer.
# The search, its speed rounds and its checks keep the profile's own motion, so every trip picks the same way as before.
# 0: no easing (build-s1c's motion). A leg that starts or ends under way (a later stage's, a crossing) keeps today's.
JERK_SECONDS = 0.5      # s


def unit(v):
    v = np.asarray(v, float)
    n = math.hypot(v[0], v[1])
    return v / n if n > 1e-9 else np.array([1.0, 0.0])


def rot(v, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array([c * v[0] - s * v[1], s * v[0] + c * v[1]])


def cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


class Spline:
    """Clamped cubic spline in 2D. Knots t_i = cumulative chord length; end first derivatives = unit headings x gain.
    Segment i: P(u) = A_i + B_i u + C_i u^2 + D_i u^3, u = t - t_i in [0, h_i]."""

    def __init__(self, pts, h0, h1, gain=1.0):
        P = np.asarray(pts, float)
        n = len(P) - 1
        assert n >= 1
        d = np.hypot(*(P[1:] - P[:-1]).T)
        d = np.maximum(d, 1e-3)
        self.t = np.concatenate([[0.0], np.cumsum(d)])
        self.P = P
        h = d
        self.coef = []
        M = np.zeros((n + 1, 2))
        for k in range(2):
            y = P[:, k]
            yp0 = unit(h0)[k] * gain
            yp1 = unit(h1)[k] * gain
            A = np.zeros((n + 1, n + 1))
            r = np.zeros(n + 1)
            A[0, 0], A[0, 1] = 2 * h[0], h[0]
            r[0] = 6 * ((y[1] - y[0]) / h[0] - yp0)
            for i in range(1, n):
                A[i, i - 1], A[i, i], A[i, i + 1] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]
                r[i] = 6 * ((y[i + 1] - y[i]) / h[i] - (y[i] - y[i - 1]) / h[i - 1])
            A[n, n - 1], A[n, n] = h[n - 1], 2 * h[n - 1]
            r[n] = 6 * (yp1 - (y[n] - y[n - 1]) / h[n - 1])
            M[:, k] = np.linalg.solve(A, r)
        for i in range(n):
            hi = h[i]
            y0, y1 = P[i], P[i + 1]
            m0, m1 = M[i], M[i + 1]
            self.coef.append((y0, (y1 - y0) / hi - hi * (2 * m0 + m1) / 6, m0 / 2, (m1 - m0) / (6 * hi), hi))
        self.length_param = self.t[-1]

    def evaluate(self, tq):
        tq = np.atleast_1d(tq)
        i = np.clip(np.searchsorted(self.t, tq, side='right') - 1, 0, len(self.coef) - 1)
        p = np.zeros((len(tq), 2))
        d1 = np.zeros_like(p)
        d2 = np.zeros_like(p)
        for j in range(len(self.coef)):
            m = i == j
            if not m.any():
                continue
            A_, B_, C_, D_, hi = self.coef[j]
            u = (tq[m] - self.t[j])[:, None]
            p[m] = A_ + u * (B_ + u * (C_ + u * D_))
            d1[m] = B_ + u * (2 * C_ + 3 * u * D_)
            d2[m] = 2 * C_ + 6 * u * D_
        return p, d1, d2

    def normalized(self):
        """Per segment (Ax, Ay, Bx, By, Cx, Cy, Dx, Dy, h) for P(tau) = A + tau (B + tau (C + tau D)), tau = u / h in
        [0, 1]: every coefficient in map units."""
        out = []
        for A_, B_, C_, D_, hi in self.coef:
            out.append((A_[0], A_[1], B_[0] * hi, B_[1] * hi, C_[0] * hi * hi, C_[1] * hi * hi,
                        D_[0] * hi ** 3, D_[1] * hi ** 3, hi))
        return out


class Path:
    """A spline sampled on a uniform arc-length grid (ds about 0.5 map units)."""

    def __init__(self, spline, ds=0.5):
        self.spline = spline
        tt = np.linspace(0, spline.length_param, max(400, int(spline.length_param / 0.2)))
        p, d1, d2 = spline.evaluate(tt)
        sp = np.hypot(d1[:, 0], d1[:, 1])
        s = np.concatenate([[0.0], np.cumsum(0.5 * (sp[1:] + sp[:-1]) * np.diff(tt))])
        self.length = s[-1]
        K = max(8, int(math.ceil(self.length / ds)))
        self.s = np.linspace(0, self.length, K + 1)
        self.tpar = np.interp(self.s, s, tt)
        self.p, d1, d2 = spline.evaluate(self.tpar)
        sp = np.hypot(d1[:, 0], d1[:, 1])
        self.heading = np.arctan2(d1[:, 1], d1[:, 0])
        self.kappa = (d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]) / np.maximum(sp, 1e-9) ** 3
        self.min_param_speed = sp.min()
        self.ds = self.s[1] - self.s[0]


def gauss_smooth(x, sigma_samples):
    """Gaussian smoothing, mirrored at the ends (odd reflection keeps the end value and slope)."""
    if sigma_samples < 0.5:
        return x.copy()
    r = int(3 * sigma_samples)
    r = min(r, len(x) - 1)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma_samples) ** 2)
    k /= k.sum()
    head = 2 * x[0] - x[1:r + 1][::-1]
    tail = 2 * x[-1] - x[-r - 1:-1][::-1]
    return np.convolve(np.concatenate([head, x, tail]), k, mode='valid')


def erode(x, half):
    """Running minimum over +-half samples; the window shrinks at both ends."""
    if half < 1:
        return x.copy()
    from numpy.lib.stride_tricks import sliding_window_view
    xp = np.concatenate([np.full(half, np.inf), x, np.full(half, np.inf)])
    out = sliding_window_view(xp, 2 * half + 1).min(axis=1)
    n = len(x)
    for i in range(min(half, n)):
        out[i] = x[0:2 * i + 1].min()
        j = n - 1 - i
        out[j] = x[j - i:n].min()
    return out


class Pace:
    """Limits at pace p (final design 5.8): v_max and a_max scale with p; the yaw cap, the yaw-acceleration cap and
    the body cap never do."""

    def __init__(self, p=1.0, **kw):
        self.p = p
        self.v_max = 45.0 * p            # map units / s
        self.a_max = 8.0 * p             # map units / s^2
        self.yaw_max = YAW_CAP           # deg / s
        self.yaw_acc_max = 2.0           # deg / s^2, measured on the smoothed yaw rate (None: off)
        self.body_max = 12.0             # deg / s, a body's bearing rate in the cockpit frame
        self.min_alpha = 1.5             # deg: a body counts from this angular radius (full weight from twice it)
        self.cockpit_frame = True        # False: the study's map-frame rule (bearing rate only)
        self.smooth_units = 8.0          # erosion + Gaussian width along the path, map units
        self.flatten = 50.0              # percentile of the leg's own limit used as its cruise (None: off)
        self.flatten_first = False       # True: the cruise is taken once, from the first profile, and kept through
                                         # the yaw-acceleration rounds (which then only slow the ship where they act)
        self.jerk_seconds = JERK_SECONDS  # s: a leg from rest to rest flies its profile averaged over this (Motion)
        for k, v in kw.items():
            setattr(self, k, v)

    def describe(self):
        return dict(p=self.p, v_max=self.v_max, a_max=self.a_max, yaw_max=self.yaw_max,
                    yaw_acc_max=self.yaw_acc_max, body_max=self.body_max, min_alpha=self.min_alpha,
                    cockpit_frame=self.cockpit_frame, smooth_units=self.smooth_units, flatten=self.flatten,
                    jerk_seconds=self.jerk_seconds)


def speed_profile(path, bodies, pace, v0=0.0, v1=0.0, extra=None, flat=None):
    """bodies: list of (x, y, r, weight). extra: an added limit per sample (the yaw-acceleration pass). flat: the
    cruise cap to use instead of the percentile (pace.flatten_first). Returns (v per sample, the limit); the cruise
    cap used is left in speed_profile.flat."""
    n = len(path.s)
    lim = np.full(n, pace.v_max)
    k = np.abs(path.kappa)
    lim = np.minimum(lim, math.radians(pace.yaw_max) / np.maximum(k, 1e-9))
    if extra is not None:
        lim = np.minimum(lim, extra)
    tx, ty = np.cos(path.heading), np.sin(path.heading)
    for (bx, by, br, w) in bodies:
        if w <= 0:
            continue
        dx, dy = bx - path.p[:, 0], by - path.p[:, 1]
        d = np.maximum(np.hypot(dx, dy), br)
        sin_t = (tx * dy - ty * dx) / d                    # sin(bearing - heading), signed
        if pace.cockpit_frame:
            # the bearing seen through the glass moves at v (sin_t / d - kappa): the ship's own turn counts
            per_v = np.abs(sin_t - path.kappa * d)
        else:
            per_v = np.abs(sin_t)
        alpha = np.degrees(np.arcsin(np.clip(br / d, 0, 1)))
        weight = np.clip((alpha - pace.min_alpha) / pace.min_alpha, 0, 1) * w
        rate_lim = math.radians(pace.body_max) * d / np.maximum(per_v, 0.15)
        lim = np.minimum(lim, rate_lim / np.maximum(weight, 1e-3))
    half = int(pace.smooth_units / path.ds)
    lim = np.minimum(lim, gauss_smooth(erode(lim, half), half / 3.0))
    if pace.flatten:
        if flat is None:
            flat = max(np.percentile(lim, pace.flatten), 1.0)
        lim = np.minimum(lim, flat)
    speed_profile.flat = flat
    # forward and backward acceleration passes, v_i^2 <= v_j^2 + 2 sum(a ds) between them: a running minimum over
    # the cumulative sum, so a per-sample acceleration limit stays vectorised. With the yaw-acceleration cap, the
    # ramp term of the nose's angular acceleration (a kappa) is held under it: a <= cap / |kappa|.
    acc = np.full(n, pace.a_max)
    if pace.yaw_acc_max:
        acc = np.minimum(acc, math.radians(pace.yaw_acc_max) / np.maximum(np.abs(path.kappa), 1e-9))
    seg = 2 * 0.5 * (acc[1:] + acc[:-1]) * path.ds
    A = np.concatenate([[0.0], np.cumsum(seg)])
    w = lim ** 2
    w[0] = min(w[0], v0 ** 2)
    fwd = np.minimum.accumulate(w - A) + A
    w = np.minimum(w, fwd)
    w[-1] = min(w[-1], v1 ** 2)
    B = A[-1] - A
    bwd = (np.minimum.accumulate((w - B)[::-1]))[::-1] + B
    v = np.sqrt(np.maximum(np.minimum(w, bwd), 0))
    passes = v.copy()
    vs = gauss_smooth(v, max(1.0, half / 2.0))
    v = np.clip(vs, 0.5 * passes, 1.03 * passes)
    v[0] = min(passes[0], v0)
    v[-1] = min(passes[-1], v1)
    return np.maximum(v, 0.0), lim


SLOW = 2.0


def turn_radius_numbers(path, t, orbit_start, orbit_end, edge=NO_PIVOT_EDGE):
    """The tight-turn rule on the path's own samples (curvature path.kappa, time t): (the tightest turn radius, 1 /
    |kappa|, or inf on a straight path; the time it comes at, or None). The first (orbit_start) and last (orbit_end)
    `edge` seconds do not count."""
    t = np.asarray(t, float)
    m = np.ones(len(t), bool)
    if orbit_start:
        m &= t >= edge
    if orbit_end:
        m &= t <= t[-1] - edge
    if not m.any():
        return float('inf'), None
    k = np.where(m, np.abs(path.kappa), 0.0)
    i = int(np.argmax(k))
    if k[i] <= 1e-9:
        return float('inf'), None
    return float(1.0 / k[i]), float(t[i])


def slow_limit(length, pace):
    """The slow rule's limit in seconds for a leg of this length at this pace."""
    return SLOW_GRACE + float(length) / (SLOW_SPEED * pace.p)


def plan_speed(path, bodies, pace, v0=0.0, v1=0.0, rounds=4):
    """speed_profile (which holds the ramp term of the yaw acceleration), then the cruise term (final design 5.8, "from
    the yaw-rate curve, smoothed"): where the smoothed yaw rate's slope still passes the cap, the limit there is
    lowered (at most four times, never under 0.3 of the first profile) and the profile made again. Returns (v, lim, t,
    yaw-acceleration rounds used); the time of every profile made, in order, is left in plan_speed.times (the class
    looks at each: the slow rule, and a candidate already slower than the best that passes)."""
    v, lim = speed_profile(path, bodies, pace, v0, v1)
    flat = speed_profile.flat if getattr(pace, 'flatten_first', False) else None
    t = timing(path, v)
    plan_speed.times = [float(t[-1])]
    cap = pace.yaw_acc_max
    if not cap:
        return v, lim, t, 0
    extra = np.full(len(path.s), np.inf)
    floor = 0.3 * v
    used = 0
    while used < rounds:
        tg, px, py, hd, vt = sample_time(path, v, t)
        if len(tg) < 40:
            break
        yr = np.degrees(np.gradient(hd, tg))
        acc = np.abs(np.gradient(gs(yr), tg))
        if acc.max() <= cap + 0.02:
            break
        s_t = np.interp(tg, t, path.s)
        over = acc > cap
        # lower the speed by sqrt(cap / acc) (the cruise term v^2 dkappa/ds scales with v^2) round the samples over
        factor = np.ones(len(path.s))
        idx = np.clip(np.searchsorted(path.s, s_t[over]), 0, len(path.s) - 1)
        for i, a in zip(idx, acc[over]):
            f = math.sqrt(cap / a) * 0.97
            lo, hi = max(0, i - int(6 / path.ds)), min(len(path.s), i + int(6 / path.ds) + 1)
            factor[lo:hi] = np.minimum(factor[lo:hi], f)
        # only where the ship is under way (>= SLOW u/s): near a start or stop from rest the ramp term rules, and
        # a limit taken from the ramp itself would compound round after round into a crawl
        hit = (factor < 1) & (v >= SLOW)
        extra = np.minimum(extra, np.where(hit, np.maximum(np.maximum(v * factor, floor), SLOW), np.inf))
        used += 1
        v, lim = speed_profile(path, bodies, pace, v0, v1, extra=extra, flat=flat)
        t = timing(path, v)
        plan_speed.times.append(float(t[-1]))
    return v, lim, t, used


def timing(path, v):
    vm = 0.5 * (v[1:] + v[:-1])
    dt = path.ds / np.maximum(vm, 1e-3)
    return np.concatenate([[0.0], np.cumsum(dt)])


def ease_motion(path, v, t, v0, v1, pace):
    """The eased motion the ship flies on a leg from rest to rest (Motion, JERK_SECONDS: pace.jerk_seconds), or None
    (a leg that starts or ends under way, or no easing: it flies v and t as they are). The search and its checks keep
    the profile's own motion (plan_speed's v and t), so they choose as before. The flown motion is that profile averaged
    over the window: never ahead of it at the same time, the same at a steady cruise; where it slows down, the flown
    speed at the same point of the path can be up to about 0.3 u/s higher (S20's sweep of every winner: yaw peaks at
    most 0.12 deg/s higher, yaw-acceleration peaks at most 0.03 deg/s2 higher, the same pass counts)."""
    tau = float(getattr(pace, 'jerk_seconds', 0.0) or 0.0)
    if tau <= 0.0 or v0 != 0.0 or v1 != 0.0:
        return None
    return Motion(path.s, t, v, tau)


class Motion:
    """The eased motion of a leg from rest to rest (JERK_SECONDS; GalaxyMapNormandyRoute.EaseAt is the same in the
    game). The profile's own motion P(u): constant acceleration between two samples (arc s, time r, speed v; the
    acceleration a_k = 2 (s_k+1 - s_k - v_k h_k) / h_k^2, which with timing()'s h_k is (v_k+1 - v_k) / h_k and lands on
    s_k+1 exactly), at rest at 0 before the start and at the end after it. The ship's arc at time t (0 to R + tau, R
    the profile's time) is the mean of P over [t - tau, t]: S(t) = (Q(t) - Q(t - tau)) / tau, Q the time integral of P
    (float64 here; the class, in float32, sums the window's pieces from P(t - tau) up instead); its speed (P(t) - P(t -
    tau)) / tau; its acceleration (v(t) - v(t - tau)) / tau, so the jerk is the change of the profile's acceleration
    over tau, divided by tau. S(0) = 0 and S(R + tau) = the length, with speed and acceleration 0 at both."""

    def __init__(self, s, r, v, tau):
        self.s = np.asarray(s, float)
        self.r = np.asarray(r, float)
        self.v = np.asarray(v, float)
        self.tau = float(tau)
        h = np.diff(self.r)
        self.h = h
        self.a = 2.0 * (np.diff(self.s) - self.v[:-1] * h) / (h * h)
        self.I = np.concatenate([[0.0], np.cumsum(self.s[:-1] * h + self.v[:-1] * h * h / 2.0 + self.a * h ** 3 / 6.0)])
        self.R = float(self.r[-1])
        self.L = float(self.s[-1])
        self.end = self.R + self.tau

    def _seg(self, u):
        k = np.clip(np.searchsorted(self.r, u, side='right') - 1, 0, len(self.r) - 2)
        return k, u - self.r[k]

    def pos(self, u):
        u = np.asarray(u, float)
        k, x = self._seg(u)
        p = self.s[k] + self.v[k] * x + self.a[k] * x * x / 2.0
        return np.where(u <= 0.0, 0.0, np.where(u >= self.R, self.L, p))

    def integral(self, u):
        u = np.asarray(u, float)
        k, x = self._seg(u)
        q = self.I[k] + self.s[k] * x + self.v[k] * x * x / 2.0 + self.a[k] * x ** 3 / 6.0
        return np.where(u <= 0.0, 0.0, np.where(u >= self.R, self.I[-1] + self.L * (u - self.R), q))

    def at(self, t):
        """(arc, speed) of the eased motion at the times t (clamped to 0 .. end)."""
        t = np.clip(np.asarray(t, float), 0.0, self.end)
        sn = (self.integral(t) - self.integral(t - self.tau)) / self.tau
        vn = (self.pos(t) - self.pos(t - self.tau)) / self.tau
        return sn, vn

    def time_of(self, k):
        """The eased motion's exact time at sample k (Route.EaseTimeOf): 0 and the end at the two ends, else three
        Newton steps from the sample's profile time plus tau / 2."""
        n = len(self.s)
        if k <= 0:
            return 0.0
        if k >= n - 1:
            return self.end
        t = self.r[k] + self.tau / 2.0
        for _ in range(3):
            sn, vn = self.at(t)
            if float(vn) > 1e-6:
                t = min(max(t - (float(sn) - self.s[k]) / float(vn), 0.0), self.end)
        return float(t)


def gs(x, s=6):
    """The study's yaw-rate smoothing before the angular acceleration is measured (6 samples at 30 Hz)."""
    k = np.exp(-0.5 * (np.arange(-3 * s, 3 * s + 1) / s) ** 2)
    k /= k.sum()
    return np.convolve(np.concatenate([np.full(3 * s, x[0]), x, np.full(3 * s, x[-1])]), k, mode='valid')


def inflections(kappa, eps=2e-4):
    sig = np.sign(np.where(np.abs(kappa) < eps, 0, kappa))
    nz = sig[sig != 0]
    return int(np.sum(np.abs(np.diff(nz)) == 2)) if len(nz) else 0


def sample_time(path, v, t, hz=30.0, motion=None):
    """The path on a uniform time grid: (tg, x, y, heading unwrapped (rad), speed). motion: the motion a leg flies
    (Leg.motion, ease_motion): the arc and the speed are its own at each tick and the grid runs to its end; None: the
    samples' arc and speed read across in straight lines (the search's grid)."""
    T = float(t[-1]) if motion is None else motion.end
    tg = np.arange(0, T, 1 / hz)
    if motion is not None:
        s_t, vt = motion.at(tg)
    else:
        s_t = np.interp(tg, t, path.s)
        vt = np.interp(s_t, path.s, v)
    hd = np.unwrap(np.interp(s_t, path.s, np.unwrap(path.heading)))
    px = np.interp(s_t, path.s, path.p[:, 0])
    py = np.interp(s_t, path.s, path.p[:, 1])
    return tg, px, py, hd, vt


def motion_numbers(tg, px, py, hd, bodies, hide_start=2.0, hz=30.0, inside=None):
    """Yaw, turning and body-rate numbers on a 30 Hz grid. bodies: Body objects (spheres and the Citadel count for the
    fastest body). inside: +1 starboard turn, -1 port turn (for the hero's stage)."""
    yr = np.degrees(np.gradient(hd, tg)) if len(tg) > 2 else np.zeros(len(tg))
    n2 = min(int(hide_start * hz), len(hd) - 1)
    hidden = float(np.degrees(abs(hd[n2] - hd[0])))
    absturn = float(np.degrees(np.sum(np.abs(np.diff(hd)))))
    out = dict(T=float(tg[-1]), net=float(np.degrees(hd[-1] - hd[0])), abs=absturn, hidden_start=hidden,
               visible_turn=absturn - hidden, yaw_peak=float(np.abs(yr).max()),
               s_over_6=float((np.abs(yr) > 6).sum() / hz),
               ang_acc_peak=float(np.abs(np.gradient(gs(yr), tg)).max()) if len(tg) > 40 else 0.0)
    fastest = (0.0, '', 0.0)
    for b in bodies:
        dx, dy = b.x - px, b.y - py
        d = np.hypot(dx, dy)
        alpha = np.degrees(np.arcsin(np.clip(b.r / np.maximum(d, b.r), 0, 1)))
        rel = np.unwrap(np.arctan2(dy, dx) - hd)
        rate = np.degrees(np.gradient(rel, tg))
        m = alpha >= 1.5
        if m.any():
            i = int(np.argmax(np.where(m, np.abs(rate), 0)))
            if abs(rate[i]) > fastest[0]:
                fastest = (float(abs(rate[i])), b.name, float(alpha[i]))
    out['fastest_body'] = fastest
    out['_yr'] = yr
    return out


def view_filter(tg, hd_deg, cap=12.0, acc=3.0, look=1.0):
    """BNC's view filter offline (final design 10.3, no framing): the view yaw eases toward the heading 1 s ahead,
    rate cap 12 deg/s, acceleration cap 3 deg/s2. Returns the view yaw per sample (deg)."""
    dt = tg[1] - tg[0]
    n = len(tg)
    v = np.zeros(n)
    v[0] = hd_deg[0]
    w = 0.0
    sh = int(round(look / dt))
    for i in range(1, n):
        tgt = hd_deg[min(i + sh, n - 1)]
        want = max(-cap, min(cap, (tgt - v[i - 1]) / 1.0))
        dw = max(-acc * dt, min(acc * dt, want - w))
        w += dw
        v[i] = v[i - 1] + w * dt
    return v
