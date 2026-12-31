#!/usr/bin/env python3
"""Check the two live markers' flight curves without starting the game.

python3 -I -B tools/live-travel/check_motion.py [--all-paces] [--arrivals] [--orbits] [--cockpit <src>]

Use the map tables and the planner's control points. Work in the XY plane
as in ltlib.launch, where multiplication by 1j turns a vector 90 degrees.
"""
from argparse import ArgumentParser
from itertools import permutations
from math import pi
from pathlib import Path
import sys

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_routes import HERE, SRC, array, default, launch_config, require
from ltlib import launch, transfer
from ltlib.curves import Pace, view_filter
from ltlib.data import Galaxy, read_director, relay_spot
from ltlib.openleg import DEPART_TURN_STOP, open_leg, orbit_departure
from ltlib.stage1 import MIN_TURN, PlannedLeg


def bow(velocity, clock, target, end_rate, cfg, radius):
    """Route.SteerMarker, starting from the exact bow at the end of the leg."""
    limit = np.minimum(np.radians(cfg['YawCapDeg']), abs(velocity) / radius)
    accel = np.radians(cfg['MarkerTurnAccel'])
    ramp = accel * np.r_[0., np.cumsum(clock)]
    limit[0] = 0.
    limit = ramp + np.minimum.accumulate(limit - ramp)
    rate = np.empty_like(target)
    yaw = target.copy()
    rate[-1] = end_rate
    for i in range(len(clock)-1, -1, -1):
        dt = clock[i]
        want = ((yaw[i+1] - target[i] + pi) % (2.*pi) - pi) / dt
        step = accel * dt
        w = min(rate[i+1] + step, max(rate[i+1] - step, want))
        rate[i] = min(limit[i], max(-limit[i], w))
        yaw[i] = yaw[i+1] - .5 * dt * (rate[i]+rate[i+1])
    return yaw, rate


def hermite(a, d, v0, v1, dt, u):
    """Independent evaluation via Bézier controls and the derivative curve."""
    b, c = a + v0 * dt / 3., d - v1 * dt / 3.
    return launch.bezier([a, b, c, d], u), launch.bezier([b-a, c-b, d-c], u) * 3. / dt


def table(x, y, at, by_time, entering):
    """Evaluate the whole joined table at once. Each boundary has a single derivative."""
    dx = np.diff(x)
    slopes = np.diff(y)/dx
    a, b = slopes[:-1], slopes[1:]
    middle = np.where((a > 0) & (b > 0), 2.*a*b / np.maximum(a+b, 1.e-12), 0.)
    v = np.r_[0. if by_time else slopes[0], middle, 0. if by_time else slopes[-1]]
    if entering and by_time:
        j = int(np.clip(round(1.5/dx[0]), 1, 85))
        mean = (y[j]-y[0])/(x[j]-x[0])
        v[0] = .5*mean
        x, y, v = [np.r_[a[0], a[j:]] for a in (x, y, v)]
        if v[1] > 2.*mean:
            # Add the coasting interval explicitly. The remaining cubic
            # accelerates from its constant speed to the first real knot.
            coast_time = x[1] * (1.-3.*v[0]/(v[1]-v[0]))
            x, y, v = (np.insert(a, 1, value) for a, value in
                       ((x, coast_time), (y, coast_time*v[0]), (v, v[0])))
        dx = np.diff(x)
    i = np.clip(np.searchsorted(x, at, side='right') - 1, 0, len(x)-2)
    u = np.clip((at-x[i])/dx[i], 0., 1.)
    return hermite(y[i], y[i+1], v[i], v[i+1], dx[i], u)


