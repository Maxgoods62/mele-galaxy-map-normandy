# Building Galaxy Map Normandy

`build.sh` builds the mod from this repo and your own copy of the games. It runs in WSL and only reads the game
files. In this repo it writes only into `build/` and `dist/`, which git ignores. The result is the folder
`dist/Galaxy Map Normandy`, which you install with ME3Tweaks Mod Manager (M3) while the game is closed.

## What you need

| What | Used for |
|---|---|
| Windows with WSL | `build.sh` is a bash script that runs Windows programs through WSL. |
| `python3`, `ffmpeg` and `git` in WSL | `build.sh` stops without them. |
| .NET SDK 10.0.402 or a later 10.0 SDK, for Windows | Building lectool and mele-mcp |
| .NET 8 runtime, x64, for Windows | Running lectool and mele-mcp |
| vgmstream | Decoding the LE3 sounds |
| A git clone of the toolkit, with its submodule | lectool and mele-mcp, the build's tools |
| LE1, LE2 and LE3 in one Legendary Edition folder | The build reads files from all three games. |
| LE1 Community Patch 2.0 or later, installed in LE1 | The settings pages are built on its Mod Settings Menu. |

Python needs only its standard library, and ffmpeg needs the `libvorbis` encoder. The .NET 10 SDK does not include
the .NET 8 runtime. The first build downloads NuGet packages, so it needs network access. vgmstream can be
`vgmstream-cli` in WSL, or the Windows `vgmstream.exe` that Legendary Explorer ships in `exec/vgmstream/`.

### Game files

