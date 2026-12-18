"""Reads the game's journal and galaxy-map data for the places in src/missions/places.tsv, and writes the three files
tools/missions/make_table.py builds the mission-line table from:

    src/missions/quests.tsv   each placed quest: its journal tab, its number of tasks, its Complete tasks
    src/missions/goals.tsv    each placed quest's goals in journal order: the test that makes a goal current, its title
    src/missions/worlds.tsv   each placed world, its system and its cluster: the map's own Visible and landing tests

    python3 -I tools/missions/goals.py           write the three files
    python3 -I tools/missions/goals.py --check   write nothing; exit 1 and name each file that is not up to date

Run it after an edit of places.tsv, and after a new LE1 Community Patch or Pinnacle Station version. Its files are
committed: the build reads only them, never the game's quest maps (script cannot read those either: BioQuestMap is
native). Each file is written beside its target, then moved over it, and only once every file is made.

Sources, in the order the game merges them (a later source's quest, or table row, replaces an earlier one with the
same id). Other mods (Spectre Expansion Mod, Galaxy Map Trackers, ours) are left out on purpose.
  Quest maps: BIOC_Materials.pcc PlotManagerAuto.QuestMap and PlotManagerAutoDLC_UNC.pcc QuestMap from ME3Tweaks Mod
    Manager's LE1 game backup, then the PlotManagerQuestMapN maps in the AutoLoad.ini of the installed DLC_MOD_LE1CP
    and DLC_MOD_Vegas (Pinnacle Station). Text: INT, from the installed game's talk files.
  Galaxy-map tables (GalaxyMap_Cluster, _System, _Planet): the backup's Engine.pcc, then the rows the .m3da merges of
    DLC_MOD_LE1CP and DLC_MOD_Vegas add to Engine.pcc, then the backup's BIOG_2DA_UNC_GalaxyMap_X.pcc parts.

Settings: build.env as build.sh reads it (MELE_LE_DIR, MELE_DOTNET, MELE_TOOLKIT, MELE_TOOL_CACHE; a variable you
export wins), plus MELE_VANILLA_ME1, the backup's Game\\ME1 folder as a Windows path (default: the
LE1VanillaBackupLocation that ME3Tweaks Mod Manager keeps in the registry). lectool and mele-mcp are the toolkit's,
built by its build-lib.sh into the tool cache build.sh uses.
"""
import json
import os
import pathlib
import re
import subprocess
import sys

REPO = pathlib.Path(__file__).resolve().parents[2]
MISSIONS = REPO / "src" / "missions"
PLACES = MISSIONS / "places.tsv"
OUTPUTS = ("quests.tsv", "goals.tsv", "worlds.tsv")
DLCS = (("LE1CP", "DLC_MOD_LE1CP"), ("Pinnacle", "DLC_MOD_Vegas"))
TABLES = ("Cluster", "System", "Planet")
NEVER_ALWAYS = (974, 975)

# Reads build.env as build.sh does, builds (or finds) the toolkit's tools, and prints the settings, NUL-separated.
SETTINGS_SH = r'''
set -euo pipefail
HERE="$1"
declare -A EXPORTED=()
for v in MELE_LE_DIR MELE_DOTNET MELE_TOOLKIT MELE_TOOL_CACHE MELE_VANILLA_ME1; do
    if [[ -v "$v" ]]; then EXPORTED[$v]="${!v}"; fi
done
if [[ -f "$HERE/build.env" ]]; then . "$HERE/build.env"; fi
for v in "${!EXPORTED[@]}"; do printf -v "$v" '%s' "${EXPORTED[$v]}"; done
TOOLKIT="${MELE_TOOLKIT:-$HERE/../../mele-maxgoods-toolkit}"
DOTNET="${MELE_DOTNET:-dotnet.exe}"
: "${MELE_LE_DIR:?set MELE_LE_DIR to the Legendary Edition folder, as a Windows path (build.env)}"
[[ -z "${MELE_TOOL_CACHE:-}" ]] || export MELE_TOOL_CACHE
. "$TOOLKIT/tools/build-lib.sh"
mele_tools_init "$TOOLKIT" >&2
printf '%s\0' "$MELE_LE_DIR" "$DOTNET" "$TOOLKIT" "$MELE_LECTOOL_EXE" "$MELE_MCP_DLL" "${MELE_VANILLA_ME1:-}"
'''


