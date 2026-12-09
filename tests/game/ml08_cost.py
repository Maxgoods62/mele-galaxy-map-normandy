"""ml08_cost.py <results.json or a run folder>: the bars of ML-08 (25-mission-lines.yaml, check lines-cost).

The test runner has no arithmetic, so lines-cost only records numbers in named steps (field "seen" of each step in
results.json):

    ml08_<on|off>_<a|b>_<start|end>_<ticks|rt|prof>

ticks is the director's TickCount, rt the game's WorldInfo.RealTimeSeconds, prof the map panel's GetProfileTimes (read
at the end of a sample only, optional). Each sample is about nine seconds of the ship flying between Pax and Strenuus
at cluster view, with the game's frame rate cap (bSmoothFrameRate) off. For each sample, the frame time is
(rt at its end - rt at its start) / (ticks at its end - ticks at its start); the lines' cost is the median frame time
with the lines on minus the median with them off.

Bars (the plan's section 1, A3): above 1.0 ms a frame FAILs, above 0.3 ms WARNs. When both medians sit on a common
refresh rate (vsync or a driver's limiter still caps the game), a cost under the bars may be hidden by the cap: that is
INCONCLUSIVE, not PASS. A cost above a bar shows through any cap, so it still FAILs or WARNs.

Exit codes: 0 PASS, 1 FAIL, 2 WARN, 3 no data, 4 INCONCLUSIVE (capped). Run with python3 -I; no package needed.
A run folder may hold several results.json: the newest one that holds ML-08's steps is read.
"""
import json
import os
import re
import statistics
import sys

NAME = re.compile(r"^ml08_(on|off)_(a|b)_(start|end)_(ticks|rt|prof)$")
FAIL_MS, WARN_MS = 1.0, 0.3
# Frame rates a cap holds the game at: the usual refresh rates, and LE's own MaxSmoothedFrameRate values.
CAPS = (30.0, 60.0, 62.0, 72.0, 75.0, 90.0, 100.0, 120.0, 144.0, 165.0, 240.0)
CAP_SHARE = 0.02
EXIT = {"PASS": 0, "FAIL": 1, "WARN": 2, "NO DATA": 3, "INCONCLUSIVE": 4}


def records(node):
    """Every dict with a 'name' and a 'seen' anywhere in the results tree."""
    if isinstance(node, dict):
        if isinstance(node.get("name"), str) and "seen" in node:
            yield node
        for v in node.values():
            yield from records(v)
    elif isinstance(node, list):
        for v in node:
            yield from records(v)


def value(seen):
    """The runner keeps seen as short text (JSON, cut at 160 characters with ' ...'); None when it does not parse."""
    if seen is None or not isinstance(seen, str):
        return seen
    try:
        return json.loads(seen)
    except ValueError:
        return None


def read(path):
    """{(way, sample, end, what): value} of one results.json, only steps that passed or warned."""
    with open(path, encoding="utf-8") as fh:
        tree = json.load(fh)
    data = {}
    for rec in records(tree):
        m = NAME.match(rec["name"])
        if m and str(rec.get("status", "ok")).lower() in ("ok", "warn"):
            data[m.groups()] = value(rec.get("seen"))
    return data


def pick(path):
    """(file, data) of the results.json to read: the file given, or the newest one under the folder with ML-08's steps."""
    if os.path.isfile(path):
        return path, read(path)
    found = []
    for root, _, files in os.walk(path):
        for f in files:
            if f == "results.json":
                full = os.path.join(root, f)
                data = read(full)
                if data:
                    found.append((os.path.getmtime(full), full, data))
    if not found:
        return None, {}
    found.sort()
    if len(found) > 1:
        print(f"{len(found)} results.json hold ML-08's steps; reading the newest")
    return found[-1][1], found[-1][2]


def capped(ms):
    """The cap a frame time of ms sits on, or None."""
    if ms <= 0:
        return None
    fps = 1000.0 / ms
    for cap in CAPS:
        if abs(fps - cap) <= cap * CAP_SHARE:
            return cap
    return None


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return EXIT["NO DATA"]
    path, data = pick(sys.argv[1])
    print(f"reading {path or sys.argv[1]}")
    frames = {"on": [], "off": []}
    profs = {"on": [], "off": []}
    for way in ("on", "off"):
        for s in ("a", "b"):
            t0, t1 = data.get((way, s, "start", "ticks")), data.get((way, s, "end", "ticks"))
            r0, r1 = data.get((way, s, "start", "rt")), data.get((way, s, "end", "rt"))
            try:
                n = int(t1) - int(t0)
                ms = (float(r1) - float(r0)) / n * 1000.0
            except (TypeError, ValueError, ZeroDivisionError):
                print(f"{way} {s}: no usable numbers (ticks {t0} -> {t1}, rt {r0} -> {r1})")
                continue
            if n <= 0 or ms <= 0:
                print(f"{way} {s}: no usable numbers ({n} frames, {ms:.3f} ms)")
                continue
            frames[way].append(ms)
            print(f"{way} {s}: {n} frames in {float(r1) - float(r0):.3f} s, {ms:.3f} ms a frame ({1000.0 / ms:.1f} fps)")
            p = data.get((way, s, "end", "prof"))
            out = p.get("out") if isinstance(p, dict) else None
            if isinstance(out, dict):
                profs[way].append(out)
                print(f"    the map movie's own times at the end: {out}")
    if not frames["on"] or not frames["off"]:
        print("NO DATA: lines-cost did not record both ways")
        return EXIT["NO DATA"]
    on, off = statistics.median(frames["on"]), statistics.median(frames["off"])
    extra = on - off
    print(f"median on {on:.3f} ms, off {off:.3f} ms: the lines cost {extra:+.3f} ms a frame")
    for key in sorted({k for d in profs["on"] + profs["off"] for k in d}):
        try:
            a = statistics.median(float(d[key]) for d in profs["on"] if key in d)
            b = statistics.median(float(d[key]) for d in profs["off"] if key in d)
            print(f"movie {key}: on {a:.4f}, off {b:.4f}, difference {a - b:+.4f}")
        except (TypeError, ValueError, statistics.StatisticsError):
            pass
    if extra > FAIL_MS:
        verdict = "FAIL"
        print(f"FAIL: the lines cost more than {FAIL_MS} ms a frame")
    elif extra > WARN_MS:
        verdict = "WARN"
        print(f"WARN: the lines cost more than {WARN_MS} ms a frame")
    elif capped(on) is not None and capped(on) == capped(off):
        verdict = "INCONCLUSIVE"
        print(f"INCONCLUSIVE: both ways ran at about {capped(on):g} fps, a cap (vsync or a frame limiter) that can hide a"
              " cost under the bars; turn the cap off and run lines-cost again")
    else:
        verdict = "PASS"
        print(f"PASS: under {WARN_MS} ms a frame")
    return EXIT[verdict]


if __name__ == "__main__":
    sys.exit(main())
