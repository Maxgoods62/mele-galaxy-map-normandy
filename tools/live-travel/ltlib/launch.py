"""Independent check of the course leading to a relay and the parallel launch.

Use complex numbers in the map plane. In the relay frame the hub is 0, real
is toward the long arms, imaginary is across the gap to the starboard side.
"""
from math import comb

import numpy as np

from . import transfer
from .data import relay_spot
from .geometry import keep_out, star_keep


def bezier(points, t):
    n = len(points) - 1
    return sum(comb(n, i) * (1.-t)**(n-i) * t**i * p for i, p in enumerate(points))


def lane(config):
    """The same five control intervals, evaluated directly in the Bernstein basis."""
    start = complex(config['GateAlong'], config['GateAcross'])
    heading = transfer.rotate(config['GateAngle'])
    end = complex(config['Along'], config['Across'])
    controls = np.array([start, start + heading * config['GateHandle'], start + heading * config['GateReach'],
                         end - config['RunReach'], end - config['RunHandle'], end])
    t = np.linspace(0., 1., 1025)
    turn = bezier(controls, t)
    velocity = bezier(np.diff(controls) * (len(controls)-1), t) / config['TurnSeconds']
    heading_change = np.angle(velocity[1:] / velocity[:-1], deg=True)
    peak = heading_change.max() * (len(t)-1) / config['TurnSeconds']
    if (start.real >= 0. or start.imag <= end.imag or np.any(np.diff(turn.real) <= 0.) or
            np.max(np.diff(turn.imag)) > 1e-6 or heading_change.min() < -1e-5 or
            peak > 30. or abs(velocity[-1].imag) > 1e-6):
        raise ValueError(f'not a continuous right turn onto the relay axis, peak {peak:.3f} degrees/s')
    speed = velocity[-1].real
    launch = end + speed * config['StraightSeconds']
    extra = config['TipAlong'] - launch.real - speed * config['LaunchSeconds']
    run = launch + speed * config['LaunchSeconds'] * t + extra * t**7
    duration = config['TurnSeconds'] + config['StraightSeconds'] + config['LaunchSeconds']
    exit_speed = speed + 7.*extra/config['LaunchSeconds']
    if not np.isclose(duration, 5.) or exit_speed < 8.*speed:
        raise ValueError(f'expected a five-second capture and a sharp release, got {duration:g} s, {exit_speed:g}')
    if (extra <= 0. or launch.real <= 0. or end.imag <= 5. or
            np.any(abs(run.imag - end.imag) > 1e-6) or np.any(np.diff(run.real) <= 0.) or
            abs(run[-1].real - 1047.83 * config['BodyScale']) > .02):
        raise ValueError('the pass does not run parallel to the arm all the way to its tip')
    return np.r_[turn, run], check_sightline(config, turn, run)


def check_sightline(config, turn, run):
    """Bearings in the pilot's horizontal plane, measured from the actual bow.

    Check both ends. Keeping only the ring to port can leave the entire arm
    sticking across the windshield. Check the right edge of the arm as well.
    """
    target = config['AimAlong'] + 1j * config['Across']
    bow = target - turn
    heading = np.unwrap(np.angle(bow))
    degrees = np.degrees(heading)
    if np.min(np.diff(degrees)) < -1e-6 or abs(degrees[-1]) > .001:
        raise ValueError('the bow reverses or misses alignment')
    nose = np.r_[bow/abs(bow), np.ones_like(run)]
    ship = np.r_[turn, run]
    hub = np.angle(-ship/nose, deg=True)
    # The last section of the fork projects at most 25 mesh units to either side.
    edge = config['TipAlong'] + 25j*config['BodyScale']
    tip = np.angle((edge - ship)/nose, deg=True)
    if not (-33. <= hub[0] <= -24.) or hub.max() > -20. or tip.max() > -9.:
        raise ValueError(f'relay outside the left pane, hub {hub[0]:.1f}, nearest tip {tip.max():.1f}')
    rate = np.diff(degrees)*(len(turn)-1)/config['TurnSeconds']
    if rate.max() > config['YawCapDeg']:
        raise ValueError(f'fast swing of the bow at the relay ({rate.max():.2f} degrees/s)')
    return hub[0], tip.max(), rate.max()


