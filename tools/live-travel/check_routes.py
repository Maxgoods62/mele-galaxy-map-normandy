#!/usr/bin/env python3
"""Check the packed crossing geometry, relay map and jump timing without starting the game.

python3 -I -B tools/live-travel/check_routes.py [--cockpit <cockpit source directory>]
The optional --flights arguments are JSON captures of the in-game route search, not game files.
"""
from argparse import ArgumentParser
from collections import deque
from itertools import permutations
import json
from pathlib import Path
import re
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
SRC = HERE.parents[1] / 'src'
sys.path.insert(0, str(HERE))
from ltlib import transfer
from ltlib.bake import signature
from ltlib.data import Galaxy, read_director, relay_spot
from ltlib.geometry import JUMP_TIME, DRIVE_TIME


def require(condition, message):
    if not condition:
        raise ValueError(message)


def default(source, name):
    s = source.split('defaultproperties')[-1]
    match = re.search(r'^\s*' + re.escape(name) + r'\s*=\s*(\(.*?\)|[-\d.]+)\s*$', s, re.M | re.S)
    if not match:
        raise ValueError(f'no default for {name}')
    return match[1]


def array(source, name):
    values = np.fromstring(default(source, name)[1:-1], sep=',')
    require(np.isfinite(values).all(), f'non-finite {name}')
    return values


def packed():
    text = (HERE / 'generated/GalaxyMapNormandyCrossings.uc').read_text(encoding='utf-8')
    tables = {k: array(text, k) for k in ('Systems', 'SigA', 'SigB', 'Shape', 'SegFirst', 'SegCount',
                                         'Seg', 'Grab', 'S', 'U')}
    keys = list(zip(tables['Systems'], tables['SigA'], tables['SigB'], strict=True))
    require(len(keys) == len(set(keys)) and len(keys) > 0, 'missing or repeated crossing')
    for key, width in [('Shape', 13), ('Grab', 17), ('S', 256), ('U', 256)]:
        tables[key] = tables[key].reshape((len(keys), width))
    for k in ('SegFirst', 'SegCount'):
        require(len(tables[k]) == len(keys), f'{k} count')
    segments = tables['Seg'].reshape(-1, 9)
    require(sum(tables['SegCount']) == len(segments), 'segment total')
    for i, key in enumerate(keys):
        first, count = (int(tables[k][i]) for k in ('SegFirst', 'SegCount'))
        shape, grab, times, arcs = (tables[k][i] for k in ('Shape', 'Grab', 'S', 'U'))
        seg = segments[first:first + count]
        require(count > 0 and len(seg) == count and (seg[:, 8] > 0).all(), f'bad spline {key}')
        require(grab[16] > 0 and abs(sum(seg[:, 8]) - shape[9]) < .02, f'bad length {key}')
        require(np.all(np.diff(times) >= 0) and np.all(np.diff(arcs) >= 0), f'nonmonotone table {key}')
        require(abs(times[-1] - shape[7]) < .01 and abs(arcs[-1] - shape[9] - grab[16]) < .01,
                f'wrong end parameter {key}')
        require(0 < shape[8] < shape[6] and 29.5 < shape[6] < 40.5, f'crossing time {key}, {shape[6]}')
        yield tuple(int(n) for n in key), (shape, seg, grab, times, arcs)


def position(table, fraction):
    """Evaluate the two lookup tables independently of the UnrealScript code."""
    shape, seg, grab, times, arcs = table
    unit = np.linspace(0, 1, 256)
    s = np.interp(fraction, unit, times)
    u = np.interp(s / shape[7], unit, arcs)
    boundaries = np.r_[0., np.cumsum(seg[:, 8])]
    index = np.minimum(np.searchsorted(boundaries[1:], u), len(seg) - 1)
    tau = np.clip((u - boundaries[index]) / seg[index, 8], 0, 1)
    result = np.einsum('ijk,ij->ik', seg[index, :8].reshape(-1, 4, 2), tau[:, None] ** np.arange(4))
    capture = u >= shape[9]
    x = np.clip((u[capture] - shape[9]) / grab[16], 0, 1)
    result[capture] = (x[:, None] ** np.arange(8)) @ grab[:16].reshape(8, 2)
    return result


