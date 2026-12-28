#!/usr/bin/env bash
# Build Galaxy Map Normandy from this repo's sources and the player's own game files, then put the M3 mod folder in
# dist/Galaxy Map Normandy (moddesc.ini at its root) and what it was built from in dist/build.stamp. Install that folder
# with ME3Tweaks Mod Manager, game closed.
#   ./build.sh            build everything
#   MELE_BUILD=build-<key> ./build.sh   build in build-<key>/ instead of build/ (relative to this folder, or absolute): one
#                         folder per agent, so parallel builds never share one; its dist then lands in build-<key>/dist/,
#                         so dist/ stays build/'s
#   MELE_GMN_SPIKE=1 ./build.sh         RETIRED: stops at once. It was the live travel spike build (Batch A, S2 S6 S7
#                         S8), from the spike's own copy of the director (src/spike, kept as it ran); its steps below
#                         are kept for the record only.
# Runs in WSL. The tools are Windows programs: lectool and mele-mcp are built from the toolkit (MELE_TOOLKIT) into
# build/tools, vgmstream decodes the LE3 travel sound. The build reads LE1, LE2 (the mass relay's flare sprites) and LE3.
# Settings come from the environment or from build.env (not in git, see build.env.example). Nothing is written outside
# build/ and dist/; the game files are only read.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
declare -A EXPORTED=()
for v in MELE_LE_DIR MELE_DOTNET MELE_TOOLKIT MELE_BUILD MELE_TOOL_CACHE MELE_VGMSTREAM; do
    if [[ -v "$v" ]]; then EXPORTED[$v]="${!v}"; fi
done
if [[ -f "$HERE/build.env" ]]; then . "$HERE/build.env"; fi
for v in "${!EXPORTED[@]}"; do printf -v "$v" '%s' "${EXPORTED[$v]}"; done

TOOLKIT="${MELE_TOOLKIT:-$HERE/../../mele-maxgoods-toolkit}"
# The toolkit commit a release is built with: scripts/release.sh refuses a build from any other. A test build at another
# commit only gets a note. It is set here, so build.env can't change it.
TOOLKIT_COMMIT=de75f1357d9fd2a9cde0f668a4bfd788f292a4d7
DOTNET="${MELE_DOTNET:-dotnet.exe}"
VGMSTREAM="${MELE_VGMSTREAM:-vgmstream-cli}"
LE_DIR="${MELE_LE_DIR:?set MELE_LE_DIR to the Legendary Edition folder, as a Windows path}"
LE1="$LE_DIR\\Game\\ME1\\BioGame\\CookedPCConsole"
LE3="$LE_DIR\\Game\\ME3\\BioGame\\CookedPCConsole"
# LE2's galaxy map, the copy LE2 loads (DLC_METR_Patch01's, mount 2000, over the base game's).
LE2_MAP="$LE_DIR\\Game\\ME2\\BioGame\\DLC\\DLC_METR_Patch01\\CookedPCConsole\\BioA_Nor_103aGalaxyMap.pcc"
BUILD="${MELE_BUILD:-build}"
[[ "$BUILD" == /* ]] || BUILD="$HERE/$BUILD"
BUILD="$(realpath -m "$BUILD")"
[[ "$BUILD" != "$HERE" && "$HERE/" != "$BUILD/"* ]] || { echo "build.sh: MELE_BUILD=$MELE_BUILD: the build folder cannot be this folder or one above it" >&2; exit 1; }
for d in src mod docs dist scripts; do
    [[ "$BUILD/" != "$HERE/$d/"* ]] || { echo "build.sh: MELE_BUILD=$MELE_BUILD: the build folder cannot be inside $d/" >&2; exit 1; }
done
if [[ "$BUILD" == "$HERE/build" ]]; then DIST_ROOT="$HERE/dist"; else DIST_ROOT="$BUILD/dist"; fi
SPIKE="${MELE_GMN_SPIKE:-}"
[[ -z "$SPIKE" || "$SPIKE" == 1 ]] || { echo "build.sh: MELE_GMN_SPIKE is 1 or unset" >&2; exit 1; }
# The spike build has not compiled since the plan mode commit ("Live travel on the galaxy map: plan mode, routes, the
# trip"): its copy of the director lacks the code the real one gained since, and it names GalaxyMapNormandyRelay, which
# is no longer a startup class (step 4b). Its steps below are kept for the record only.
[[ -z "$SPIKE" ]] || { echo "build.sh: MELE_GMN_SPIKE=1: the live travel spike build is retired: its copy of the director (src/spike) has not compiled since the plan mode commit (\"Live travel on the galaxy map: plan mode, routes, the trip\") and names GalaxyMapNormandyRelay, now a level class (step 4b); build without MELE_GMN_SPIKE" >&2; exit 1; }
DIST="$DIST_ROOT/Galaxy Map Normandy"
COOKED="$DIST/DLC_MOD_GalaxyMapNormandy/CookedPCConsole"

# The three LE3 sources of Play_gui_galaxy_travel_start, in SFXGame.pcc's Wwise_Generic_Galaxy_Map bank: the whoosh,
# then the two layers of the engine loop (docs/ASSETS.md).
BANK_UINDEX=53327
WHOOSH=256246750
LOOP_A=191335730
LOOP_B=634254545
# The SR-1 static mesh in BIOA_ICE20_11_LAY.pcc (ice20_normandy).
SR1_UINDEX=31
# BioVFX_Env_Galaxymap.Particles.Normandy_Engine_Trails in LE3's BioA_Nor_203aGalaxyMap.pcc.
TRAIL_UINDEX=757
# The mass relay in system view (docs/ASSETS.md): LE1's relay model as the Normandy's flyby shows it,
# BIOG_VEH_MassRelay.VEH_MassRelay_MDL in NOR10_01_DS2_Flyby_CIN.pcc; the hub glow of Ilos's relay,
# BIOG_V_Cin_MassRelay.Particles.RingActivation in BIOA_LOS50_06_LAY.pcc, which becomes the rings that grow out of the
# relay's core; and the material the galaxy maps of LE2 and LE3 draw those rings with,
# BioVFX_Env_Galaxymap.Materials.02_rings_INST in LE3's BioA_Nor_203aGalaxyMap.pcc. Its flare's star rays and soft ring
# are the pixels of two sprites of LE2's relay flare, in LE2_MAP.
RELAY_BODY_UINDEX=86
RELAY_GLOW_UINDEX=402
RELAY_RINGS_MAT_UINDEX=293
# The edge's arrow in system view: BioVFX_Env_Galaxymap.Meshes.Galaxy_Arrow in LE3's BioA_Nor_203aGalaxyMap.pcc.
ARROW_UINDEX=825
RELAY_RAYS=EffectsLensFlares.ME_Flare_Rays
RELAY_RING=EffectsLensFlares.FX_ME2_Flare_SoftHalo_METR

win() { wslpath -w "$1"; }
die() { echo "build.sh: $*" >&2; exit 1; }

for t in python3 ffmpeg git flock realpath; do command -v "$t" >/dev/null || die "$t not found"; done
command -v "$DOTNET" >/dev/null || die "$DOTNET not found: set MELE_DOTNET to the Windows dotnet.exe (.NET SDK 10.0.402 or later, as the toolkit's global.json asks)"
command -v "$VGMSTREAM" >/dev/null || die "$VGMSTREAM not found: set MELE_VGMSTREAM (Legendary Explorer ships exec/vgmstream/vgmstream.exe)"
[[ -f "$TOOLKIT/tools/lectool/lectool.csproj" ]] || die "no toolkit at $TOOLKIT: set MELE_TOOLKIT to a mele-maxgoods-toolkit checkout"
[[ -f "$TOOLKIT/tools/mele-mcp/external/LegendaryExplorer/LegendaryExplorer/LegendaryExplorerCore/LegendaryExplorerCore.csproj" ]] \
    || die "the toolkit's LEC submodule is missing: git -C '$TOOLKIT' submodule update --init"
[[ -f "$(wslpath -u "$LE2_MAP" 2> /dev/null)" ]] \
    || die "no $LE2_MAP: the mass relay's flare sprites come from Mass Effect 2's galaxy map, so the build needs LE2 installed in MELE_LE_DIR, beside LE1 and LE3"
[[ -f "$TOOLKIT/tools/build-lib.sh" ]] || die "no $TOOLKIT/tools/build-lib.sh: update mele-maxgoods-toolkit"

# A build that stops leaves no stamp: the old one goes now, and the new one is written last (step 9).
rm -f "$DIST_ROOT/build.stamp" "$DIST_ROOT/build.stamp.tmp"
mkdir -p "$BUILD/sound" "$DIST_ROOT"
# One build at a time in a build folder (the lock goes with the process, on every way out).
exec 9> "$BUILD/.lock"
flock -n 9 || die "another build runs in $BUILD: wait for it, or give this one its own MELE_BUILD"

# in_git <folder>: the folder is the top of a git checkout, not a copy of the sources or a folder inside another one.
in_git() { [[ "$(git -C "$1" rev-parse --show-toplevel 2> /dev/null)" -ef "$1" ]]; }
# git_state <folder>: its commit, its number of uncommitted changes and a hash of them. The changes are the lines of its
# git status and the files whose edits git hides (git update-index --skip-worktree or --assume-unchanged), submodules
# included. "none none -" when the folder is not the top of a git checkout.
git_state() {
    local head changes
    if in_git "$1" && head="$(git -C "$1" rev-parse --verify -q HEAD)"; then
        changes="$(git -C "$1" status --porcelain --ignore-submodules=none
            git -C "$1" ls-files -v --recurse-submodules | grep '^[[:lower:]S]' || true)"
        echo "$head $(grep -c . <<< "$changes" || true)" \
            "$({ printf '%s\n' "$changes"; git -C "$1" diff HEAD --submodule=diff; } | md5sum | cut -c1-8)"
    else
        echo "none none -"
    fi
}
# unread_hash <folder>: a hash of the content of the files that git_state names but does not read: new files, which git
# status lists by name only (in submodules too), and the files whose edits git hides.
unread_hash() {
    local sub f
    {
        git -C "$1" ls-files -z --others --exclude-standard
        git -C "$1" submodule foreach --quiet --recursive 'printf "%s\0" "$displaypath"' \
            | while IFS= read -r -d '' sub; do
                git -C "$1/$sub" ls-files -z --others --exclude-standard \
                    | while IFS= read -r -d '' f; do printf '%s/%s\0' "$sub" "$f"; done
            done
        { git -C "$1" ls-files -v -z --recurse-submodules | grep -z '^[[:lower:]S]' || true; } | sed -z 's/^. //'
    } | (cd "$1" && xargs -0 -r sha256sum 2>&1 || true) | md5sum | cut -c1-8
}
# mod_files: the files of mod/ that go into the mod folder, NUL-separated and relative to mod/. In a git checkout these
# are the files git sees, committed or new: a file git ignores, such as a stray .pcc, never ships.
mod_files() {
    if in_git "$HERE"; then
        git -C "$HERE" ls-files -z --cached --others --exclude-standard -- mod | sed -z 's|^mod/||' | sort -zu \
            | while IFS= read -r -d '' f; do if [[ -f "$HERE/mod/$f" ]]; then printf '%s\0' "$f"; fi; done
    else
        (cd "$HERE/mod" && find . -type f -print0 | sed -z 's|^\./||')
    fi
}
# manifest_hash <folder>: the SHA-256 of the sorted list of its files with their own SHA-256. scripts/release.sh
# computes it the same way.
manifest_hash() { (cd "$1" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum) | sha256sum | cut -c1-64; }
# What the build is made from, for dist/build.stamp: sampled now and again at the end, as another program could change
# the repo or the toolkit meanwhile.
modver="$(sed -n 's/^modver=//p' "$HERE/mod/moddesc.ini" | tr -d '\r')"
mod_state="$(git_state "$HERE")"
kit_state="$(git_state "$TOOLKIT")"
if [[ "${kit_state%% *}" != "$TOOLKIT_COMMIT" ]]; then
    echo "note: the toolkit is at ${kit_state%% *}, not at TOOLKIT_COMMIT $TOOLKIT_COMMIT: fine for a test build," \
        "but scripts/release.sh refuses it"
fi
# The LE1 Community Patch the menu's base class comes from (step 2): line 2 of its _metacmm.txt is its version.
le1cp="$(sed -n 2p "$(wslpath -u "$LE_DIR\\Game\\ME1\\BioGame\\DLC\\DLC_MOD_LE1CP\\_metacmm.txt" 2> /dev/null)" 2> /dev/null \
    | tr -d '\r')" || true
if [[ ! "$le1cp" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    le1cp=unknown
    echo "note: no LE1 Community Patch version in DLC_MOD_LE1CP\\_metacmm.txt: scripts/release.sh refuses this build"
fi

# Shared NTFS tool cache + persistent lectool & mele-mcp daemons (cleaned up on every exit).
BACKUPS="$BUILD/backups"
rm -rf "$BACKUPS"
export MELE_BACKUP_DIR="$(win "$BACKUPS")"
export MELE_LEVELS_JSON="$(win "$BUILD/levels.json")"
# shellcheck source=../../mele-maxgoods-toolkit/tools/build-lib.sh
. "$TOOLKIT/tools/build-lib.sh"
mele_tools_init "$TOOLKIT"
mele_register_cleanup
lectool_start
mcp_start

# lectool <command> <args>: its output lands in $OUT; LEC's own log (stderr) is shown only on a failure.
OUT="$BUILD/lectool.out"
lectool() {
    if ! lectool_game "${LECGAME:-LE1}" "$@" > "$OUT.raw" 2> "$BUILD/lectool.err"; then
        tr -d '\r' < "$OUT.raw"; tr -d '\r' < "$BUILD/lectool.err" | tail -20 >&2
        die "lectool $1 failed"
    fi
    tr -d '\r' < "$OUT.raw" > "$OUT"
}

# mcp <tool> <json>: one call of the mele-mcp built above (routes through persistent daemon).
mcp() {
    MELE_DOTNET="$DOTNET" MELE_DLL="$MELE_MCP_DLL" MELE_LE_DIR="$LE_DIR" \
        python3 -I "$TOOLKIT/tools/mele-mcp/scripts/mcp_call.py" "$@"
}
# json <key> <value>...: a JSON object, every value a string. A key written <key>:= takes its value as JSON
# (json game LE1 installed:= false), as in the other mods' build.sh: a tool refuses "false" for a bool.
json() {
    python3 -I -c 'import json, sys
a = sys.argv[1:]
if len(a) % 2:
    sys.exit("json: an odd number of arguments (key value pairs): %s" % a)
out = {}
for k, v in zip(a[0::2], a[1::2]):
    if k.endswith(":="):
        try:
            out[k[:-2]] = json.loads(v)
        except ValueError:
            sys.exit("json: %s %r is not JSON" % (k, v))
    else:
        out[k] = v
print(json.dumps(out))' "$@"
}

# nor10_tree <tree> <base.uc>[:<base.uc>...] <src.uc>...: classes that load with the Normandy, not at boot. The classes of
# the sources (each file is named after its class) are compiled into a package of their own, under the Package export
# <tree> (not forced), with forced copies of the startup classes they build on, <base.uc> (several joined by ":"), which
# the game resolves to the startup package's classes, already in memory. That tree is copied into
# GalaxyMapNormandy_NOR10.pcc (mele-mcp export_import), the level LE1CP's Sideloader loads with the Normandy, so the
# director finds them as GalaxyMapNormandy_NOR10.<tree>.<class>. Then the level is checked (pkglist, pkgcheck): every
# class of the tree is there and not forced; each base is a forced copy, and no other startup class is (the bases of
# every tree so far count, NOR10_BASES): a tree that named the director would carry a copy of it; the director's class
# is still only an import and its actor is still in the level; pkgcheck finds no error (the director's class is an
# import of the startup package, which no game file holds). Work files in <build>/trees/<tree>. Prints the tree's
# DataSize with its bases' copies, which loads with the Normandy only.
NOR10_BASES=""
nor10_tree() {
    local tree="$1" work="$BUILD/trees/$1" nor10="$BUILD/GalaxyMapNormandy_NOR10.pcc" bases=() base_srcs=() srcs=() classes=()
    local f c bad size
    IFS=: read -r -a bases <<< "$2"
    shift 2
    for f in "${bases[@]}"; do
        base_srcs+=("$(win "$f")")
        NOR10_BASES="$NOR10_BASES $(basename "$f" .uc)"
    done
    for f in "$@"; do
        srcs+=("$(win "$f")")
        classes+=("$(basename "$f" .uc)")
    done
    (( ${#base_srcs[@]} > 0 && ${#srcs[@]} > 0 )) || die "nor10_tree $tree: no base or no source"
    rm -rf "$work"
    mkdir -p "$work"
    lectool compileclass "$(win "$work/$tree.pcc")" "$tree" "${srcs[@]}" --pkg=GalaxyMapNormandy "${base_srcs[@]}" \
        --unforce="$tree" --no-referencer
    cp "$OUT" "$work/compile.txt"
    for c in "${classes[@]}"; do
        grep -qP "\tClass\t$tree\.$c\t" "$OUT" || die "the class $c did not compile into $tree (see $work/compile.txt)"
    done
    mcp export_import "$(json game LE1 sourcePackage "$(win "$work/$tree.pcc")" export "$tree" targetPackage "$(win "$nor10")")" \
        > "$work/nor10-import.json" \
        || { cat "$work/nor10-import.json" >&2; die "could not copy $tree into GalaxyMapNormandy_NOR10.pcc"; }
    lectool pkglist "$(win "$nor10")"
    cp "$OUT" "$work/nor10-pkglist.txt"
    grep -qP "^[0-9]+\tPackage\t$tree\t-\t" "$OUT" || die "no $tree package (not forced) in GalaxyMapNormandy_NOR10.pcc"
    for c in "${classes[@]}"; do
        grep -qP "^[0-9]+\tClass\t$tree\.$c\t-\t" "$OUT" || die "no $tree.$c (not forced) in GalaxyMapNormandy_NOR10.pcc"
    done
    for f in "${bases[@]}"; do
        c="$(basename "$f" .uc)"
        grep -qP "^[0-9]+\tClass\tGalaxyMapNormandy\.$c\tF\t" "$OUT" \
            || die "$c, a base of $tree, is not a forced copy in GalaxyMapNormandy_NOR10.pcc"
    done
    bad="$(awk -F'\t' -v ok=" $NOR10_BASES " '$1 > 0 && $2 == "Class" && $4 == "F" && index($3, "GalaxyMapNormandy.") == 1 \
        && index(ok, " " substr($3, 19) " ") == 0 { printf "%s ", substr($3, 19) }' "$OUT")"
    [[ -z "$bad" ]] || die "GalaxyMapNormandy_NOR10.pcc carries a copy of the startup class(es) $bad: a class of $tree names" \
        "them; only a tree's bases may be copied (see $work/nor10-pkglist.txt)"
    grep -qP '^[0-9]+\tGalaxyMapNormandyDirector\tTheWorld\.PersistentLevel\.GalaxyMapNormandyDirector_0\t' "$OUT" \
        || die "the director actor is gone from GalaxyMapNormandy_NOR10.pcc"
    grep -qP '^-[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyDirector$' "$OUT" \
        || die "the director's class is no longer an import of GalaxyMapNormandy_NOR10.pcc"
    size="$(awk -F'\t' -v t="$tree" -v b="$(printf ' %s' "${bases[@]##*/}" | sed 's/\.uc//g') " \
        'function base(p,  n) { if (index(p, "GalaxyMapNormandy.") != 1) return 0; n = substr(p, 19); sub(/\..*/, "", n);
            sub(/^Default__/, "", n); return index(b, " " n " ") > 0 }
        $1 > 0 && ($3 == t || index($3, t ".") == 1 || base($3)) { s += $6 } END { print s + 0 }' "$OUT")"
    MELE_LE_DIR="$LE_DIR" WSLENV="MELE_LE_DIR${WSLENV:+:$WSLENV}" "$MELE_LECTOOL_EXE" pkgcheck "$(win "$nor10")" \
        --allow-import GalaxyMapNormandy.GalaxyMapNormandyDirector \
        --allow-import GalaxyMapNormandy.Default__GalaxyMapNormandyDirector 2> /dev/null | tr -d '\r' > "$work/pkgcheck.txt" || true
    cat "$work/pkgcheck.txt"
    grep -qE '^pkgcheck .*, errors 0$' "$work/pkgcheck.txt" \
        || die "pkgcheck of GalaxyMapNormandy_NOR10.pcc with $tree is not clean: see $work/pkgcheck.txt"
    echo "$size" > "$work/datasize.txt"
    echo "$tree: in GalaxyMapNormandy_NOR10.pcc, DataSize $size bytes with its bases' copies (loaded with the Normandy only)"
}