def die(msg):
    sys.exit(f"goals.py: {msg}")


def wsl(win_path):
    return subprocess.run(["wslpath", "-u", win_path], check=True, capture_output=True, text=True).stdout.strip()


class Game:
    """The settings, the tools and the game folders goals.py reads."""

    def __init__(self):
        out = subprocess.run(["bash", "-c", SETTINGS_SH, "bash", str(REPO)], stdout=subprocess.PIPE)
        if out.returncode != 0:
            die("could not read build.env or build the toolkit's tools (see above)")
        le_dir, self.dotnet, toolkit, self.lectool, self.mcp_dll, vanilla = out.stdout.decode().split("\0")[:6]
        self.toolkit = pathlib.Path(toolkit)
        self.cooked = le_dir.rstrip("\\") + "\\Game\\ME1\\BioGame\\CookedPCConsole"
        self.dlc = le_dir.rstrip("\\") + "\\Game\\ME1\\BioGame\\DLC"
        self.le_dir = le_dir
        if not vanilla:
            vanilla = self.registry_backup()
        self.vanilla = vanilla.rstrip("\\") + "\\BioGame\\CookedPCConsole"
        for name in ("Engine.pcc", "BIOC_Materials.pcc", "PlotManagerAutoDLC_UNC.pcc", "BIOG_2DA_UNC_GalaxyMap_X.pcc"):
            if not os.path.isfile(wsl(self.vanilla + "\\" + name)):
                die(f"no {name} in the LE1 backup at {self.vanilla} (set MELE_VANILLA_ME1 to the backup's Game\\ME1)")

    @staticmethod
    def registry_backup():
        try:
            out = subprocess.run(["reg.exe", "query", r"HKCU\Software\ME3Tweaks", "/v", "LE1VanillaBackupLocation"],
                                 capture_output=True, text=True, cwd="/mnt/c").stdout
        except OSError:
            out = ""
        m = re.search(r"LE1VanillaBackupLocation\s+REG_SZ\s+(.+)", out)
        if not m:
            die("no LE1 game backup: make one in ME3Tweaks Mod Manager, or set MELE_VANILLA_ME1 to its Game\\ME1 folder")
        return m.group(1).strip()

    def run_lectool(self, *args):
        out = subprocess.run([self.lectool, *args], capture_output=True, cwd=os.path.dirname(self.lectool))
        text = out.stdout.decode("utf-8", "replace").replace("\r", "")
        if out.returncode != 0:
            die(f"lectool {' '.join(args)} failed: {text.strip()[-500:]} {out.stderr.decode('utf-8', 'replace')[-500:]}")
        return text

    def exports(self, pcc):
        """{full path: (uIndex, class)} of a package's exports (lectool pkglist)."""
        found = {}
        for line in self.run_lectool("pkglist", pcc).splitlines():
            cols = line.split("\t")
            if len(cols) >= 3 and cols[0].isdigit():
                found[cols[2]] = (int(cols[0]), cols[1])
        return found

    def table(self, pcc, uindex):
        """A Bio2DA as {row id: {column: text}} (lectool 2da)."""
        lines = self.run_lectool("2da", pcc, str(uindex)).splitlines()
        head = lines[0].split("\t")
        rows = {}
        for line in lines[1:]:
            cols = line.split("\t")
            if len(cols) == len(head):
                rows[int(cols[0])] = dict(zip(head[1:], cols[1:]))
        return rows

    def quest_map(self, pcc, export, quest_ids):
        env = {k: v for k, v in os.environ.items() if k != "MELE_MCP_SOCK"}
        env.update(MELE_DOTNET=self.dotnet, MELE_DLL=self.mcp_dll, MELE_LE_DIR=self.le_dir)
        args = {"game": "LE1", "package": pcc, "export": export, "questIds": sorted(quest_ids), "language": "INT",
                "limit": 10000}
        out = subprocess.run(["python3", "-I", str(self.toolkit / "tools/mele-mcp/scripts/mcp_call.py"), "quest_map_get",
                              json.dumps(args)], capture_output=True, text=True, env=env)
        if out.returncode != 0:
            die(f"quest_map_get {pcc} {export} failed: {(out.stdout + out.stderr).strip()[-800:]}")
        return json.loads(out.stdout)

    def dlc_version(self, folder):
        try:
            return open(wsl(f"{self.dlc}\\{folder}\\_metacmm.txt"), encoding="utf-8-sig").read().splitlines()[1].strip()
        except (OSError, IndexError):
            return "unknown"