def coast(system, point, velocity, duration, incoming):
    """The visible end of a transit. Test its tangent from the actual displacement."""
    dt = np.r_[0., .00001, np.linspace(.001, duration, 128)]
    sign = -1. if incoming else 1.
    offset = sign * transfer.unit(velocity) * dt * (abs(velocity) + 4.*dt + dt**3)
    require(abs(sign*offset[1]/dt[1] - velocity) < .001, f'{system.name} velocity at tunnel')
    require(transfer.clearance(system, point + offset) > 0., f'{system.name} tunnel crosses a surface')


def check_local(system, flight, entering, split, source=None, tight=None):
    """The real 256-entry tables for a spline, with and without a cruise/arrival split."""
    path = flight.path
    indices = [0, len(path.s)-1]
    if split and len(flight.pts) > 2:
        k = 1 + np.argmin(np.linalg.norm(np.asarray(flight.pts[1:-1])-flight.W, axis=1))
        index = np.searchsorted(path.tpar, flight.spline.t[k])
        if 0 < index < len(path.s)-1:
            indices.insert(1, index)
    legs = [PlannedLeg(2 if i == 0 else 6, i, j, path.s, path.tpar, flight.t, flight.motion)
            for i, j in zip(indices, indices[1:])]

    def joined(get):
        return np.concatenate([get(leg)[int(i > 0):] for i, leg in enumerate(legs)])

    times = joined(lambda leg: np.linspace(leg.t0, leg.t0+leg.T, 256))
    arcs = joined(lambda leg: leg.arcs)
    lengths = joined(lambda leg: np.linspace(leg.s0, leg.s0+leg.length, 256))
    params = joined(lambda leg: leg.params)
    # Very close samples either side of every cell detect steps hidden
    # between ordinary frames, particularly at the cruise/arrival split.
    sample = np.linspace(0., times[-1], int(times[-1]*60)+1)
    t = np.r_[sample, times[1:-1] - 1.e-6, times[1:-1] + 1.e-6]
    s, ds = table(times, arcs, t, True, entering)
    u, du = table(lengths, params, s, False, False)
    p, direction, _ = flight.spline.evaluate(u)
    speed = ds*du * np.linalg.norm(direction, axis=1)
    gap = abs(np.diff(speed[len(sample):].reshape(2, -1), axis=0)).max()
    require(gap < .001 and np.min(speed) > -1.e-6, f'{system.name} speed discontinuity {gap}')
    require(speed[0] > .01 if entering else abs(speed[0]) < 1.e-6, f'{system.name} departure speed {speed[0]}')
    require(speed[len(sample)-1] < 1.e-6, f'{system.name} not stopped at destination')
    map_s = np.interp(t, times, arcs)
    clearance = transfer.clearance(system, p[:, 0]+1j*p[:, 1])
    if not entering and clearance <= 0.:
        # A map orbit can end inside a companion's icon (Earth and Luna).
        # Keep the original orbit. The cockpit has separate physical radii.
        original = flight.spline.evaluate(np.interp(map_s, lengths, params))[0]
        old = transfer.clearance(system, original[:, 0]+1j*original[:, 1])
        require(old <= 0. and clearance >= old-.01, f'{system.name} new companion overlap')
    else:
        require(clearance > 0., f'{system.name} surface crossing')
    if entering:
        coast(system, complex(*p[0]), transfer.unit(complex(*direction[0]))*speed[0],
              2.25 if source == 'relay' else 1.4, True)
    deviation = abs(s-map_s).max()
    require(deviation < (.75 if entering else .1), f'{system.name} diverged from plan by {deviation}')
    if tight is not None:
        # PrepareMarkerTurns samples the original plan only when the winning
        # local spline missed the turn-radius target. Its last yaw must stand.
        n = int(np.clip(np.ceil(times[-1]*2.), 16, 192))
        knots = np.linspace(0., times[-1], n+1)
        i = np.clip(np.searchsorted(times, knots, side='right')-1, 0, len(times)-2)
        old_speed = np.diff(arcs)[i]/np.diff(times)[i]
        old_speed[[0, -1]] = 0.
        param = np.interp(np.interp(knots, times, arcs), lengths, params)
        heading = flight.spline.evaluate(param)[1]
        target = np.arctan2(heading[:, 1], heading[:, 0])
        yaw, rate = bow(old_speed, np.diff(knots), target, 0., tight, tight['MinTurnRadius'])
        require(yaw[-1] == target[-1] and rate[0] == rate[-1] == 0., f'{system.name} orbit handoff')
        require(np.max(abs(rate) - old_speed/tight['MinTurnRadius']) < 1.e-6, f'{system.name} pivot')
        require(np.max(abs(np.angle(np.exp(1j*(yaw-target))))) < pi/2., f'{system.name} reversed course')
    return gap