# 1. Startup_MOD_GalaxyMapNormandy.pcc: the classes, loaded at startup through AutoLoad.ini. GalaxyMapNormandyLinesBase is
# what the director and the relay know of the mission lines (docs/how-it-works.md, "Mission lines"); the lines
# themselves go into the level package (step 4b). GalaxyMapNormandyRelayBase is what the director knows of the mass
# relay; the relay itself goes into the level package too (step 4b). GalaxyMapNormandyLiveBase is what the director
# knows of live travel (ai-docs/60-live-travel, design 7.1); the live classes themselves go into the level package (step
# 6c). The spike build (MELE_GMN_SPIKE=1, retired: see the top) compiled instead the spike's copy of the director, whose
# default bLiveSpike it made TRUE, with the S8 base GalaxyMapNormandyLiveProbeBase, and no live travel. Then the first
# boot gate (workspace rule startup-memory): the startup package's DataSize (pkglist column 6) must stay at most
# BOOT_MAX bytes. Step 3b counts it again with the heaviest talk table, which also loads at boot.
echo "== classes"
BOOT_MAX=300000
# Above this, step 3b warns: the margin under BOOT_MAX the design keeps (ai-docs/60-live-travel).
BOOT_WARN=290000
DIRECTOR_SRC="$HERE/src/GalaxyMapNormandyDirector.uc"
LIVE_BASE_SRC="$HERE/src/GalaxyMapNormandyLiveBase.uc"
if [[ -n "$SPIKE" ]]; then
    mkdir -p "$BUILD/spike"
    SPIKE_DIRECTOR="$HERE/src/spike/GalaxyMapNormandyDirector.uc"
    [[ "$(grep -c '^    bLiveSpike = FALSE$' "$SPIKE_DIRECTOR")" == 1 ]] || die "no single 'bLiveSpike = FALSE' default in $SPIKE_DIRECTOR"
    sed 's/^    bLiveSpike = FALSE$/    bLiveSpike = TRUE/' "$SPIKE_DIRECTOR" > "$BUILD/spike/GalaxyMapNormandyDirector.uc"
    DIRECTOR_SRC="$BUILD/spike/GalaxyMapNormandyDirector.uc"
    LIVE_BASE_SRC="$HERE/src/GalaxyMapNormandyLiveProbeBase.uc"
else
    # The normal build's director carries no spike code.
    ! grep -qE 'bLiveSpike|Spike[A-Z]' "$DIRECTOR_SRC" || die "spike code in $DIRECTOR_SRC: it belongs in src/spike"
fi
# LEC includes lines of comment text inside a function in its bytecode. Keep the
# documented source as-is and blank just those full comment lines in the compiled
# copy. Line numbers in compiler diagnostics still refer to the original file.
mkdir -p "$BUILD/startup"
director_input="$BUILD/startup/GalaxyMapNormandyDirector.uc"
sed 's@^[[:blank:]][[:blank:]]*//.*$@@' "$DIRECTOR_SRC" > "$director_input.tmp"
mv -T "$director_input.tmp" "$director_input"
DIRECTOR_SRC="$director_input"
STARTUP_SRCS=("$(win "$HERE/src/GalaxyMapNormandySettings.uc")" "$(win "$HERE/src/GalaxyMapNormandyShipLight.uc")"
    "$(win "$HERE/src/GalaxyMapNormandyLinesBase.uc")" "$(win "$HERE/src/GalaxyMapNormandyRelayBase.uc")"
    "$(win "$HERE/src/GalaxyMapNormandySink.uc")" "$(win "$LIVE_BASE_SRC")" "$(win "$DIRECTOR_SRC")")