def read_places():
    quests, worlds = set(), set()
    for n, line in enumerate(PLACES.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        cols = line.split("\t")
        try:
            quests.add(int(cols[0]))
            worlds.add(int(cols[2]))
        except (IndexError, ValueError):
            die(f"places.tsv line {n}: needs quest, tasks, world, until and note, tab separated (make_table.py says more)")
    return quests, worlds


def loose_json(text):
    """M3's .m3da files are JSON that may hold trailing commas."""
    return json.loads(re.sub(r",(\s*[\]}])", r"\1", text))


def autoload_quest_maps(game, folder):
    ini = wsl(f"{game.dlc}\\{folder}\\AutoLoad.ini")
    if not os.path.isfile(ini):
        die(f"no {folder} installed in {game.dlc}: goals.py reads its quest map and galaxy-map rows")
    maps = []
    for line in open(ini, encoding="utf-8-sig", errors="replace"):
        m = re.match(r"\s*PlotManagerQuestMap(\d+)\s*=\s*([^.\s]+)\.(\S+)", line)
        if m:
            maps.append((int(m.group(1)), m.group(2), m.group(3)))
    return [(f"{game.dlc}\\{folder}\\CookedPCConsole\\{pkg}.pcc", export) for _, pkg, export in sorted(maps)]


def merged_quests(game, wanted):
    """{quest id: (quest, [sources])} for the wanted quests, later maps replacing earlier ones."""
    sources = [("vanilla", game.vanilla + "\\BIOC_Materials.pcc", "PlotManagerAuto.QuestMap"),
               ("DLC_UNC", game.vanilla + "\\PlotManagerAutoDLC_UNC.pcc", "QuestMap")]
    for name, folder in DLCS:
        sources += [(name, pcc, export) for pcc, export in autoload_quest_maps(game, folder)]
    found = {}
    for name, pcc, export in sources:
        for q in game.quest_map(pcc, export, wanted).get("quests", []):
            if q["id"] in wanted:
                found[q["id"]] = (q, found.get(q["id"], (None, []))[1] + [name])
    return found


def merged_tables(game):
    """{'Cluster'|'System'|'Planet': {row id: (row, source)}}, merged in the game's order."""
    merged = {t: {} for t in TABLES}

    def apply(source, pcc, exports, pattern):
        for path, (uindex, cls) in sorted(exports.items(), key=lambda e: e[1][0]):
            m = re.fullmatch(pattern, path)
            if m and cls.startswith("Bio2DA"):
                for row, cells in game.table(pcc, uindex).items():
                    merged[m.group(1)][row] = (cells, source)

    engine = game.vanilla + "\\Engine.pcc"
    apply("vanilla", engine, game.exports(engine), r"BIOG_2DA_GalaxyMap_X\.GalaxyMap_(Cluster|System|Planet)")
    for name, folder in DLCS:
        cooked = wsl(f"{game.dlc}\\{folder}\\CookedPCConsole")
        for m3da in sorted(pathlib.Path(cooked).glob("*.m3da")):
            for entry in loose_json(m3da.read_text(encoding="utf-8-sig")):
                if entry.get("packagefile", "").lower() != "engine.pcc":
                    continue
                tables = [t for t in entry.get("mergetables", [])
                          if re.fullmatch(r"GalaxyMap_(Cluster|System|Planet)_part_\d+", t.split(".")[-1])]
                if not tables:
                    continue
                pcc = f"{game.dlc}\\{folder}\\CookedPCConsole\\{entry['mergepackagefile']}"
                exports = game.exports(pcc)
                for table in tables:
                    short = table.split(".")[-1]
                    hits = {p: e for p, e in exports.items() if p == table or p.endswith("." + short)}
                    if not hits:
                        die(f"{m3da.name} merges {table}, which {entry['mergepackagefile']} does not hold")
                    apply(f"{name} {m3da.name}", pcc, hits, r"(?:.*\.)?GalaxyMap_(Cluster|System|Planet)_part_\d+")
    unc = game.vanilla + "\\BIOG_2DA_UNC_GalaxyMap_X.pcc"
    apply("DLC_UNC", unc, game.exports(unc), r"(?:.*\.)?GalaxyMap_(Cluster|System|Planet)_part_\d+")
    return merged


def test(cells, prefix):
    """A table's test as 'kind:function:parameter' (kind 1 = a conditional, 0 = a bool)."""
    try:
        return ":".join(str(int(cells[prefix + k])) for k in ("Conditional", "Function", "Parameter"))
    except (KeyError, ValueError):
        return "-"


def world_index(merged):
    """{world code: (kind, row, parent code, visible test, landing test, source, name)} from the merged tables."""
    worlds, dups = {}, []
    cluster_of = {}
    for row, (c, src) in merged["Cluster"].items():
        m = re.fullmatch(r"Cluster(\d+)", c.get("Label", ""))
        if m:
            code = int(m.group(1)) * 10000
            cluster_of[row] = code
            worlds[code] = ("cluster", row, 0, test(c, "Visible"), "-", src, c.get("NameText", ""))
    system_of = {}
    for row, (s, src) in merged["System"].items():
        m = re.fullmatch(r"System(\d+)", s.get("Label", ""))
        parent = cluster_of.get(int(s.get("Cluster") or -1))
        if m and parent is not None:
            code = parent + int(m.group(1)) * 100
            system_of[row] = code
            if code in worlds:
                dups.append(code)
            worlds[code] = ("system", row, parent, test(s, "Visible"), "-", src, s.get("NameText", ""))
    for row, (p, src) in merged["Planet"].items():
        try:
            code = int(p.get("ActiveWorld", ""))
        except ValueError:
            continue
        parent = system_of.get(int(p.get("System") or -1))
        if code <= 0 or code % 100 == 0 or parent is None:
            continue
        if code in worlds:
            dups.append(code)
        worlds[code] = ("planet", row, parent, test(p, "Visible"), test(p, "UsablePlanet"), src, p.get("NameText", ""))
    return worlds, set(dups)


def clean(text):
    return re.sub(r"\s+", " ", text or "").strip()


def render(game, quests, worlds_found, placed_worlds, dups):
    versions = ", ".join(f"{folder} {game.dlc_version(folder)}" for _, folder in DLCS)
    made = (f"# Made by tools/missions/goals.py from the LE1 game backup and the installed {versions}.\n"
            "# Do not edit: change places.tsv, then run goals.py.\n")
    q_lines = [made, "# The quests places.tsv names. mission: 1 = the journal's Missions tab, 0 = Assignments. tasks: "
               "how many the quest has.\n# complete: its Complete tasks, never a place's task. title: goal 0's INT "
               "title (a comment).\n", "# quest\tmission\ttasks\tcomplete\tsource\ttitle\n"]
    g_lines = [made, "# Each placed quest's goals in journal order. The current goal is the last whose conditional "
               "(cond) or bool is true,\n# else goal 0 (as the journal and Quest Tracker pick it); -1 = no test. "
               "title: the goal's title strref; text: its INT text.\n", "# quest\torder\tcond\tbool\ttitle\ttext\n"]
    for qid in sorted(quests):
        q, srcs = quests[qid]
        complete = [t["index"] for t in q["tasks"] if t.get("questComplete")]
        first = clean(q["goals"][0].get("nameText")) if q["goals"] else ""
        q_lines.append(f"{qid}\t{1 if q.get('isMission') else 0}\t{len(q['tasks'])}\t"
                       f"{','.join(map(str, complete)) or '-'}\t{'+'.join(srcs)}\t{first}\n")
        for g in sorted(q["goals"], key=lambda g: g["index"]):
            g_lines.append(f"{qid}\t{g['index']}\t{g['conditional']}\t{g['state']}\t{g['name']}\t"
                           f"{clean(g.get('nameText'))}\n")
    w_lines = [made, "# Each world places.tsv names, with its system and cluster. visible and landing: the map's own "
               "tests, kind:function:parameter\n# (kind 1 = conditional F<function>, 0 = a bool; 974 = always, 975 = "
               "never); landing is UsablePlanet, planets only.\n# row: the GalaxyMap_<kind> row. name: the table's "
               "label (a comment).\n", "# world\tkind\trow\tparent\tvisible\tlanding\tsource\tname\n"]
    chain = set()
    for code in placed_worlds:
        while code and code in worlds_found:
            chain.add(code)
            code = worlds_found[code][2]
    for code in sorted(chain):
        kind, row, parent, vis, land, src, name = worlds_found[code]
        w_lines.append(f"{code:06d}\t{kind}\t{row}\t{parent:06d}\t{vis}\t{land}\t{src}\t{clean(name)}\n")
    bad = sorted(dups & chain)
    if bad:
        die("more than one table row for world(s) " + ", ".join(f"{c:06d}" for c in bad) + ": pick one by hand")
    files = {"quests.tsv": "".join(q_lines), "goals.tsv": "".join(g_lines), "worlds.tsv": "".join(w_lines)}
    return files, len(chain)


def main():
    check = "--check" in sys.argv[1:]
    unknown = [a for a in sys.argv[1:] if a != "--check"]
    if unknown:
        die(f"unknown argument {unknown[0]} (see the top of {pathlib.Path(__file__).name})")
    wanted_quests, placed_worlds = read_places()
    game = Game()
    quests = merged_quests(game, wanted_quests)
    missing = sorted(wanted_quests - set(quests))
    if missing:
        die("places.tsv names quests no quest map holds: " + ", ".join(map(str, missing)))
    worlds_found, dups = world_index(merged_tables(game))
    unknown_worlds = sorted(placed_worlds - set(worlds_found))
    if unknown_worlds:
        die("places.tsv names worlds no galaxy-map table holds: " + ", ".join(f"{c:06d}" for c in unknown_worlds))
    files, world_count = render(game, quests, worlds_found, placed_worlds, dups)
    stale = [n for n in OUTPUTS if not (MISSIONS / n).is_file() or (MISSIONS / n).read_text(encoding="utf-8") != files[n]]
    goals = sum(len(q["goals"]) for q, _ in quests.values())
    print(f"goals.py: {len(quests)} quests, {goals} goals, {world_count} worlds")
    if check:
        if stale:
            sys.exit("goals.py: not up to date: " + ", ".join(stale) + " (run goals.py without --check)")
        print("goals.py: quests.tsv, goals.tsv and worlds.tsv are up to date")
        return
    written = []
    for n in stale:
        tmp = MISSIONS / f".{n}.tmp"
        try:
            tmp.write_text(files[n], encoding="utf-8", newline="\n")
            os.replace(tmp, MISSIONS / n)
        except OSError as e:
            die(f"writing {n} failed ({e}); written before it: {', '.join(written) or 'none'}")
        finally:
            tmp.unlink(missing_ok=True)
        written.append(n)
    print("goals.py: wrote " + (", ".join(written) if written else "nothing (all up to date)"))


if __name__ == "__main__":
    main()
