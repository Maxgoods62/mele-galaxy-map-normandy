# The near sweep (live_travel.py near): free starts beside the star and beside the big planets, where the start rule
# (geometry.start_keep) applies, planned with the in-system rules. The sweep command plans from orbits, the resume spot and
# the relay arrival, all of them clear of every keep-out; the player can leave the ship anywhere.
import math

import numpy as np

from .curves import Pace, turn_radius_numbers
from .geometry import StarSpot, keep_out, star_keep, start_inside
from .openleg import open_leg, FAIL_LONG
from .stage1 import MIN_TURN, relay_keep
from . import cost as C

SHARES = (0.0, 0.1, 0.2, 0.35, 0.5, 0.65, 0.8, 0.95, 1.05, 1.15, 1.3)     # of the keep-out, from the centre
WAYS = [11.25 + 45.0 * i for i in range(8)]                             # deg: the start's bearing, and its nose
BIG = 15.0               # map units: planets with a wider keep-out; their starts this far out or more (nearer ones have
                         # the rule of 0.7 of the distance)


def _dir(deg):
    return np.array([math.cos(math.radians(deg)), math.sin(math.radians(deg))])


def trip(sy, at, centre, r, start, nose, dest, relay):
    """One trip's numbers: centre and r the star's or the planet's the ship starts by."""
    leg, info = open_leg(sy, 2, start, _dir(nose), 'planet', dest, 0.0, 0.0, Pace(1.0), min_turn=MIN_TURN,
                         orbit_start=False, relay=relay)
    win = [i for i in info if i.get('winner')][0]
    rad, _ = turn_radius_numbers(leg.path, leg.t, False, True)
    p = leg.path.p
    nticks, peak, ops = C.ticks(leg.plan_steps)
    return dict(system=sy.name, by=at, start=[round(float(x), 2) for x in start], nose=nose, dest=dest.name,
                kind=dest.kind, T=round(leg.flown_time, 2), length=round(float(leg.path.length), 1), fails=win['fails'],
                way=win.get('fallback') or win['flyby'] or ('run-out' if win['run_out'] else 'plain'),
                min_radius=None if rad == float('inf') else round(rad, 2),
                gap=round(float(np.hypot(p[:, 0] - centre[0], p[:, 1] - centre[1]).min()) - r, 2),
                start_gap=round(math.hypot(start[0] - centre[0], start[1] - centre[1]) - r, 2),
                ruled=start_inside(sy, start, _dir(nose)), ticks=nticks, ops=ops, peak=peak)


def near(ctx, every):
    """Every `every`-th trip of the grid: each system's star and big planets, SHARES of the keep-out, WAYS bearings and
    noses, to each body the ship can orbit and to the star."""
    g = ctx.gs['sem']
    hosts = set(g.host(c) for c in g.relay_clusters())
    rows, n = [], 0
    for sy in g.systems:
        bodies = [b for b in sy.bodies if b.kind in ('sphere', 'citadel', 'object') and not b.never and b.orbit >= 1.0]
        relay = relay_keep(g, sy) if sy in hosts else None
        centres = [(None, (0.0, 0.0), sy.star_r, star_keep(sy))]
        centres += [(b, b.pos, b.r, keep_out(sy, b)) for b in bodies if keep_out(sy, b) > BIG]
        for by, c, r, k in centres:
            for dest in bodies + [StarSpot(sy)]:
                for share in SHARES:
                    if dest is by or (by is not None and share * k < BIG):
                        continue
                    for bearing in (WAYS if share > 0.0 else WAYS[:1]):
                        for nose in WAYS:
                            n += 1
                            if n % every == 0:
                                q = np.array(c, float) + share * k * _dir(bearing)
                                rows.append(dict(trip(sy, by.name if by else 'star', c, r, q, nose, dest, relay),
                                                 share=share))
    return dict(layout='sem', every=every, rows=rows)


def near_text(res):
    o = [f"Near sweep (live travel): free starts beside the star and beside the planets whose keep-out is over {BIG:g} units,",
         f"one trip of {res['every']} of the grid (near.py), planned with the start rule of geometry.start_keep.", '']
    star = lambda r: r['by'] == 'star' and r['dest'] != 'star'      # noqa: E731
    for name, sel in (('by the star, inside its keep-out', lambda r: star(r) and r['share'] < 1.0),
                      ('by the star, outside it (1.05 to 1.3)', lambda r: star(r) and r['share'] > 1.0),
                      ('by a big planet, inside its keep-out', lambda r: r['by'] != 'star' and r['share'] < 1.0),
                      ('by a big planet, outside it', lambda r: r['by'] != 'star' and r['share'] > 1.0),
                      ('by the star, to the spot by the star', lambda r: r['by'] == 'star' and r['dest'] == 'star')):
        rs = [r for r in res['rows'] if sel(r)]
        if not rs:
            continue
        T = np.array([r['T'] for r in rs])
        tk = np.array([r['ticks'] for r in rs])
        rad = np.array([r['min_radius'] for r in rs if r['min_radius'] is not None])
        out = [r for r in rs if r['start_gap'] >= 0.0]
        o.append(f"{name}: {len(rs)} trips, {sum(1 for r in rs if r['fails'])} fail a check, the start rule applies to "
                 f"{sum(1 for r in rs if r['ruled'])}")
        o.append('  time s: ' + ', '.join(f'p{q} {np.percentile(T, q):.1f}' for q in (50, 90, 99)) +
                 f', max {T.max():.1f}; over {FAIL_LONG:g} s {(T > FAIL_LONG).sum()}')
        o.append(f'  tightest turn: {(rad < 15.0).sum()} under 15 units, the tightest {rad.min():.1f}; of {len(out)} '
                 f"starts outside the drawn surface {sum(1 for r in out if r['gap'] < 0.0)} go through it, the deepest "
                 f"{max([-r['gap'] for r in out] + [0.0]):.1f} units")
        o.append(f'  planner cost in game: ticks p50 {np.percentile(tk, 50):.0f}, p90 {np.percentile(tk, 90):.0f}, max '
                 f"{tk.max()}; peak a tick {max(r['peak'] for r in rs)}")
        o.append('  the slowest: ' + '; '.join(
            f"{r['system']} {r['by']} {r['share']:g} at ({r['start'][0]}, {r['start'][1]}) nose {r['nose']:g} to {r['dest']} "
            f"{r['T']} s ({r['way'].split(',')[0]}{', fails' if r['fails'] else ''})"
            for r in sorted(rs, key=lambda r: -r['T'])[:5]))
        o.append('')
    return '\n'.join(o) + '\n'