def orbit_pairs(g, orbits):
    if orbits:
        for system in g.systems:
            bodies = [b for b in transfer.destinations(system) if b.kind in ('sphere', 'citadel')]
            for start, end in permutations(bodies, 2):
                yield system, start, end
        return
    for name, origin, destination in (('Sol', 'earth', 'Jupiter'), ('Pax', 'Veles', 'Noveria'),
                                      ('Sol', 'Pluto', 'Venus'), ('Knossos', 'Phaistos', 'Zakros')):
        system = g.system(name)
        yield system, system.body_named(origin), system.body_named(destination)


def local_routes(g, code, paces, arrivals, orbits, cfg):
    angles, limit = array(code, 'EntryAngles'), float(default(code, 'LongApproach'))
    for system, body, dest in orbit_pairs(g, orbits):
        start, head = orbit_departure(system, body, dest.pos, DEPART_TURN_STOP)
        for pace in paces:
            flight, info = open_leg(system, 2, start, head, 'planet', dest, 0., 0., Pace(pace),
                                    exclude=(body,), min_turn=MIN_TURN)
            winner = next(row for row in info if row.get('winner'))
            tight = any(reason.startswith('tight turn') for reason in winner['fails'])
            yield check_local(system, flight, False, True, tight=cfg if tight else None)
    for system in g.systems:
        if not system.bodies or (not arrivals and system.name not in ('Sol', 'Pax')):
            continue
        for source, point in transfer.entry_points(g, system):
            targets = list(transfer.destinations(system))
            for target in targets if arrivals else targets[:2]:
                for pace in paces:
                    flight, tight = transfer.arrival(system, target, point, angles, limit, pace)
                    require(not tight, f'{system.name} tight turn from {source}')
                    yield check_local(system, flight, True, target.kind != 'star', source)


def open_curve(system, a, b, orbit, berth, inbound, pace, cfg):
    """The open transfer's 96 chords and its original times, including the minimum berth time."""
    bend = transfer.choose(system, a, b, orbit)
    u = np.linspace(0., 1., 97)
    p = transfer.arc(a, b, bend, u)
    tangent = b-a + 4j * transfer.unit(b-a) * bend * (1.-2.*u)
    span = abs(np.diff(p))
    chord = np.unwrap(np.angle(np.diff(p)))
    turn = np.r_[0., np.degrees(abs(np.diff(chord)))]
    limit = np.minimum(22.*pace, cfg['YawCapDeg'] * span / np.maximum(.001, turn))
    if berth:
        limit = np.minimum(limit, np.sqrt(2.*cfg['AMax'] * abs(b-p[1:])))
        limit[-1] = 0.
    slope = 2.*cfg['AMax'] * np.r_[0., np.cumsum(span)]
    speed = np.sqrt(np.maximum(0., slope + np.minimum.accumulate(np.r_[0., limit**2]-slope)))
    clock = 2.*span / np.maximum(.1, speed[1:]+speed[:-1])
    seconds = max(clock.sum(), 5.5)
    yaw = np.unwrap(np.angle(tangent))
    if berth:
        end = np.angle(b-a) + np.radians(18.5)
        seconds = max(seconds, 2.*abs(np.angle(np.exp(1j*(end-chord[-1])), deg=True))/cfg['YawCapDeg'])
        w = np.clip((np.r_[0., np.cumsum(clock)]/clock.sum()-.20)/.80, 0., 1.)
        yaw += np.angle(np.exp(1j*(end-yaw))) * w**2 * (3.-2.*w)
    speed *= clock.sum()/seconds
    clock *= seconds/clock.sum()
    if inbound:
        speed[0] = .25 * speed[1]
    return p, tangent / abs(tangent) * speed, clock, yaw


