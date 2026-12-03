# The galaxy map's data as GMN's director sees it: systems, bodies, relay links, the relay spot.
# Ported from the live-travel study (research/curves/lt_data.py, U8), with the layout read from data/<layout>/*.tsv
# and GMN's relay settings read from the director's defaultproperties.
import csv
import hashlib
import math
import os
import re

# Native BuildSystem (system view): a planet actor sits at star + (320 X - 165, 320 Y - 165); its shown radius is the
# mesh radius x the map's scale x the row's Scale (study: system-layout/scripts/system_layout.py).
MAP_SCALE, MAP_BIAS = 320.0, 165.0
PLANET_R = 10.0 * 0.0746697634          # x Scale: a sphere's radius in map units
OBJECT_R = 53.91184 * 0.2               # x Scale: a station or ship marker (SystemLevelType 1)
STAR_R = 10.0 * 0.6                     # x the system's Scale
RING_R = 42.0 * 0.363743961 * 0.2       # x Scale: a ringed planet's ring (SystemLevelType 2)
LAYOUT_SCALE = 630.0                    # cluster and galaxy views: base + (630 X - 315, 630 Y - 315)
SCAN_RANGE = 120                        # GalaxyCam.m_nScanRange (plot int 103): the map's "on this planet" radius^2

# GMN settings the planner needs, with the director's defaults at relay-placement 5a03fb9; read_director() replaces them
# with the values in the director file it is given.
GMN_DEFAULTS = {
    'ClusterHosts': [0, 1, 0, 1, 0, 0, 0, 1, 1, 7, 1, 3, 1, 1, 4, 5, 2, 2, 1, 1, 1, 1],
    'RelayBearings': [0, 0, 0, 20, 0, 0, 0, 18, 0, 0, 0, 359, 0, 0, 0, 8, 0, 0, 0, 358, 330] + [0] * 29
                     + [6, 333, 2, 353, 0, 0, 357, 0, 0, 358],
    'RelayOrbitShares': [0.0] * 7 + [1.153, 0.0, 1.139, 0.0, 1.21] + [0.0] * 38
                        + [1.101, 1.237, 1.099, 1.138, 0.0, 0.0, 1.099, 0.0, 0.0, 1.1],
    'RelayOrbitShare': 1.15,
    'RelayTurnLimit': 45,
    'RelayClearMargin': 2.0,
    'HoverRadius': 32.0,
    'EdgeShare': 1.5,
    'EntryShare': 1.25,
    # where the ship parks beside the relay after a jump into the system (the director's ParkSpot and PutShipAt)
    'ParkDistance': 51.2,
    'ParkStep': 12.8,
    'ParkEdgeMargin': 0.25,
    'ParkSwingStep': 15,
    'ParkSwingShare': 1.1,
    'ParkSide': 1.0,
    'RelayYaw': -12800,
}


def read_director(path):
    """GMN's settings from the director's defaultproperties ("Name = value" or "Name = (a, b, c)")."""
    cfg = dict(GMN_DEFAULTS)
    if not path:
        return cfg, 'built-in defaults (relay-placement 5a03fb9)'
    text = open(path, encoding='utf-8', errors='replace').read()
    dp = text[text.rfind('defaultproperties'):]
    for key, val in GMN_DEFAULTS.items():
        m = re.search(r'^\s*' + key + r'\s*=\s*(.+?)\s*$', dp, re.M)
        if not m:
            continue
        raw = m.group(1)
        if isinstance(val, list):
            items = [x.strip() for x in raw.strip('()').split(',') if x.strip()]
            cfg[key] = [float(x) if isinstance(val[0], float) else int(x) for x in items]
        elif isinstance(val, float):
            cfg[key] = float(raw)
        else:
            cfg[key] = int(float(raw))
    return cfg, os.path.basename(path)


def read_tsv(path):
    with open(path, newline='', encoding='utf-8') as f:
        return list(csv.DictReader(f, delimiter='\t'))


def num(x, d=0.0):
    try:
        return float(x)
    except (TypeError, ValueError):
        return d


