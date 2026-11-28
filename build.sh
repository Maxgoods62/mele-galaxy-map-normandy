#!/usr/bin/env bash
# Build Galaxy Map Normandy from this repo's sources and the player's own game files, then put the M3 mod folder in
# dist/Galaxy Map Normandy (moddesc.ini at its root) and what it was built from in dist/build.stamp. Install that folder
# with ME3Tweaks Mod Manager, game closed.
#   ./build.sh            build everything
# Runs in WSL. The tools are Windows programs: lectool and mele-mcp are built from the toolkit (MELE_TOOLKIT) into
# build/tools, vgmstream decodes the LE3 travel sound. Settings come from the environment or from build.env (not in
# git, see build.env.example). Nothing is written outside build/ and dist/; the game files are only read.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$HERE/build.env" ]]; then . "$HERE/build.env"; fi

TOOLKIT="${MELE_TOOLKIT:-$HERE/../../mele-maxgoods-toolkit}"
# The toolkit commit a release is built with: scripts/release.sh refuses a build from any other. A test build at another
# commit only gets a note. It is set here, so build.env can't change it.
TOOLKIT_COMMIT=c5a1aa4d05a6df94f20563b596a763b20e1487d4
DOTNET="${MELE_DOTNET:-dotnet.exe}"
VGMSTREAM="${MELE_VGMSTREAM:-vgmstream-cli}"
LE_DIR="${MELE_LE_DIR:?set MELE_LE_DIR to the Legendary Edition folder, as a Windows path}"
LE1="$LE_DIR\\Game\\ME1\\BioGame\\CookedPCConsole"
LE3="$LE_DIR\\Game\\ME3\\BioGame\\CookedPCConsole"
BUILD="$HERE/build"
DIST="$HERE/dist/Galaxy Map Normandy"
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

win() { wslpath -w "$1"; }
die() { echo "build.sh: $*" >&2; exit 1; }

for t in python3 ffmpeg git; do command -v "$t" >/dev/null || die "$t not found"; done
command -v "$DOTNET" >/dev/null || die "$DOTNET not found: set MELE_DOTNET to the Windows dotnet.exe (.NET SDK 10.0.402 or later, as the toolkit's global.json asks)"
command -v "$VGMSTREAM" >/dev/null || die "$VGMSTREAM not found: set MELE_VGMSTREAM (Legendary Explorer ships exec/vgmstream/vgmstream.exe)"
[[ -f "$TOOLKIT/tools/lectool/lectool.csproj" ]] || die "no toolkit at $TOOLKIT: set MELE_TOOLKIT to a mele-maxgoods-toolkit checkout"
[[ -f "$TOOLKIT/tools/mele-mcp/external/LegendaryExplorer/LegendaryExplorer/LegendaryExplorerCore/LegendaryExplorerCore.csproj" ]] \
    || die "the toolkit's LEC submodule is missing: git -C '$TOOLKIT' submodule update --init"

# A build that stops leaves no stamp: the old one goes now, and the new one is written last (step 9).
rm -f "$HERE/dist/build.stamp" "$HERE/dist/build.stamp.tmp"
mkdir -p "$BUILD/tools" "$BUILD/sound"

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

# Tools: rebuilt when the toolkit's commit or working tree changed since the last build. The key is the toolkit's
# git_state and the content of the files it only names. A toolkit that is not a git checkout has no key, so its tools
# are built every time.
stamp=""
if [[ "${kit_state%% *}" != none ]]; then stamp="$kit_state $(unread_hash "$TOOLKIT")"; fi
build_tool() {    # build_tool <name> <project dir> <csproj> <output file>
    local out="$BUILD/tools/$1"
    if [[ -n "$stamp" && -f "$out/$4" && -f "$out.stamp" && "$(cat "$out.stamp")" == "$stamp" ]]; then return; fi
    echo "== building $1"
    rm -rf "$out" "$out.stamp"
    (cd "$2" && "$DOTNET" build "$3" -c Release -nologo -v q -o "$(win "$out")" | tr -d '\r' | grep -E ' error ' | sort -u) || true
    [[ -f "$out/$4" ]] || die "$1 did not build"
    chmod +x "$out/$4"    # a file Windows writes on the WSL disk has no exec bit
    echo "$stamp" > "$out.stamp"
}
build_tool lectool "$TOOLKIT/tools/lectool" lectool.csproj lectool.exe
build_tool mele-mcp "$TOOLKIT/tools/mele-mcp" src/MeleMcp/MeleMcp.csproj MeleMcp.dll
LECTOOL="$BUILD/tools/lectool/lectool.exe"