lectool compileclass "$(win "$BUILD/Startup_MOD_GalaxyMapNormandy.pcc")" GalaxyMapNormandy "${STARTUP_SRCS[@]}"
grep -E '^log:|\sClass\s' "$OUT" || true
lectool pkglist "$(win "$BUILD/Startup_MOD_GalaxyMapNormandy.pcc")"
cp "$OUT" "$BUILD/startup-pkglist.txt"
BOOT="$(awk -F'\t' '$1 > 0 { s += $6 } END { print s + 0 }' "$OUT")"
rm -f "$BUILD/bootmem.txt"
echo "boot: Startup_MOD_GalaxyMapNormandy.pcc DataSize $BOOT bytes, at most $BOOT_MAX (relay-placement 3e804f9: 279064, the relay still in it)"
(( BOOT <= BOOT_MAX )) || die "Startup_MOD_GalaxyMapNormandy.pcc keeps $BOOT bytes loaded from boot, over $BOOT_MAX:" \
    "move a class into the level package (nor10_tree), see $BUILD/startup-pkglist.txt"

# 2. ModSettings_Submenus_GalaxyMapNormandy.pcc: the settings pages in LE1CP's Mod Settings Menu, which loads them from
# this file by path when the player opens them. Their base class is LE1CP's ModSettingsSubmenu: the file carries a copy,
# as other mods' pages do, decompiled from the player's LE1CP so that its layout matches. The copy, and the copy of
# GalaxyMapNormandySettings, are ForcedExports: the game uses the class already in memory.
echo "== menu"
MSM_PCC="$LE_DIR\\Game\\ME1\\BioGame\\DLC\\DLC_MOD_LE1CP\\CookedPCConsole\\ModSettingsMenu.pcc"
mcp export_decompile "$(json game LE1 package "$MSM_PCC" export ModSettingsSubmenu)" > "$BUILD/ModSettingsSubmenu.raw" \
    || { cat "$BUILD/ModSettingsSubmenu.raw" >&2; die "could not read ModSettingsSubmenu from LE1CP's ModSettingsMenu.pcc"; }
head -1 "$BUILD/ModSettingsSubmenu.raw" | grep -q ' Class ModSettingsSubmenu$' \
    || { head -5 "$BUILD/ModSettingsSubmenu.raw" >&2; die "LE1CP's ModSettingsMenu.pcc has no class ModSettingsSubmenu"; }
tail -n +2 "$BUILD/ModSettingsSubmenu.raw" > "$BUILD/ModSettingsSubmenu.uc"
lectool compileclass "$(win "$BUILD/ModSettings_Submenus_GalaxyMapNormandy.pcc")" GalaxyMapNormandyMenu \
    "$(win "$HERE/src/ModSettingsSubmenu_GalaxyMapNormandy.uc")" "$(win "$HERE/src/ModSettingsSubmenu_GalaxyMapNormandyStep.uc")" \
    --pkg=ModSettingsMenu "$(win "$BUILD/ModSettingsSubmenu.uc")" \
    --pkg=GalaxyMapNormandy "$(win "$HERE/src/GalaxyMapNormandySettings.uc")" \
    --unforce=GalaxyMapNormandyMenu --no-referencer
grep -E '^log:|\sClass\s' "$OUT" || true

# 3. DLC_MOD_GalaxyMapNormandy_GlobalTlk*.pcc: the mod's name, the menu's words, the number patterns and the button's
# words, a package per file name the game looks for. Each text language has its own src/tlk/<language>.tsv, and every
# one must have the ids of INT.tsv. The file without a suffix is English. The game's FE, GE, IE, RA and PLPC show the
# text of FR, DE, IT, RU and PL: copies, as in LE1CP. Each package holds GlobalTlk_tlk and GlobalTlk_tlk_M, both with
# every id.
echo "== strings"
TLK="$BUILD/tlk"
rm -rf "$TLK"
mkdir -p "$TLK"
tlk_file() { echo "$TLK/DLC_MOD_GalaxyMapNormandy_GlobalTlk$1.pcc"; }
python3 -I - "$(win "$TLK/DLC_MOD_GalaxyMapNormandy_GlobalTlk")" "$(win "$HERE/src/tlk")" "$(win "$TLK")" <<'PY' | lectool_batch || die "lectool tlkpackage batch failed"
import json, sys
tlk, src, log = sys.argv[1:4]
int_tsv = src + "\\INT.tsv"
for lang in ("INT", "FR", "DE", "IT", "ES", "PL", "RU", "JA"):
    suf = "" if lang == "INT" else f"_{lang}"
    print(json.dumps({"id": lang, "game": "LE1",
                      "args": ["tlkpackage", f"{tlk}{suf}.pcc", f"{src}\\{lang}.tsv", "--ids-from", int_tsv],
                      "outFile": f"{log}\\tlk_{lang}.log"}))
PY
for lang in INT FR DE IT ES PL RU JA; do
    tr -d '\r' < "$TLK/tlk_$lang.log" | grep -F 'strings' || die "lectool wrote no $lang strings: the toolkit needs tlkpackage"
done
cp "$(tlk_file _FR)" "$(tlk_file _FE)"
cp "$(tlk_file _DE)" "$(tlk_file _GE)"
cp "$(tlk_file _IT)" "$(tlk_file _IE)"
cp "$(tlk_file _RU)" "$(tlk_file _RA)"
cp "$(tlk_file _PL)" "$(tlk_file _PLPC)"

# 3b. The boot gate on everything the mod keeps loaded from boot (workspace rule startup-memory): the startup package
# (step 1) and the player's talk table package, one per language (AutoLoad.ini's GlobalTalkTable1, both tables), counted
# at its heaviest. Over BOOT_MAX the build stops; over BOOT_WARN it warns. <build>/bootmem.txt holds the three numbers
# (the startup package, the heaviest talk table and its language, the sum); it is written only when the gate passes.
echo "== boot memory"
TLK_MAX=0
TLK_MAX_LANG=""
for lang in INT FR DE IT ES PL RU JA; do
    suf=""
    [[ "$lang" == INT ]] || suf="_$lang"
    lectool pkglist "$(win "$(tlk_file "$suf")")"
    size="$(awk -F'\t' '$1 > 0 { s += $6 } END { print s + 0 }' "$OUT")"
    (( size > 0 )) || die "no DataSize in the $lang talk table package $(tlk_file "$suf")"
    if (( size > TLK_MAX )); then TLK_MAX="$size"; TLK_MAX_LANG="$lang"; fi
done
BOOT_ALL=$(( BOOT + TLK_MAX ))
echo "boot: Startup_MOD_GalaxyMapNormandy.pcc $BOOT + the $TLK_MAX_LANG talk tables $TLK_MAX = $BOOT_ALL bytes, at most $BOOT_MAX (warning over $BOOT_WARN)"
(( BOOT_ALL <= BOOT_MAX )) || die "the mod keeps $BOOT_ALL bytes loaded from boot (startup $BOOT, $TLK_MAX_LANG talk tables $TLK_MAX), over" \
    "$BOOT_MAX: move a class into the level package (nor10_tree), see $BUILD/startup-pkglist.txt"
(( BOOT_ALL <= BOOT_WARN )) || echo "warning: the mod keeps $BOOT_ALL bytes loaded from boot, over $BOOT_WARN: less than 10 KB left under $BOOT_MAX"
printf '%s\n' "startup $BOOT" "globaltlk $TLK_MAX $TLK_MAX_LANG" "total $BOOT_ALL" > "$BUILD/bootmem.txt"

# 4. GalaxyMapNormandy_NOR10.pcc: an empty level with one director actor, sideloaded with the Normandy by LE1CP.
echo "== level"
rm -f "$BUILD/GalaxyMapNormandy_NOR10.pcc"
mcp level_new "$(json game LE1 path "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")")" \
    > "$BUILD/level_new.json" || { cat "$BUILD/level_new.json" >&2; die "level_new failed"; }
lectool addactor "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")" GalaxyMapNormandy GalaxyMapNormandyDirector
cat "$OUT"
# The level as it is now, with no class tree: step 6 carries a texture in a copy of it.
cp "$BUILD/GalaxyMapNormandy_NOR10.pcc" "$BUILD/level_empty.pcc"

# 4b. The mission lines (docs/how-it-works.md, "Mission lines"), loaded with the Normandy, never at boot: their place
# table, GalaxyMapNormandyMissionTable, written from src/missions by tools/missions/make_table.py after its checks of the
# data (and --mutations first: each check still catches what it is for), and GalaxyMapNormandyMissionLines, the tree
# GalaxyMapNormandyMissions in GalaxyMapNormandy_NOR10.pcc (nor10_tree). The director finds the class by its path,
# GalaxyMapNormandy_NOR10.GalaxyMapNormandyMissions.GalaxyMapNormandyMissionLines. Work files in <build>/missions.
echo "== mission lines"
MIS="$BUILD/missions"
rm -rf "$MIS"
mkdir -p "$MIS"
python3 -I "$HERE/tools/missions/make_table.py" --mutations > "$MIS/mutations.txt" 2>&1 \
    || { cat "$MIS/mutations.txt" >&2; die "make_table.py --mutations failed (above): a check of the mission data misses what it is for"; }
tail -1 "$MIS/mutations.txt"
python3 -I "$HERE/tools/missions/make_table.py" --out "$MIS/GalaxyMapNormandyMissionTable.uc" \
    || die "the mission data in src/missions has problems (above)"
MISSION_SRCS=("$MIS/GalaxyMapNormandyMissionTable.uc" "$HERE/src/missions/GalaxyMapNormandyMissionLines.uc")
nor10_tree GalaxyMapNormandyMissions "$HERE/src/GalaxyMapNormandyLinesBase.uc" "${MISSION_SRCS[@]}"
# The mass relay, loaded with the Normandy too: GalaxyMapNormandyRelay, the tree GalaxyMapNormandyMassRelay, on its
# bases GalaxyMapNormandyLinesBase (where it notes its stacks) and GalaxyMapNormandyRelayBase (what the director knows
# of it). The director finds it as GalaxyMapNormandy_NOR10.GalaxyMapNormandyMassRelay.GalaxyMapNormandyRelay
# (RelayClassPath). Both trees carry LinesBase: the level must hold one copy of it, which both share.
nor10_tree GalaxyMapNormandyMassRelay "$HERE/src/GalaxyMapNormandyLinesBase.uc:$HERE/src/GalaxyMapNormandyRelayBase.uc" \
    "$HERE/src/GalaxyMapNormandyRelay.uc"
[[ "$(grep -cP '^[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyLinesBase\t' "$BUILD/trees/GalaxyMapNormandyMassRelay/nor10-pkglist.txt")" == 1 ]] \
    || die "GalaxyMapNormandy_NOR10.pcc has more or less than one copy of GalaxyMapNormandyLinesBase after the relay's tree" \
        "(see $BUILD/trees/GalaxyMapNormandyMassRelay/nor10-pkglist.txt)"

# 4c. The enum check: LEC's enum and struct names are global to one compile, so every startup class and every class of
# the level's trees (the mission lines, the relay, live travel's four of step 6c) compile together into a throwaway
# package (<build>/missions/enumcheck.pcc, never shipped). Then the value prefixes of this branch's new enums
# (NEW_ENUMS) must be theirs alone among the enums of src/ (an enum name twice, or one value name in two enums, fails
# too; src/spike is left out: the live travel spike's copy of the director and its probe repeat enums on purpose).
# Report: <build>/missions/enumcheck.txt.
echo "== enum check"
NEW_ENUMS="EAutoSave EMissionLink EMissionData EMissionClip ERelayLink ECabinAudio"
LIVE_SRCS=("$(win "$HERE/src/GalaxyMapNormandyChart.uc")" "$(win "$HERE/src/GalaxyMapNormandyCourse.uc")"
    "$(win "$HERE/src/GalaxyMapNormandyFlightPlan.uc")" "$(win "$HERE/src/GalaxyMapNormandyOrbits.uc")"
    "$(win "$HERE/src/GalaxyMapNormandyNavigation.uc")" "$(win "$HERE/src/GalaxyMapNormandyArrival.uc")"
    "$(win "$HERE/src/GalaxyMapNormandyLanding.uc")"
    "$(win "$HERE/src/GalaxyMapNormandyRoute.uc")" "$(win "$HERE/src/GalaxyMapNormandyLive.uc")"
    "$(win "$HERE/src/GalaxyMapNormandyPlanView.uc")" "$(win "$HERE/src/GalaxyMapNormandyTripView.uc")")
