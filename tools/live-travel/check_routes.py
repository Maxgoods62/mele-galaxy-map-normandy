#!/usr/bin/env python3
"""Check the relay approach geometry, relay map and jump timing without starting the game.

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
from ltlib import launch, transfer
from ltlib.data import Galaxy, read_director, relay_spot
from ltlib.geometry import JUMP_TIME, DRIVE_TIME


def require(condition, message):
    if not condition:
        raise ValueError(message)


def default(source, name):
    s = source.split('defaultproperties')[-1]
    match = re.search(r'^\s*' + re.escape(name) + r'\s*=\s*(\(.*?\)|\{.*?\}|[-\d.]+)\s*$', s, re.M | re.S)
    if not match:
        raise ValueError(f'no default for {name}')
    return match[1]


def array(source, name):
    values = np.fromstring(default(source, name)[1:-1], sep=',')
    require(np.isfinite(values).all(), f'non-finite {name}')
    return values


def crossing_frame(system, loop, turn, radius):
    """Project the ship onto the standard LE1 system camera at 16:9 with a horizontal FOV of 90.

    Values measured with the map open. The camera moves half the cursor distance and looks
    at 90 percent of it. The game also eases the camera, so allow a margin at the edges here.
    """
    reach = 1.2 * system.true_orbit
    curve = np.column_stack((loop.real, loop.imag))
    centre = (curve.min(axis=0) + curve.max(axis=0)) * .5
    curve = np.vstack((curve, np.column_stack((turn.real, turn.imag))))
    delta = centre - curve
    # The last 1025 points cover the straight launch. The camera moves from
    # the loop frame toward the hub while the ship passes the arms.
    u = np.linspace(0., 1., 1025)
    delta[-len(u):] += (u*u*(3.-2.*u))[:, None] * (curve[0]-centre)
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


def launch_config(code):
    relay = (SRC / 'GalaxyMapNormandyRelay.uc').read_text(encoding='utf-8')
    route = (SRC / 'GalaxyMapNormandyRoute.uc').read_text(encoding='utf-8')
    keys = ('RunYaw GateAlong GateAcross GateAngle GateHandle GateReach Along Across RunHandle RunReach '
            'AimAlong AimStart AimFull MaxLeadDeg TipAlong TurnSeconds StraightSeconds LaunchSeconds').split()
    config = {k: float(default(code, k)) for k in keys}
    config['BodyScale'] = float(default(relay, 'BodyScale'))
    for name in ('YawCapDeg', 'AMax'):
        config[name] = float(default(route, name))
    for name in ('DepartureAngles', 'Bends'):
        config[name] = array(code, name)
    handles = re.findall(r'[XYZ] = ([0-9.]+)', default(code, 'LoopHandles'))
    config['LoopHandles'] = np.asarray(handles, dtype=float).reshape(-1, 3)
    yaw = int(re.search(r'Yaw = (-?\d+)', default(relay, 'BodyRotation'))[1])
    require((yaw+32768) % 65536 == config['RunYaw'], 'flight direction does not match the map model')
    return config


def check_tables(cfg, code, paces):
    angles = array(code, 'DepartureAngles')
    radius = float(default((SRC / 'GalaxyMapNormandyLive.uc').read_text(encoding='utf-8'), 'CourseFrameRadius'))
    require(radius > 0, 'the camera cannot follow wide turns')
    farthest = 0.
    run = launch_config(code)
    menu = (SRC / 'ModSettingsSubmenu_GalaxyMapNormandyStep.uc').read_text(encoding='utf-8')
    sizes = array(menu, 'RelaySteps') / 100.
    spots = {}
    times = []
    for name in ('vanilla', 'sem'):
        g = Galaxy(str(HERE / 'data'), name, cfg)
        clusters = g.relay_clusters()
        count, gap = transfer.check(g, angles)
        print(f'{name}: {count} transfers clear all spheres, minimum clearance {gap:.3f} map units')
        launches, closest = 0, np.inf
        for size in sizes:
            scaled = dict(cfg, HoverRadius=cfg['HoverRadius'] * size)
            count, gap, sightline, durations, extent = launch.check(
                Galaxy(str(HERE / 'data'), name, scaled), run, size,
                lambda system, loop, turn: crossing_frame(system, loop, turn, radius))
            times.extend(durations)
            require(extent < .9, f'{name} at size {size}: ship crosses a screen edge at {extent:.3f}')
            farthest = max(farthest, extent)
            launches += count
            closest = min(closest, gap)
        print(f'{name}: {launches} relay approaches across {len(sizes)} sizes, minimum surface gap {closest:.3f}, '
              f'peak bow turn {sightline[2]:.2f} degrees/s')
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
            expected = np.array(relay_spot(g, sy)[0])
            require(sy.code not in spots or np.linalg.norm(spots[sy.code] - expected) < .02,
                    f'layout differs at {sy.name}')
            spots[sy.code] = expected
        print(f'{name}: {len(clusters)} relays, {len(clusters)*(len(clusters)-1)} directed routes')
    print(f'cockpit: ring starts {-sightline[0]:.1f} degrees to port, tip stays at least '
          f'{-sightline[1]:.1f} degrees to port')
    print(f'{len(times)} crossings at normal pace from {min(times):.2f} to {max(times):.2f} seconds')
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
    course = (SRC / 'GalaxyMapNormandyCourse.uc').read_text(encoding='utf-8')
    require(float(default(course, 'LaunchSeconds')) == start, 'map must reach the tip at the cockpit flash')
    live = (SRC / 'GalaxyMapNormandyLive.uc').read_text(encoding='utf-8')
    blast = float(default(live, 'RelayRelease'))
    require(blast == float(default(model, 'ClipRelease')) == 126 / 30, 'wrong release frame')
    lead = sum(float(default(course, k)) for k in ('TurnSeconds', 'StraightSeconds')) + start - blast
    require(abs(lead - .8) < .001 and blast + end - start > 9.05, 'relay soundtrack window')
    print(f'cockpit: {lead:g} s lead-in, charge to release {blast:g} s')
    require(0 < start < JUMP_TIME / 2 < end < JUMP_TIME and 6 <= end - start <= 10, 'relay window')
    require(0 < enter < DRIVE_TIME / 2 < DRIVE_TIME - leave < DRIVE_TIME, 'FTL window')
    print(f'cockpit: {len(hosts)} points match, {start:g} s launch, {end-start:g} s warp, {JUMP_TIME-end:g} s exit')


def check_audio(path):
    """Use a log of complete jumps, with the live cockpit installed and flight audio on."""
    live = (SRC / 'GalaxyMapNormandyLive.uc').read_text(encoding='utf-8')
    blast = float(default(live, 'RelayRelease'))
    delay = float(default(live, 'RelayDelay'))
    require(0 <= delay < .2, 'unexpected mixer compensation')
    pending = None
    flight = None
    releases = 0
    for line in path.read_text(encoding='utf-8', errors='replace').splitlines():
        # Old cue names here would indicate two builds trying to play audio.
        require(not re.search(r'Relay: (charge|launch|exit) sound ', line), 'layered relay sound')
        # A hold can also interrupt the fade after a release. The tail has no
        # subsequent launch of its own. Stopping a course cancels the cue.
        if 'Live: relay audio held at ' in line or re.search(r'Live: trip \w+ -> LT_(Stopping|None) ', line):
            pending = None
        start = re.search(r'Live: relay audio start (\d+), ([-\d.]+) s to warp, (\w+), .*offset (\d+)', line)
        if start:
            system, left, cue, offset = start.groups()
            require(pending is None, 'relay recording played twice')
            if int(offset) == 0:
                require(cue == 'c_bnc_relay_transit', f'unexpected full cue {cue}')
                # The ship can still be accelerating at the beginning of a direct pick.
                require(abs(float(left) - blast - delay) < .15, f'late or early start at {left}')
            else:
                require(1 <= int(offset) <= 8 and cue == f'c_bnc_relay_resume{offset}', 'wrong resume cue')
            if float(left) < 0:
                require(int(offset) > blast, 'a hold in the tunnel repeated the blast')
            else:
                require(int(offset) < blast, 'charge skipped the blast')
                pending = system, offset
        launch = re.search(r'Live: relay release (\d+) at ', line)
        if launch:
            require(flight is None and pending and pending[0] == launch[1], 'missing sound on release')
            flight = launch[1]
        hit = re.search(r'Live: relay audio release (\d+), playing (\w+), time ([\d.]+), offset (\d+)', line)
        if hit:
            system, playing, elapsed, offset = hit.groups()
            require(flight == system and pending == (system, offset), 'sound from another flight')
            error = float(elapsed) - delay - blast
            require(playing == 'True' and abs(error) < .09, f'bad sound at release in {system}: {hit[0]}')
            print(f'{system}: release at {float(elapsed) - delay:.3f} s with mixer compensation, start {offset} s')
            releases += 1
            flight = pending = None
    require(releases > 0 and not pending and not flight, 'use a log of complete relay flights')


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--cockpit', type=Path)
    parser.add_argument('--sound-log', type=Path, action='append', default=[],
                        help='check a DebugLogger capture of full jumps, including held approaches')
    parser.add_argument('--flights', type=Path, nargs='*', default=[])
    parser.add_argument('--arrivals', action='store_true', help='also sample all final approaches at 100%% pace')
    parser.add_argument('--all-paces', action='store_true', help='sample arrivals at every pace the menu offers')
    args = parser.parse_args()
    for path in args.sound_log:
        check_audio(path)
    code = (SRC / 'GalaxyMapNormandyCourse.uc').read_text(encoding='utf-8')
    require(float(default(code, 'JumpSeconds')) == JUMP_TIME, 'map jump time')
    require(float(default(code, 'DriveSeconds')) == DRIVE_TIME, 'map FTL time')
    settings, _ = read_director(SRC / 'GalaxyMapNormandyDirector.uc')
    paces = [100] if args.arrivals else []
    if args.all_paces:
        menu = (SRC / 'GalaxyMapNormandySettings.uc').read_text(encoding='utf-8')
        paces = array(menu, 'PaceSteps')
        # Above 100% the map flies the plan of 100% on a faster clock.
        paces = paces[paces <= 100]
        require(len(paces) > 0 and (paces > 0).all(), 'no valid pace steps')
    spots = check_tables(settings, code, paces)
    if args.cockpit:
        check_cockpit(args.cockpit, spots)
    for path in args.flights:
        flights(path)


if __name__ == '__main__':
    main()
