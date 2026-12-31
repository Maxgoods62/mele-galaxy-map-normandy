# The planner's cost in game, estimated the way GalaxyMapNormandyRoute does it (StepCost, ChunkCount, Step): every pass
# over a path's samples, the 30 Hz grid or the obstacles is cut into chunks of about CHUNK_OPS estimated float
# operations, and a tick runs steps until STEP_BUDGET is spent (at least one step, at most MAX_STEPS). The numbers below
# are the class's defaultproperties; OPS_PER_MS is the rate measured in game (about 96,000 estimated operations a millisecond).
# open_leg records, for each candidate, the steps the class would run for it (candidate_steps), so a plan's ticks and
# operations come out of the same candidates, in the same order, with the same early stops (bends, skipped, slow, out on
# the path alone), and the search's own steps between them (the end of the first candidates, the fallback rows, the
# screen, the swing list a departure a step, the next swing and its clear test, the completion), as StepCost prices them.
import math

STEP_BUDGET = 150000
CHUNK_OPS = 40000
MAX_STEPS = 64
OPS_PER_MS = 96000.0
FPS = 60.0
COST_PATH_FINE = 45
COST_PATH_SAMPLE = 60
COST_OBSTACLE = 12
COST_WAY_SAMPLE = 40
COST_LIMIT = 20
COST_SPEED_BODY = 12
COST_TAP = 3
COST_SORT = 40
COST_GRID_SAMPLE = 80
COST_GRID_STEP = 15
COST_GRID_FACTOR = 60
# the flown motion (curves.Motion, the class's EaseAt): one segment piece of a window's sum. A table entry of the
# winner's legs sums about ease_segs pieces: the window's mean share of the leg's samples, plus its two ends.
COST_EASE_SEG = 12
WIDE_SAMPLES = 32
SMOOTH_UNITS = 8.0
# the screen (openleg.screen_candidate): a spline of a few waypoints (Thomas algorithm, about 60 operations a
# waypoint), its curvature at SCREEN_SAMPLES points a segment and the last end (about COST_SCREEN_SAMPLE each: a Horner
# evaluation, the curvature, the sign; the class's CostScreenSample)
COST_SCREEN_SPLINE = 60
COST_SCREEN_SAMPLE = 40
SCREEN_SAMPLES = 8


