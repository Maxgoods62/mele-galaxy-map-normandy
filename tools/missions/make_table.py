"""Checks the mission-line data in src/missions and writes the table class the mission lines read in game.

    python3 -I tools/missions/make_table.py --out <file.uc>   check the data, then write the class (build.sh does this)
    python3 -I tools/missions/make_table.py --check           check the data only
    python3 -I tools/missions/make_table.py --mutations       break a copy of the data in each way the checks know, in
                                                              memory, and prove each one fails, naming the line

Reads places.tsv (by hand) and quests.tsv, goals.tsv and worlds.tsv (made by tools/missions/goals.py). Writes
GalaxyMapNormandyMissionTable.uc: an abstract class whose defaults hold two arrays, never committed (build/ only):

  Places, one per lit place, ordered as the lines show: main missions first, then quest id, then world.
    Quest      journal quest id
    Tasks      bit t set = the place waits while the quest's latest task (History's last entry) is t; bits 0-30
    World      ccsspp (planet), ccss00 (system) or cc0000 (cluster)
    UntilBool  plot bool that takes the place off once true (0 = none)
    Gate, GateParam, Gate2, Gate2Param
               the map's own conditional tests for the world: CheckConditional(Gate, GateParam) must pass
               (0 = none). Only conditional-kind Visible tests of the planet, system and cluster rows and the planet's
               UsablePlanet (landing) test, never F974 (always) or F975 (never); bool-kind tests are left out
    GoalFirst, GoalCount
               the quest's goals in Goals, in journal order; every place of a quest shares them
    bMission   the journal's Missions tab (else Assignments)
  Goals
    Cond       conditional whose CheckConditional(Cond, 0) makes the goal current (0 = none)
    Bool       plot bool whose GetBool makes the goal current (0 = none)
    Title      the goal's title strref; the line shows its text
  The current goal is the last of the quest's goals whose Cond or Bool is true, else the first. A field left out of a
  literal is 0 (FALSE).

The build fails, naming the file and line, when: a line has the wrong columns or a value that is not a number; a quest
is missing from quests.tsv or goals.tsv; a task is 31 or more, is not one of the quest's tasks, or is a Complete task;
a world is not in worlds.tsv or does not have the shape of a code; a world has more than two gates; a quest has two
lines for the same world and until bool; a goal after the first has no test; a goal has both a conditional and a bool;
a test is id 0 (the table reads 0 as none); a goal has no INT title.
"""
import os
import pathlib
import re
import sys

REPO = pathlib.Path(__file__).resolve().parents[2]
SRC = REPO / "src" / "missions"
FILES = ("places.tsv", "quests.tsv", "goals.tsv", "worlds.tsv")
COLUMNS = {"places.tsv": 5, "quests.tsv": 6, "goals.tsv": 6, "worlds.tsv": 8}
NEVER_ALWAYS = (974, 975)
MAX_GATES = 2
CLASS = "GalaxyMapNormandyMissionTable"


class DataError(Exception):
    pass


