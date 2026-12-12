"""Sample the transfer curves from GalaxyMapNormandyCourse on both published map layouts.

These curves are used before/after system jumps. The separate final orbit and the
fitted intermediate crossings have their own planners. Work in the XY plane,
with complex coordinates so a rotation is a multiplication.
"""
import cmath
from math import radians

import numpy as np

from .data import relay_spot
from .geometry import StarSpot, keep_out, star_keep


def rotate(degrees):
    return cmath.rect(1., radians(degrees))


def unit(d):
    return d / abs(d) if abs(d) > 1e-8 else 1 + 0j


def arm_gap(point, core, axis):
    local = (point-core)/axis
    return abs(local - np.clip(local.real, -15., 34.)) * abs(axis)


def edge(system, other, inward, avoid=0j, axis=None):
    direction = unit(complex(*other.layout) - complex(*system.layout))
    best = -np.inf
    for i in range(13):
        turn = ((i + 1) // 2) * (12 if i % 2 else -12)
        head = direction * rotate(turn + (12 if inward else -12))
        point = head * max(40., system.shown_orbit * (1.24 if inward else 1.46))
        gap = abs(point - avoid) if axis is None else arm_gap(point, avoid, axis)
        room = min(42., gap - 25.)
        for body in system.bodies:
            if keep_out(system, body):
                room = min(room, abs(point - complex(*body.pos)) - keep_out(system, body))
        score = room - .18 * abs(turn)
        if score > best:
            best, chosen = score, point
    return chosen


def start(system, body, goal, angles, axis=None):
    best = -np.inf
    origin = complex(*body.pos)
    distance = max(9., 1.35 * body.r)
    for i, angle in enumerate(angles):
        point = origin + rotate(angle) * unit(goal - origin) * distance
        room = abs(point) - system.star_r
        if axis is not None:
            room = min(room, arm_gap(point, goal, axis) - 13.*abs(axis))
        for other in system.bodies:
            if other is not body and not other.never and other.kind == 'sphere':
                room = min(room, abs(point - complex(*other.pos)) - other.r)
        score = min(6., room) - .30 * i
        if score > best:
            best, chosen = score, point
    return chosen


def arc(a, b, bend, u):
    return a + (b - a) * u + 1j * unit(b - a) * (4 * bend * u * (1 - u))


def choose(system, a, b, orbit):
    i = np.arange(16)
    bends = np.where(i % 2, -1., 1.) * (.13 + .065 * (i // 2)) * max(22., abs(b - a))
    p = arc(a, b, bends[:, None], np.arange(1, 33) / 33.)
    room = abs(p) - min(star_keep(system), .95 * abs(a))
    for body in system.bodies:
        if keep_out(system, body):
            centre = complex(*body.pos)
            margin = min(keep_out(system, body), max(0., abs(a - centre) - 1.))
            room = np.minimum(room, abs(p - centre) - margin)
    cost = np.maximum(0., -room.min(axis=1)) * 100. + i // 2
    if orbit:
        cost[i % 2 == 0] += 1.5
    return bends[cost.argmin()]


def transfers(g, angles):
    """The starts and stops in open space that the game can choose at the standard relay size."""
    for system in g.systems:
        host = g.host(system.cluster.num) is system
        neighbours = [other for other in system.cluster.systems if other is not system]
        if host:
            core = complex(*relay_spot(g, system)[0])

            def berth(a):
                return core - unit(core - a) * min(19., abs(core - a) * .58)

            a = core - unit(core) * min(54., abs(core) * .60)
            yield system, None, 'finish beside receiver', a, berth(a)
            for other in neighbours:
                entry = edge(system, other, True, core)
                yield system, None, 'edge to berth', entry, berth(entry)
                yield system, None, 'receiver to edge', core, edge(system, other, False, core)

        for body in system.bodies:
            if body.never or body.kind in ('belt', 'placeholder') or not body.world:
                continue
            if host:
                a = start(system, body, core, angles)
                yield system, body, 'orbit to berth', a, berth(a)
            for other in neighbours:
                goal = edge(system, other, False)
                yield system, body, 'orbit to edge', start(system, body, goal, angles), goal


def clearance(system, p):
    gap = np.min(abs(p)) - system.star_r
    for other in system.bodies:
        if not other.never and other.kind == 'sphere':
            gap = min(gap, np.min(abs(p - complex(*other.pos))) - other.r)
    return gap


def check(g, angles):
    """Use denser samples than the game's search. Count physical sphere crossings,
    including the starting point itself. A safety margin can be smaller than preferred
    in tight systems. The ship must still clear the star and the planets.
    """
    least = np.inf
    count = 0
    for system, body, direction, a, b in transfers(g, angles):
        label = f"{system.name} / {body.name if body else direction} / {direction}"
        count += 1
        t = np.linspace(0, 1, 1025)
        p = arc(a, b, choose(system, a, b, body is not None), t)
        if abs(p[0] - a) > .001 or abs(p[-1] - b) > .001 or not np.isfinite(p).all():
            raise ValueError(f'broken curve at {label}')
        gap = clearance(system, p)
        if gap <= 0:
            raise ValueError(f'curve crosses a surface at {label} by {-gap:.3f}')
        least = min(least, gap)
    return count, least


def destinations(system):
    """Objects the native camera can show in system view, including scanned objects.

    The Liara journal entry is a direction to Artemis Tau on the galaxy map.
    Both tests on that row use LE1 F1671. It is false while viewing the cluster
    (140000 <= Current_Galaxy_Viewing < 150000). Therum is the actual planet.
    """
    yield StarSpot(system)
    seen = set()
    for b in system.bodies:
        if b.kind not in ('sphere', 'citadel', 'object') or b.never or b.world <= 0 or b.world in seen:
            continue
        if b.scale <= 0. or b.orbit < 1.:
            continue
        if system.cluster.num == 14 and all(b.raw[name + 'Conditional'] == '1'
                                            and b.raw[name + 'Function'] == '1671' for name in ('Visible', 'Usable')):
            continue
        seen.add(b.world)
        yield b


def entry_points(g, system):
    """Independent starts of the last in-system leg after a jump or local FTL."""
    if g.host(system.cluster.num) is system:
        yield 'relay', complex(*relay_spot(g, system)[0])
    for other in system.cluster.systems:
        if other is not system and other.bodies:
            yield other.name, edge(system, other, True)


def arrival(system, body, start_at, angles, limit, pace):
    """Compare arrival headings as in Course.StepApproach, with the in-system pace."""
    from .curves import Pace
    from .openleg import open_leg
    from .stage1 import MIN_TURN

    start_xy = np.array([start_at.real, start_at.imag])
    end_at = complex(*body.pos)
    side = -1 if (start_at.conjugate() * end_at).imag > 0 else 1
    best, winner = None, None
    for i, angle in enumerate(angles):
        if best and not (best[0] or (i == 1 and best[2] * min(1., pace) > limit)):
            break
        head = unit(end_at - start_at) * rotate(side * angle)
        # Match the game's integer yaw on entry to the local planner.
        yaw = round(cmath.phase(head) * 65536. / (2 * np.pi))
        direction = cmath.rect(1., yaw * 2 * np.pi / 65536.)
        leg, info = open_leg(system, 2, start_xy, np.array([direction.real, direction.imag]),
                             'planet', body, 0., 0., Pace(pace), min_turn=MIN_TURN, orbit_start=False)
        picked = next(row for row in info if row.get('winner'))
        tight = any(reason.startswith('tight turn') for reason in picked['fails'])
        score = (tight, len(picked['fails']), leg.flown_time)
        if best is None or score < best:
            best, winner = score, leg
    if winner is None:
        raise ValueError(f'no arrival at {system.name} / {body.name}')
    return winner, best[0]


def check_arrivals(g, angles, limit, pace):
    """Sample each final spiral, independently of the direct transfer curves."""
    least = np.inf
    count, tight, targets = 0, [], set()
    for system in g.systems:
        if not system.bodies:
            continue
        for source, point in entry_points(g, system):
            for body in destinations(system):
                label = f'{source} to {system.name} / {body.name}'
                leg, short = arrival(system, body, point, angles, limit, pace)
                xy = leg.spline.evaluate(np.linspace(0., leg.spline.t[-1], 2049))[0]
                if not np.isfinite(xy).all() or not (0 < leg.flown_time < np.inf):
                    raise ValueError(f'invalid approach from {label}')
                p = xy[:, 0] + 1j * xy[:, 1]
                gap = np.min(abs(p)) - system.star_r
                for other in system.bodies:
                    if not other.never and other.kind == 'sphere':
                        gap = min(gap, np.min(abs(p - complex(*other.pos))) - other.r)
                if gap <= 0:
                    raise ValueError(f'approach from {label} crosses a surface by {-gap:.3f}')
                if short:
                    tight.append(label)
                least = min(least, gap)
                count += 1
                targets.add(system.code if body.kind == 'star' else body.world)
    return count, len(targets), least, tight
