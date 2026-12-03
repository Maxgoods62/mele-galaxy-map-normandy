#!/usr/bin/env python3
"""Live travel offline tool (M0): crossings, S1 checks, open legs, trip totals, BNC poses and the baked crossings.

Run with python3 -I (see README.txt):
    python3 -I live_travel.py [--site DIR] all --out OUT
    python3 -I live_travel.py crossings|openlegs|poses|bake --out OUT
    python3 -I live_travel.py stage1 --out OUT        (Stage 1's reference legs: reference-legs.txt and .json)
    python3 -I live_travel.py stage1 --g2a-start X,Y,YAW --out OUT    (G2a from the free spot a game run logs)
    python3 -I live_travel.py sweep --out OUT         (every in-system trip Stage 1 can plan: sweep.txt and .json)
    python3 -I live_travel.py near --every N --out OUT   (free starts beside the star and big planets: near.txt, .json)
"""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def main(argv=None):
    ap = argparse.ArgumentParser(prog='live_travel.py', description=__doc__.split('\n')[0])
    ap.add_argument('--site', action='append', default=[],
                    help='a folder to add to the import path before numpy is imported (python3 -I leaves out the '
                         'user site); repeatable')
    ap.add_argument('--data', default=os.path.join(HERE, 'data'), help='the layout tables (default: data/)')
    ap.add_argument('--director', default=os.path.join(HERE, '..', '..', 'src', 'GalaxyMapNormandyDirector.uc'),
                    help="the director source whose defaultproperties give GMN's relay settings")
    ap.add_argument('--out', required=True, help='the folder for the results (json and txt)')
    ap.add_argument('--uc', default=os.path.join(HERE, 'generated', 'GalaxyMapNormandyCrossings.uc'),
                    help='bake: the class file to write')
    ap.add_argument('--compare', default=None, help="openlegs: the study's totals_final.json, to print beside")
    ap.add_argument('--quiet', action='store_true')
    ap.add_argument('--g2a-start', default=None, metavar='X,Y,YAW',
                    help="stage1: G2a's free spot and nose yaw in degrees (default: the entry spot from Fortuna, nose "
                         "to the star)")
    ap.add_argument('--every', type=int, default=211, help='near: one trip of this many of the grid (1: all of it)')
    ap.add_argument('command', choices=['crossings', 'openlegs', 'poses', 'bake', 'all', 'stage1', 'sweep', 'near'])
    a = ap.parse_args(argv)
    for d in a.site:
        sys.path.insert(0, os.path.abspath(d))
    sys.path.insert(0, HERE)
    sys.dont_write_bytecode = True          # no __pycache__ in the repo
    try:
        import numpy  # noqa: F401
    except ImportError:
        ap.error('numpy not found: python3 -I leaves out the user site; give its folder with --site, or use a venv')
    from ltlib import runs

    os.makedirs(a.out, exist_ok=True)
    log = (lambda *x: None) if a.quiet else (lambda *x: print(*x, flush=True))
    director = a.director if os.path.isfile(a.director) else None
    ctx = runs.Context(a.data, director, log)

    def dump(name, obj):
        p = os.path.join(a.out, name)
        with open(p, 'w', newline='\n') as f:
            json.dump(obj, f, indent=1)
            f.write('\n')
        return p

    def text(name, s):
        p = os.path.join(a.out, name)
        with open(p, 'w', newline='\n') as f:
            f.write(s)
        return p

    if a.command in ('crossings', 'all'):
        rows = runs.run_crossings(ctx)
        dump('crossings.json', rows)
        text('crossings.txt', runs.crossings_text(rows))
        chk = runs.run_checks(ctx, rows)
        dump('checks.json', chk)
        log('checks:', json.dumps({k: {kk: vv for kk, vv in v.items() if kk in ('built', 'loops_pass', 'legs_pass')}
                                   for k, v in chk.items() if isinstance(v, dict) and 'loops_pass' in v}))
    if a.command in ('openlegs', 'all'):
        rows = runs.run_openlegs(ctx, a.compare)
        dump('openlegs.json', rows)
        text('openlegs.txt', runs.openlegs_text(rows))
    if a.command in ('poses', 'all'):
        idx = runs.run_poses(ctx, os.path.join(a.out, 'poses'))
        log(f'poses: {len(idx)} files')
    if a.command in ('bake', 'all'):
        os.makedirs(os.path.dirname(os.path.abspath(a.uc)), exist_ok=True)
        res = runs.run_bake(ctx, a.uc, os.path.join(a.out, 'GalaxyMapNormandyCrossingShapes.uc'))
        res['file'] = os.path.basename(res['file'])
        res['compact']['file'] = os.path.basename(res['compact']['file'])
        dump('bake.json', res)
        log(f"bake: {res['bytes']} bytes of text, {res['counts']}")
    if a.command == 'stage1':
        from ltlib import stage1
        g2a = None
        if a.g2a_start:
            try:
                g2a = tuple(float(x) for x in a.g2a_start.split(','))
            except ValueError:
                g2a = ()
            if len(g2a) != 3:
                ap.error('--g2a-start takes x,y,yaw_deg')
        res = stage1.run(ctx, g2a_start=g2a)
        dump('reference-legs.json', res)
        log('stage1:', text('reference-legs.txt', stage1.text(res)))
    if a.command == 'sweep':
        from ltlib import stage1
        res = stage1.sweep(ctx)
        dump('sweep.json', res)
        log('sweep:', text('sweep.txt', stage1.sweep_text(res)))
    if a.command == 'near':
        from ltlib import near
        res = near.near(ctx, a.every)
        dump('near.json', res)
        log('near:', text('near.txt', near.near_text(res)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