The build reads `BIOA_ICE20_11_LAY.pcc`, `snd_gui.pcc`, `NOR10_01_DS2_Flyby_CIN.pcc` and `BIOA_LOS50_06_LAY.pcc` from
LE1, and `SFXGame.pcc`, `Startup.pcc` and `BioA_Nor_203aGalaxyMap.pcc` from LE3. Each one is in
`Game\ME<n>\BioGame\CookedPCConsole` in the Legendary Edition folder. From LE2 it reads only
`BioA_Nor_103aGalaxyMap.pcc`, and it takes the copy that LE2 loads, in its patch DLC:
`Game\ME2\BioGame\DLC\DLC_METR_Patch01\CookedPCConsole`. The build checks for that file before anything else, and
stops without it. From the Community Patch folder, `Game\ME1\BioGame\DLC\DLC_MOD_LE1CP`, it reads
`CookedPCConsole\ModSettingsMenu.pcc` and `_metacmm.txt`. [ASSETS.md](ASSETS.md#files-the-build-reads) says what it does
with each one.

### The toolkit

The build's tools, [lectool](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/tools/lectool/README.md) and
[mele-mcp](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/tools/mele-mcp/README.md), come from
[mele-maxgoods-toolkit](https://github.com/Maxgoods62/mele-maxgoods-toolkit). Clone it with its submodule,
LegendaryExplorerCore (LEC), the library both tools are built on:

```bash
git clone https://github.com/Maxgoods62/mele-maxgoods-toolkit.git
git -C mele-maxgoods-toolkit submodule update --init
```

By default `build.sh` looks for the toolkit at `../../mele-maxgoods-toolkit` from this repo's folder. That is
`<folder>/mele-maxgoods-toolkit` when this repo is `<folder>/mods/galaxy-map-normandy`. Set `MELE_TOOLKIT` for any
other place.

`TOOLKIT_COMMIT` near the top of `build.sh` is the toolkit commit that releases are built with. `build.env` can't
change it. At another commit, the build goes on and prints a note, so a recent checkout works for a test build.
Uncommitted changes in the toolkit print nothing: the tools are built with them, and the build stamp counts them.
`scripts/release.sh` refuses both kinds of build. To build at the pinned commit, run this in this repo's folder:

```bash
git -C <toolkit> checkout "$(sed -n 's/^TOOLKIT_COMMIT=//p' build.sh)"
git -C <toolkit> submodule update --init
```

## Settings

`build.sh` reads its settings from `build.env` next to it, or from the environment. `build.env` is not in git. Copy
the example and fix its paths:

```bash
cp build.env.example build.env
```

| Variable | Default | Path | What |
|---|---|---|---|
| `MELE_LE_DIR` | None: required | Windows | The Legendary Edition folder |
| `MELE_DOTNET` | `dotnet.exe` on `PATH` | WSL | The Windows `dotnet.exe` |
| `MELE_VGMSTREAM` | `vgmstream-cli` on `PATH` | WSL | vgmstream |
| `MELE_TOOLKIT` | `../../mele-maxgoods-toolkit` from this repo | WSL | The toolkit clone |
| `MELE_BNC_SRC` | `../better-normandy-cockpit-live/src` or `../better-normandy-cockpit/src` from this repo, the first that exists | WSL | Better Normandy Cockpit's sources, read by live travel's checks: the function `LiveTravelV1`, the shared flight plan classes and the enum names. With none, the build reads only this mod's and prints a note |
| `MELE_NEED_BNC` | None | - | Any value: the build stops when it finds no Better Normandy Cockpit sources. Release builds set it to 1 ([Releases](#releases)) |

`MELE_LE_DIR` is the folder that holds `Game\ME1`, `Game\ME2` and `Game\ME3`. `build.env` is a bash file that
`build.sh` sources first, so a variable set there replaces the same one from the environment. When
`MELE_VGMSTREAM` ends in `.exe`, the build passes it Windows paths. A relative `MELE_TOOLKIT` is read from the folder
you run `build.sh` in, so an absolute path is safer.

## Run

```bash
./build.sh
```

It takes no options. Each step prints a header line, such as `== classes`. Lines that start with `note:` are about the
toolkit commit, the patch version or a file left out. At the end, a `built` line gives the Windows path of the mod
folder and its `modver`. The files of its `CookedPCConsole` folder and the `stamp:` lines follow.

The tools are rebuilt only when the toolkit's commit or one of its files changed since the last build. New files count,
and so do files whose edits git hides with `git update-index`. A file that git ignores does not, so delete
`build/tools/` to force a rebuild after you edit one. A toolkit that is not a git checkout gets its tools built every
time.

## What the build makes

| Header | Output | What it is |
|---|---|---|
| `== building <tool>` | `build/tools/lectool/`, `build/tools/mele-mcp/` | The two tools, when rebuilt |
| `== classes` | `build/Startup_MOD_GalaxyMapNormandy.pcc`, `build/startup-pkglist.txt` | The mod's classes, loaded at game start, and the size of each. The build stops when they hold more than 300,000 bytes |
| `== menu` | `build/ModSettings_Submenus_GalaxyMapNormandy.pcc` | The settings pages |
| `== strings` | `build/tlk/` | The mod's name, the menu's text, the number patterns, the button's words and the relay's, 13 packages |
| `== boot memory` | `build/bootmem.txt` | What the mod keeps in memory from game start: the startup package plus the heaviest talk table package. Over 300,000 bytes the build stops, over 290,000 it warns. The file holds the three numbers |
| `== level` | `build/GalaxyMapNormandy_NOR10.pcc` | A small level that holds the director. It loads with the Normandy, and the next steps add classes to it |
| `== mission lines` | `build/missions/`, `build/trees/` | The mission table, checked and written from `src/missions`, then two packages of classes added to the level: the mission lines' (`GalaxyMapNormandyMissions`) and the mass relay's (`GalaxyMapNormandyMassRelay`). They load with the Normandy, not at game start |
| `== enum check` | `build/missions/enumcheck.txt` | A test compile of every class together, never shipped. It stops the build when two enums share a name or a value prefix |
| `== sound` | `build/sound/` | The travel sound and the flight sound waves |
| `== sfx` | `build/GalaxyMapNormandy_SFX.pcc` | The sound cues, the SR-1 model, the engine trail and the mass relay |
| `== live travel` | `build/live/`, `build/GalaxyMapNormandy_Live.pcc` | Live travel's classes, in a package of their own that the director loads by its path only when Better Normandy Cockpit is installed ([the lock](how-it-works.md#the-lock)). Then the checks: both packages, no live class in the level, live travel's enum names against the rest of the mod and Better Normandy Cockpit's, the same flight plan classes in both mods, and the function `LiveTravelV1` in Better Normandy Cockpit's sources |
| `== dist` | `dist/Galaxy Map Normandy/` | The M3 mod folder |
| `== strings shown` | `build/strings_shown.json` | What each of the game's languages shows of the mod's strings, read from the mod folder as the game reads it. An error or a warning stops the build |
| None, last | `dist/build.stamp` | What the build was made from |

The `.uc` files in `src/` are UnrealScript, the game's script language. mele-mcp decompiles the menu's base class
from your installed Community Patch into `build/ModSettingsSubmenu.uc`
([ASSETS.md](ASSETS.md#the-community-patch-settings-page-class)). The strings come from `src/tlk/<language>.tsv`, and
each file must have exactly the ids of `INT.tsv`. Each package holds the talk tables `GlobalTlk_tlk` and
`GlobalTlk_tlk_M`, both with every id ([translating.md](translating.md)).

The flight sound waves belong to the variant that `FlightSound` names. That value is in the defaultproperties block,
the class defaults at the end of `src/GalaxyMapNormandyDirector.uc`. With `FlightSound = 0` the build makes none.
[ASSETS.md](ASSETS.md#flight-sound-variants) says how the sounds and the model are made.

`build/` also keeps each step's work files, such as the relay's flare pictures in `build/relay/`. `build/lectool.out` holds the output of the last lectool command that
worked. The last command's raw output, even if it failed, is in `build/lectool.out.raw`, and its log in
`build/lectool.err`. In `dist/`, `package.sh` writes its zip and `SHA256SUMS`, and `scripts/release.sh` writes
`release/`.

### The mod folder

The dist step deletes the old mod folder and makes it again:

```text
dist/Galaxy Map Normandy/
    moddesc.ini
    README.txt
    LICENSE/
        LICENSE
        NOTICE
    DLC_MOD_GalaxyMapNormandy/
        AutoLoad.ini
        CookedPCConsole/
            ConfigDelta-GalaxyMapNormandy.m3cd
            DLC_MOD_GalaxyMapNormandy_GlobalTlk*.pcc (13 files)
            GalaxyMapNormandy_Live.pcc
            GalaxyMapNormandy_NOR10.pcc
            GalaxyMapNormandy_SFX.pcc
            ModSettings_Submenus_GalaxyMapNormandy.pcc
            Startup_MOD_GalaxyMapNormandy.pcc
```

It copies the files of `mod/` that git sees, committed or new. A file that git ignores, such as a stray `.pcc`, is left
out with a note. Without git, every file of `mod/` is copied. M3 refuses to load the mod when `README.txt` or the
`LICENSE` folder is missing, because the `[UPDATES]` section of `moddesc.ini` names them.

### The build stamp

`dist/build.stamp` says what the build was made from, one `key=value` per line. `modver` comes from
`mod/moddesc.ini`. `mod_commit` and `toolkit_commit` are the two commits. `mod_dirty` and `toolkit_dirty` count their
uncommitted changes, with submodules and the edits that git hides (`git update-index --skip-worktree` or
`--assume-unchanged`). `le1cp` is the patch version or `unknown`, and `files` is one SHA-256 over every file of the mod
folder.

A count is `changed` when that repo changed during the build. Without git, this repo's commit and count are `none`. A
build that stops leaves no stamp. `scripts/release.sh` checks the stamp against the repo, the toolkit and the mod
folder.

## Change the mod

Edit `src/` or `mod/`, run `./build.sh` again and install the new folder as below. [tuning.md](tuning.md) shows how to
try the director's values in a running game first. [how-it-works.md](how-it-works.md) says what each file holds.

## Install your build

1. Close the game.
2. In M3's mod library, open the `LE1` folder. Delete the old `Galaxy Map Normandy` folder if there is one. A copy on
   top of it can leave old files behind.
3. Copy `dist/Galaxy Map Normandy` into that `LE1` folder. The `built` line of the build gives its Windows path.
4. In M3, refresh the mod library, select Galaxy Map Normandy and click Apply Mod.

## Package

`./package.sh` runs `build.sh`, then zips the mod folder into `dist/GalaxyMapNormandy-v<modver>.zip` and writes its
checksum into `dist/SHA256SUMS`. The zip holds the `Galaxy Map Normandy` folder alone, with `moddesc.ini` at its top.
If you drop the zip on M3's window, M3 imports it with a warning that the mod was not deployed through M3.

`./package.sh --no-build` zips the folder already in `dist/`. It stops if a file there is missing or extra, or differs
from `mod/`, `LICENSE` or `NOTICE`. It also stops when `dist/build.stamp` is missing: the last build stopped, and the
folder may be the build before it.

For a separate build folder, use the same `MELE_BUILD` value on the build and packaging commands.
The archive and checksum go into that folder's `dist`. The package check includes
`GalaxyMapNormandy_Live.pcc`, the only package with the live travel classes.

The zip holds content made from your game files ([NOTICE](../NOTICE)), so keep it for your own tests. Players get the
7z that M3's Deploy mod makes, on Nexus Mods only.

## Releases

`scripts/release.sh` checks and publishes a release, and its steps are at the top of the script. Build a release with
`MELE_NEED_BNC=1 ./build.sh`, so that the build stops when it cannot compare the live flights with Better Normandy
Cockpit's sources. The toolkit page [Releasing my
mods](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/releasing.md) says how my mods are released,
and how to check a download.

## Troubleshooting

`build.sh`'s own messages start with `build.sh:`. When a message names a program or a path, it shows the value you set.

- `MELE_LE_DIR: set MELE_LE_DIR to the Legendary Edition folder, as a Windows path`: set it in `build.env`.
- `<program> not found`: install `python3`, `ffmpeg`, `git` or `vgmstream-cli` in WSL, or set `MELE_DOTNET` or
  `MELE_VGMSTREAM` as the message says.
- `no toolkit at <path>` or `the toolkit's LEC submodule is missing`: clone the toolkit as above, or fix
  `MELE_TOOLKIT`. A toolkit copied without git builds, but its tools are rebuilt each time and `scripts/release.sh`
  refuses the build.
- `lectool did not build` or `mele-mcp did not build`: the build shows only the compiler lines that contain ` error `.
  An error `CS0121` about `CopyTo` means an SDK older than 10. Also check the SDK, the network for the first NuGet
  download, and the submodule. For the whole output, run `dotnet.exe build lectool.csproj -c Release` in the toolkit's
  `tools/lectool`, or `dotnet.exe build src/MeleMcp/MeleMcp.csproj -c Release` in `tools/mele-mcp`.
- `lectool <command> failed`: lectool's output and the end of its log are printed above it, and the whole log is in
  `build/lectool.err`. For `compileclass`, the `log:` lines show the script errors. For `tlkpackage`, a `.tsv` file
  lacks an id of `INT.tsv` or has an extra one. For other commands, check `MELE_LE_DIR` and the game files. If the
  first command fails with a message about .NET, install the .NET 8 x64 runtime.
- `could not read ModSettingsSubmenu ...` or `... has no class ModSettingsSubmenu`: install the LE1 Community Patch 2.0
  or later in the game that `MELE_LE_DIR` names. If it is there, the lines above say why mele-mcp failed.
- `note: no LE1 Community Patch version ...`: the build can't read `_metacmm.txt`, so the stamp says `le1cp=unknown`.
  Check the patch install.
- `lectool wrote no <language> strings`, `lectool gave <cue> no wave of its own`, `the star cube map is still whole`
  or `the SR-1's materials are not under the game's paths`: the toolkit is older than the mod. Check out
  `TOOLKIT_COMMIT`.
- `Startup_MOD_GalaxyMapNormandy.pcc keeps <n> bytes loaded from boot, over 300000` or `the mod keeps <n> bytes
  loaded from boot (startup <n>, <language> talk tables <n>), over 300000`: the classes loaded at game start, alone or
  with the heaviest talk table package, hold more than the mod allows itself. Move a class into the level package, as
  the mission lines and the mass relay are (`nor10_tree` in `build.sh`), or into a package the director loads by its
  path, as live travel is. `build/startup-pkglist.txt` lists each export of the startup package with its size in the
  sixth column. The `warning: ... over 290000` line says less than 10 KB is left.
- `level_new failed`: mele-mcp's reply is printed above it and kept in `build/level_new.json`.
- `make_table.py --mutations failed` or `the mission data in src/missions has problems`: the lines above it name the
  check and the place.
- `GalaxyMapNormandy_NOR10.pcc has more or less than one copy of GalaxyMapNormandyLinesBase after the relay's tree`,
  `GalaxyMapNormandy_NOR10.pcc does not hold exactly one forced copy of <class>` or `GalaxyMapNormandy_NOR10.pcc
  carries a copy of the startup class(es) <classes>`: the level package must hold one copy of each small base class its
  class packages build on (`GalaxyMapNormandyLinesBase`, `GalaxyMapNormandyRelayBase`), and no other class of the
  startup package. A class that names another startup class brings a copy of it, so name that class through its base
  instead. A toolkit older or newer than `TOOLKIT_COMMIT` can also copy a package differently: check it out. The list
  file the message names shows what the level holds.
- `GalaxyMapNormandy_NOR10.pcc holds live travel's classes: they load only from GalaxyMapNormandy_Live.pcc`: a class of
  the mission lines or the mass relay names a live class, or a step puts one into the level. The level loads for every
  player, so keep live travel out of it.
- `GalaxyMapNormandy_Live.pcc must hold the forced live base and no other startup class`: a live class names a startup
  class other than `GalaxyMapNormandyLiveBase`. Go through that base instead.
- `Better Normandy Cockpit's director has no LiveTravelV1: its players would never see live travel`: the Better Normandy
  Cockpit sources the build found (`MELE_BNC_SRC`) are a version without live travel. Use a newer one.
- `no Better Normandy Cockpit sources (MELE_BNC_SRC): ...`: `MELE_NEED_BNC` is set and the build found none. Set
  `MELE_BNC_SRC` to their `src` folder, or leave `MELE_NEED_BNC` out.
- `flight plan interface mismatch (<class>)`: `src/<class>.uc` differs between the two mods. Both must hold the same
  file. A change to it needs a new class name.
- `the enum check compile has no <class>`: a source failed to compile with the others. The `log:` lines in
  `build/lectool.out` show the script error.
- `enum check failed: see <file>`: two enums share a name, or a value prefix such as `LT_`. The file lists every enum
  and the problem. Rename the newer one.
- `SFXGame.pcc export 53327 is not the Wwise_Generic_Galaxy_Map bank` or `WEM <id> was not in the bank`: the build
  finds the sound bank by its export number, its place in the package. Another game version, or a mod that changed
  LE3's `SFXGame.pcc`, can move it.
- `no EngineTrail`: the toolkit has no `lectool portfx`, so check out `TOOLKIT_COMMIT`. If it has, export 757 of
  LE3's `BioA_Nor_203aGalaxyMap.pcc` is not the engine trail: another game version or a mod moved it.
- `ERROR ... can't load it` or `ERROR broken material` from portfx: an object of the engine trail did not come across
  from LE3. The line names it.
- `no <path>\BioA_Nor_103aGalaxyMap.pcc: the mass relay's flare sprites come from Mass Effect 2's galaxy map ...`:
  install LE2 in the Legendary Edition folder that `MELE_LE_DIR` names. The build reads LE2's copy in its patch DLC
  folder, `DLC_METR_Patch01`.
- `export 86 of NOR10_01_DS2_Flyby_CIN.pcc is not BIOG_VEH_MassRelay.VEH_MassRelay_MDL` or `export 402 of
  BIOA_LOS50_06_LAY.pcc is not BIOG_V_Cin_MassRelay.Particles.RingActivation`: the build finds the relay's model and
  glow by their export numbers. Another game version, or a mod that changed that LE1 file, can move them.
- `broken material in the relay model port` or `broken material in the relay glow port`: the `BROKEN` lines above it
  name the material.
- `export 293 of LE3's BioA_Nor_203aGalaxyMap.pcc is not BioVFX_Env_Galaxymap.Materials.02_rings_INST` or
  `RelayRings_Mat has no Depth of -1`: the build finds the material of the relay's growing rings by its export number
  in LE3's galaxy map. Another game version, or a mod that changed that file, can
  move them. An `ERROR` line from portfx above it names an object that did not come across.
- `could not trim RelayGlow_PS to LE2's relay core: Ilos's glow changed shape`: one of the glow's modules that the
  build sets is missing. The mele-mcp answer above it names the module.
- `lectool wrote no picture of <sprite> from <path>` or `lectool added no RelayFlare_<name>`: the toolkit is older than
  the mod, so check out `TOOLKIT_COMMIT`. If it is not, the sprite is missing from LE2's galaxy map: another game
  version or a mod changed the file.
- `BIOG_NOR is not forced in the saved GalaxyMapNormandy_SFX.pcc: every port must come before forcepackage`: a port
  step of `build.sh` runs after `lectool forcepackage`. Ports clear the forced mark on every export of the file, so move
  the port above it. A Normandy retexture would miss the ship otherwise
  ([ASSETS.md](ASSETS.md#the-sr-1-model-sr1_normandy)).
- `no FlightSound in the director's defaultproperties`: the build reads the line `FlightSound = <n>` near the end of
  `src/GalaxyMapNormandyDirector.uc`. Keep that form: only spaces before it, one space on each side of `=`, and nothing
  after the number.
- `flight_sounds.py: no flight sound variant <n>`: set `FlightSound` to one of the numbers the message lists.
- `broken material in the SR-1 port`: the `BROKEN material` lines above it name the material that LEC reports as broken.
- `no moddesc.ini among the files of mod/ that git sees`: `mod/moddesc.ini` is missing, or git ignores it.
- `strings_shown found errors or warnings (above)`: in one of the game's languages a string shows empty, or shows other
  words than `src/tlk`'s. The lines above name the string, the language codes and the gender. `the toolkit has no
  strings_shown tool` means the toolkit is older than the mod: check out `TOOLKIT_COMMIT`.
- `MELE_GMN_SPIKE=1: the live travel spike build is retired`: build without `MELE_GMN_SPIKE`.
- ffmpeg stops on the `libvorbis` encoder: install an ffmpeg that has it.
- `package.sh: ... run ./package.sh without --no-build`: the folder in `dist/` does not match the sources, or the last
  build stopped before its end. Run `./package.sh` alone.