def crossing_frame(curve, shape, reach, radius):
    """Project the ship onto the standard LE1 system camera at 16:9 with a horizontal FOV of 90.

    Values measured with the map open. The camera moves half the cursor distance and looks
    at 90 percent of it. The game also eases the camera, so allow a margin at the edges here.
    """
    bearing = np.radians(shape[0])
    centre = curve[0] + np.array([np.cos(bearing), np.sin(bearing)]) * shape[1] * .5
    delta = centre - curve
    cursor = curve + delta * radius / np.sqrt(radius ** 2 + np.sum(delta ** 2, axis=1, keepdims=True))
    cursor *= np.minimum(1., reach / np.maximum(.01, np.linalg.norm(cursor, axis=1, keepdims=True)))
    camera = np.array([-4.176, 129.732]) + cursor * .5
    target = .9 * cursor - camera
    distance = np.linalg.norm(target, axis=1)
    axis = target / distance[:, None]
    pitch = np.arctan2(-79.32, distance)
    to_ship = curve - camera
    ahead = np.sum(to_ship * axis, axis=1)
    depth = ahead * np.cos(pitch) - 79.32 * np.sin(pitch)
    require((depth > 0).all(), 'the crossing goes behind the camera')
    x = (to_ship[:, 1] * axis[:, 0] - to_ship[:, 0] * axis[:, 1]) / depth
    y = (ahead * np.sin(pitch) + 79.32 * np.cos(pitch)) / depth * (16 / 9)
    return float(np.max(np.abs([x, y])))


def check_tables(cfg, code, paces):
    angles = array(code, 'DepartureAngles')
    radius = float(default((SRC / 'GalaxyMapNormandyLive.uc').read_text(encoding='utf-8'), 'CourseFrameRadius'))
    require(radius > 0, 'the camera cannot follow wide turns')
    farthest = 0.
    raw = dict(packed())
    used, spots = set(), {}
    max_gap = 0.
    for name in ('vanilla', 'sem'):
        g = Galaxy(str(HERE / 'data'), name, cfg)
        clusters = g.relay_clusters()
        count, gap = transfer.check(g, angles)
        print(f'{name}: {count} transfers clear all spheres, minimum clearance {gap:.3f} map units')
        for percent in paces:
            n, targets, margin, tight = transfer.check_arrivals(
                g, array(code, 'EntryAngles'), float(default(code, 'LongApproach')), percent / 100.)
            require(n > 0 and targets > 0, f'no approaches found on {name}')
            print(f'{name} at {percent:g}%: {n} approaches to {targets} targets, minimum clearance {margin:.3f} map units')
            require(not tight, f'tight turns on entry: {tight}')
        for a, b in permutations(clusters, 2):
            route = g.cluster_route(a, b)
            require(route and route[0] == a and route[-1] == b and len(set(route)) == len(route), str((a, b)))
            require(all(g.host(i) for i in route), f'no relay for {route}')
        for c in clusters:
            sy = g.host(c)
            key = (sy.code, *signature(g, sy))
            require(key in raw, f'no crossing for {name} {sy.name} {key}')
            expected = np.array(relay_spot(g, sy)[0])
            require(sy.code not in spots or np.linalg.norm(spots[sy.code] - expected) < .02,
                    f'layout differs at {sy.name}')
            spots[sy.code] = expected
            table = raw[key]
            curve = position(table, np.linspace(0., 1., 1025))
            gap = np.linalg.norm(curve[[0, -1]] - expected, axis=1).max()
            max_gap = max(max_gap, gap)
            require(gap < .04, f'{sy.name} misses its relay by {gap:.4f}')
            speed = np.linalg.norm(np.diff(curve, axis=0), axis=1) * 1024 / table[0][6]
            require(np.isfinite(curve).all() and speed.min() > .1 and speed.max() < 47.,
                    f'bad curve or speed at {sy.name}: {speed.min()} to {speed.max()}')
            extent = crossing_frame(curve, table[0], 1.2 * sy.true_orbit, radius)
            require(extent < .9, f'{sy.name} crosses a screen edge at {extent:.3f}')
            farthest = max(farthest, extent)
            used.add(key)
        print(f'{name}: {len(clusters)} relays, {len(clusters)*(len(clusters)-1)} directed routes')
    require(set(raw) == used, f'obsolete crossings: {set(raw)-used}')
    print(f'{len(used)} fitted crossings, greatest distance from a relay at a join {max_gap:.6f} map units')
    print(f'16:9 system camera: {100 * (1 - farthest) / 2:.1f}% minimum margin to the nearest screen edge')
    return spots


