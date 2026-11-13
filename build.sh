#!/usr/bin/env bash
# Build Galaxy Map Normandy from this repo's sources and the player's own game files, then put the M3 mod folder in
# dist/Galaxy Map Normandy (moddesc.ini at its root) and what it was built from in dist/build.stamp. Install that folder
# with ME3Tweaks Mod Manager, game closed.
#   ./build.sh            build everything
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
[[ "$BUILD" != "$HERE" && "$HERE/" != "$BUILD/"* ]] || { echo "build.sh: MELE_BUILD=${MELE_BUILD:-build}: invalid build folder" >&2; exit 1; }
for d in src mod scripts docs dist; do
    [[ "$BUILD/" != "$HERE/$d/"* ]] || { echo "build.sh: MELE_BUILD=${MELE_BUILD:-build}: cannot be inside $d/" >&2; exit 1; }
done
if [[ "$BUILD" == "$HERE/build" ]]; then DIST_ROOT="$HERE/dist"; else DIST_ROOT="$BUILD/dist"; fi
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
mkdir -p "$BUILD/sound"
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

# 1. Startup_MOD_GalaxyMapNormandy.pcc: the classes, loaded at startup through AutoLoad.ini.
echo "== classes"
lectool compileclass "$(win "$BUILD/Startup_MOD_GalaxyMapNormandy.pcc")" GalaxyMapNormandy \
    "$(win "$HERE/src/GalaxyMapNormandySettings.uc")" "$(win "$HERE/src/GalaxyMapNormandyShipLight.uc")" \
    "$(win "$HERE/src/GalaxyMapNormandyRelay.uc")" "$(win "$HERE/src/GalaxyMapNormandySink.uc")" \
    "$(win "$HERE/src/GalaxyMapNormandyDirector.uc")"
grep -E '^log:|\sClass\s' "$OUT" || true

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

# 4. GalaxyMapNormandy_NOR10.pcc: an empty level with one director actor, sideloaded with the Normandy by LE1CP.
echo "== level"
rm -f "$BUILD/GalaxyMapNormandy_NOR10.pcc"
mcp level_new "$(json game LE1 path "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")")" \
    > "$BUILD/level_new.json" || { cat "$BUILD/level_new.json" >&2; die "level_new failed"; }
lectool addactor "$(win "$BUILD/GalaxyMapNormandy_NOR10.pcc")" GalaxyMapNormandy GalaxyMapNormandyDirector
cat "$OUT"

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
    "$SR1_UINDEX" "$TRAIL_UINDEX" "$(win "$SFX_LOG")" <<'PY' | lectool_batch --sequential || die "lectool sfx batch failed"