ENUM_SRCS=("${STARTUP_SRCS[@]}")
for f in "${MISSION_SRCS[@]}" "$HERE/src/GalaxyMapNormandyRelay.uc"; do ENUM_SRCS+=("$(win "$f")"); done
FLIGHT_API=("$(win "$HERE/src/NormandyFlightPlanV1.uc")" "$(win "$HERE/src/NormandyFlightPlanV2.uc")" "$(win "$HERE/src/NormandyFlightPlanV3.uc")")
ENUM_SRCS+=("${LIVE_SRCS[@]}" "${FLIGHT_API[@]}")
rm -f "$MIS/enumcheck.pcc"
lectool compileclass "$(win "$MIS/enumcheck.pcc")" GalaxyMapNormandy "${ENUM_SRCS[@]}" --no-referencer
for c in GalaxyMapNormandyMissionLines GalaxyMapNormandyRelay GalaxyMapNormandyLive GalaxyMapNormandyPlanView; do
    grep -qP "\tClass\tGalaxyMapNormandy\.$c\t" "$OUT" || die "the enum check compile has no $c"
done
python3 -I - "$MIS/enumcheck.txt" "$HERE/src" "$MIS/GalaxyMapNormandyMissionTable.uc" $NEW_ENUMS <<'PYEOF' \
    || die "enum check failed: see $MIS/enumcheck.txt"
import collections, pathlib, re, sys
out, src, table, *new = sys.argv[1:]
def enums(path):
    text = re.sub(r'//[^\n]*', '', pathlib.Path(path).read_text(errors='replace'))
    for m in re.finditer(r'\benum\s+(\w+)\s*\{([^}]*)\}', text):
        yield m.group(1), [v.strip() for v in m.group(2).split(',') if v.strip()]
def prefix(v):
    return v.split('_')[0] + '_'
files = sorted(f for f in pathlib.Path(src).rglob('*.uc') if 'spike' not in f.relative_to(src).parts) + [pathlib.Path(table)]
found = [(f.name, e, vals) for f in files for e, vals in enums(f)]
lines = [f"{len(files)} .uc files, {len(found)} enums"]
problems = []
where = collections.defaultdict(list)
for name, e, vals in found:
    where[e].append(name)
    lines.append(f"  {name} {e}: {', '.join(vals)}")
problems += [f"enum {e} declared in {', '.join(n)}" for e, n in where.items() if len(n) > 1]
owner = collections.defaultdict(set)
for name, e, vals in found:
    for v in vals:
        owner[v].add(e)
problems += [f"value {v} in {', '.join(sorted(es))}" for v, es in owner.items() if len(es) > 1]
for e in new:
    if e not in where:
        lines.append(f"note: no enum {e} in src/ yet")
        continue
    mine = {prefix(v) for n, ee, vals in found if ee == e for v in vals}
    for n, ee, vals in found:
        if ee != e and any(prefix(v) in mine for v in vals):
            problems.append(f"{ee} in {n} uses a prefix of {e} ({' '.join(sorted(mine))})")
lines.append("problems: " + ("; ".join(problems) if problems else "none"))
pathlib.Path(out).write_text("\n".join(lines) + "\n")
print("\n".join([lines[0]] + [l for l in lines if l.startswith("note:")] + [lines[-1]]))
sys.exit(1 if problems else 0)
PYEOF

# 5. The travel sound, from the player's LE3: extract the three WEMs, decode them, mix them (docs/ASSETS.md).
echo "== sound"
S="$BUILD/sound"
rm -rf "$S"
mkdir -p "$S"
LECGAME=LE3 WEMDIR="$(win "$S")" WEMIDS="$WHOOSH,$LOOP_A,$LOOP_B" lectool wwise "$LE3\\SFXGame.pcc" "$BANK_UINDEX"
grep -E '^bank .*Wwise_Generic_Galaxy_Map' "$OUT" \
    || die "SFXGame.pcc export $BANK_UINDEX is not the Wwise_Generic_Galaxy_Map bank"
vgm_pids=()
for id in "$WHOOSH" "$LOOP_A" "$LOOP_B"; do
    [[ -f "$S/$id.wem" ]] || die "WEM $id was not in the bank"
    if [[ "$VGMSTREAM" == *.exe ]]; then
        "$VGMSTREAM" -i -o "$(win "$S/$id.wav")" "$(win "$S/$id.wem")" > /dev/null &
    else
        "$VGMSTREAM" -i -o "$S/$id.wav" "$S/$id.wem" > /dev/null &
    fi
    vgm_pids+=($!)
done
for pid in "${vgm_pids[@]}"; do wait "$pid" || die "vgmstream failed"; done
ff() { ffmpeg -v error -y "$@"; }
FLIGHT_SOUND="$(sed -n 's/^ *FlightSound = \([0-9][0-9]*\)$/\1/p' "$HERE/src/GalaxyMapNormandyDirector.uc")"
[[ "$FLIGHT_SOUND" =~ ^[0-9]+$ ]] || die "no FlightSound in the director's defaultproperties"
V="$S/variants"
# Parallel audio pipelines: (A) whoosh, (B) loop_a + loop_b -> mix -> crossfade -> ogg, (C) flight_sounds variants -> ogg.
(
    ff -i "$S/$WHOOSH.wav" -af "volume=0.8" -c:a pcm_s16le "$S/whoosh_stereo.wav"
    ff -i "$S/whoosh_stereo.wav" -ac 1 -c:a pcm_s16le "$S/travel_whoosh.wav"
    ff -i "$S/travel_whoosh.wav" -c:a libvorbis -q:a 8 "$S/travel_whoosh.ogg"
) &
p_whoosh=$!
(
    ff -i "$S/$LOOP_A.wav" -af "atrim=end_sample=111744" "$S/loop_a.wav" &
    p_la=$!
    ff -i "$S/$LOOP_B.wav" -af "atrim=end_sample=97088,atempo=0.86885,pan=stereo|c0=c0|c1=c0,atrim=end_sample=111744,apad=whole_len=111744" "$S/loop_b.wav" &
    p_lb=$!
    wait "$p_la" && wait "$p_lb"
    ff -i "$S/loop_a.wav" -i "$S/loop_b.wav" \
        -filter_complex "[0][1]amix=inputs=2:normalize=0,volume=0.8,atrim=end_sample=111744" -c:a pcm_s16le "$S/loop_mix.wav"
    python3 -I - "$S/loop_mix.wav" "$S/travel_loop.wav" <<'EOF'
import struct, sys, wave
src, dst = sys.argv[1:3]
with wave.open(src) as w:
    n, ch, rate = w.getnframes(), w.getnchannels(), w.getframerate()
    d = struct.unpack('<%dh' % (n * ch), w.readframes(n))
xf = int(rate * 0.02)
m = n - xf
out = []
for c in range(ch):
    a = list(d[c::ch])
    head = a[:m]
    for i in range(xf):
        t = i / xf
        head[i] = int(round(a[i] * t + a[m + i] * (1 - t)))
    out.append(head)
with wave.open(dst, 'wb') as w:
    w.setnchannels(ch); w.setsampwidth(2); w.setframerate(rate)
    w.writeframes(struct.pack('<%dh' % (m * ch), *[s for frame in zip(*out) for s in frame]))
EOF
    ff -i "$S/travel_loop.wav" -c:a libvorbis -q:a 8 "$S/travel_loop.ogg"
) &
p_loop=$!
(
    python3 -I "$HERE/src/sound/flight_sounds.py" "$S" "$V" --variants "$FLIGHT_SOUND"
    vpids=()
    while IFS=$'\t' read -r name file ch n vol mode; do
        ff -i "$V/$file" -c:a libvorbis -q:a 6 "$V/$name.ogg" < /dev/null &
        vpids+=($!)
    done < "$V/manifest.tsv"
    for vp in "${vpids[@]}"; do wait "$vp"; done
) &
p_var=$!
wait "$p_whoosh" || die "whoosh audio build failed"
wait "$p_loop" || die "loop audio build failed"
wait "$p_var" || die "variant audio build failed"

# 6. GalaxyMapNormandy_SFX.pcc: the cues (on cloned LE1 donor cues), the SR-1 mesh, the engine trail and the mass relay.
echo "== sfx"
SFX="$(win "$BUILD/GalaxyMapNormandy_SFX.pcc")"
SFX_LOG="$BUILD/sfx"
rm -rf "$BUILD/GalaxyMapNormandy_SFX.pcc" "$SFX_LOG"
mkdir -p "$SFX_LOG"
python3 -I - "$LE1" "$LE3" "$SFX" "$(win "$S")" "$(win "$V")" "$V/manifest.tsv" "$S/travel_whoosh.wav" "$S/travel_loop.wav" \
    "$SR1_UINDEX" "$TRAIL_UINDEX" "$RELAY_BODY_UINDEX" "$RELAY_GLOW_UINDEX" "$RELAY_RINGS_MAT_UINDEX" "$(win "$SFX_LOG")" <<'PY' | lectool_batch --sequential || die "lectool sfx batch failed"
import json, sys, wave
le1, le3, sfx, s_win, v_win, manifest, whoosh_wav, loop_wav, sr1, trail, relay_body, relay_glow, relay_rings, log = sys.argv[1:15]
def frames(p):
    with wave.open(p) as w:
        return str(w.getnframes())
def emit(cid, args, game="LE1"):
    print(json.dumps({"id": cid, "game": game, "args": args, "outFile": f"{log}\\{cid}.log"}))

emit("whoosh", ["buildsound", f"{le1}\\snd_gui.pcc", "c_snd_guiswish", f"{s_win}\\travel_whoosh.ogg",
                frames(whoosh_wav), "1", "44100", sfx, "c_travel_whoosh", "travel_whoosh", "0.5"])
for line in open(manifest, encoding="utf-8"):
    line = line.rstrip("\r\n")
    if not line:
        continue
    name, _file, ch, n, vol, mode = line.split("\t")
    args = ["buildsound", f"{le1}\\snd_gui.pcc", "c_galaxymap_enter", f"{v_win}\\{name}.ogg",
            n, ch, "44100", sfx, name, name[2:] if name.startswith("c_") else name, vol]
    if mode == "loop":
        args.append("--loop")
    args.append("--unique-wave")
    emit(f"var_{name}", args)
emit("loop", ["buildsound", f"{le1}\\snd_gui.pcc", "c_galaxymap_enter", f"{s_win}\\travel_loop.ogg",
              frames(loop_wav), "2", "44100", sfx, "c_travel_loop", "travel_loop", "0.5", "--loop"])