def flights(file):
    sample = json.loads(file.read_text(encoding='utf-8'))
    nodes = set(sample['valid'])
    stops = [stop['Host'] for stop in sample['stops']]
    edges = {tuple(sorted((stops[p['A']], stops[p['B']]))) for p in sample['paths']}

    def shortest(start, end, extra):
        q, seen = deque([[start]]), set()
        while q:
            path = q.popleft()
            if path[-1] == end:
                return path
            if path[-1] in seen:
                continue
            seen.add(path[-1])
            for v in sorted(nodes):
                if tuple(sorted((v, path[-1]))) in edges | extra:
                    q.append(path + [v])
        return None

    pairs = set(permutations(nodes, 2))
    for call in sample['calls']:
        a, b = call['From'], call['To']
        pairs.remove((a, b))
        normal = shortest(a, b, set())
        require(call['alt'] == (not normal), f'unnecessary Citadel fallback {a} to {b}')
        route = normal or shortest(a, b, {(10100, 70100), (10100, 80100)})
        require(call['ok'] == bool(route) and call['hosts'] == (route or []), f'wrong route {a} to {b}')
    require(not pairs, f'missing route checks {pairs}')
    print(f'{file.name}: {len(nodes)} visible hosts, {len(sample["calls"])} in-game searches matched')


def check_cockpit(folder, spots):
    model = (folder / 'BetterNormandyCockpitRelay.uc').read_text(encoding='utf-8')
    timing = (folder / 'BetterNormandyCockpitTravel.uc').read_text(encoding='utf-8')
    hosts = [int(x) for x in array(model, 'Hosts')]
    coords = np.array([float(x) for x in re.findall(r'[XYZ] = ([-\d.]+)', default(model, 'Spots'))]).reshape(-1, 3)
    require(len(hosts) == len(coords) == len(spots) and set(hosts) == set(spots), 'cockpit hosts')
    for code, spot in zip(hosts, coords):
        require(np.linalg.norm(spots[code] - spot[:2]) < .005, f'cockpit relay {code} at {spot}')
    start, end = [float(default(timing, k)) for k in ('LaunchSeconds', 'CorridorEndSeconds')]
    enter, leave = [float(default(timing, k)) for k in ('FtlInSeconds', 'FtlOutSeconds')]
    require(0 < start < JUMP_TIME / 2 < end < JUMP_TIME and 6 <= end - start <= 10, 'relay window')
    require(0 < enter < DRIVE_TIME / 2 < DRIVE_TIME - leave < DRIVE_TIME, 'FTL window')
    print(f'cockpit: {len(hosts)} points match, {start:g} s launch, {end-start:g} s warp, {JUMP_TIME-end:g} s exit')


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--cockpit', type=Path)
    parser.add_argument('--flights', type=Path, nargs='*', default=[])
    parser.add_argument('--arrivals', action='store_true', help='also sample all final approaches at 100%% pace')
    parser.add_argument('--all-paces', action='store_true', help='sample arrivals at every pace the menu offers')
    args = parser.parse_args()
    code = (SRC / 'GalaxyMapNormandyCourse.uc').read_text(encoding='utf-8')
    require(float(default(code, 'JumpSeconds')) == JUMP_TIME, 'map jump time')
    require(float(default(code, 'DriveSeconds')) == DRIVE_TIME, 'map FTL time')
    settings, _ = read_director(SRC / 'GalaxyMapNormandyDirector.uc')
    paces = [100] if args.arrivals else []
    if args.all_paces:
        menu = (SRC / 'GalaxyMapNormandySettings.uc').read_text(encoding='utf-8')
        paces = array(menu, 'PaceSteps')
        require(len(paces) > 0 and (paces > 0).all(), 'no valid pace steps')
    spots = check_tables(settings, code, paces)
    if args.cockpit:
        check_cockpit(args.cockpit, spots)
    for path in args.flights:
        flights(path)


if __name__ == '__main__':
    main()