def join(system, origin, core, axis, config, crossing=False, free_start=False):
    """Sample the cubic candidates and check the winning curve at higher resolution."""
    size = abs(axis)
    forward = axis / size
    end = core + axis * complex(config['GateAlong'], config['GateAcross'])
    head = forward * transfer.rotate(config['GateAngle'])
    delta = end - origin
    length = abs(delta)
    bend = .22 * abs(np.angle(head / delta)) / np.pi
    if crossing:
        angles, outward, inward = config['LoopHandles'].T
        first = core + forward * abs(core) * outward * np.exp(1j*np.radians(angles))
        reach = abs(core) * inward - config['GateAcross'] * (size-1.)
        reach = np.maximum(14.*size, reach)
    else:
        turns = config['Bends']
        first = origin + delta * (np.where(np.arange(len(turns)) < 9, .36, .43) + 1j * turns)
        reach = np.where(np.arange(len(turns)) < 9, .35, .70)
        reach = np.clip(length * (reach+bend), 14.*size, max(48., 56.*size))
    lateral = abs(((first-end)/head).imag)
    speed = 5.*config['GateHandle']*size/config['TurnSeconds']
    radius = speed / np.radians(.98 * config['YawCapDeg'])
    second = end - head * np.maximum(reach, 1.1 * np.sqrt(radius * lateral / 1.5))
    controls = [origin, first[:, None], second[:, None], end]
    t = np.linspace(0., 1., 49 if crossing else 34)
    if not crossing:
        t = t*t*(3.-2.*t)
    points = bezier(controls, t)
    headings = bezier([b-a for a, b in zip(controls, controls[1:])], t)
    change = abs(np.angle(headings[:, 1:] / headings[:, :-1], deg=True))
    radius = (abs(np.diff(points, axis=1)) / np.radians(np.maximum(.001, change))).min(axis=1)
    points = points[:, 1:]
    room = abs(points) - min(star_keep(system), .95 * abs(origin))
    for body in system.bodies:
        if keep_out(system, body):
            centre = complex(*body.pos)
            margin = min(keep_out(system, body), max(0., abs(origin-centre) - 1.))
            room = np.minimum(room, abs(points - centre) - margin)
    room = room.min(axis=1)
    far = abs(points).max(axis=1)
    if crossing:
        depth = abs(points-core).max(axis=1) / abs(core)
        score = (100.*np.maximum(0., .5-room) + 300.*np.maximum(0., far/system.shown_orbit-1.5)
                 + 18.*np.maximum(0., 16.-radius) + 12.*np.maximum(0., depth-.93) + 20.*np.maximum(0., .68-depth)
                 + .3*np.maximum(0., angles-168.) + .15*np.clip(room, 0., 13.) + .07*np.arange(len(first)))
    else:
        gap = np.minimum(abs(points-core) - 9.*size, transfer.arm_gap(points, core, axis) - 6.*size)
        far -= max(1.34*system.shown_orbit, abs(origin))
        score = (100.*np.maximum(0., -room) + 250.*np.maximum(0., -gap.min(axis=1))
                 + 2.*np.maximum(0., 14.-radius) + 10.*np.maximum(0., 8.-radius)
                 + .15*np.maximum(0., far) + .032*change.sum(axis=1) + .15*np.arange(len(first)))
    i = score.argmin()
    chosen = np.array([origin, first[i], second[i], end])
    curve = bezier(chosen, np.linspace(0., 1., 1025))
    # A player can park inside the normal margin. Even then the ship
    # must leave without moving closer to the arm.
    if not crossing:
        # Use the same vector calculation for the start and the minimum.
        # A separate scalar norm can round one bit higher at the same point.
        gaps = transfer.arm_gap(curve, core, axis)
        clearance = min(4.*size, gaps[0]) if free_start else 4.*size
        if np.min(gaps) < clearance:
            raise ValueError(f'{system.name} entry clips the relay from {origin}')
    return curve


def approach_profile(points, size, config, crossing=False, from_orbit=False, pace=1.):
    """The actual approach knots, travel velocities, clock and bow headings.

    The acceleration bound is a bound on the slope of squared speed
    against distance. Take its lower envelope forward and backward.
    """
    step = 4 if crossing else 8
    sampled = points[::step]
    ds = abs(np.diff(sampled))
    heading = np.gradient(points, edge_order=2)[::step]
    angle = abs(np.angle(heading[1:]/heading[:-1]))
    radius = ds/np.maximum(np.radians(.001), angle)
    if crossing and radius.min() < 15.:
        raise ValueError(f'tight turn on the way to a relay ({radius.min():.2f})')
    cap = np.radians(.98 * config['YawCapDeg']) * radius
    gate_speed = size * 5. * config['GateHandle'] / config['TurnSeconds']
    velocity = np.minimum(np.r_[0. if from_orbit else 14., cap], np.r_[cap, gate_speed])
    cruise = 22. * (min(1.25, pace) if crossing else pace)
    velocity[1:-1] = np.minimum(velocity[1:-1],
                               np.minimum(cruise, max(6., gate_speed) + .45*abs(sampled[1:-1]-sampled[-1])))
    slope = 2.*config['AMax'] * np.r_[0., np.cumsum(ds)]
    backward = np.minimum.accumulate((velocity**2+slope)[::-1])[::-1]-slope
    speed = np.sqrt(np.maximum(0., np.minimum.accumulate(backward-slope)+slope))
    clock = 2.*ds/(speed[1:] + speed[:-1])
    if not np.isfinite(clock).all() or clock.min() <= 0.:
        raise ValueError('invalid relay approach time')
    capture = config['TurnSeconds'] + config['StraightSeconds']
    if crossing:
        # The eased clock preserves the speed at both ends of a short crossing.
        extra = max(0., (30. - capture) / pace - clock.sum())
        u = np.r_[0., np.cumsum(clock)] / clock.sum()
        speed /= 1. + 6. * u * (1.-u) * extra / clock.sum()
        clock += extra * np.diff(u**2 * (3.-2.*u))
        if clock.min() <= 0.:
            raise ValueError('non-monotone crossing clock')
    yaw = check_entry(sampled, heading, clock, size, config)
    return sampled, heading / abs(heading) * speed, clock, yaw