emit("portmesh", ["portmesh", f"{le1}\\BIOA_ICE20_11_LAY.pcc", sr1, sfx, "SR1_Normandy"])
emit("cubeshrink", ["cubeshrink", sfx, "BIOG_NOR.StarsCube01_Tex", "256", "DXT1"])
emit("portfx", ["portfx", f"{le3}\\BioA_Nor_203aGalaxyMap.pcc", trail, sfx, "EngineTrail"])
emit("relay_body", ["portmesh", f"{le1}\\NOR10_01_DS2_Flyby_CIN.pcc", relay_body, sfx, "MassRelay_VEH"])
emit("relay_glow", ["portmesh", f"{le1}\\BIOA_LOS50_06_LAY.pcc", relay_glow, sfx, "RelayGlow_PS"])
emit("relay_rings", ["portfx", f"{le3}\\BioA_Nor_203aGalaxyMap.pcc", relay_rings, sfx, "RelayRings_Mat"])
PY
for f in "$SFX_LOG"/*.log; do tr -d '\r' < "$f" > "$f.tmp" && mv "$f.tmp" "$f"; done
grep -E '^wave' "$SFX_LOG/whoosh.log" || true
while IFS=$'\t' read -r name file ch n vol mode; do
    grep -E '^wave' "$SFX_LOG/var_$name.log" | grep -F "$name:" \
        || die "lectool gave $name no wave of its own: the toolkit needs buildsound --unique-wave"
done < "$V/manifest.tsv"
grep -E '^wave' "$SFX_LOG/loop.log" || true
if grep -E 'BROKEN' "$SFX_LOG/portmesh.log"; then die "broken material in the SR-1 port"; fi
# The port copies the SR-1's star cube map whole: six 1024x1024 uncompressed faces, 25 MB once loaded, for a reflection
# its material draws only on the window strips. 256 DXT1 with mips is what the cube's own LOD group asks for
# (TEXTUREGROUP_Environment_64: MaxLODSize 256), about 266 KB.
grep -E '^BIOG_NOR\.StarsCube01_Tex	6 faces 256x256 PF_DXT1' "$SFX_LOG/cubeshrink.log" || die "the star cube map is still whole: the toolkit needs cubeshrink"
# The engine trail of ME3's galaxy map Normandy (ME2's look), with its LE3 materials, textures and shaders. portfx stops
# with ERROR on a broken material or on anything LE1 can't load.
grep -E '^[0-9]+	ParticleSystem	EngineTrail	' "$SFX_LOG/portfx.log" || die "no EngineTrail: the toolkit needs portfx, or export $TRAIL_UINDEX is not Normandy_Engine_Trails"
# The mass relay in system view (GalaxyMapNormandyRelay loads each piece by its path when it first shows the relay): LE1's
# model and Ilos's ring glow, each with its materials and textures. The new name says nothing about the source, so the
# package each one brings along is the check that the export number still points at it.
if grep -E 'BROKEN' "$SFX_LOG/relay_body.log"; then die "broken material in the relay model port"; fi
grep -E '^[0-9]+	SkeletalMesh	MassRelay_VEH	' "$SFX_LOG/relay_body.log" && grep -qE '^[0-9]+	Package	BIOG_VEH_MassRelay	' "$SFX_LOG/relay_body.log" \
    || die "export $RELAY_BODY_UINDEX of NOR10_01_DS2_Flyby_CIN.pcc is not BIOG_VEH_MassRelay.VEH_MassRelay_MDL"
if grep -E 'BROKEN' "$SFX_LOG/relay_glow.log"; then die "broken material in the relay glow port"; fi
grep -E '^[0-9]+	ParticleSystem	RelayGlow_PS	' "$SFX_LOG/relay_glow.log" && grep -qE '^[0-9]+	Package	BIOG_V_Cin_MassRelay	' "$SFX_LOG/relay_glow.log" \
    || die "export $RELAY_GLOW_UINDEX of BIOA_LOS50_06_LAY.pcc is not BIOG_V_Cin_MassRelay.Particles.RingActivation"
# The material LE2's galaxy map draws its relay's rings with, from LE3's map, which holds the same one (LE2's can't be
# ported to LE1, LE3's can): 02_rings_INST, its parent, textures and shaders. Ilos's own material fades a sprite out
# wherever something solid stands within some tens of units behind it, which at the map's scale is the whole hub: the
# rings would show only round the model's outline. The parent has that distance as a parameter, Depth, and LE2's
# instance sets it to -1 for the map, so the rings draw over the model behind them and the parts in front cut them, as
# in LE2.
grep -E '^[0-9]+	MaterialInstanceConstant	RelayRings_Mat	' "$SFX_LOG/relay_rings.log" \
    && grep -qE '^[0-9]+	Material	BioVFX_Cin_MassRelay\.Materials\.02_rings	' "$SFX_LOG/relay_rings.log" \
    || die "export $RELAY_RINGS_MAT_UINDEX of LE3's BioA_Nor_203aGalaxyMap.pcc is not" \
        "BioVFX_Env_Galaxymap.Materials.02_rings_INST"
RINGS_MAT="$(awk -F'\t' '$2 == "MaterialInstanceConstant" && $3 == "RelayRings_Mat" { print $1 }' "$SFX_LOG/relay_rings.log")"
# The relay's flare (LE2's star rays and soft ring) and the exit arrow's Gradient texture (from LE3's SFXGame.pcc):
# materials don't cross games, pixels do. Extract all 3 sprites in parallel via lectool_batch, darken them (gamma 2.2,
# since addtexture stores DXT5 not sRGB; never --argb, which violates startup-memory even for on-demand packages) in
# parallel via ffmpeg, then addtexture them into $SFX and $A/gradient.pcc.
R="$BUILD/relay"
A="$BUILD/arrow"
rm -rf "$R" "$A"
mkdir -p "$R" "$A"
python3 -I - "$LE2_MAP" "$LE3\\SFXGame.pcc" "$RELAY_RAYS" "$RELAY_RING" "$(win "$R")" "$(win "$A")" "$(win "$SFX_LOG")" <<'PY' | lectool_batch || die "lectool texpng batch failed"
import json, sys
le2_map, le3_sfx, rays, ring, r_win, a_win, log = sys.argv[1:8]
print(json.dumps({"id": "tex_rays", "game": "LE2", "args": ["texpng", le2_map, rays, f"{r_win}\\RelayFlare_Rays_le2.png"], "outFile": f"{log}\\tex_rays.log"}))
print(json.dumps({"id": "tex_ring", "game": "LE2", "args": ["texpng", le2_map, ring, f"{r_win}\\RelayFlare_Ring_le2.png"], "outFile": f"{log}\\tex_ring.log"}))
print(json.dumps({"id": "tex_grad", "game": "LE3", "args": ["texpng", le3_sfx, "BioVFX_Z_TEXTURES.Gradients.Gradient", f"{a_win}\\gradient_le3.png"], "outFile": f"{log}\\tex_grad.log"}))
PY
[[ -f "$R/RelayFlare_Rays_le2.png" ]] || die "lectool wrote no picture of $RELAY_RAYS from $LE2_MAP"
[[ -f "$R/RelayFlare_Ring_le2.png" ]] || die "lectool wrote no picture of $RELAY_RING from $LE2_MAP"
[[ -f "$A/gradient_le3.png" ]] || die "lectool wrote no picture of BioVFX_Z_TEXTURES.Gradients.Gradient from LE3's SFXGame.pcc"
GREY=colorchannelmixer=.299:.587:.114:0:.299:.587:.114:0:.299:.587:.114:0
UNDO="lutrgb=r='255*pow(val/255,2.2)':g='255*pow(val/255,2.2)':b='255*pow(val/255,2.2)'"
ff -i "$R/RelayFlare_Rays_le2.png" -vf "format=rgba,$GREY,scale=256:256,$UNDO" -pix_fmt rgba "$R/RelayFlare_Rays.png" &
pid_rays=$!
ff -i "$R/RelayFlare_Ring_le2.png" -vf "format=rgba,$GREY,scale=256:256,$UNDO" -pix_fmt rgba "$R/RelayFlare_Ring.png" &
pid_ring=$!
ff -i "$A/gradient_le3.png" -vf "format=rgba,$UNDO" -pix_fmt rgba "$A/gradient.png" &
pid_grad=$!
wait "$pid_rays" "$pid_ring" "$pid_grad"
cp "$BUILD/level_empty.pcc" "$A/gradient.pcc"
python3 -I - "$SFX" "$(win "$R")" "$(win "$A")" "$(win "$SFX_LOG")" <<'PY' | lectool_batch --sequential || die "lectool addtexture batch failed"
import json, sys
sfx, r_win, a_win, log = sys.argv[1:5]
print(json.dumps({"id": "add_rays", "game": "LE1", "args": ["addtexture", sfx, "RelayFlare_Rays", f"{r_win}\\RelayFlare_Rays.png"], "outFile": f"{log}\\add_rays.log"}))
print(json.dumps({"id": "add_ring", "game": "LE1", "args": ["addtexture", sfx, "RelayFlare_Ring", f"{r_win}\\RelayFlare_Ring.png"], "outFile": f"{log}\\add_ring.log"}))
print(json.dumps({"id": "add_grad", "game": "LE1", "args": ["addtexture", f"{a_win}\\gradient.pcc", "Gradient", f"{a_win}\\gradient.png"], "outFile": f"{log}\\add_grad.log"}))
print(json.dumps({"id": "pre_grad_list", "game": "LE1", "args": ["pkglist", sfx], "outFile": f"{log}\\pre_grad_list.log"}))
PY
for f in add_rays add_ring add_grad pre_grad_list; do
    tr -d '\r' < "$SFX_LOG/$f.log" > "$SFX_LOG/$f.log.tmp" && mv "$SFX_LOG/$f.log.tmp" "$SFX_LOG/$f.log"
done
grep -E '^[0-9]+	RelayFlare_Rays	256x256	' "$SFX_LOG/add_rays.log" || die "lectool added no RelayFlare_Rays: the toolkit needs addtexture"
grep -E '^[0-9]+	RelayFlare_Ring	256x256	' "$SFX_LOG/add_ring.log" || die "lectool added no RelayFlare_Ring: the toolkit needs addtexture"
grep -E '^[0-9]+	Gradient	64x64	' "$SFX_LOG/add_grad.log" || die "lectool added no Gradient: the toolkit needs addtexture"
grep -qE '^[0-9]+	Package	BioVFX_Z_TEXTURES\.Gradients	' "$SFX_LOG/pre_grad_list.log" \
    || die "no BioVFX_Z_TEXTURES.Gradients in the SFX package: the engine trail's port changed"
grep -qE '^[0-9]+	Texture2D	BioVFX_Z_TEXTURES\.Gradients\.Gradient	' "$SFX_LOG/pre_grad_list.log" \
    && die "the SFX package already holds a BioVFX_Z_TEXTURES.Gradients.Gradient: the arrow's would not be ours"
# Apply all SFX package mutations in one pkg_batch save (backup=false on this freshly built scratch package):
# 1. Trim RelayGlow_PS to LE2's relay core (soft glow off via RequiredModule bEnabled true->false so it is stored,
#    rings material -> RelayRings_Mat with Depth -1, LE2 size/spawn/colour values).
# 2. Clone EngineTrail -> RelayCore (beam off via ParticleModuleRequired_517, halo & hot core cyan-blue).
# 3. Import the DXT5 Gradient into BioVFX_Z_TEXTURES.Gradients before porting GMN_ExitArrow so the port links to it.
python3 -I - "$SFX" "$RINGS_MAT" "$(win "$A/gradient.pcc")" > "$BUILD/sfx.batch.args" <<'EOF'
import json, sys
package, rings_mat, grad_pcc = sys.argv[1:4]
if not rings_mat.isdigit():
    sys.exit("no export number for RelayRings_Mat")
g = "RelayGlow_PS."
glow_changes = [
    (g + "ParticleModuleRequired_0", "bEnabled", "True"),
    (g + "ParticleModuleRequired_0", "bEnabled", "False"),
    (g + "ParticleModuleRequired_3", "Material", "#" + rings_mat),
    ("RelayRings_Mat", "ScalarParameterValues[0].ParameterValue", "-1.0"),
]
for i, v in enumerate((200.0, 400.0, 200.0, 400.0)):
    for axis, w in zip("XYZ", (v, 0.0, 0.0)):
        glow_changes.append((g + "ParticleModuleSize_3", "StartSizeRw.LookupTable[%d].%s" % (i, axis), str(w)))
glow_changes.append((g + "ParticleModuleSize_3", "StartSizeRw.LookupTableMinOut", "0.0"))
glow_changes.append((g + "ParticleModuleSize_3", "StartSizeRw.LookupTableMaxOut", "400.0"))
for i in range(4):
    glow_changes.append((g + "ParticleModuleSpawn_9833", "Rate.LookupTable[%d]" % i, "5.0"))
for i, rgb in enumerate((("0.0738279969", "0.133", "5.0"), ("0.0738279969", "0.5", "2.0"))):
    for axis, v in zip("XYZ", rgb):
        glow_changes.append((g + "ParticleModuleColorOverLife_3", "ColorOverLifeRw.LookupTable[%d].%s" % (i, axis), v))
glow_changes.append((g + "ParticleModuleColorOverLife_3", "ColorOverLifeRw.LookupTableMaxOut", "5.0"))

c = "RelayCore."
core_changes = [
    (c + "ParticleModuleRequired_517", "bEnabled", "True"),
    (c + "ParticleModuleRequired_517", "bEnabled", "False"),
]
for module, rgb in (("ParticleModuleColorOverLife_0", (0.6, 1.5, 3.6)), ("ParticleModuleColorOverLife_2", (0.6, 1.5, 3.0))):
    for axis, v in zip("XYZ", rgb):
        core_changes.append((c + module, "ColorOverLifeRw.LookupTable[0]." + axis, str(v)))
    core_changes.append((c + module, "ColorOverLifeRw.LookupTableMinOut", str(min(rgb))))
    core_changes.append((c + module, "ColorOverLifeRw.LookupTableMaxOut", str(max(rgb))))

print(json.dumps({
    "game": "LE1",
    "package": package,
    "backup": False,
    "ops": [
        {"op": "export_set_batch", "changes": [{"export": e, "propertyPath": p, "value": v} for e, p, v in glow_changes]},
        {"op": "export_clone", "export": "EngineTrail", "addToLevelActors": False, "name": "core"},
        {"op": "export_rename", "export": "core", "newName": "RelayCore"},
        {"op": "export_set_batch", "changes": [{"export": e, "propertyPath": p, "value": v} for e, p, v in core_changes]},
        {"op": "export_import", "sourcePackage": grad_pcc, "export": "Gradient", "targetParent": "BioVFX_Z_TEXTURES.Gradients"},
    ],
}))
EOF
mcp pkg_batch "$(cat "$BUILD/sfx.batch.args")" > "$BUILD/sfx.batch.json" \
    || { cat "$BUILD/sfx.batch.json" >&2
         die "could not configure RelayGlow_PS / RelayCore / Gradient in the SFX package"; }
# Read back RelayGlow_PS, RelayRings_Mat and RelayCore properties.
mcp export_get "$(json game LE1 package "$SFX" export RelayGlow_PS.ParticleModuleRequired_0)" > "$BUILD/relayglow.req0.txt" \
    || die "could not read RelayGlow_PS.ParticleModuleRequired_0 back"
grep -qE '^ *bEnabled = False' "$BUILD/relayglow.req0.txt" \
    || die "the soft glow of RelayGlow_PS is still on: ParticleModuleRequired_0 stores no bEnabled false"
mcp export_get "$(json game LE1 package "$SFX" export RelayGlow_PS.ParticleSpriteEmitter_0.ParticleLODLevel_0)" \
    > "$BUILD/relayglow.lod0.txt" || die "could not read the soft glow's LOD level back"
grep -qE "RequiredModule = .*'RelayGlow_PS\.ParticleModuleRequired_0'" "$BUILD/relayglow.lod0.txt" \
    || die "ParticleModuleRequired_0 is not the soft glow's: Ilos's glow changed shape"
mcp export_get "$(json game LE1 package "$SFX" export RelayRings_Mat)" > "$BUILD/RelayRings_Mat.txt" \
    || die "could not read RelayRings_Mat back"
grep -q 'ParameterName = Depth' "$BUILD/RelayRings_Mat.txt" && grep -qE 'ParameterValue = -1' "$BUILD/RelayRings_Mat.txt" \
    || die "RelayRings_Mat has no Depth of -1: LE3's 02_rings_INST changed shape"
mcp export_get "$(json game LE1 package "$SFX" export RelayCore.ParticleSpriteEmitter_8.ParticleLODLevel_503)" \
    > "$BUILD/relaycore.lod.txt" || die "could not read RelayCore's beam LOD level back"
grep -qE "RequiredModule = .*'RelayCore\.ParticleModuleRequired_517'" "$BUILD/relaycore.lod.txt" \
    || die "ParticleModuleRequired_517 is not RelayCore's beam: the copy of EngineTrail changed shape"
mcp export_get "$(json game LE1 package "$SFX" export RelayCore.ParticleModuleRequired_517)" > "$BUILD/relaycore.req.txt" \
    || die "could not read RelayCore's beam RequiredModule back"
grep -qE '^ *bEnabled = False' "$BUILD/relaycore.req.txt" || die "RelayCore's beam is still on: no bEnabled false stored"
# Port the exit arrow (after DXT5 Gradient is in place), then force BIOG_NOR (must come AFTER every portfx/portmesh,
# which clear ForcedExport on every export of the file), then read back pkglist to verify RelayCore & forced BIOG_NOR.
python3 -I - "$LE3" "$ARROW_UINDEX" "$SFX" "$(win "$SFX_LOG")" <<'PY' | lectool_batch --sequential || die "lectool arrow/forcepackage batch failed"
import json, sys
le3, arrow, sfx, log = sys.argv[1:5]
print(json.dumps({"id": "arrow", "game": "LE1", "args": ["portfx", f"{le3}\\BioA_Nor_203aGalaxyMap.pcc", arrow, sfx, "GMN_ExitArrow"], "outFile": f"{log}\\arrow.log"}))
print(json.dumps({"id": "forcepackage", "game": "LE1", "args": ["forcepackage", sfx, "BIOG_NOR", "--move-out", "BIOG_NOR.StarsCube01_Tex"], "outFile": f"{log}\\forcepackage.log"}))
print(json.dumps({"id": "final_list", "game": "LE1", "args": ["pkglist", sfx], "outFile": f"{log}\\final_list.log"}))
PY
for f in arrow forcepackage final_list; do
    tr -d '\r' < "$SFX_LOG/$f.log" > "$SFX_LOG/$f.log.tmp" && mv "$SFX_LOG/$f.log.tmp" "$SFX_LOG/$f.log"
done
grep -E '^[0-9]+	StaticMesh	GMN_ExitArrow	' "$SFX_LOG/arrow.log" \
    && grep -qE '^[0-9]+	Material	BioVFX_Env_Galaxymap\.Materials\.Galaxy_Arrow_mat	' "$SFX_LOG/arrow.log" \
    || die "export $ARROW_UINDEX of LE3's BioA_Nor_203aGalaxyMap.pcc is not BioVFX_Env_Galaxymap.Meshes.Galaxy_Arrow"
if grep -E '^copied ' "$SFX_LOG/arrow.log"; then die "the arrow's port copied art of its own: only the mesh and its material belong to it"; fi
mcp export_get "$(json game LE1 package "$SFX" export BioVFX_Z_TEXTURES.Gradients.Gradient)" > "$A/gradient.get.txt" \
    || die "could not read the arrow's Gradient back"
grep -qE 'Format = EPixelFormat\.PF_DXT5' "$A/gradient.get.txt" || die "the arrow's Gradient is not DXT5 in the SFX package"
mcp export_refs "$(json game LE1 package "$SFX" export BioVFX_Z_TEXTURES.Gradients.Gradient)" > "$A/gradient.refs.txt" \
    || die "could not list what uses the arrow's Gradient"
grep -q 'Galaxy_Arrow_mat' "$A/gradient.refs.txt" || die "Galaxy_Arrow_mat does not draw with the DXT5 Gradient: the port made its own"
grep -E '^top	[0-9]+	Package	BIOG_NOR	forced	' "$SFX_LOG/forcepackage.log" || die "the SR-1's materials are not under the game's paths: the toolkit needs forcepackage"
grep -qE '^[0-9]+	ParticleSystem	RelayCore	' "$SFX_LOG/final_list.log" || die "no ParticleSystem RelayCore in the SFX package"
# Read back from the saved file: every export under BIOG_NOR is still forced. A port that ran after forcepackage would
# clear the flag with no error of its own and undo v1.5's fix for retexture mods, so this stays the last check of step 6.
awk -F'\t' '$1 > 0 && ($3 == "BIOG_NOR" || index($3, "BIOG_NOR.") == 1) { n++; if ($4 != "F") bad++ }
    END { exit !(n > 0 && bad == 0) }' "$SFX_LOG/final_list.log" \
    || die "BIOG_NOR is not forced in the saved GalaxyMapNormandy_SFX.pcc: every port must come before forcepackage"
# 6b. The live travel spike's packages (MELE_GMN_SPIKE=1 only; logs and work files in <build>/spike):
#  - the class defaults: the compiled director's bLiveSpike is TRUE;
#  - S8, the level route: GalaxyMapNormandyLiveProbe (src/spike) compiled into a package of its own, under the Package
#    export GalaxyMapNormandyLive (not forced) with a forced copy of its base GalaxyMapNormandyLiveProbeBase, then that
#    GalaxyMapNormandyLive tree copied into GalaxyMapNormandy_NOR10.pcc (mele-mcp export_import, LEC's "clone all
#    references"): the class loads with the level, as GalaxyMapNormandy_NOR10.GalaxyMapNormandyLive.GalaxyMapNormandyLiveProbe.
#    The level as step 4 made it is kept as spike/GalaxyMapNormandy_NOR10.plain.pcc, for the second mod folder;
#  - S8, fallback 1: GalaxyMapNormandy_Live.pcc, the same class as GalaxyMapNormandyLiveProbeOD, which the director
#    loads by its path GalaxyMapNormandy_Live.GalaxyMapNormandyLive.GalaxyMapNormandyLiveProbeOD (the layout of the Mod
#    Settings pages' package: the base a forced copy, the class in a package that is not forced);
#  - the enum check: the probe compiled with every startup class in one compile (spike/enumcheck.pcc, never shipped),
#    and the design's new enums against every enum of this mod and of Better Normandy Cockpit's sources (MELE_BNC_SRC,
#    else the first of ../better-normandy-cockpit-live/src and ../better-normandy-cockpit/src beside this folder):
#    spike/enumcheck.txt.
if [[ -n "$SPIKE" ]]; then
    echo "== spike"
    SP="$BUILD/spike"
    mkdir -p "$SP"
    rm -f "$SP/LiveProbe.pcc" "$SP/enumcheck.pcc" "$SP/GalaxyMapNormandy_NOR10.plain.pcc" "$BUILD/GalaxyMapNormandy_Live.pcc"
    mcp export_get "$(json game LE1 package "$(win "$BUILD/Startup_MOD_GalaxyMapNormandy.pcc")" \
        export GalaxyMapNormandy.Default__GalaxyMapNormandyDirector)" > "$SP/director-defaults.txt" \
        || { cat "$SP/director-defaults.txt" >&2; die "could not read the director's class defaults"; }
    grep -qE '^ *bLiveSpike = True' "$SP/director-defaults.txt" || die "the spike build's director has no bLiveSpike TRUE default"
    PROBE_SRC="$HERE/src/spike/GalaxyMapNormandyLiveProbe.uc"
    BASE_SRC="$HERE/src/GalaxyMapNormandyLiveProbeBase.uc"
    lectool compileclass "$(win "$SP/LiveProbe.pcc")" GalaxyMapNormandyLive "$(win "$PROBE_SRC")" \
        --pkg=GalaxyMapNormandy "$(win "$BASE_SRC")" --unforce=GalaxyMapNormandyLive --no-referencer
    cp "$OUT" "$SP/LiveProbe.compile.txt"
    grep -qP '\tClass\tGalaxyMapNormandyLive\.GalaxyMapNormandyLiveProbe\t' "$OUT" || die "the probe class did not compile"
    cp "$BUILD/GalaxyMapNormandy_NOR10.pcc" "$SP/GalaxyMapNormandy_NOR10.plain.pcc"
    mcp export_import "$(json game LE1 sourcePackage "$(win "$SP/LiveProbe.pcc")" export GalaxyMapNormandyLive \
        targetPackage "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")")" > "$SP/nor10-import.json" \
        || { cat "$SP/nor10-import.json" >&2; die "could not copy the probe class into GalaxyMapNormandy_NOR10.pcc"; }
    lectool pkglist "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")"
    cp "$OUT" "$SP/nor10-pkglist.txt"
    grep -qP '^[0-9]+\tClass\tGalaxyMapNormandyLive\.GalaxyMapNormandyLiveProbe\t-\t' "$OUT" \
        || die "no GalaxyMapNormandyLive.GalaxyMapNormandyLiveProbe (not forced) in GalaxyMapNormandy_NOR10.pcc"
    grep -qP '^[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyLiveProbeBase\tF\t' "$OUT" \
        || die "the probe's base is not a forced copy in GalaxyMapNormandy_NOR10.pcc"
    grep -qP '^[0-9]+\tGalaxyMapNormandyDirector\tTheWorld\.PersistentLevel\.GalaxyMapNormandyDirector_0\t' "$OUT" \
        || die "the director actor is gone from GalaxyMapNormandy_NOR10.pcc"
    grep -qP '^-[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyDirector$' "$OUT" \
        || die "the director's class is no longer an import of GalaxyMapNormandy_NOR10.pcc"
    sed 's/^Class GalaxyMapNormandyLiveProbe extends /Class GalaxyMapNormandyLiveProbeOD extends /' "$PROBE_SRC" \
        > "$SP/GalaxyMapNormandyLiveProbeOD.uc"
    grep -q '^Class GalaxyMapNormandyLiveProbeOD extends ' "$SP/GalaxyMapNormandyLiveProbeOD.uc" || die "no class line in $PROBE_SRC"
    lectool compileclass "$(win "$BUILD/GalaxyMapNormandy_Live.pcc")" GalaxyMapNormandyLive "$(win "$SP/GalaxyMapNormandyLiveProbeOD.uc")" \
        --pkg=GalaxyMapNormandy "$(win "$BASE_SRC")" --unforce=GalaxyMapNormandyLive --no-referencer
    cp "$OUT" "$SP/Live.compile.txt"
    grep -qP '\tClass\tGalaxyMapNormandyLive\.GalaxyMapNormandyLiveProbeOD\t' "$OUT" || die "the on-demand probe class did not compile"
    # LEC's own reference check of the three packages, for the record (not a gate: the director's class is an import of
    # the startup package, which no game file holds).
    for f in "$SP/GalaxyMapNormandy_NOR10.plain.pcc" "$BUILD/GalaxyMapNormandy_NOR10.pcc" "$BUILD/GalaxyMapNormandy_Live.pcc"; do
        MELE_LE_DIR="$LE_DIR" WSLENV="MELE_LE_DIR${WSLENV:+:$WSLENV}" "$MELE_LECTOOL_EXE" pkgcheck "$(win "$f")" \
            --allow-import GalaxyMapNormandy.GalaxyMapNormandyDirector --allow-import GalaxyMapNormandy.Default__GalaxyMapNormandyDirector \
            2> /dev/null | tr -d '\r' | sed "s|^|$(basename "$f"): |"
    done > "$SP/pkgcheck.txt" || true
    cat "$SP/pkgcheck.txt"
    lectool compileclass "$(win "$SP/enumcheck.pcc")" GalaxyMapNormandy "${STARTUP_SRCS[@]}" "$(win "$PROBE_SRC")" --no-referencer
    grep -qP '\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyLiveProbe\t' "$OUT" || die "the enum check compile has no probe class"
    BNC_SRC="${MELE_BNC_SRC:-}"
    if [[ -z "$BNC_SRC" ]]; then
        for d in "$HERE/../better-normandy-cockpit-live/src" "$HERE/../better-normandy-cockpit/src"; do
            if [[ -d "$d" ]]; then BNC_SRC="$d"; break; fi
        done
    fi
    python3 -I - "$SP/enumcheck.txt" "$PROBE_SRC" "$HERE/src" ${BNC_SRC:+"$BNC_SRC"} <<'EOF' || die "enum check failed: see $SP/enumcheck.txt"
import pathlib, re, sys
out, probe, *dirs = sys.argv[1:]
def enums(path):
    text = re.sub(r'//[^\n]*', '', pathlib.Path(path).read_text(errors='replace'))
    for m in re.finditer(r'\benum\s+(\w+)\s*\{([^}]*)\}', text):
        yield m.group(1), [v.strip() for v in m.group(2).split(',') if v.strip()]
new = list(enums(probe))
prefixes = sorted({v.split('_')[0] + '_' for _, vals in new for v in vals})
lines = ["new enums (" + probe + "): " + "; ".join(f"{e} {{{', '.join(v)}}}" for e, v in new),
         "prefixes: " + " ".join(prefixes)]
clashes = []
for d in dirs:
    files = sorted(pathlib.Path(d).rglob('*.uc'))
    lines.append(f"{d}: {len(files)} .uc files")
    for f in files:
        if f.resolve() == pathlib.Path(probe).resolve() or f.name == 'GalaxyMapNormandyLiveProbeOD.uc':
            continue
        for e, vals in enums(f):
            used = sorted({v.split('_')[0] + '_' for v in vals})
            lines.append(f"  {f.name} {e}: {len(vals)} values, prefixes {' '.join(used)}")
            for ne, nvals in new:
                if e == ne:
                    clashes.append(f"enum name {e} in {f}")
            for v in vals:
                if any(v.startswith(p) for p in prefixes):
                    clashes.append(f"value {v} of {e} in {f}")
lines.append("clashes: " + (", ".join(clashes) if clashes else "none"))
pathlib.Path(out).write_text("\n".join(lines) + "\n")
print("\n".join(lines[:2] + lines[-1:]))
sys.exit(1 if clashes else 0)
EOF
    [[ -n "$BNC_SRC" ]] || echo "note: no Better Normandy Cockpit sources found: the enum check read only this mod's"
fi

# 6c. Live travel (ai-docs/60-live-travel, design 7.1, lead decision D2; not in the spike build; work files in
# <build>/live):
#  - GalaxyMapNormandyLive, GalaxyMapNormandyRoute and the two views of Stage 1 (GalaxyMapNormandyPlanView: plan mode;
#    GalaxyMapNormandyTripView: a trip on the open map) compiled into a package of their own, under the Package export
#    GalaxyMapNormandyLiveTravel (not forced), with a forced copy of their base GalaxyMapNormandyLiveBase (the game
#    resolves it to the startup package's class, already in memory);
#  - that tree copied into GalaxyMapNormandy_NOR10.pcc (mele-mcp export_import): the classes load with the Normandy, as
#    GalaxyMapNormandy_NOR10.GalaxyMapNormandyLiveTravel.GalaxyMapNormandyLive (the director's LiveClassPath), and
#    nothing of them at boot;
#  - fallback 1, GalaxyMapNormandy_Live.pcc, the same classes in a package the director loads by its path only when the
#    level's class is not found (LiveClassFallbackPath);
#  - lectool pkgcheck of both packages, a gate (errors 0; the director's class is an import of the startup package,
#    which no game file holds);
#  - the enum check (D4): every startup class and both live classes in one compile (live/enumcheck.pcc, never shipped:
#    LEC's enum names are global to a compile), then the live classes' enums and the director's live and audio enums against every
#    other enum of this mod (src/spike left out: the spike's probe declares the design's enums on purpose) and of Better
#    Normandy Cockpit's sources (MELE_BNC_SRC, else the first of ../better-normandy-cockpit-live/src and
#    ../better-normandy-cockpit/src beside this folder): live/enumcheck.txt.
if [[ -z "$SPIKE" ]]; then
    echo "== live travel"
    LV="$BUILD/live"
    mkdir -p "$LV"
    rm -f "$LV/LiveTravel.pcc" "$LV/enumcheck.pcc" "$BUILD/GalaxyMapNormandy_Live.pcc"
    LIVE_CLASSES=(GalaxyMapNormandyLive GalaxyMapNormandyRoute GalaxyMapNormandyPlanView GalaxyMapNormandyTripView
        GalaxyMapNormandyChart GalaxyMapNormandyCourse GalaxyMapNormandyNavigation GalaxyMapNormandyArrival
        GalaxyMapNormandyLanding GalaxyMapNormandyFlightPlan GalaxyMapNormandyOrbits)
    lectool compileclass "$(win "$LV/LiveTravel.pcc")" GalaxyMapNormandyLiveTravel "${LIVE_SRCS[@]}" \
        --pkg=NormandyTravelAPI "${FLIGHT_API[@]}" \
        --pkg=GalaxyMapNormandy "$(win "$LIVE_BASE_SRC")" --unforce=GalaxyMapNormandyLiveTravel --no-referencer
    cp "$OUT" "$LV/LiveTravel.compile.txt"
    for c in "${LIVE_CLASSES[@]}"; do
        grep -qP "\tClass\tGalaxyMapNormandyLiveTravel\.$c\t" "$OUT" || die "the live class $c did not compile"
    done
    mcp export_import "$(json game LE1 sourcePackage "$(win "$LV/LiveTravel.pcc")" export GalaxyMapNormandyLiveTravel \
        targetPackage "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")")" > "$LV/nor10-import.json" \
        || { cat "$LV/nor10-import.json" >&2; die "could not copy the live classes into GalaxyMapNormandy_NOR10.pcc"; }
    lectool pkglist "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")"
    cp "$OUT" "$LV/nor10-pkglist.txt"
    grep -qP '^[0-9]+\tClass\tNormandyTravelAPI\.NormandyFlightPlanV1\tF\t' "$OUT" \
        || die "the Normandy level lacks the optional flight plan interface"
    grep -qP '^[0-9]+\tClass\tNormandyTravelAPI\.NormandyFlightPlanV2\tF\t' "$OUT" \
        || die "the Normandy level lacks the system clock interface"
    grep -qP '^[0-9]+\tClass\tNormandyTravelAPI\.NormandyFlightPlanV3\tF\t' "$OUT" \
        || die "the Normandy level lacks the lunar orbit interface"
    for c in "${LIVE_CLASSES[@]}"; do
        grep -qP "^[0-9]+\tClass\tGalaxyMapNormandyLiveTravel\.$c\t-\t" "$OUT" \
            || die "no GalaxyMapNormandyLiveTravel.$c (not forced) in GalaxyMapNormandy_NOR10.pcc"
    done
    grep -qP '^[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyLiveBase\tF\t' "$OUT" \
        || die "the live classes' base is not a forced copy in GalaxyMapNormandy_NOR10.pcc"
    grep -qP '^[0-9]+\tGalaxyMapNormandyDirector\tTheWorld\.PersistentLevel\.GalaxyMapNormandyDirector_0\t' "$OUT" \
        || die "the director actor is gone from GalaxyMapNormandy_NOR10.pcc"
    grep -qP '^-[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyDirector$' "$OUT" \
        || die "the director's class is no longer an import of GalaxyMapNormandy_NOR10.pcc"
    ! grep -qP '^[0-9]+\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyDirector\t' "$OUT" \
        || die "GalaxyMapNormandy_NOR10.pcc carries a copy of the director's class"
    # The level with its three trees: one forced copy each of the three bases they build on, and no other startup class.
    for c in GalaxyMapNormandyLinesBase GalaxyMapNormandyRelayBase GalaxyMapNormandyLiveBase; do
        [[ "$(grep -cP "^[0-9]+\tClass\tGalaxyMapNormandy\.$c\tF\t" "$OUT")" == 1 ]] \
            || die "GalaxyMapNormandy_NOR10.pcc does not hold exactly one forced copy of $c (see $LV/nor10-pkglist.txt)"
    done
    bad="$(awk -F'\t' '$1 > 0 && $2 == "Class" && index($3, "GalaxyMapNormandy.") == 1 && $3 != "GalaxyMapNormandy.GalaxyMapNormandyLinesBase" \
        && $3 != "GalaxyMapNormandy.GalaxyMapNormandyRelayBase" && $3 != "GalaxyMapNormandy.GalaxyMapNormandyLiveBase" { printf "%s ", $3 }' "$OUT")"
    [[ -z "$bad" ]] || die "GalaxyMapNormandy_NOR10.pcc carries a copy of the startup class(es) $bad (see $LV/nor10-pkglist.txt)"
    NOR10_SIZE="$(awk -F'\t' '$1 > 0 { s += $6 } END { print s + 0 }' "$OUT")"
    LIVE_SIZE="$(awk -F'\t' '$1 > 0 && (index($3, "GalaxyMapNormandyLiveTravel") == 1 || index($3, "NormandyTravelAPI") == 1 \
        || index($3, "GalaxyMapNormandy.GalaxyMapNormandyLiveBase") == 1 || index($3, "GalaxyMapNormandy.Default__GalaxyMapNormandyLiveBase") == 1) { s += $6 } END { print s + 0 }' "$OUT")"
    lectool compileclass "$(win "$BUILD/GalaxyMapNormandy_Live.pcc")" GalaxyMapNormandyLiveTravel "${LIVE_SRCS[@]}" \
        --pkg=NormandyTravelAPI "${FLIGHT_API[@]}" \
        --pkg=GalaxyMapNormandy "$(win "$LIVE_BASE_SRC")" --unforce=GalaxyMapNormandyLiveTravel --no-referencer
    cp "$OUT" "$LV/Live.compile.txt"
    grep -qP '\tClass\tGalaxyMapNormandyLiveTravel\.GalaxyMapNormandyLive\t' "$OUT" || die "the on-demand live class did not compile"
    for f in "$BUILD/GalaxyMapNormandy_NOR10.pcc" "$BUILD/GalaxyMapNormandy_Live.pcc"; do
        MELE_LE_DIR="$LE_DIR" WSLENV="MELE_LE_DIR${WSLENV:+:$WSLENV}" "$MELE_LECTOOL_EXE" pkgcheck "$(win "$f")" \
            --allow-import GalaxyMapNormandy.GalaxyMapNormandyDirector --allow-import GalaxyMapNormandy.Default__GalaxyMapNormandyDirector \
            2> /dev/null | tr -d '\r' | sed "s|^|$(basename "$f"): |"
    done > "$LV/pkgcheck.txt" || true
    cat "$LV/pkgcheck.txt"
    [[ "$(grep -cE 'pkgcheck .*, errors 0$' "$LV/pkgcheck.txt")" == 2 ]] || die "pkgcheck of the live packages is not clean: see $LV/pkgcheck.txt"
    lectool compileclass "$(win "$LV/enumcheck.pcc")" GalaxyMapNormandy "${STARTUP_SRCS[@]}" "${LIVE_SRCS[@]}" "${FLIGHT_API[@]}" --no-referencer
    grep -qP '\tClass\tGalaxyMapNormandy\.GalaxyMapNormandyLive\t' "$OUT" || die "the enum check compile has no live class"
    BNC_SRC="${MELE_BNC_SRC:-}"
    if [[ -z "$BNC_SRC" ]]; then
        for d in "$HERE/../better-normandy-cockpit-live/src" "$HERE/../better-normandy-cockpit/src"; do
            if [[ -d "$d" ]]; then BNC_SRC="$d"; break; fi
        done
    fi
    for api in NormandyFlightPlanV1 NormandyFlightPlanV2 NormandyFlightPlanV3; do
        if [[ -n "$BNC_SRC" && -f "$BNC_SRC/$api.uc" ]]; then
            cmp "$HERE/src/$api.uc" "$BNC_SRC/$api.uc" || die "flight plan interface mismatch ($api)"
        fi
    done
    python3 -I - "$LV/enumcheck.txt" "$HERE/src" "$HERE/src/GalaxyMapNormandyLive.uc" "$HERE/src/GalaxyMapNormandyRoute.uc" \
        "$HERE/src/GalaxyMapNormandyPlanView.uc" "$HERE/src/GalaxyMapNormandyTripView.uc" \
        "$HERE/src/GalaxyMapNormandyDirector.uc" ${BNC_SRC:+"$BNC_SRC"} <<'PYEOF' || die "enum check failed: see $LV/enumcheck.txt"
import pathlib, re, sys
out, gmn, live, route, planview, tripview, director, *others = sys.argv[1:]
def enums(path):
    text = re.sub(r'//[^\n]*', '', pathlib.Path(path).read_text(errors='replace'))
    for m in re.finditer(r'\benum\s+(\w+)\s*\{([^}]*)\}', text):
        yield m.group(1), [v.strip() for v in m.group(2).split(',') if v.strip()]
def prefix(v):
    return v.split('_')[0] + '_'
livefiles = [live, route, planview, tripview] + [pathlib.Path(gmn) / ('GalaxyMapNormandy' + name + '.uc')
    for name in ('Chart', 'Course', 'Navigation', 'Arrival', 'Landing')]
new = [(f, e, v) for f in livefiles for e, v in enums(f)]
director_enums = {'ELiveLink', 'ECabinAudio'}
new += [(director, e, v) for e, v in enums(director) if e in director_enums]
lines = ["new enums: " + "; ".join(f"{pathlib.Path(f).name} {e} {{{', '.join(v)}}}" for f, e, v in new)]
clashes = []
seen = {}
for f, e, vals in new:
    for p in sorted({prefix(v) for v in vals}):
        if p in seen and seen[p] != e:
            clashes.append(f"prefix {p} in both {seen[p]} and {e}")
        seen[p] = e
lines.append("prefixes: " + " ".join(sorted(seen)))
newfiles = {pathlib.Path(f).resolve() for f in livefiles}
for d in [gmn] + others:
    root = pathlib.Path(d)
    files = sorted(f for f in root.rglob('*.uc') if 'spike' not in f.relative_to(root).parts)
    lines.append(f"{d}: {len(files)} .uc files (src/spike left out)")
    for f in files:
        if f.resolve() in newfiles:
            continue
        for e, vals in enums(f):
            if f.resolve() == pathlib.Path(director).resolve() and e in director_enums:
                continue
            lines.append(f"  {f.name} {e}: {len(vals)} values, prefixes {' '.join(sorted({prefix(v) for v in vals}))}")
            for _, ne, _ in new:
                if e == ne:
                    clashes.append(f"enum name {e} in {f}")
            for v in vals:
                if prefix(v) in seen:
                    clashes.append(f"value {v} of {e} in {f}")
lines.append("clashes: " + (", ".join(clashes) if clashes else "none"))
pathlib.Path(out).write_text("\n".join(lines) + "\n")
print("\n".join(lines[:2] + lines[-1:]))
sys.exit(1 if clashes else 0)
PYEOF
    [[ -n "$BNC_SRC" ]] || echo "note: no Better Normandy Cockpit sources found: the enum check read only this mod's"
    echo "live travel: GalaxyMapNormandy_NOR10.pcc DataSize $NOR10_SIZE bytes, of which the live classes $LIVE_SIZE"
    echo "$NOR10_SIZE $LIVE_SIZE" > "$LV/nor10-datasize.txt"
fi

# 7. The M3 mod folder: the files of mod/ that git sees, the packages, and LICENSE and NOTICE in a LICENSE folder.
# moddesc.ini's [UPDATES] section makes M3's deployment put the LICENSE folder and README.txt in the 7z beside the mod;
# M3 never installs them into the game, and it refuses to load the mod when one is missing.
echo "== dist"
rm -rf "$DIST"
mkdir -p "$DIST/LICENSE"
mod_files > "$BUILD/mod_files"
while IFS= read -r -d '' f; do
    mkdir -p "$(dirname "$DIST/$f")"
    cp "$HERE/mod/$f" "$DIST/$f"
done < "$BUILD/mod_files"
[[ -f "$DIST/moddesc.ini" ]] || die "no moddesc.ini among the files of mod/ that git sees"
if in_git "$HERE"; then
    git -C "$HERE" ls-files --others --ignored --exclude-standard -- mod | sed 's/^/note: left out, git ignores it: /'
fi
cp "$HERE/LICENSE" "$HERE/NOTICE" "$DIST/LICENSE/"
cp "$BUILD"/{Startup_MOD_GalaxyMapNormandy,ModSettings_Submenus_GalaxyMapNormandy,GalaxyMapNormandy_NOR10,GalaxyMapNormandy_SFX}.pcc "$TLK"/*.pcc "$COOKED/"
cp "$BUILD/GalaxyMapNormandy_Live.pcc" "$COOKED/"
echo "built $(win "$DIST") (modver $modver)"
ls -l "$COOKED" | tail -n +2
if [[ -n "$SPIKE" ]]; then
    echo "$BOOT" > "$BUILD/spike/bootmem.txt"
    # The second mod folder: the same, but GalaxyMapNormandy_NOR10.pcc without the probe class (S8's level route), for a
    # tester whose Normandy will not load with it. Fallback 1 still runs from it.
    PLAIN="$BUILD/dist-plain/Galaxy Map Normandy"
    rm -rf "$BUILD/dist-plain"
    mkdir -p "$BUILD/dist-plain"
    cp -r "$DIST" "$PLAIN"
    cp "$BUILD/spike/GalaxyMapNormandy_NOR10.plain.pcc" "$PLAIN/DLC_MOD_GalaxyMapNormandy/CookedPCConsole/GalaxyMapNormandy_NOR10.pcc"
    echo "built $(win "$PLAIN") (no probe class in the level)"
fi

# 8. What each language shows, read from the mod folder as the game reads it: for each of LE1's 13 text codes and both
# genders, the file each GlobalTalkTable line loads and the table that answers each id the mod defines or uses. Only the
# base game and this mod count (installed false), so another mod on this machine changes nothing, and the text must be
# src/tlk's. An error or a warning stops the build, since a release must have none: a string that shows empty, words
# other than src/tlk's, Cyrillic or Japanese letters in a Latin-script language, a male table that differs from the
# female one, or two codes of one language (RA and RU) that differ, as in the Russian report of 2026-11-28. Infos, such
# as the mod's name in English in every language, are only printed.
echo "== strings shown"
# An older toolkit has no strings_shown: mcp_call.py then says "Unknown tool" on stderr and prints nothing.
status=0
mcp strings_shown "$(json game LE1 mod "$(win "$DIST")" installed:= false expect "$(win "$HERE/src/tlk")" limit:= 200)" \
    > "$BUILD/strings_shown.json" 2> "$BUILD/strings_shown.err" || status=$?
cat "$BUILD/strings_shown.err" >&2
if (( status != 0 )); then
    grep -q "Unknown tool: 'strings_shown'" "$BUILD/strings_shown.err" && die "the toolkit has no strings_shown tool: the toolkit needs strings_shown"
    cat "$BUILD/strings_shown.json" >&2
    die "strings_shown failed (above)"
fi
# Exit 1: errors or warnings. Exit 2: the tool printed nothing, or not the result this step reads (an older strings_shown).
python3 -I - "$BUILD/strings_shown.json" <<'EOF' || status=$?
import json, sys
sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")
path = sys.argv[1]
text = open(path, encoding="utf-8", errors="replace").read()
try:
    r = json.loads(text)
    if not isinstance(r, dict):
        raise ValueError("not a JSON object")
    missing = [k for k in ("findings", "errors", "warnings", "infos", "ids") if k not in r]
    if missing:
        raise ValueError("no " + ", ".join(missing))
    if not isinstance(r["findings"], list) or not all(isinstance(f, dict) for f in r["findings"]):
        raise ValueError("findings is not a list of objects")
    if not all(type(r[k]) is int for k in ("errors", "warnings", "infos", "ids")):
        raise ValueError("errors, warnings, infos and ids are not all numbers")
except ValueError as e:
    print(f"{path}: {e}" + (f". It holds:\n{text[:2000]}" if text.strip() else ": it is empty"), file=sys.stderr)
    sys.exit(2)
for f in r["findings"]:
    codes = " ".join(map(str, f.get("codes") or [])) or "-"
    print(f'{f.get("severity") or "?"} {f.get("check") or "?"} {f.get("id") or "-"} [{codes}] {f.get("gender") or "-"}: {f.get("message") or ""}')
total = r["errors"] + r["warnings"] + r["infos"]
if total > len(r["findings"]):
    print(f"(the first {len(r['findings'])} of {total} findings)")
print(f'strings shown: {r["ids"]} ids, {r["errors"]} errors, {r["warnings"]} warnings, {r["infos"]} infos, {r.get("seconds", "?")} s')
sys.exit(1 if r["errors"] or r["warnings"] else 0)
EOF
case $status in
    0) ;;
    1) die "strings_shown found errors or warnings (above): a release must have none" ;;
    2) die "strings_shown printed no result (above): the toolkit needs strings_shown" ;;
    *) die "the strings_shown check stopped (exit $status, above)" ;;
esac

# 9. dist/build.stamp, written last so that a build that stops leaves none. scripts/release.sh checks it against the
# repo, the toolkit and dist/Galaxy Map Normandy. A dirty count is "changed" when the folder changed during the build.
read -r mod_commit mod_dirty _ <<< "$mod_state"
[[ "$(git_state "$HERE")" == "$mod_state" ]] || mod_dirty=changed
read -r kit_commit kit_dirty _ <<< "$kit_state"
[[ "$(git_state "$TOOLKIT")" == "$kit_state" ]] || kit_dirty=changed
files="$(manifest_hash "$DIST")"
printf '%s\n' "modver=$modver" "mod_commit=$mod_commit" "mod_dirty=$mod_dirty" "toolkit_commit=$kit_commit" \
    "toolkit_dirty=$kit_dirty" "le1cp=$le1cp" "files=$files" > "$DIST_ROOT/build.stamp.tmp"
sed 's/^/stamp: /' "$DIST_ROOT/build.stamp.tmp"
mv "$DIST_ROOT/build.stamp.tmp" "$DIST_ROOT/build.stamp"
rm -rf "$BACKUPS"