def relay_curves(g, cfg, size, paces):
    axis = size * transfer.rotate(cfg['RunYaw'] * 360./65536.)
    for cluster in g.relay_clusters():
        system = g.host(cluster)
        core = complex(*relay_spot(g, system)[0])
        starts = [('crossing', core, True, False)]
        for body in system.bodies:
            if not body.never and body.kind not in ('belt', 'placeholder') and body.world:
                start = transfer.start(system, body, core, cfg['DepartureAngles'], axis)
                starts.append((body.name, start, False, True))
        for other in system.cluster.systems:
            if other is not system:
                starts.append((other.name, transfer.edge(system, other, True, core, axis), False, False))
        for name, origin, crossing, orbit in starts:
            curve = launch.join(system, origin, core, axis, cfg, crossing)
            for pace in paces:
                points = launch.approach_profile(curve, size, cfg, crossing, orbit, pace)
                label = f'{system.name} from {name} relay {size:g} pace {pace:g}'
                yield label, system, points, core, axis, orbit


def free_starts(g, cfg, size, paces):
    """Starts from the open chart that exercise the last steering attempt,
    a short run that cannot reach gate speed, and a start inside the arm margin.
    The point is a share of the outer orbit at a bearing in degrees.
    """
    examples = {('Hong', .5): (.9, 0), ('Acheron', 2.): (.3, 45),
                ('Utopia', 1.75): (1.15, 0), ('Vetus', 2.): (.9, 0)}
    axis = size * transfer.rotate(cfg['RunYaw'] * 360./65536.)
    for cluster in g.relay_clusters():
        system = g.host(cluster)
        if (system.name, size) not in examples:
            continue
        share, bearing = examples[system.name, size]
        start = share * system.shown_orbit * transfer.rotate(bearing)
        core = complex(*relay_spot(g, system)[0])
        gate = core + axis * complex(cfg['GateAlong'], cfg['GateAcross'])
        require(abs(start-core) >= max(24., 25.*size) and abs(start-gate) >= 14.*size,
                f'{system.name} now starts directly in the launch lane')
        curve = launch.join(system, start, core, axis, cfg, free_start=True)
        for pace in paces:
            # TimeRun starts all kind 1 legs at rest, including a free start.
            profile = launch.approach_profile(curve, size, cfg, from_orbit=True, pace=pace)
            label = f'{system.name} free start, relay {size:g} pace {pace:g}'
            yield check_curve(cfg, label, system, profile, core, axis, from_rest=True)


def match_gate(p, v, dt, axis, cfg):
    """Course.MatchGate corrects only the marker knots, never the map's curve or clock."""
    p, v = p.copy(), v.copy()
    entry = axis * transfer.rotate(cfg['GateAngle']) * (5.*cfg['GateHandle']/cfg['TurnSeconds'])
    extra = entry - v[-1]
    changed = abs(extra) > .001
    if changed:
        # Exclude the first and last points. The end position is fixed.
        left = np.cumsum(dt[::-1])[::-1]
        window = min(.5, left[0])
        indices = np.flatnonzero(left[1:] < window) + 1
        u = 1. - left[indices]/window
        p[indices] -= extra * left[indices] * u**2
        v[indices] += extra * u * (3.*u - 2.)
    v[-1] = entry
    return p, v, changed