def approach_time(points, size, config, crossing=False, from_orbit=False):
    """Normal-pace duration, including the final turn and the straight run."""
    _, velocity, clock, _ = approach_profile(points, size, config, crossing, from_orbit)
    if not np.isclose(abs(velocity[-1]), size * 5. * config['GateHandle'] / config['TurnSeconds'], atol=.001):
        raise ValueError('speed mismatch at the final turn')
    return clock.sum() + config['TurnSeconds'] + config['StraightSeconds']


def check_entry(points, heading, clock, size, config):
    """Trace the nose back from the final turn, just as the pilot plans it.

    A route can start on either side of the system, or at the receiving relay.
    Check that the ship keeps flying forward and settles onto the same sightline
    regardless of the previous direction of travel.
    """
    axis = size * transfer.rotate(config['RunYaw'] * 360. / 65536.)
    hub = points[-1] - axis * complex(config['GateAlong'], config['GateAcross'])
    target = hub + axis * complex(config['AimAlong'], config['Across'])
    look = np.angle(target - points)
    track = np.angle(heading)
    time = np.r_[np.cumsum(clock[::-1])[::-1], 0.]
    blend = np.clip((time - config['AimFull'])/(config['AimStart'] - config['AimFull']), 0., 1.)
    blend = blend**2 * (3.-2.*blend)
    limit = np.radians(config['MaxLeadDeg'])
    offset = np.angle(np.exp(1j*(look-track)))
    want = track + (1.-blend) * np.clip(offset, -limit, limit)
    steps = .97 * np.radians(config['YawCapDeg']) * clock
    yaw = np.empty_like(look)
    yaw[-1] = look[-1]
    for i in range(len(steps)-1, -1, -1):
        turn = (want[i] - yaw[i+1] + np.pi) % (2.*np.pi) - np.pi
        yaw[i] = yaw[i+1] + max(-steps[i], min(steps[i], turn))
    if np.cos(yaw-track).min() < .45:
        raise ValueError('the bow turns too far ahead of the ship')
    if abs(np.angle(np.exp(1j*(look[-1]-track[-1])))) > limit:
        raise ValueError('entry needs more lead than the pilot can give')
    # Both the ring and the tip must already be on the left before the
    # five-second sequence. The closest part of the arm is checked above.
    close = time <= 1.5
    for p in (hub, hub + axis * config['TipAlong']):
        bearing = np.angle((p - points[close]) * np.exp(-1j*yaw[close]), deg=True)
        if bearing.max() > -9.:
            raise ValueError(f'relay crosses the centre line before capture ({bearing.max():.1f} degrees)')
    return yaw


def check(galaxy, config, size, camera):
    axis = size * transfer.rotate(config['RunYaw'] * 360. / 65536.)
    flyby, sightline = lane(config)
    least = np.inf
    runs = 0
    times, extents = [], []
    for cluster in galaxy.relay_clusters():
        system = galaxy.host(cluster)
        core = complex(*relay_spot(galaxy, system)[0])
        loop = join(system, core, core, axis, config, crossing=True)
        seconds = approach_time(loop, size, config, crossing=True)
        if not 29.999 <= seconds <= 40.:
            raise ValueError(f'{system.name} at size {size:g}: {seconds:.2f} seconds through the system')
        times.append(seconds)
        turn = core + axis * flyby
        if abs(loop[-1] - turn[0]) > .001:
            raise ValueError(f'gap at the turn in {system.name}')
        extents.append(camera(system, loop, turn))
        curves = [('beside the relay', turn), ('crossing', loop)]
        for body in system.bodies:
            if body.never or body.kind in ('belt', 'placeholder') or not body.world:
                continue
            start = transfer.start(system, body, core, config['DepartureAngles'], axis)
            curve = join(system, start, core, axis, config)
            approach_time(curve, size, config, from_orbit=True)
            curves.append((body.name, curve))
        for other in system.cluster.systems:
            if other is not system:
                entry = transfer.edge(system, other, True, core, axis)
                curve = join(system, entry, core, axis, config)
                approach_time(curve, size, config)
                curves.append((other.name, curve))
        for name, points in curves:
            gap = transfer.clearance(system, points)
            if not np.isfinite(points).all() or gap <= 0.:
                raise ValueError(f'{system.name}: invalid relay route from {name} at {size:g}, gap {gap}')
            least = min(least, gap)
            runs += 1
    return runs, least, sightline, times, max(extents)