import json, sys, wave
le1, le3, sfx, s_win, v_win, manifest, whoosh_wav, loop_wav, sr1, trail, log = sys.argv[1:12]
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
PY
for f in "$SFX_LOG"/*.log; do tr -d '\r' < "$f" > "$f.tmp" && mv "$f.tmp" "$f"; done
grep -E '^wave' "$SFX_LOG/whoosh.log" || true
while IFS=$'\t' read -r name file ch n vol mode; do
    grep -E '^wave' "$SFX_LOG/var_$name.log" | grep -F "$name:" \
        || die "lectool gave $name no wave of its own: the toolkit needs buildsound --unique-wave"
done < "$V/manifest.tsv"
grep -E '^wave' "$SFX_LOG/loop.log" || true
if grep -E 'BROKEN' "$SFX_LOG/portmesh.log"; then die "broken material in the SR-1 port"; fi
grep -E '^BIOG_NOR\.StarsCube01_Tex	6 faces 256x256 PF_DXT1' "$SFX_LOG/cubeshrink.log" || die "the star cube map is still whole: the toolkit needs cubeshrink"
grep -E '^[0-9]+	ParticleSystem	EngineTrail	' "$SFX_LOG/portfx.log" || die "no EngineTrail: the toolkit needs portfx, or export $TRAIL_UINDEX is not Normandy_Engine_Trails"
# The mass relay in system view (GalaxyMapNormandyRelay loads each piece by its path when it first shows the relay): LE1's
# model and Ilos's ring glow, each with its materials and textures. The new name says nothing about the source, so the
# package each one brings along is the check that the export number still points at it.
lectool portmesh "$LE1\\NOR10_01_DS2_Flyby_CIN.pcc" "$RELAY_BODY_UINDEX" "$SFX" MassRelay_VEH
if grep -E 'BROKEN' "$OUT"; then die "broken material in the relay model port"; fi
grep -E '^[0-9]+	SkeletalMesh	MassRelay_VEH	' "$OUT" && grep -qE '^[0-9]+	Package	BIOG_VEH_MassRelay	' "$OUT" \
    || die "export $RELAY_BODY_UINDEX of NOR10_01_DS2_Flyby_CIN.pcc is not BIOG_VEH_MassRelay.VEH_MassRelay_MDL"
lectool portmesh "$LE1\\BIOA_LOS50_06_LAY.pcc" "$RELAY_GLOW_UINDEX" "$SFX" RelayGlow_PS
if grep -E 'BROKEN' "$OUT"; then die "broken material in the relay glow port"; fi
grep -E '^[0-9]+	ParticleSystem	RelayGlow_PS	' "$OUT" && grep -qE '^[0-9]+	Package	BIOG_V_Cin_MassRelay	' "$OUT" \
    || die "export $RELAY_GLOW_UINDEX of BIOA_LOS50_06_LAY.pcc is not BIOG_V_Cin_MassRelay.Particles.RingActivation"
# The material LE2's galaxy map draws its relay's rings with, from LE3's map, which holds the same one (LE2's can't be
# ported to LE1, LE3's can): 02_rings_INST, its parent, textures and shaders. Ilos's own material fades a sprite out
# wherever something solid stands within some tens of units behind it, which at the map's scale is the whole hub: the
# rings would show only round the model's outline. The parent has that distance as a parameter, Depth, and LE2's
# instance sets it to -1 for the map, so the rings draw over the model behind them and the parts in front cut them, as
# in LE2.
lectool portfx "$LE3\\BioA_Nor_203aGalaxyMap.pcc" "$RELAY_RINGS_MAT_UINDEX" "$SFX" RelayRings_Mat
grep -E '^[0-9]+	MaterialInstanceConstant	RelayRings_Mat	' "$OUT" \
    && grep -qE '^[0-9]+	Material	BioVFX_Cin_MassRelay\.Materials\.02_rings	' "$OUT" \
    || die "export $RELAY_RINGS_MAT_UINDEX of LE3's BioA_Nor_203aGalaxyMap.pcc is not" \
        "BioVFX_Env_Galaxymap.Materials.02_rings_INST"
uindex() { awk -F'\t' -v c="$1" -v n="$2" '$2 == c && $3 == n { print $1 }' "$OUT"; }
RINGS_MAT="$(uindex MaterialInstanceConstant RelayRings_Mat)"
# The rings that grow out of the relay's core (GalaxyMapNormandyRelay.MakeGlow) are Ilos's glow with the expanding
# rings (ParticleSpriteEmitter_1) of LE2's galaxy map (Mass_Relay_Mini in LE2_MAP draws Ilos's first and third
# emitters, rescaled), drawn with the material above. The soft glow (ParticleSpriteEmitter_0) is off: LE1 draws LE2's
# soft-glow material white whatever the particles' colour, Ilos's own one shows only round the model's outline, and the
# user had it removed on 2026-11-13. An emitter is turned off by its RequiredModule's bEnabled: when the file loads, LE1
# copies that flag into each of the emitter's LOD levels, so a LOD level's own bEnabled in the file counts for nothing.
# The flag is absent from the file (true) until set, so it is set true then false, which stores it whatever the tool
# takes an absent flag for. The second ring flipbook (ParticleSpriteEmitter_2) and the sparks (ParticleSpriteEmitter_3)
# stay on, as Ilos has them: every look of the relay the user saw had them, and off they make the hub whiter. The
# rings get LE2's values where Ilos's differ: sprites 200 to 400 units wide at birth (in X only, as LE2 stores it: both
# games draw these sprites square, from X), 5 a second (not 8), overbright blue, between (0.074, 0.133, 5) and
# (0.074, 0.5, 2). Their lifetime (1-2 s), growth (x5 in X) and fade are already LE2's.
# mele-mcp keeps a copy of the file before each edit; here they go to build/.
mcpe() { MELE_BACKUP_DIR="$(win "$BUILD/mcp-backups")" mcp "$@"; }
python3 -I - "$SFX" "$RINGS_MAT" > "$BUILD/relayglow.set.args" <<'EOF'
import json, sys
package, rings_mat = sys.argv[1:3]
if not rings_mat.isdigit():
    sys.exit("no export number for RelayRings_Mat")
g = "RelayGlow_PS."
changes = []
# The soft glow's RequiredModule (its LOD levels name it).
changes.append((g + "ParticleModuleRequired_0", "bEnabled", "True"))
changes.append((g + "ParticleModuleRequired_0", "bEnabled", "False"))
changes.append((g + "ParticleModuleRequired_3", "Material", "#" + rings_mat))
changes.append(("RelayRings_Mat", "ScalarParameterValues[0].ParameterValue", "-1.0"))
for i, v in enumerate((200.0, 400.0, 200.0, 400.0)):
    for axis, w in zip("XYZ", (v, 0.0, 0.0)):
        changes.append((g + "ParticleModuleSize_3", "StartSizeRw.LookupTable[%d].%s" % (i, axis), str(w)))
changes.append((g + "ParticleModuleSize_3", "StartSizeRw.LookupTableMinOut", "0.0"))
changes.append((g + "ParticleModuleSize_3", "StartSizeRw.LookupTableMaxOut", "400.0"))
for i in range(4):
    changes.append((g + "ParticleModuleSpawn_9833", "Rate.LookupTable[%d]" % i, "5.0"))
for i, rgb in enumerate((("0.0738279969", "0.133", "5.0"), ("0.0738279969", "0.5", "2.0"))):
    for axis, v in zip("XYZ", rgb):
        changes.append((g + "ParticleModuleColorOverLife_3", "ColorOverLifeRw.LookupTable[%d].%s" % (i, axis), v))
changes.append((g + "ParticleModuleColorOverLife_3", "ColorOverLifeRw.LookupTableMaxOut", "5.0"))
print(json.dumps({"game": "LE1", "package": package,
                  "changes": [{"export": e, "propertyPath": p, "value": v} for e, p, v in changes]}))
EOF
mcpe export_set_batch "$(cat "$BUILD/relayglow.set.args")" > "$BUILD/relayglow.set.json" \
    || { cat "$BUILD/relayglow.set.json" >&2
         die "could not trim RelayGlow_PS to LE2's relay core: Ilos's glow changed shape"; }
# Read back: the soft glow's RequiredModule stores bEnabled false, and it is the one its LOD levels name.
mcp export_get "$(json game LE1 package "$SFX" export RelayGlow_PS.ParticleModuleRequired_0)" > "$BUILD/relayglow.req0.txt" \
    || die "could not read RelayGlow_PS.ParticleModuleRequired_0 back"
grep -qE '^ *bEnabled = False' "$BUILD/relayglow.req0.txt" \
    || die "the soft glow of RelayGlow_PS is still on: ParticleModuleRequired_0 stores no bEnabled false"
mcp export_get "$(json game LE1 package "$SFX" export RelayGlow_PS.ParticleSpriteEmitter_0.ParticleLODLevel_0)" \
    > "$BUILD/relayglow.lod0.txt" || die "could not read the soft glow's LOD level back"
grep -qE "RequiredModule = .*'RelayGlow_PS\.ParticleModuleRequired_0'" "$BUILD/relayglow.lod0.txt" \
    || die "ParticleModuleRequired_0 is not the soft glow's: Ilos's glow changed shape"
# Read back: the instance still names Depth (the parameter the -1 above is for).
mcp export_get "$(json game LE1 package "$SFX" export RelayRings_Mat)" > "$BUILD/RelayRings_Mat.txt" \
    || die "could not read RelayRings_Mat back"
grep -q 'ParameterName = Depth' "$BUILD/RelayRings_Mat.txt" && grep -qE 'ParameterValue = -1' "$BUILD/RelayRings_Mat.txt" \
    || die "RelayRings_Mat has no Depth of -1: LE3's 02_rings_INST changed shape"
# The relay's flare: LE2's star rays and soft ring. Materials don't cross games, pixels do: each sprite's top mip, made
# grey so that the flare row's tint sets the colour, at 256. addtexture stores DXT5 and not sRGB, as LE1's own flare
# sprites are drawn, so the pixels are darkened first (gamma 2.2). Never --argb: art at 4 bytes a pixel breaks the
# startup-memory rule, even in this package that loads only with the map.
R="$BUILD/relay"
rm -rf "$R"
mkdir -p "$R"
GREY=colorchannelmixer=.299:.587:.114:0:.299:.587:.114:0:.299:.587:.114:0
UNDO="lutrgb=r='255*pow(val/255,2.2)':g='255*pow(val/255,2.2)':b='255*pow(val/255,2.2)'"
for sprite in "$RELAY_RAYS RelayFlare_Rays" "$RELAY_RING RelayFlare_Ring"; do
    read -r src name <<< "$sprite"
    LECGAME=LE2 lectool texpng "$LE2_MAP" "$src" "$(win "$R/${name}_le2.png")"
    [[ -f "$R/${name}_le2.png" ]] || die "lectool wrote no picture of $src from $LE2_MAP"
    ff -i "$R/${name}_le2.png" -vf "format=rgba,$GREY,scale=256:256,$UNDO" -pix_fmt rgba "$R/$name.png"
    lectool addtexture "$SFX" "$name" "$(win "$R/$name.png")"
    grep -E "^[0-9]+	$name	256x256	" "$OUT" || die "lectool added no $name: the toolkit needs addtexture"
done
# The relay's glowing core (GalaxyMapNormandyRelay.MakeCore), under the rings above: a copy of the engine trail,
# RelayCore, with its halo and hot core and without its beam, both made a paler cyan-blue than the engines' deep blue.
# Nothing new is ported: the copy draws with the trail's own material.
CORE_JSON="$BUILD/relaycore.json"
python3 -I -c 'import json, sys; print(json.dumps({"game": "LE1", "package": sys.argv[1], "export": "EngineTrail",
    "addToLevelActors": False}))' "$SFX" > "$BUILD/relaycore.args"
mcpe export_clone "$(cat "$BUILD/relaycore.args")" > "$CORE_JSON" || { cat "$CORE_JSON" >&2; die "could not copy EngineTrail"; }
CORE_COPY="$(python3 -I -c 'import json, sys; c = json.load(open(sys.argv[1]))["copy"]; print(c["uIndex"])' "$CORE_JSON")" \
    || die "export_clone gave no copy: $(cat "$CORE_JSON")"
mcpe export_rename "$(json game LE1 package "$SFX" export "$CORE_COPY" newName RelayCore)" > "$BUILD/relaycore.rename.json" \
    || { cat "$BUILD/relaycore.rename.json" >&2; die "could not name the copy of EngineTrail RelayCore"; }
# The beam is the third emitter (ParticleSpriteEmitter_8, a mesh emitter that the Size parameter stretches): off, by
# bEnabled false on its RequiredModule, ParticleModuleRequired_517 (LE1 copies that flag into the emitter's LOD levels
# when the file loads, so their own flag in the file counts for nothing; set true then false so that it is stored). With
# no Size the beam drew nothing anyway (tested 2026-11-13). The wide faint halo (the first emitter, ColorOverLife_0) and the bright hot core (the second,
# ColorOverLife_2, drawn at 50 times its colour) become cyan-blue, brighter in blue than in green and red: the core's
# centre reads near white, its edge blue, and the rings in front of it still show, as in LE2.
python3 -I - "$SFX" > "$BUILD/relaycore.set.args" <<'EOF'
import json, sys
c = "RelayCore."
changes = [
    (c + "ParticleModuleRequired_517", "bEnabled", "True"),
    (c + "ParticleModuleRequired_517", "bEnabled", "False"),
]
for module, rgb in (("ParticleModuleColorOverLife_0", (0.6, 1.5, 3.6)), ("ParticleModuleColorOverLife_2", (0.6, 1.5, 3.0))):
    for axis, v in zip("XYZ", rgb):
        changes.append((c + module, "ColorOverLifeRw.LookupTable[0]." + axis, str(v)))
    changes.append((c + module, "ColorOverLifeRw.LookupTableMinOut", str(min(rgb))))
    changes.append((c + module, "ColorOverLifeRw.LookupTableMaxOut", str(max(rgb))))
print(json.dumps({"game": "LE1", "package": sys.argv[1],
                  "changes": [{"export": e, "propertyPath": p, "value": v} for e, p, v in changes]}))
EOF
mcpe export_set_batch "$(cat "$BUILD/relaycore.set.args")" > "$BUILD/relaycore.set.json" \
    || { cat "$BUILD/relaycore.set.json" >&2; die "could not set RelayCore's beam and colour: the copy of EngineTrail changed shape"; }
mcp export_get "$(json game LE1 package "$SFX" export RelayCore.ParticleSpriteEmitter_8.ParticleLODLevel_503)" \
    > "$BUILD/relaycore.lod.txt" || die "could not read RelayCore's beam LOD level back"
grep -qE "RequiredModule = .*'RelayCore\.ParticleModuleRequired_517'" "$BUILD/relaycore.lod.txt" \
    || die "ParticleModuleRequired_517 is not RelayCore's beam: the copy of EngineTrail changed shape"
mcp export_get "$(json game LE1 package "$SFX" export RelayCore.ParticleModuleRequired_517)" > "$BUILD/relaycore.req.txt" \
    || die "could not read RelayCore's beam RequiredModule back"
grep -qE '^ *bEnabled = False' "$BUILD/relaycore.req.txt" || die "RelayCore's beam is still on: no bEnabled false stored"
lectool pkglist "$SFX"
grep -qE '^[0-9]+	ParticleSystem	RelayCore	' "$OUT" || die "no ParticleSystem RelayCore in the SFX package"
# The edge's arrows in system view (the director's MakeArrows loads GMN_ExitArrow by its path): ME3's galaxy map arrow,
# Galaxy_Arrow, and its material. The material's one texture, BioVFX_Z_TEXTURES.Gradients.Gradient in LE3's SFXGame.pcc,
# is 64x64 A8R8G8B8 there: a copy at the same path, made DXT5 by addtexture, goes in first, so the port links the
# material to it and copies no art at 4 bytes a pixel. addtexture stores it not sRGB, so its pixels are darkened first
# (gamma 2.2), as the relay's flare sprites are. The engine trail above brought the Gradients package.
A="$BUILD/arrow"
rm -rf "$A"
mkdir -p "$A"
LECGAME=LE3 lectool texpng "$LE3\\SFXGame.pcc" BioVFX_Z_TEXTURES.Gradients.Gradient "$(win "$A/gradient_le3.png")"
[[ -f "$A/gradient_le3.png" ]] || die "lectool wrote no picture of BioVFX_Z_TEXTURES.Gradients.Gradient from LE3's SFXGame.pcc"
ff -i "$A/gradient_le3.png" -vf "format=rgba,$UNDO" -pix_fmt rgba "$A/gradient.png"
cp "$BUILD/GalaxyMapNormandy_NOR10.pcc" "$A/gradient.pcc"
lectool addtexture "$(win "$A/gradient.pcc")" Gradient "$(win "$A/gradient.png")"
grep -E '^[0-9]+	Gradient	64x64	' "$OUT" || die "lectool added no Gradient: the toolkit needs addtexture"
lectool pkglist "$SFX"
grep -qE '^[0-9]+	Package	BioVFX_Z_TEXTURES\.Gradients	' "$OUT" \
    || die "no BioVFX_Z_TEXTURES.Gradients in the SFX package: the engine trail's port changed"
grep -qE '^[0-9]+	Texture2D	BioVFX_Z_TEXTURES\.Gradients\.Gradient	' "$OUT" \
    && die "the SFX package already holds a BioVFX_Z_TEXTURES.Gradients.Gradient: the arrow's would not be ours"
mcpe export_import "$(json game LE1 sourcePackage "$(win "$A/gradient.pcc")" export Gradient targetPackage "$SFX" \
    targetParent BioVFX_Z_TEXTURES.Gradients)" > "$A/gradient.import.json" \
    || { cat "$A/gradient.import.json" >&2; die "could not copy the arrow's Gradient into the SFX package"; }
lectool portfx "$LE3\\BioA_Nor_203aGalaxyMap.pcc" "$ARROW_UINDEX" "$SFX" GMN_ExitArrow
grep -E '^[0-9]+	StaticMesh	GMN_ExitArrow	' "$OUT" \
    && grep -qE '^[0-9]+	Material	BioVFX_Env_Galaxymap\.Materials\.Galaxy_Arrow_mat	' "$OUT" \
    || die "export $ARROW_UINDEX of LE3's BioA_Nor_203aGalaxyMap.pcc is not BioVFX_Env_Galaxymap.Meshes.Galaxy_Arrow"
if grep -E '^copied ' "$OUT"; then die "the arrow's port copied art of its own: only the mesh and its material belong to it"; fi
mcp export_get "$(json game LE1 package "$SFX" export BioVFX_Z_TEXTURES.Gradients.Gradient)" > "$A/gradient.get.txt" \
    || die "could not read the arrow's Gradient back"
grep -qE 'Format = EPixelFormat\.PF_DXT5' "$A/gradient.get.txt" || die "the arrow's Gradient is not DXT5 in the SFX package"
mcp export_refs "$(json game LE1 package "$SFX" export BioVFX_Z_TEXTURES.Gradients.Gradient)" > "$A/gradient.refs.txt" \
    || die "could not list what uses the arrow's Gradient"
grep -q 'Galaxy_Arrow_mat' "$A/gradient.refs.txt" || die "Galaxy_Arrow_mat does not draw with the DXT5 Gradient: the port made its own"
# The ship's materials and textures load under the game's own paths (BIOG_NOR.Base.VEH_NOR_Diff_Stack), as forced
# exports, the way the game's levels store them. The game then uses its own copy when one is in memory, and a texture
# override that repaints the Normandy (M3's .m3to, matched by full path, as in Alliance Vehicle Consistency) reaches
# ours too. The cube map is ours (smaller), so it moves out to the top level, under the file's name. This comes after
# portfx and the relay's portmesh, which clear ForcedExport on every export of the file.
lectool forcepackage "$SFX" BIOG_NOR --move-out BIOG_NOR.StarsCube01_Tex
grep -E '^top	[0-9]+	Package	BIOG_NOR	forced	' "$OUT" || die "the SR-1's materials are not under the game's paths: the toolkit needs forcepackage"
# Read back from the saved file: every export under BIOG_NOR is still forced. A port that ran after forcepackage would
# clear the flag with no error of its own and undo v1.5's fix for retexture mods, so this stays the last check of step 6.
lectool pkglist "$SFX"
awk -F'\t' '$1 > 0 && ($3 == "BIOG_NOR" || index($3, "BIOG_NOR.") == 1) { n++; if ($4 != "F") bad++ }
    END { exit !(n > 0 && bad == 0) }' "$OUT" \
    || die "BIOG_NOR is not forced in the saved GalaxyMapNormandy_SFX.pcc: every port must come before forcepackage"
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
echo "built $(win "$DIST") (modver $modver)"
ls -l "$COOKED" | tail -n +2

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