def aim_marker(cfg, v, dt, target, end_rate, back_off):
    """Course.AimMarker retries from the original headings at each smaller radius."""
    shares = cfg['MarkerRadiusShares']
    yaw = np.zeros_like(target)
    for trial, share in enumerate(shares):
        radius = cfg['MinTurnRadius'] * share
        # The final attempt looks at the previous attempt's first moving
        # knot before restoring the desired headings.
        if trial == len(shares)-1 and (v[1]*np.exp(-1j*yaw[1])).real < .02*abs(v[1]):
            cfg = dict(cfg, MarkerTurnAccel=cfg['CrossingTurnAccel'])
        yaw, rate = bow(v, dt, target, end_rate, cfg, radius)
        # SteerMarker only tests knots before the fixed capture heading.
        forward = (v[:-1]*np.exp(-1j*yaw[:-1])).real
        if back_off or np.all(forward >= (.25 if trial < 2 else .02)*abs(v[:-1])):
            break
    return yaw, rate, radius, cfg['MarkerTurnAccel']


def cockpit_rate(cfg, axis, dt, yaw, rate, hz=30):
    """Replay the cockpit view, including its four-second alignment before capture.

    The filter alone cannot detect a sudden correction when it hands off to
    the exact bow. Include one second of the actual final turn for the forecast.
    """
    times = np.r_[0., np.cumsum(dt)]
    relative = np.arange(-int(times[-1]*hz), 1) / hz
    t = relative + times[-1]
    i = np.clip(np.searchsorted(times, t, side='right')-1, 0, len(dt)-1)
    elapsed = t-times[i]
    nose = yaw[i] + elapsed * (rate[i] + .5*elapsed/dt[i]*np.diff(rate)[i])
    future = np.interp(np.arange(1, hz+1)/hz, cfg['turnTime'], cfg['turnYaw']) + np.angle(axis)
    # Unreal yaw is an unsigned integer with 65536 units per turn.
    units = np.rint(np.r_[nose, future] * 65536./(2.*pi))
    nose = np.degrees(np.unwrap(units*2.*pi/65536.))
    view = view_filter(np.arange(len(nose))/hz, nose, cfg['ViewRateCap'], cfg['ViewAccelCap'])[:-hz]
    seconds = times[-1] + cfg['TurnSeconds'] + cfg['StraightSeconds']
    rounded = np.floor(seconds*10. + .5)/10.
    weight = np.clip(1. + relative*rounded/seconds/4., 0., 1.)
    view += (nose[:-hz] - view) * weight**2 * (3.-2.*weight)
    return abs(np.diff(view)).max()*hz