# lectool <command> <args>: its output lands in $OUT; LEC's own log (stderr) is shown only on a failure.
OUT="$BUILD/lectool.out"
lectool() {
    if ! MELE_LE_DIR="$LE_DIR" WSLENV="MELE_LE_DIR:LECGAME:WEMDIR:WEMIDS${WSLENV:+:$WSLENV}" "$LECTOOL" "$@" \
            > "$OUT.raw" 2> "$BUILD/lectool.err"; then
        tr -d '\r' < "$OUT.raw"; tr -d '\r' < "$BUILD/lectool.err" | tail -20 >&2
        die "lectool $1 failed"
    fi
    tr -d '\r' < "$OUT.raw" > "$OUT"
}

# mcp <tool> <json>: one call of the mele-mcp built above.
mcp() {
    MELE_DOTNET="$DOTNET" MELE_DLL="$(win "$BUILD/tools/mele-mcp/MeleMcp.dll")" MELE_LE_DIR="$LE_DIR" \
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
tlk() {    # tlk <file suffix> <language>
    lectool tlkpackage "$(win "$(tlk_file "$1")")" "$(win "$HERE/src/tlk/$2.tsv")" --ids-from "$(win "$HERE/src/tlk/INT.tsv")"
    # lectool exits 0 on a command it does not know.
    grep -F 'strings' "$OUT" || die "lectool wrote no $2 strings: the toolkit needs tlkpackage"
}
tlk "" INT
for lang in FR DE IT ES PL RU JA; do tlk "_$lang" "$lang"; done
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
for id in "$WHOOSH" "$LOOP_A" "$LOOP_B"; do
    [[ -f "$S/$id.wem" ]] || die "WEM $id was not in the bank"
    if [[ "$VGMSTREAM" == *.exe ]]; then
        "$VGMSTREAM" -i -o "$(win "$S/$id.wav")" "$(win "$S/$id.wem")" > /dev/null
    else
        "$VGMSTREAM" -i -o "$S/$id.wav" "$S/$id.wem" > /dev/null
    fi
done
ff() { ffmpeg -v error -y "$@"; }
# Whoosh: layer gain 0.8, then mono (its donor wave is mono).
ff -i "$S/$WHOOSH.wav" -af "volume=0.8" -c:a pcm_s16le "$S/whoosh_stereo.wav"
ff -i "$S/whoosh_stereo.wav" -ac 1 -c:a pcm_s16le "$S/travel_whoosh.wav"
# Loop: LOOP_A cut at its last sound; LOOP_B without its encoder padding, stretched to the same length, on both
# sides; mixed at 0.8 each.
ff -i "$S/$LOOP_A.wav" -af "atrim=end_sample=111744" "$S/loop_a.wav"
ff -i "$S/$LOOP_B.wav" -af "atrim=end_sample=97088,atempo=0.86885,pan=stereo|c0=c0|c1=c0,atrim=end_sample=111744,apad=whole_len=111744" "$S/loop_b.wav"
ff -i "$S/loop_a.wav" -i "$S/loop_b.wav" \
    -filter_complex "[0][1]amix=inputs=2:normalize=0,volume=0.8,atrim=end_sample=111744" -c:a pcm_s16le "$S/loop_mix.wav"
# Seamless loop: the last 20 ms are crossfaded into the first 20 ms and cut off.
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
for f in travel_whoosh travel_loop; do ff -i "$S/$f.wav" -c:a libvorbis -q:a 8 "$S/$f.ogg"; done
frames() { python3 -I -c 'import sys, wave; print(wave.open(sys.argv[1]).getnframes())' "$1"; }
# The flight sound variant the director plays (its FlightSound; 0 is the original sound above), from the same three
# WEMs (docs/ASSETS.md): its waves and manifest.tsv (cue name, wave, channels, frames, cue volume, loop or once).
FLIGHT_SOUND="$(sed -n 's/^ *FlightSound = \([0-9][0-9]*\)$/\1/p' "$HERE/src/GalaxyMapNormandyDirector.uc")"
[[ "$FLIGHT_SOUND" =~ ^[0-9]+$ ]] || die "no FlightSound in the director's defaultproperties"
V="$S/variants"
python3 -I "$HERE/src/sound/flight_sounds.py" "$S" "$V" --variants "$FLIGHT_SOUND"
while IFS=$'\t' read -r name file ch n vol mode; do
    ff -i "$V/$file" -c:a libvorbis -q:a 6 "$V/$name.ogg" < /dev/null
done < "$V/manifest.tsv"

# 6. GalaxyMapNormandy_SFX.pcc: the cues (on cloned LE1 donor cues), the SR-1 mesh and the engine trail.
echo "== sfx"
SFX="$(win "$BUILD/GalaxyMapNormandy_SFX.pcc")"
rm -f "$BUILD/GalaxyMapNormandy_SFX.pcc"
lectool buildsound "$LE1\\snd_gui.pcc" c_snd_guiswish "$(win "$S/travel_whoosh.ogg")" "$(frames "$S/travel_whoosh.wav")" 1 44100 \
    "$SFX" c_travel_whoosh travel_whoosh 0.5
grep -E '^wave' "$OUT" || true
# The variant's cues, all stereo, on the same template as c_travel_loop: each wave gets its cue's name before the colon
# of its <bank>:<title> name (--unique-wave), so each cue has a wave of its own. c_travel_loop comes last and keeps the
# template's wave name, as in v0.24.
while IFS=$'\t' read -r name file ch n vol mode; do
    lectool buildsound "$LE1\\snd_gui.pcc" c_galaxymap_enter "$(win "$V/$name.ogg")" "$n" "$ch" 44100 \
        "$SFX" "$name" "${name#c_}" "$vol" $([[ "$mode" == loop ]] && echo --loop) --unique-wave < /dev/null
    # lectool exits 0 on an option it does not know: without --unique-wave, every cue here would play one shared wave.
    grep -E '^wave' "$OUT" | grep -F "$name:" \
        || die "lectool gave $name no wave of its own: the toolkit needs buildsound --unique-wave"
done < "$V/manifest.tsv"
lectool buildsound "$LE1\\snd_gui.pcc" c_galaxymap_enter "$(win "$S/travel_loop.ogg")" "$(frames "$S/travel_loop.wav")" 2 44100 \
    "$SFX" c_travel_loop travel_loop 0.5 --loop
grep -E '^wave' "$OUT" || true
lectool portmesh "$LE1\\BIOA_ICE20_11_LAY.pcc" "$SR1_UINDEX" "$SFX" SR1_Normandy
if grep -E 'BROKEN' "$OUT"; then die "broken material in the SR-1 port"; fi
# The port copies the SR-1's star cube map whole: six 1024x1024 uncompressed faces, 25 MB once loaded, for a reflection
# its material draws only on the window strips. 256 DXT1 with mips is what the cube's own LOD group asks for
# (TEXTUREGROUP_Environment_64: MaxLODSize 256), about 266 KB.
lectool cubeshrink "$SFX" BIOG_NOR.StarsCube01_Tex 256 DXT1
# The last line cubeshrink prints, once it has read the package back.
grep -E '^BIOG_NOR\.StarsCube01_Tex	6 faces 256x256 PF_DXT1' "$OUT" || die "the star cube map is still whole: the toolkit needs cubeshrink"
# The engine trail of ME3's galaxy map Normandy (ME2's look), with its LE3 materials, textures and shaders. portfx stops
# with ERROR on a broken material or on anything LE1 can't load.
lectool portfx "$LE3\\BioA_Nor_203aGalaxyMap.pcc" "$TRAIL_UINDEX" "$SFX" EngineTrail
grep -E '^[0-9]+	ParticleSystem	EngineTrail	' "$OUT" || die "no EngineTrail: the toolkit needs portfx, or export $TRAIL_UINDEX is not Normandy_Engine_Trails"
# The ship's materials and textures load under the game's own paths (BIOG_NOR.Base.VEH_NOR_Diff_Stack), as forced
# exports, the way the game's levels store them. The game then uses its own copy when one is in memory, and a texture
# override that repaints the Normandy (M3's .m3to, matched by full path, as in Alliance Vehicle Consistency) reaches
# ours too. The cube map is ours (smaller), so it moves out to the top level, under the file's name. This comes after
# portfx, which clears ForcedExport on every export of the file.
lectool forcepackage "$SFX" BIOG_NOR --move-out BIOG_NOR.StarsCube01_Tex
grep -E '^top	[0-9]+	Package	BIOG_NOR	forced	' "$OUT" || die "the SR-1's materials are not under the game's paths: the toolkit needs forcepackage"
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
    "toolkit_dirty=$kit_dirty" "le1cp=$le1cp" "files=$files" > "$HERE/dist/build.stamp.tmp"
sed 's/^/stamp: /' "$HERE/dist/build.stamp.tmp"
mv "$HERE/dist/build.stamp.tmp" "$HERE/dist/build.stamp"
