# A whole trip, leg by leg, with its time (final design 3.14 and 5.2): open legs from openleg.py, crossings from
# crossing.py (the chosen loop at the trip's cap, its grab flown as crossing.build_leg does), FTL arcs and 13.5 s jumps.
# Ported from the study's lt_route.plan_route with the final design's leg kinds.
import numpy as np

from .curves import unit, rot
from .data import relay_spot
from .geometry import ClusterArc, edge_exit, entry, JUMP_TIME, RELAY_SPEED, EDGE_SPEED
from .openleg import open_leg, orbit_departure, DEPART_TURN, DEPART_TURN_STOP
from . import crossing as X

KIND = {1: 'depart', 2: 'cruise', 3: 'ftl', 4: 'jump', 5: 'crossing', 6: 'arrive', 7: 'edge', 8: 'approach'}


class Stage:
    def __init__(self, kind, time, what, leg=None, info=None, design_time=None):
        self.kind, self.time, self.what, self.leg, self.info = kind, time, what, leg, info
        self.design_time = design_time if design_time is not None else time

    def row(self):
        r = dict(kind=self.kind, kind_name=KIND[self.kind], time=round(self.time, 1), what=self.what)
        if self.design_time != self.time:
            r['time_loop_plus_dist_over_16'] = round(self.design_time, 1)
        if self.info is not None:
            r['candidates'] = self.info
        return r


def crossing_stage(g, host, pace, cache):
    key = host.name
    if key not in cache:
        plain, _, _ = X.search(g, host, pace, 'plain')
        hero, _, _ = X.search(g, host, pace, 'hero')
        L = X.choose(plain, hero)
        G = X.build_leg(L, pace)
        cache[key] = (L, G)
    L, G = cache[key]
    name = f"{host.name}: relay crossing" + (f" (hero {L.shape.hero.name})" if L.shape.hero else '')
    return Stage(5, G.T, name, leg=G, design_time=L.T + L.grab_dist / X.GRAB_SPEED)


def plan_route(g, start_sys, start_body, dest_sys, dest_body, pace, cache):
    cfg = g.cfg
    stages = []
    sa, sb = g.system(start_sys), g.system(dest_sys)
    ba, bd = sa.body_named(start_body), sb.body_named(dest_body)
    ca, cb = sa.cluster.num, sb.cluster.num
    route = g.cluster_route(ca, cb)

    def depart_to(sy, body, goal_pt, end_mode, end, v1, kind, what, end_heading=None, min_turn=0.0):
        A, hA = orbit_departure(sy, body, goal_pt, DEPART_TURN_STOP if v1 == 0.0 else DEPART_TURN)
        leg, info = open_leg(sy, kind, A, hA, end_mode, end, 0.0, v1, pace, exclude=(body,),
                             end_heading=end_heading, min_turn=min_turn)
        stages.append(Stage(kind, leg.flown_time, what, leg=leg, info=info))

    def arrive_from_entry(sy, arc, body):
        I, hI = entry(sy, arc.h_end, body.pos, cfg)
        leg, info = open_leg(sy, 6, I, hI, 'planet', body, EDGE_SPEED, 0.0, pace)
        stages.append(Stage(6, leg.flown_time, f'{sy.name}: entry to {body.name}', leg=leg, info=info))

    if sa is sb:
        depart_to(sa, ba, bd.pos, 'planet', bd, 0.0, 2, f'{sa.name}: {ba.name} to {bd.name}', min_turn=40.0)
        return stages, route
    if ca == cb:
        arc = ClusterArc(sa, sb, pace)
        E, hE = edge_exit(sa, arc.h_start, cfg)
        depart_to(sa, ba, E, 'pose', E, EDGE_SPEED, 1, f'{sa.name}: {ba.name} to the edge', end_heading=hE)
        stages.append(Stage(3, arc.time, f'FTL {sa.name} to {sb.name} ({arc.length:.0f} cluster units)'))
        arrive_from_entry(sb, arc, bd)
        return stages, route
    host_a = g.host(ca)
    if sa is host_a:
        Pr = np.array(relay_spot(g, sa)[0])
        depart_to(sa, ba, Pr, 'relay', Pr, RELAY_SPEED, 1, f'{sa.name}: {ba.name} to the relay')
    else:
        arc = ClusterArc(sa, host_a, pace)
        E, hE = edge_exit(sa, arc.h_start, cfg)
        depart_to(sa, ba, E, 'pose', E, EDGE_SPEED, 1, f'{sa.name}: {ba.name} to the edge', end_heading=hE)
        stages.append(Stage(3, arc.time, f'FTL {sa.name} to {host_a.name} ({arc.length:.0f} cluster units)'))
        Pr = np.array(relay_spot(g, host_a)[0])
        I, hI = entry(host_a, arc.h_end, Pr, cfg)
        leg, info = open_leg(host_a, 8, I, hI, 'relay', Pr, EDGE_SPEED, RELAY_SPEED, pace)
        stages.append(Stage(8, leg.flown_time, f'{host_a.name}: entry to the relay', leg=leg, info=info))
    for i in range(1, len(route)):
        stages.append(Stage(4, JUMP_TIME, f'relay jump {g.clusters[route[i - 1]].name} to '
                                          f'{g.clusters[route[i]].name}'))
        if i < len(route) - 1:
            stages.append(crossing_stage(g, g.host(route[i]), pace, cache))
    host_b = g.host(cb)
    Pr = np.array(relay_spot(g, host_b)[0])
    if sb is host_b:
        h0 = rot(unit(np.array(bd.pos) - Pr), 25)
        leg, info = open_leg(sb, 6, Pr, h0, 'planet', bd, RELAY_SPEED, 0.0, pace, free_start=True)
        stages.append(Stage(6, leg.flown_time, f'{sb.name}: relay to {bd.name}', leg=leg, info=info))
    else:
        arc = ClusterArc(host_b, sb, pace)
        E, hE = edge_exit(host_b, arc.h_start, cfg)
        leg, info = open_leg(host_b, 7, Pr, rot(unit(-Pr), 25), 'pose', E, RELAY_SPEED, EDGE_SPEED, pace,
                             end_heading=hE, free_start=True)
        stages.append(Stage(7, leg.flown_time, f'{host_b.name}: relay to the edge', leg=leg, info=info))
        stages.append(Stage(3, arc.time, f'FTL {host_b.name} to {sb.name} ({arc.length:.0f} cluster units)'))
        arrive_from_entry(sb, arc, bd)
    return stages, route


def fmt(t):
    t = int(round(t))
    return f'{t // 60}:{t % 60:02d}'