def check_curve(cfg, label, system, profile, core=None, axis=None, from_rest=True, receiver=False):
    p, v, dt, target = profile
    end_rate = 0.
    back_off = False
    peak = 0.
    if core is not None:
        receiver = abs(p[0]-core) < .001
        if receiver:
            cfg = dict(cfg, MarkerTurnAccel=cfg['CrossingTurnAccel'])
        gate = core + axis * complex(cfg['GateAlong'], cfg['GateAcross'])
        p, v, changed = match_gate(p, v, dt, axis, cfg)
        aim = core + axis * complex(cfg['AimAlong'], cfg['Across'])
        end_rate = (-v[-1] / (aim-p[-1])).imag
        near_gate = abs(p[0]-gate) < 14.*abs(axis)
        back_off = near_gate or (changed and abs(p[0]-gate) < 25.*abs(axis))
        if back_off:
            target = np.angle(aim-p)
        yaw, rate, radius, accel = aim_marker(cfg, v, dt, target, end_rate, back_off)
    else:
        radius, accel = cfg['MinTurnRadius'], cfg['MarkerTurnAccel']
        yaw, rate = bow(v, dt, target, end_rate, cfg, radius)
    u = np.linspace(0., 1., 9)[:, None]
    path, velocity = hermite(p[:-1], p[1:], v[:-1], v[1:], dt, u)
    speed = abs(velocity)
    omega = rate[:-1] + u * np.diff(rate)
    nose = yaw[:-1] + dt*u*(rate[:-1] + .5*u*np.diff(rate))
    require(np.max(abs(path[0]-p[:-1])) < 1e-6 and np.max(abs(path[-1]-p[1:])) < 1e-6,
            f'{label} position jump')
    require(np.max(abs(velocity[0]-v[:-1])) < 1e-6 and np.max(abs(velocity[-1]-v[1:])) < 1e-6,
            f'{label} speed jump')
    require(np.max(abs(nose[-1]-yaw[1:])) < 1e-6 and abs(yaw[-1]-target[-1]) < 1e-6, f'{label} bow jump')
    require(abs(rate[0]) < 1e-6 and abs(rate[-1]-end_rate) < 1e-6, f'{label} turn at join')
    require(np.max(abs(omega)) <= np.radians(cfg['YawCapDeg']) + 1e-6, f'{label} turn rate')
    require(np.max(abs(np.diff(rate))/dt) <= np.radians(accel) + 1e-6, f'{label} turn acceleration')
    require(np.max(abs(omega)-speed/radius) < .001, f'{label} rotating too fast at low speed')
    require(transfer.clearance(system, path) > 0., f'{label} crosses a surface')
    require((abs(v[0]) < 1e-5) == from_rest, f'{label} wrong launch speed')
    if not from_rest:
        coast(system, p[0], v[0], 2.25 if receiver else 1.4, True)
    if core is None and abs(v[-1]) > .01:
        coast(system, p[-1], v[-1], 1.25, False)
    if core is not None:
        entry = axis * transfer.rotate(cfg['GateAngle']) * 5. * cfg['GateHandle']/cfg['TurnSeconds']
        require(abs(path[-1, -1] - gate) < 1e-5 and abs(velocity[-1, -1]-entry) < .001,
                f'{label} velocity at capture')
        if not receiver:
            gaps = transfer.arm_gap(path, core, axis)
            require(gaps.min() >= min(4.*abs(axis), gaps[0, 0]), f'{label} marker clips the relay')
        time_left = np.cumsum(dt[::-1])[::-1] - u*dt
        for end in (core, core + axis*cfg['TipAlong']):
            bearing = np.angle((end-path)*np.exp(-1j*nose), deg=True)
            require(np.max(bearing[time_left <= 1.5]) < -9., f'{label} relay crosses the centre line')
        if near_gate:
            require(np.degrees(np.ptp(yaw)) < 5., f'{label} spins beside the relay')
        elif back_off:
            # A longer back-off moves the sightline itself. The pilot
            # must keep looking down the same lane throughout the turn.
            error = abs(np.angle((aim-path)*np.exp(-1j*nose), deg=True)).max()
            require(error < 1., f'{label} loses the launch lane by {error:.2f} degrees')
        else:
            require(np.min((velocity*np.exp(-1j*nose)).real) >= -1e-5, f'{label} flies backwards')
        if 'turnYaw' in cfg:
            peak = cockpit_rate(cfg, axis, dt, yaw, rate)
            require(peak < cfg['ViewRateCap'] + .5, f'{label} cockpit catch-up at {peak:.2f} degrees/s')
    return np.degrees(abs(omega)).max(), np.degrees(np.ptp(yaw)) if back_off else 0., peak