def vis_kind(cond, fn):
    """A Visible or Usable test: 'always' (conditional F974), 'never' (conditional F975 or -1), else 'cond' (another
    conditional, or a plot bool when the ...Conditional column is 0)."""
    if int(num(cond)) == 0:
        return 'cond'
    f = int(num(fn))
    if f in (975, -1):
        return 'never'
    if f == 974:
        return 'always'
    return 'cond'


class Body:
    def __init__(self, r, index):
        self.index = index                       # 0-based index in the merged Planet table
        self.row = int(num(r['ROW']))            # the row's name, GetRowNumber
        self.label = r['Label']
        self.name = r['NameText']
        self.world = int(num(r['ActiveWorld']))
        self.tx, self.ty = num(r['X']), num(r['Y'])
        self.x = self.tx * MAP_SCALE - MAP_BIAS
        self.y = self.ty * MAP_SCALE - MAP_BIAS
        self.scale = num(r['Scale'])
        self.slt = int(num(r['SystemLevelType']))
        self.plt = int(num(r['PlanetLevelType']))
        self.orbitring = int(num(r['OrbitRing']))
        self.r = (OBJECT_R if self.slt == 1 else PLANET_R) * self.scale
        self.ring = RING_R * self.scale if self.slt == 2 else 0.0
        self.vis = vis_kind(r['VisibleConditional'], r['VisibleFunction'])
        self.use = vis_kind(r['UsableConditional'], r['UsableFunction'])
        self.raw = r
        if self.orbitring == 2:
            self.kind = 'belt'
        elif self.plt == 4 and self.slt == 1:
            self.kind = 'citadel'
        elif self.plt == 1 and self.slt in (0, 2):
            self.kind = 'sphere'                 # BNC's IsSphere rule
        elif self.name == '*Placeholder*':
            self.kind = 'placeholder'
        else:
            self.kind = 'object'                 # anomaly, station, ship: a marker, no 3D model in LE1
        # GMN NeverShownRow: not a belt, both tests a conditional whose function is 975 or -1
        self.never = (self.orbitring != 2 and self.vis == 'never' and self.use == 'never')

    @property
    def pos(self):
        return (self.x, self.y)

    @property
    def orbit(self):
        return math.hypot(self.x, self.y)

    @property
    def ringed(self):
        return self.slt == 2


class System:
    def __init__(self, r, index):
        self.index = index
        self.row = int(num(r['ROW']))
        self.label = r['Label']
        self.num = int(self.label[6:])
        self.cluster_row = int(num(r['Cluster']))
        self.name = r['NameText']
        self.star_scale = num(r['Scale'], 1.0)
        self.star_r = STAR_R * self.star_scale
        self.X, self.Y = num(r['X']), num(r['Y'])
        self.bodies = []
        self.cluster = None
        self.keep_share = 1.0       # the share of its keep-outs the running search keeps (openleg.SECOND_SHARE)

    def finish(self):
        self.true_orbit = max([b.orbit for b in self.bodies] or [0.0])
        shown = [b.orbit for b in self.bodies if not b.never and b.orbit >= 1.0]
        self.shown_orbit = max(shown) if shown else self.true_orbit

    @property
    def code(self):
        """Plot int 13's form: cluster * 10000 + system * 100."""
        return self.cluster.num * 10000 + self.num * 100

    def body_named(self, name):
        for b in self.bodies:
            if b.name.lower() == name.lower():
                return b
        raise KeyError(f'{name} in {self.name}')

    @property
    def layout(self):
        return (LAYOUT_SCALE * self.X - LAYOUT_SCALE / 2, LAYOUT_SCALE * self.Y - LAYOUT_SCALE / 2)


class Cluster:
    def __init__(self, r, index):
        self.index = index
        self.row = int(num(r['ROW']))
        self.label = r['Label']
        self.num = int(self.label[7:])
        self.name = r['NameText']
        self.X, self.Y = num(r['X']), num(r['Y'])
        self.systems = []