def rows(texts, name, errors):
    """(line number, columns) of each data line of a file; a line with the wrong column count is an error."""
    out = []
    for n, line in enumerate(texts[name].splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        cols = line.split("\t")
        if len(cols) != COLUMNS[name]:
            errors.append(f"{name} line {n}: {len(cols)} columns, needs {COLUMNS[name]} (tab separated)")
            continue
        out.append((n, cols))
    return out


def num(text, where, errors, what):
    try:
        return int(text)
    except ValueError:
        errors.append(f"{where}: {what} '{text}' is not a whole number")
        return None


def ints(text, where, errors, what):
    if text.strip() == "-":
        return []
    found = [num(t, where, errors, what) for t in text.split(",")]
    return None if None in found else found


def parse_test(text, where, errors):
    """'kind:function:parameter' -> (kind, function, parameter), or None for '-'."""
    if text == "-":
        return None
    m = re.fullmatch(r"(-?\d+):(-?\d+):(-?\d+)", text)
    if not m:
        errors.append(f"{where}: test '{text}' is not kind:function:parameter")
        return None
    return tuple(int(x) for x in m.groups())


def world_kind(code):
    if not 10000 <= code <= 999999:
        return None
    if code % 10000 == 0:
        return "cluster"
    return "system" if code % 100 == 0 else "planet"


def load(texts):
    """Checks every file and returns (places, goals) for the class, or raises DataError with every problem found."""
    errors = []
    quests = {}
    for n, c in rows(texts, "quests.tsv", errors):
        where = f"quests.tsv line {n}"
        qid, mission, count = (num(c[i], where, errors, w) for i, w in ((0, "quest"), (1, "mission"), (2, "tasks")))
        complete = ints(c[3], where, errors, "complete task")
        if None in (qid, mission, count) or complete is None:
            continue
        if qid in quests:
            errors.append(f"{where}: quest {qid} is listed twice")
        quests[qid] = {"mission": mission == 1, "count": count, "complete": set(complete), "line": n}

    goals = {}
    for n, c in rows(texts, "goals.tsv", errors):
        where = f"goals.tsv line {n}"
        qid, order, cond, boolid, title = (num(c[i], where, errors, w)
                                           for i, w in enumerate(("quest", "order", "cond", "bool", "title")))
        if None in (qid, order, cond, boolid, title):
            continue
        where = f"{where} (quest {qid}, goal {order})"
        if cond >= 0 and boolid >= 0:
            errors.append(f"{where}: has both a conditional ({cond}) and a bool ({boolid})")
        if cond == 0 or boolid == 0:
            errors.append(f"{where}: a test with id 0 reads as no test in the table")
        if title <= 0 or not c[5].strip():
            errors.append(f"{where}: no INT title (strref {title}, text '{c[5]}')")
        goals.setdefault(qid, []).append({"order": order, "cond": max(cond, 0), "bool": max(boolid, 0),
                                          "title": title, "where": where})

    worlds = {}
    for n, c in rows(texts, "worlds.tsv", errors):
        where = f"worlds.tsv line {n}"
        code, row, parent = (num(c[i], where, errors, w) for i, w in ((0, "world"), (2, "row"), (3, "parent")))
        vis, land = parse_test(c[4], where, errors), parse_test(c[5], where, errors)
        if None in (code, row, parent):
            continue
        if world_kind(code) != c[1]:
            errors.append(f"{where}: world {code:06d} does not have the shape of a {c[1]} code")
        worlds[code] = {"parent": parent, "tests": [t for t in (vis, land) if t], "where": where}

    used_quests = set()
    places = []
    seen = {}
    for n, c in rows(texts, "places.tsv", errors):
        where = f"places.tsv line {n}"
        qid, world, until = (num(c[i], where, errors, w) for i, w in ((0, "quest"), (2, "world"), (3, "until")))
        tasks = ints(c[1], where, errors, "task")
        if None in (qid, world, until) or tasks is None:
            continue
        where = f"{where} (quest {qid}, world {world:06d})"
        q = quests.get(qid)
        if q is None:
            errors.append(f"{where}: quest {qid} is not in quests.tsv (run tools/missions/goals.py)")
        if qid not in goals:
            errors.append(f"{where}: quest {qid} is not in goals.tsv (run tools/missions/goals.py)")
        if not tasks:
            errors.append(f"{where}: no task")
        if len(set(tasks)) != len(tasks):
            errors.append(f"{where}: a task is listed twice")
        mask = 0
        for t in tasks:
            if not 0 <= t <= 30:
                errors.append(f"{where}: task {t} does not fit the table's task bits (0-30)")
                continue
            if q is not None and t >= q["count"]:
                errors.append(f"{where}: quest {qid} has no task {t} (its tasks are 0 to {q['count'] - 1})")
            if q is not None and t in q["complete"]:
                errors.append(f"{where}: task {t} is a Complete task of quest {qid}, never an open one")
            mask |= 1 << t
        if until < 0:
            errors.append(f"{where}: until bool {until} (0 = none)")
        if world_kind(world) is None:
            errors.append(f"{where}: world {world} is not a ccsspp, ccss00 or cc0000 code")
        if world not in worlds:
            errors.append(f"{where}: world {world:06d} is not in worlds.tsv (run tools/missions/goals.py)")
        key = (qid, world, until)
        if key in seen:
            errors.append(f"{where}: same quest, world and until bool as line {seen[key]}: merge their tasks")
        seen[key] = n
        gates, chain, code = [], [], world
        while code in worlds and code not in chain:
            chain.append(code)
            for kind, function, param in worlds[code]["tests"]:
                if kind == 1 and function > 0 and function not in NEVER_ALWAYS and (function, param) not in gates:
                    gates.append((function, param))
            code = worlds[code]["parent"]
        if code and code != world and code not in chain:
            errors.append(f"{where}: world {code:06d}, a parent of {world:06d}, is not in worlds.tsv")
        if len(gates) > MAX_GATES:
            errors.append(f"{where}: {len(gates)} gates (" + ", ".join(f"F{f}" for f, _ in gates)
                          + f"); the table holds {MAX_GATES}")
        gates = (gates + [(0, 0)] * MAX_GATES)[:MAX_GATES]
        used_quests.add(qid)
        places.append({"Quest": qid, "Tasks": mask, "World": world, "UntilBool": until,
                       "Gate": gates[0][0], "GateParam": gates[0][1], "Gate2": gates[1][0], "Gate2Param": gates[1][1],
                       "bMission": bool(q and q["mission"])})

    for qid in sorted(used_quests & set(goals)):
        gs = sorted(goals[qid], key=lambda g: g["order"])
        if [g["order"] for g in gs] != list(range(len(gs))):
            errors.append(f"{gs[0]['where']}: quest {qid}'s goals are not numbered 0 to {len(gs) - 1}, each once")
        for g in gs[1:]:
            if not g["cond"] and not g["bool"]:
                errors.append(f"{g['where']}: a goal after the first has no test, so it could never be the current one")
        goals[qid] = gs
    if errors:
        raise DataError("\n".join(errors))

    places.sort(key=lambda p: (not p["bMission"], p["Quest"], p["World"], p["UntilBool"]))
    table_goals, first = [], {}
    for p in places:
        if p["Quest"] not in first:
            first[p["Quest"]] = len(table_goals)
            table_goals += [{"Cond": g["cond"], "Bool": g["bool"], "Title": g["title"]} for g in goals[p["Quest"]]]
        p["GoalFirst"], p["GoalCount"] = first[p["Quest"]], len(goals[p["Quest"]])
    return places, table_goals


PLACE_FIELDS = ("Quest", "Tasks", "World", "UntilBool", "Gate", "GateParam", "Gate2", "Gate2Param", "GoalFirst",
                "GoalCount", "bMission")
GOAL_FIELDS = ("Cond", "Bool", "Title")


def literal(item, fields):
    parts = []
    for f in fields:
        v = item[f]
        if v:
            parts.append(f"{f} = {'TRUE' if v is True else v}")
    return "{" + ", ".join(parts) + "}"


def render(places, goals):
    out = [f"Class {CLASS} extends Object", "    abstract;", "",
           "// Generated by tools/missions/make_table.py from src/missions/places.tsv, quests.tsv, goals.tsv and",
           "// worlds.tsv. Do not edit. The fields are described at the top of make_table.py; a field left out of a",
           "// literal is 0 (FALSE). Places are in display order: main missions first, then quest id, then world.", "",
           "struct MissionPlace", "{"]
    out += [f"    var {'bool' if f.startswith('b') else 'int'} {f};" for f in PLACE_FIELDS]
    out += ["};", "", "struct MissionGoal", "{"]
    out += [f"    var int {f};" for f in GOAL_FIELDS]
    out += ["};", "", "var array<MissionPlace> Places;", "var array<MissionGoal> Goals;", "", "defaultproperties", "{"]
    out.append("    Places = (" + ",\n        ".join(literal(p, PLACE_FIELDS) for p in places) + ")")
    out.append("    Goals = (" + ",\n        ".join(literal(g, GOAL_FIELDS) for g in goals) + ")")
    out.append("}")
    return "\n".join(out) + "\n"


def read_texts():
    texts = {}
    for name in FILES:
        path = SRC / name
        if not path.is_file():
            sys.exit(f"make_table.py: no {path} (quests.tsv, goals.tsv and worlds.tsv come from "
                     "tools/missions/goals.py)")
        texts[name] = path.read_text(encoding="utf-8")
    return texts


def summary(places, goals):
    gated = [p for p in places if p["Gate"]]
    return (f"{len(places)} places ({sum(p['bMission'] for p in places)} main missions), "
            f"{len({p['Quest'] for p in places})} quests, {len(goals)} goals, {len(gated)} places with a gate "
            f"({sum(1 for p in gated if p['Gate2'])} with two), "
            f"highest task bit {max(p['Tasks'] for p in places).bit_length() - 1}")


# Each mutation breaks one line of a copy of the data; the checks must fail and name that line.
def _edit(texts, name, pick, change):
    """Applies change(columns) to the first data line of a file where pick(columns) holds (a change that returns None
    deletes the line); returns the line's number."""
    lines = texts[name].splitlines()
    for i, line in enumerate(lines):
        if line and not line.startswith("#"):
            cols = line.split("\t")
            if pick(cols):
                new = change(cols)
                if new is None:
                    del lines[i]
                else:
                    lines[i] = "\t".join(new)
                texts[name] = "\n".join(lines) + "\n"
                return i + 1
    raise RuntimeError(f"no line in {name} to break")


def _set(cols, *changes):
    cols = list(cols)
    for i, value in zip(changes[::2], changes[1::2]):
        cols[i] = value
    return cols


def _line_of(texts, name, key):
    """The number of the first data line of a file whose first column is key."""
    for n, line in enumerate(texts[name].splitlines(), 1):
        if not line.startswith("#") and line.split("\t")[0] == key:
            return n
    raise RuntimeError(f"{key} not in {name}")


def mutations(texts):
    """[(what, file, breaker)]: a breaker breaks texts in place and returns the line of that file the checks must name."""
    quests = {c[0]: c for _, c in rows(texts, "quests.tsv", [])}
    worlds = {c[0]: c for _, c in rows(texts, "worlds.tsv", [])}
    places = [c for _, c in rows(texts, "places.tsv", [])]
    first = places[0][0]
    every = lambda c: True

    def complete_task(t):
        has = lambda c: quests.get(c[0], ["-"] * 4)[3] != "-"
        return _edit(t, "places.tsv", has, lambda c: _set(c, 1, c[1] + "," + quests[c[0]][3].split(",")[0]))

    def drop_quest(file):
        def breaker(t):
            while True:
                try:
                    _edit(t, file, lambda c: c[0] == first, lambda c: None)
                except RuntimeError:
                    return _line_of(t, "places.tsv", first)
        return breaker

    def duplicate_place(t):
        lines = t["places.tsv"].splitlines()
        n = _line_of(t, "places.tsv", first)
        lines.insert(n, lines[n - 1])
        t["places.tsv"] = "\n".join(lines) + "\n"
        return n + 1

    def three_gates(t):
        # A place with two gates gets a third: its cluster's Visible test becomes a conditional of its own.
        def gates(world):
            found, code = set(), world
            while code in worlds:
                for test in worlds[code][4:6]:
                    kind, function = (test.split(":") + ["", ""])[:2]
                    if kind == "1" and function not in ("974", "975"):
                        found.add(function)
                code = worlds[code][3]
            return found
        place = next(c for c in places if len(gates(f"{int(c[2]):06d}")) == 2)
        cluster = f"{int(place[2]) // 10000 * 10000:06d}"
        _edit(t, "worlds.tsv", lambda c: c[0] == cluster, lambda c: _set(c, 4, "1:1999:1"))
        return _edit(t, "places.tsv", lambda c: c == place, lambda c: c)

    return [
        ("a Complete task", "places.tsv", complete_task),
        ("task 31", "places.tsv", lambda t: _edit(t, "places.tsv", every, lambda c: _set(c, 1, "31"))),
        ("a task the quest does not have", "places.tsv",
         lambda t: _edit(t, "places.tsv", every, lambda c: _set(c, 1, quests[c[0]][2]))),
        ("an unknown world", "places.tsv", lambda t: _edit(t, "places.tsv", every, lambda c: _set(c, 2, "990101"))),
        ("a world that is not a code", "places.tsv", lambda t: _edit(t, "places.tsv", every, lambda c: _set(c, 2, "5"))),
        ("a quest missing from goals.tsv", "places.tsv", drop_quest("goals.tsv")),
        ("a quest missing from quests.tsv", "places.tsv", drop_quest("quests.tsv")),
        ("a later goal with no test", "goals.tsv",
         lambda t: _edit(t, "goals.tsv", lambda c: c[1] == "1", lambda c: _set(c, 2, "-1", 3, "-1"))),
        ("a goal with both a conditional and a bool", "goals.tsv",
         lambda t: _edit(t, "goals.tsv", lambda c: c[1] == "0", lambda c: _set(c, 2, "1241", 3, "4327"))),
        ("a test with id 0", "goals.tsv",
         lambda t: _edit(t, "goals.tsv", lambda c: c[1] == "1" and c[3] != "-1", lambda c: _set(c, 3, "0"))),
        ("an empty INT title", "goals.tsv", lambda t: _edit(t, "goals.tsv", every, lambda c: _set(c, 5, ""))),
        ("three gates", "places.tsv", three_gates),
        ("the same quest and world twice", "places.tsv", duplicate_place),
        ("a wrong column count", "places.tsv", lambda t: _edit(t, "places.tsv", every, lambda c: c[:4])),
    ]


def run_mutations(texts):
    try:
        load(dict(texts))
    except DataError as e:
        sys.exit("make_table.py: the data itself has problems, fix them first:\n  " + str(e).replace("\n", "\n  "))
    failed = 0
    for what, name, breaker in mutations(texts):
        broken = dict(texts)
        line = breaker(broken)
        try:
            load(broken)
            print(f"FAIL  {what}: the checks passed")
            failed += 1
            continue
        except DataError as e:
            message = str(e)
        if f"{name} line {line}" in message:
            print(f"ok    {what}: {message.splitlines()[0]}")
        else:
            print(f"FAIL  {what}: no error names {name} line {line}:\n      " + message.replace("\n", "\n      "))
            failed += 1
    return failed


def main():
    args = sys.argv[1:]
    out = None
    if args[:1] == ["--out"] and len(args) == 2:
        out = pathlib.Path(args[1])
    elif args not in (["--check"], ["--mutations"]):
        sys.exit("make_table.py: use --out <file.uc>, --check or --mutations (see the top of make_table.py)")
    texts = read_texts()
    if args == ["--mutations"]:
        failed = run_mutations(texts)
        print(f"make_table.py: {len(mutations(texts)) - failed} of {len(mutations(texts))} broken copies refused")
        sys.exit(1 if failed else 0)
    try:
        places, goals = load(texts)
    except DataError as e:
        sys.exit("make_table.py: the mission data has problems:\n  " + str(e).replace("\n", "\n  "))
    print("make_table.py: " + summary(places, goals))
    if out is None:
        return
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(f".{out.name}.tmp")
    try:
        tmp.write_text(render(places, goals), encoding="ascii", newline="\n")
        os.replace(tmp, out)
    finally:
        tmp.unlink(missing_ok=True)
    print(f"make_table.py: wrote {out}")


if __name__ == "__main__":
    main()