def main():
    parser = ArgumentParser()
    parser.add_argument('--all-paces', action='store_true')
    parser.add_argument('--arrivals', action='store_true', help='include every star, planet and station approach')
    parser.add_argument('--orbits', action='store_true', help='include all pairs of local planetary orbits')
    parser.add_argument('--cockpit', type=Path, help='also replay the view with the cockpit source settings')
    args = parser.parse_args()
    code = (SRC / 'GalaxyMapNormandyCourse.uc').read_text(encoding='utf-8')
    cfg = launch_config(code)
    cfg['CrossingTurnAccel'] = float(default(code, 'CrossingTurnAccel'))
    cfg['MarkerRadiusShares'] = array(code, 'MarkerRadiusShares')
    require(len(cfg['MarkerRadiusShares']) > 0 and np.all(cfg['MarkerRadiusShares'] > 0.),
            'no valid marker turn radii')
    route = (SRC / 'GalaxyMapNormandyRoute.uc').read_text(encoding='utf-8')
    cfg['MarkerTurnAccel'] = float(default(route, 'MarkerTurnAccel'))
    cfg['MinTurnRadius'] = float(default(route, 'MinTurnRadius'))
    if args.cockpit:
        travel = (args.cockpit / 'BetterNormandyCockpitTravel.uc').read_text(encoding='utf-8')
        require(float(default(travel, 'ViewTau')) == 1., 'update the reference view filter for this response')
        for key in ('ViewRateCap', 'ViewAccelCap'):
            cfg[key] = float(default(travel, key))
        lane = np.split(launch.lane(cfg)[0], 2)[0]
        cfg['turnTime'] = np.linspace(0., cfg['TurnSeconds'], len(lane))
        cfg['turnYaw'] = np.angle(complex(cfg['AimAlong'], cfg['Across']) - lane)
    menu = (SRC / 'ModSettingsSubmenu_GalaxyMapNormandyStep.uc').read_text(encoding='utf-8')
    sizes = array(menu, 'RelaySteps') / 100.
    settings = (SRC / 'GalaxyMapNormandySettings.uc').read_text(encoding='utf-8')
    # Above 100% the map flies the plan of 100% on a faster clock.
    steps = array(settings, 'PaceSteps')
    paces = steps[steps <= 100] / 100. if args.all_paces else [1.]
    base, _ = read_director(SRC / 'GalaxyMapNormandyDirector.uc')
    for layout in ('vanilla', 'sem'):
        g = Galaxy(str(HERE / 'data'), layout, base)
        results = []
        for system, body, name, a, b in transfer.transfers(g, cfg['DepartureAngles']):
            for pace in paces:
                label = f'{system.name} {body.name if body else ""} {name} pace {pace:g}'
                profile = open_curve(system, a, b, body is not None, not name.endswith('to edge'),
                                     body is None, pace, cfg)
                results.append(check_curve(cfg, label, system, profile, from_rest=body is not None,
                                           receiver='receiver' in name))
        transfers = len(results)
        free = []
        for size in sizes:
            scaled = Galaxy(str(HERE / 'data'), layout, dict(base, HoverRadius=base['HoverRadius'] * size))
            for item in relay_curves(scaled, cfg, size, paces):
                results.append(check_curve(cfg, *item))
            free.extend(free_starts(scaled, cfg, size, paces))
        turn, back, peak = np.max(results, axis=0)
        print(f'{layout}: {transfers} open transfers, {len(results)-transfers} relay approaches, '
              f'peak turn {turn:.2f} degrees/s, close starts turn at most {back:.2f} degrees before capture')
        require(free, f'{layout} missing the free-start checks')
        print(f'{layout}: {len(free)} free starts, largest back-off turn {max(row[1] for row in free):.2f} degrees')
        if args.cockpit:
            peak = max(peak, max(row[2] for row in free))
            print(f'{layout}: cockpit turn before capture at 30 fps peaks at {peak:.2f} degrees/s')
        gaps = []
        for gap in local_routes(g, code, paces, args.arrivals, args.orbits, cfg):
            gaps.append(gap)
            if len(gaps) % 1000 == 0:
                print(f'{layout}: checked {len(gaps)} local curves so far', flush=True)
        print(f'{layout}: {len(gaps)} local curves, largest speed change across a table boundary '
              f'in two microseconds {max(gaps):.6f} units/s')


if __name__ == '__main__':
    main()