class Galaxy:
    def __init__(self, data_dir, layout, cfg):
        self.layout_name = layout
        self.cfg = cfg
        folder = os.path.join(data_dir, layout)
        self.files = {}
        for t in ('Planet', 'System', 'Cluster', 'Relay'):
            p = os.path.join(folder, f'{t}.tsv')
            self.files[f'{layout}/{t}.tsv'] = hashlib.sha256(open(p, 'rb').read()).hexdigest()[:16]
        self.clusters, self.cluster_by_row = {}, {}
        for i, r in enumerate(read_tsv(os.path.join(folder, 'Cluster.tsv'))):
            c = Cluster(r, i)
            self.clusters[c.num] = c
            self.cluster_by_row[c.row] = c
        self.systems, self.system_by_row = [], {}
        for i, r in enumerate(read_tsv(os.path.join(folder, 'System.tsv'))):
            s = System(r, i)
            cl = self.cluster_by_row.get(s.cluster_row)
            if cl is None:
                continue
            s.cluster = cl
            cl.systems.append(s)
            self.systems.append(s)
            self.system_by_row[s.row] = s
        for i, r in enumerate(read_tsv(os.path.join(folder, 'Planet.tsv'))):
            s = self.system_by_row.get(int(num(r['System'])))
            if s is not None:
                s.bodies.append(Body(r, i))
        # a system with no Planet row (a placeholder) has nothing to fly among and is not drawn: left out
        self.systems = [s for s in self.systems if s.bodies]
        for cl in self.clusters.values():
            cl.systems = [s for s in cl.systems if s.bodies]
        for s in self.systems:
            s.finish()
        self.edges = set()
        for r in read_tsv(os.path.join(folder, 'Relay.tsv')):
            a, b = int(num(r['StartCluster'])) // 10000, int(num(r['EndCluster'])) // 10000
            if a in self.clusters and b in self.clusters:
                self.edges.add((min(a, b), max(a, b)))

    def system(self, name):
        for s in self.systems:
            if s.name.lower() == name.lower() and s.bodies:
                return s
        raise KeyError(name)

    def host(self, cluster_num):
        """The relay system of a cluster: GMN ClusterHosts, else FirstSystemOf (the lowest system number)."""
        cl = self.clusters[cluster_num]
        hosts = self.cfg['ClusterHosts']
        h = hosts[cluster_num] if cluster_num < len(hosts) else 0
        if h > 0:
            for s in cl.systems:
                if s.num == h:
                    return s
        return min(cl.systems, key=lambda s: s.num) if cl.systems else None

    def relay_clusters(self):
        """Clusters with a relay system that has bodies, in number order."""
        return [c for c in sorted(self.clusters) if self.host(c) is not None]

    def neighbours(self, c):
        return sorted([b if a == c else a for (a, b) in self.edges if c in (a, b)])

    def cluster_route(self, a, b):
        """Fewest relay jumps, ties to the lower cluster number (breadth first over sorted neighbours)."""
        if a == b:
            return [a]
        prev, q = {a: None}, [a]
        while q:
            n = q.pop(0)
            for m in self.neighbours(n):
                if m not in prev:
                    prev[m] = n
                    q.append(m)
        if b not in prev:
            return None
        path = [b]
        while prev[path[-1]] is not None:
            path.append(prev[path[-1]])
        return path[::-1]