def chunks(total, item):
    """The chunk costs of a pass over `total` items of `item` operations (ChunkCount: at least one item a chunk)."""
    out, cur = [], 0
    total = max(int(total), 0)
    while True:
        n = max(1, min(CHUNK_OPS // max(int(item), 1), max(total - cur, 1)))
        out.append(int(item) * n)
        cur += n
        if cur >= total:
            return out


def path_steps(npts, length_param, nsamples):
    """RP_*Path (the spline), RP_PathFine and RP_PathSample."""
    nfine = max(400, int(length_param / 0.2))
    return [1000 + 200 * npts] + chunks(nfine, COST_PATH_FINE) + chunks(nsamples, COST_PATH_SAMPLE)


def obstacle_steps(nobs, n):
    return chunks(nobs, COST_OBSTACLE * n) + [40 * n]


def profile_steps(n, nbodies, ds, done_extra=0):
    """One speed profile: the limit, erosion, Gaussian, the passes (one step), the smoothing and SpeedDone (done_extra:
    the tight-turn test SpeedDone adds on a first profile that can leave the race)."""
    half = int(SMOOTH_UNITS / max(ds, 0.001))
    reach_g = min(int(3.0 * (half / 3.0) + 0.0001), n - 1) if half / 3.0 >= 0.5 else 0
    sig2 = max(1.0, half / 2.0)
    reach_s = min(int(3.0 * sig2 + 0.0001), n - 1)
    return (chunks(n, COST_LIMIT + COST_SPEED_BODY * (nbodies + 1)) + chunks(n, COST_TAP * (2 * half + 1)) +
            chunks(n, COST_TAP * (2 * reach_g + 1)) + [COST_SORT * n] + chunks(n, COST_TAP * (2 * reach_s + 1) + 5) +
            [20 * n + done_extra])


def ease_segs(length, ds, tau, total):
    """The class's EaseSegs: the segment pieces a window of the eased motion sums on average, 0 with no easing."""
    if not tau or tau <= 0.0:
        return 0
    return 2 + int(float(length) * tau / (max(float(ds), 0.001) * max(float(total), 0.001)))


def grid_steps(gridn):
    return (chunks(gridn, COST_GRID_SAMPLE) + chunks(gridn, COST_GRID_STEP) + chunks(gridn, COST_TAP * 37) +
            chunks(gridn, COST_GRID_STEP) + [100])


def yaw_round_steps(gridn, n):
    c = chunks(gridn, COST_GRID_FACTOR)
    c[0] += 2 * n
    return c + [10 * n]


def candidate_steps(leg, nobs, nbodies, planet_end=True, stop=None, out=None, geo=False, first=True):
    """The class's steps for one candidate. first: its waypoints are RP_Candidate's (a first candidate; a fallback's
    are RP_Fallback's, a swing's RP_SwingNext's, a rebuild's RP_Complete's, all counted apart). Then its paths (the
    keep-out fixes, the never-straight bows, the final path and RP_FinalDone); out 'bends': it stops there. Then
    RP_GeoChecks (the clearances, a pass over the obstacles, and the path's own checks). stop: the profile it left the
    race at (skipped, slow, or a tight turn on its first profile; -1: out on its path alone, before any profile), None
    when it ran to its checks (RP_Checks). geo: it could leave on its path alone (bGeoOut), so the first profile's
    SpeedDone also takes the tight-turn test."""
    steps = []
    if first:
        steps.append(2000 + (24 * (WIDE_SAMPLES + 1) * COST_WAY_SAMPLE if planet_end else 0))
    for stage, npts, lp, n in leg.builds:
        steps += path_steps(npts, lp, n)
        if stage == 'fix':
            steps += obstacle_steps(nobs, n)
        else:
            steps.append(10 * n)
    if out == 'bends':
        return steps
    n = len(leg.path.s)
    ds = float(leg.path.ds)
    steps += chunks(nobs, COST_OBSTACLE * n) + [10 * n]
    if stop is not None and stop < 0:
        return steps
    times = list(leg.profile_times)
    for j, tj in enumerate(times):
        steps += profile_steps(n, nbodies, ds, 10 * n if geo and j == 0 else 0)
        if stop is not None and j >= stop:
            return steps
        gridn = int(math.ceil(tj * 30.0))
        steps += grid_steps(gridn)
        if j < len(times) - 1:
            steps += yaw_round_steps(gridn, n)
    steps.append(40 * n)
    return steps


def tier_end_step(planet_end=True):
    """The RP_Candidate step that finds no first candidate left (StepCost prices it as one more candidate's)."""
    return [2000 + (24 * (WIDE_SAMPLES + 1) * COST_WAY_SAMPLE if planet_end else 0)]


def fallback_step(nbodies, ndepart):
    """RP_Fallback: a row's start (OrbitDepartureClear over ndepart turns) and its approach spiral."""
    return [2000 + 24 * (WIDE_SAMPLES + 1) * COST_WAY_SAMPLE + ndepart * (nbodies + 1) * 10]


def fallback_end_step():
    """The RP_Fallback step that finds the rows done (or FallbackFull built) and starts the swings."""
    return [100]


def complete_step(nbodies, ndepart):
    """RP_Complete: a candidate of the completion set up again, or the end of a completion group."""
    return fallback_step(nbodies, ndepart)


def finish_steps(n, segs=0):
    """RP_Finish over the winner: its legs, their tables (512 entries) and, eased, the split's three Newton steps."""
    if segs <= 0:
        return [40 * n + 512 * 40]
    return [40 * n + 515 * (40 + COST_EASE_SEG * segs)]


def winner_finish_steps(leg):
    """RP_Finish's step for the winner: eased when it flies an eased motion (Leg.motion)."""
    tau = leg.motion.tau if leg.motion is not None else 0.0
    return finish_steps(len(leg.path.s), ease_segs(leg.path.length, leg.path.ds, tau, leg.flown_time))


def screen_steps(npts):
    """RP_Screen: the spline through npts waypoints and its (npts - 1) x SCREEN_SAMPLES + 1 samples."""
    return [COST_SCREEN_SPLINE * npts + ((npts - 1) * SCREEN_SAMPLES + 1) * COST_SCREEN_SAMPLE]


def ticks(steps):
    """Step(): (ticks, the peak operations in one tick, the operations in all)."""
    t, i, peak, total = 0, 0, 0, 0
    while i < len(steps):
        used, k = 0, 0
        while i < len(steps) and k < MAX_STEPS:
            c = steps[i]
            if k > 0 and used + c > STEP_BUDGET:
                break
            used += c
            i += 1
            k += 1
        t += 1
        peak = max(peak, used)
        total += used
    return t, peak, total


COST_CSC = 90           # one Dubins way: two circle centres, the tangent, two angles, the list's insertion
COST_SPIRAL_START = 60  # one of the approach spiral's 24 starts: B, W, their headings, the star test
COST_CLEAR_POINT = 4    # one point of a swing's clear test, against each obstacle (a squared distance)


def swing_list_steps(ndep, orbit_start, nbodies, ndepart):
    """RP_SwingList, one step a departure (a free spot has one): OrbitDepartureClear, the 24 spiral starts, 3 Dubins
    ways each (4 from a free spot)."""
    return [500 + 24 * (COST_SPIRAL_START + (3 if orbit_start else 4) * COST_CSC) + ndepart * (nbodies + 1) * 10] * ndep


def swing_next_step(nbodies):
    """RP_SwingNext: the next entry and bow set up (its waypoints, obstacles and clear-test count), or the end of a
    radius."""
    return [2000 + 20 * nbodies]


def clear_steps(points, nobs):
    """RP_SwingClear over all of the polyline's points (StepCost counts them all, the test may stop at the first)."""
    return [200 + points * (10 + COST_CLEAR_POINT * nobs)]


COST_TURN_EVAL = 40     # one angle of a turn's scan or halving: the pose round the first turn, the chord's angle, the miss


def turn_list_steps(nscan, nbisect, nbodies, nlist=0):
    """RP_TurnList, one step a side and radius: the 24 spiral starts, each with its scan and (StepCost's allowance) two
    roots' halvings, and (StepCost's allowance) a walk over the merged list as it stands before the step (nlist)."""
    return [500 + 24 * (COST_SPIRAL_START + (nscan + 2 * nbisect) * COST_TURN_EVAL) + 20 * nlist]