def relay_bearing(g, sy):
    """GMN RelaySpot + RelayClearBearing (director 4209-4330) at relay size 100 %: the table's bearing, turned a degree
    at a time one way then the other until no planet is within the clearance. Returns (bearing as GMN keeps it, not
    wrapped; distance from the star)."""
    cfg = g.cfg
    c = sy.cluster.num
    tb = cfg['RelayBearings'][c] if c < len(cfg['RelayBearings']) else 0
    shares = cfg['RelayOrbitShares']
    share = shares[c] if c < len(shares) and shares[c] > 0 else cfg['RelayOrbitShare']
    dist = share * sy.shown_orbit
    clearance = cfg['HoverRadius'] + math.sqrt(SCAN_RANGE) + cfg['RelayClearMargin']
    planets = [b.pos for b in sy.bodies if b.orbit >= 1.0]
    chosen = tb
    for t in range(0, 2 * int(cfg['RelayTurnLimit']) + 1):
        turned = tb + ((t + 1) // 2) * (1 if t % 2 == 1 else -1)
        x = math.cos(math.radians(turned)) * dist
        y = math.sin(math.radians(turned)) * dist
        near = min([math.hypot(px - x, py - y) for px, py in planets] or [1e6])
        if near >= clearance:
            chosen = turned
            break
    return chosen, dist, share


def relay_spot(g, sy):
    brg, dist, _ = relay_bearing(g, sy)
    return (math.cos(math.radians(brg)) * dist, math.sin(math.radians(brg)) * dist), brg, dist


def relay_arrival(g, sy, size=1.0):
    """Where the director leaves the ship after a relay jump into sy (ParkSpot, then PutShipAt), at relay size `size`
    (the Mass relay size setting, 1.0 = 100 %): (spot, nose yaw in degrees, how, clear). ParkSpot: ParkDistance across
    the relay's bearing (ParkSide: to starboard of the bearing as the map's Z cross gives it, +90 deg here), stepped
    ParkStep toward the star, 12 tries; then ParkSwingShare hover radii from the relay, swung ParkSwingStep deg a try
    from across toward the star, up to 180; then on the relay's line on the star's side. A spot is clear (ParkClear)
    within Limit of the star (1.2 times the map's widest orbit, or EdgeShare - ParkEdgeMargin shown widest orbits if
    less), outside the hover radius, and at least sqrt(scan range) from every planet the map draws and from the star.
    The nose (PutShipAt) is RelayYaw plus a quarter turn, the same in every system: 3584 yaw units, 19.6875 deg."""
    cfg = g.cfg
    spot, _, _ = relay_spot(g, sy)
    S = (float(spot[0]), float(spot[1]))
    ls = math.hypot(*S)
    U = (S[0] / ls, S[1] / ls)
    A = (-U[1] * cfg['ParkSide'], U[0] * cfg['ParkSide'])
    limit = min(1.2 * sy.true_orbit, (cfg['EdgeShare'] - cfg['ParkEdgeMargin']) * sy.shown_orbit)
    hover = cfg['HoverRadius'] * size
    scan = float(SCAN_RANGE)
    drawn = [b.pos for b in sy.bodies if not b.never]

    def clear(P):
        near = min([math.hypot(P[0] - x, P[1] - y) for x, y in drawn] or [1e6])
        r = math.hypot(*P)
        return (r <= limit and math.hypot(P[0] - S[0], P[1] - S[1]) > hover and near * near >= scan
                and r * r >= scan)

    for t in range(12):
        P = (S[0] + A[0] * cfg['ParkDistance'] * size - U[0] * cfg['ParkStep'] * size * t,
             S[1] + A[1] * cfg['ParkDistance'] * size - U[1] * cfg['ParkStep'] * size * t)
        if clear(P):
            break
    else:
        P = None
        sw = int(cfg['ParkSwingStep'])
        a = sw
        while sw > 0 and a <= 180:
            r = math.radians(a)
            Q = (S[0] + (A[0] * math.cos(r) - U[0] * math.sin(r)) * cfg['ParkSwingShare'] * hover,
                 S[1] + (A[1] * math.cos(r) - U[1] * math.sin(r)) * cfg['ParkSwingShare'] * hover)
            if clear(Q):
                P, t = Q, f'swung {a} deg round the relay'
                break
            a += sw
        if P is None:
            keep = math.sqrt(scan) + cfg['RelayClearMargin']
            along = ls - (hover + cfg['RelayClearMargin'])
            if abs(along) < keep:
                along = -keep
            along = max(-limit, min(limit, along))
            P = (U[0] * along, U[1] * along)
            t = 'nothing clear: on the star side of the relay'
    how = f'try {t}' if isinstance(t, int) else t
    nose = ((cfg['RelayYaw'] + 16384) & 65535) * 360.0 / 65536.0
    return P, nose, how, clear(P)
