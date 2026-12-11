# In-game tests

These files test Galaxy Map Normandy inside the running game: "when I do this, I get that". A run builds the mod (or
takes a build you made), installs it, starts the game straight into a test save, plays each use case, checks what
happened, and then puts the game back as it was: the build you had installed, and your save folder. The same tests run
again before every release, so a change that breaks something already working shows up.

The runner is `e2e.py` from [mele-maxgoods-toolkit](https://github.com/Maxgoods62/mele-maxgoods-toolkit), and the
grammar of these files is in its
[docs/scenarios.md](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/scenarios.md).

## What you need

- Mass Effect Legendary Edition with LE1 Community Patch 2.0 or later, and ME3Tweaks Mod Manager (the runner installs
  the build through it, with the game closed).
- In LE1's ASI folder: MeleBridge 3 or later, and the DebugLogger and Kismet Logger ASIs. The checks read the game's
  objects through MeleBridge and its two logs through the other two.
- Two developer saves, the game's numbered save slots in its own `BioGame/Save` folder:
  - slot 99 (`BioSaveGame99.sav`): the Normandy docked at Noveria (Port Hanshan), before any departure;
  - slot 98 (`BioSaveGame98.sav`): the Normandy docked at the Citadel. It starts in the Normandy's airlock.
  The tests only read these files. A test never saves, and never loads a save in a game already running. The mod's
  own autosaves are decided and logged but never written: a game started from a developer save belongs to no career,
  which stops them, and every file's setup also turns on the mod's dry run (`bAutoSaveDryRun`, in memory only).
- A clone of the toolkit with mele-mcp deployed, and WSL with Python 3 and PyYAML.
- The game closed. The run starts its own game and closes only that one.

## How to run

From this repo's root folder, with the toolkit's folder in place of `<toolkit>`:

```
python3 -I <toolkit>/tools/mele-mcp/scripts/e2e.py tests/game --build
```

- `--build` builds the mod first with `./build.sh`. `--dist <folder>` tests a build you already have instead.
- `--only <ids>` runs some checks only, for example `--only '10-noveria-dock/*'`.
- `--runs <names>` runs some game starts only, for example `--runs citadel` or `--runs noveria,robust`.
- `--dry-run` checks the files and prints the plan, without the game.
- `--restore-run <run folder>` finishes putting the game back after a run that was cut short.

The whole folder holds 91 checks in five game starts. Its last full run, on 2026-12-11, took 35 minutes, install and
restore included, with a build made before (`--dist`); all 91 passed, the new checks of that day included (the mission
lines off by default: ML-09 in `25-mission-lines.yaml`, the lines turned on by the checks that need them, and
`27-settings-page.yaml` in its own start). On 2026-12-09 the 84 checks of four starts had taken 30 minutes.

Since 2026-12-11 the mission lines are off by default, and the tests turn them on only where they need them: the
setup of `25-mission-lines.yaml` and of `24-robust.yaml`, the jump check of `21-relay.yaml` and the two line checks of
`23-cluster-travel.yaml`. Every other file that opens the map (`00`, `10`, `20`, `22`, `29`, `30` and the rest of `21`
and `23`) runs with the lines off, unless your profile holds exactly 1 in their setting. Before that day, with the
lines on by default, every file ran with them on.

Run this folder through `e2e.py` only. `e2e.yaml` is not a test file: it tells `e2e.py` which files run in which game
start. The toolkit's `scenario.py`, given the whole folder, would run every file in one game. To run single files by
hand with it, name the files, not the folder.

Each run gets its own folder in the e2e store (`E2E_STORE`, or `MELE_E2E_STORE` in the toolkit's
`tools/mele-mcp/build.env`). Read its `summary.md` first: its first line says whether you have anything to do. The exit
code is 0 when every check passed, 1 when a check failed, 2 when something the run needs was missing (nothing was
tested), 3 when the run was stopped, and 4 when the game could not be put back as it was (the summary says how to
finish).

## The game starts

`e2e.yaml` lists them, five today. Within one start the files run in order, in the same game, and each goes on from
where the one before it left the game.

- **noveria** (slot 99): `00-smoke.yaml`, `10-noveria-dock.yaml`, `20-pax-system.yaml`, `22-pax-flight.yaml`,
  `25-mission-lines.yaml`, `21-relay.yaml`. `22` and `25` run before `21` because `21` ends with a jump out of the Pax
  cluster.
- **noveria-travel** (slot 99): `10-noveria-dock.yaml`, then `23-cluster-travel.yaml`, which travels to Strenuus. It
  needs its own game start: the Pax files need the Normandy in Pax.
- **robust** (slot 99): `24-robust.yaml` alone, so a crash from its button mashing harms no other file.
- **citadel** (slot 98): `29-citadel-refusals.yaml`, then `30-citadel-dock.yaml`. A Citadel save is loaded only when
  the game starts: loading it again in a running game crashed about 4 times in 10. `29` never leaves the dock, so `30`
  still has the departure to test. The Citadel files are numbered 29 and 30 so that they sort after the Noveria files.
- **settings** (slot 99): `27-settings-page.yaml` alone, so a Mod Settings menu left open, or a crash in the mod's
  settings code, harms no other file. It never opens the galaxy map. It is numbered 27 because the live-travel branch
  has its own `26-live-interplay.yaml`.

## What each file checks

- **`00-smoke.yaml`**, a quick first round. The mod is loaded once and running, and keeps none of its ship models or
  sounds in memory while the map is closed (VER-02). The map opens on Noveria up close and the mod's listener for the
  Back button passes its own test (OPEN-01, short). The controller's X closes the map at the dock at once, and the
  Normandy stays docked (CLOSE-02). Over the whole file, the mod logged no failure and caused no script error
  (ROBUST-01). If this file fails, look here before the others.
- **`10-noveria-dock.yaml`**, docked at Noveria. Opening the map shows Noveria up close, ready to leave the dock with a
  zoom out (OPEN-01). Then Esc there plays the Normandy's departure: the map comes back over the Pax system 15 to 21
  seconds later, the ship is out of the dock, the three game links the mod borrowed are the game's own again, no relay
  movie played, and closing the map locks the airlock (UNDOCK-02). This check runs last because it changes the game:
  the Pax files start from it. It also checks that the opening's autosave decision came before the departure, and that
  the departure, which stays in the same system, makes no arrival autosave (SAVE-06).
- **`20-pax-system.yaml`**, undocked over the Pax system. The map opens where the ship was left, with the ship drawn
  and the game's cursor ring hidden (FLY-01). Esc closes it at once, keeps the spot and loads no level (CLOSE-01), and
  after the controller's X everything the mod changed on the map is the game's own again (CLOSE-04). A spot of your own
  comes back after a close (SPOT-01). The ship models and sounds are let go after a close and come back at the next
  opening (BOOTMEM-02). Flying past the ring at the edge of the system goes up to cluster view (EDGE-01); a close there
  opens again in cluster view, and a pick of Pax goes back to system view (SPOT-02). After a dive back from the relay,
  Esc closes the map in place (DIVE-02). The autosave on opening is decided about half a second after the map stands
  still (SAVE-01), and the one on closing after the close, with the spot written into plot ints 752 to 756 (SAVE-02,
  SPOT-13). The director is made to read those ints again, as after a load, and takes the spot back in system view
  and in cluster view (SPOT-14, SPOT-15), but not a spot noted in another system (SPOT-16). Nobody travels in this
  file.
- **`21-relay.yaml`**, the mass relay over Pax. The cursor on the relay lights it up, B does nothing there and Esc
  closes the map (RELAY-01). A reopen on the relay shows Plot Mass Relay Jump on A at once (SPOT-09). Enter on the relay
  pulls the map out to the galaxy view (RELAY-02), and B or Esc there dives straight back to the relay (DIVE-01). B does
  nothing over the system or in the cluster view (PAD-01). A lockdown that starts at the galaxy view, set in memory,
  stops the jump before anything is written (JUMP-10). Last, a jump to the Attican Traverse with the relay movie turned
  off in memory only: no movie plays, the map lands beside the new relay, and no second departure from Noveria plays
  (JUMP-02); the arrival autosave is decided only after the landing (SAVE-05), and the mission the arrival's call gives
  gets its line (ML-04). The mission lines are off by default, so that check turns them on for itself, in memory only,
  and puts the setting back at its end. The test save has not heard the Attican Traverse's story transmission yet: the
  test checks that it still plays on arrival, and answers it with the controller's A, only while the game shows a
  conversation.
- **`22-pax-flight.yaml`**, flying over the Pax system. The ship follows the cursor and turns toward where it flies
  (FLY-02). The speed, turn and size settings, changed in memory on the mod only, reach the map's numbers, and every
  way out puts the game's own cursor speed back (FLY-05, SETTINGS-05, PAD-03). The engine sounds follow the speed and
  fade at the stop, a whoosh plays on every start, volume 0 % silences them and 140 % scales them (SOUND-01 to 03; the
  test reads the sounds' volume and pitch, not what you hear). The game's left-button bind is back outside the map's
  cluster and system views (MOUSE-03), the Enter button reads what the ship is on and hides elsewhere (BTN-01), and a
  reopen while the sound fades keeps the mod's files loaded (OPEN-09, with the fade stretched to 20 s in memory: the
  real 0.9 s window is too short for a scripted reopen). Flying out to cluster view and picking Pax again makes no
  arrival autosave (SAVE-04). Every setting is put back in each check's cleanup.
- **`23-cluster-travel.yaml`**, travel inside the Pax cluster, in its own game start. A pick of Strenuus in cluster
  view travels with no prompt, no fly-by movie and no black screen (CLUSTER-01), and the map comes in at the ship's
  edge spot (ENTRY-01, by the mod's log lines and states, not by pictures). The green ring has one arrow per other
  system (EDGE-02), the relay is only in the relay system and is let go at a close (RELAY-04), travel forgets the kept
  spot (SPOT-06), X reads Exit at the galaxy view and a close there keeps the spot (PAD-02, SPOT-04), and the two dives
  back to the relay work with the cursor on or off the ship's own cluster (DIVE-03, DIVE-08). While the Normandy is
  locked down, set in memory, a pick of Strenuus by Enter or by a click travels nowhere, and the game's own travel box
  is answered No (CLUSTER-06). The arrival autosave is decided only after the landing (SAVE-03), and the mission the
  arrival's call gives gets its line (ML-05). The test save's story transmission still plays on the way, and the test
  answers it with the controller's A. It ends in Strenuus, where the edge arrow back to Pax carries Noveria's missions
  (ML-03). The two checks with mission lines turn them on for themselves, in memory only, as they are off by default.
- **`25-mission-lines.yaml`**, the blue mission boxes, in the noveria start before `21`. The lines are off by default
  (since 2026-12-11), so the setup turns them on in memory only, after noting your setting. They show at the galaxy
  view and the cluster view (ML-01, ML-02), an edge arrow carries the next system's missions (ML-03), every box goes at
  a close and comes back at the next opening (ML-07), the test's own switch turns them off (ML-06), and their cost per
  frame is recorded (ML-08). Last, with the setting at 0 (a new profile's value) and at a stray value another mod could
  leave in its place (101, which this PC's profile held), the galaxy view shows no box; with 1 the boxes come back
  (ML-09). Then your setting is put back, and the file's teardown puts it back again in case a check stopped early. The
  test save's journal holds no quest, so each check first gives the game the Noveria mission "Quarantine" through its
  story value (bool 2606), put back at the end of the file. `23-cluster-travel.yaml` does the same before its arrow
  back to Pax.
- **`24-robust.yaml`**, robustness, in its own game start. The docked map opens 8 times in a row (ROBUST-05). Esc
  pressed several times at each close step, and a close during a zoom, during the rise at the edge and right after a
  pick, crash nothing and leave nothing behind (ROBUST-04, CLOSE-03). Esc and X mashed around the Noveria departure
  still give one departure and an undocked ship (UNDOCK-09). With the map closed, the map's music and rooms, set on
  by hand as a save made with the map open leaves them, are put back when the director reads the game's state again
  (STATE-01). The game still answers (ROBUST-02). Last, the travel box search passes the game's saving box by
  (SAVE-08). A key press takes about half a second to send, so the mashing is slower than a person's. The setup
  turns the mission lines on, in memory only, so the closes and zooms run with the full lines object, whose boxes
  must all go at each close; the teardown puts your setting back.
- **`27-settings-page.yaml`**, the mod's page in Mod Settings, in its own game start. Mod Settings opens without the
  pause wheel, its first page has the Galaxy Map Normandy row, and the row opens the page. The page lists Flight sound
  volume, Mass relay movie, Mission lines, Mass relay size, the four cluster rows, the four system rows and Restore
  defaults, in that order, and Mission lines reads Off with its setting at 0 (SETTINGS-01). Its button turns the lines
  on (stored 1, the row reads On) and off (stored 0, Off); with a stray 101 in its place the row reads Off, and one
  press turns the lines on (ML-09). Restore defaults puts 0 in all twelve of the mod's settings, so the lines are off
  and the relay movie is on (SETTINGS-07). Each press logs that the profile was not saved, as the game comes from a
  test save (part of SETTINGS-02). Esc goes back to the first page and Esc again closes the menu. The setup notes the
  mod's twelve settings one by one, and at the end each is put back as it was and read back, in memory; the teardown
  does it again in case a check stopped early. Pictures of the page with Mission lines Off and On are for a person to
  look at.
- **`29-citadel-refusals.yaml`**, docked at the Citadel, before the departure. Two openings in a row (OPEN-02), a
  wait, X, Enter, A, E and Y, and Esc with the departure option off: none leaves the dock (UNDOCK-06), and the next
  opening drops the kept spot (SPOT-07). Then six cases where the mod must refuse the departure (the travel event off,
  another mod's changes to the departure, the wrong dock level, the previous place differs, the ship locked down): Esc
  only zooms out, one line gives the exact reason, the ship stays docked and nothing is changed (UNDOCK-07). Each case
  is set up in memory only and put back in the same check. With the lockdown set in memory, the Widow relay offers no
  jump on A, and Enter and A on it play the map's error sound and take the ship nowhere (RELAY-11).
- **`30-citadel-dock.yaml`**, docked at the Citadel, after `29` in the citadel start. The same two use cases at the
  Citadel (OPEN-02 and the departure part of UNDOCK-01, back over the Widow system). Then the map, opened again, comes
  back over Widow at the spot the ship was left, and no longer offers to leave a dock.
- **`_gmn.yaml`** holds what the files share: the mod's object names, the one list of log lines that mean the mod
  failed (`gmn_failed`), and the steps to open the map, wait until it stands still, close it, press a key or a
  controller button, and check that the mod logged nothing that failed, in a check (`GMN_CLEAN`) or in a whole file
  (`GMN_FILE_CLEAN`). It also turns the mission lines on for a check that needs them (`LINES_ON`) and puts your
  setting back (`LINES_BACK`). Files that start with `_` are never run on their own.
- **`_gmn_travel.yaml`**, included after `_gmn.yaml` by the travel files: the map's cursor, ship and relay, the cluster
  actors, and the steps to move the cursor, put it on the relay, pick Pax in cluster view (that pick fails at once if
  it starts a travel), and check that a close gave the map back to the game as it was.

Every file starts and ends with the galaxy map closed. Every file's last check is also ROBUST-01: over the whole file,
the mod logged no failure and caused no script error.

## Left out for now

- **SETTINGS-02 in full** (a settings change in a game started from a developer save neither crashes nor writes the
  profile). `27-settings-page.yaml` presses the page's rows, which makes the mod's settings code ask for the game's
  profile save, and checks the mod's line that says it did not save. Only the mod's own check stops that save: if it
  ever broke, the save could crash the game (it did before the check, on 2026-11-09), which is one reason that file has
  its own game start, and e2e.py puts the save folder back after the run. What is left out: a check that the profile
  file on disk stayed the same (the runner reads no file), which waits for a run that boots a career.
- **The relay jump after leaving the Citadel** (the rest of UNDOCK-01): it needs the relay and cluster-pick steps that
  `21-relay.yaml` brings. The first jump in `21-relay.yaml`, after the Noveria departure, checks the same thing: no
  second departure plays.
- **VER-02's configuration rows** (the level and settings-menu rows of the mod's config file): the test files have no
  step that reads the game's merged configuration.
- **JUMP-07** (a jump to a cluster another mod adds): the run cannot count on such a mod being installed.
- **The planet-view level of FLY-01 and PAD-01** (the ship and the controller's B in a planet close-up while undocked):
  the files test system and cluster view only.
- **The real fade window of a reopen** (OPEN-09 within 0.9 s of a close): a scripted reopen takes about 5 s, so
  `22-pax-flight.yaml` stretches the fade to 20 s in memory.
- **Real mouse and stick input, and what you hear** (the mouse heading, a real left click, the stick's speed, the
  sound's loudness): these need the game window's focus or ears.
- **Mashing at a person's speed** (Esc every 100 ms; X 100 ms after Esc at the dock): the runner sends one key in
  about half a second.
- **The Citadel cases that leave the dock** (UNDOCK-11 with the movie off, a refusal through the departure's last
  link) and the refusals no test round has seen (a relay trip running, a message box open, no pawn): only one
  departure fits in a game start, and `30` uses it.
- **JUMP-02 from a dock** (a jump with the relay movie off while the Normandy is docked and the dock departure is off):
  the noveria start jumps only after its departure.

## Checked by hand

Some cases need what these files never do: a career game, a real save written and loaded, a setting written to the
profile, pictures, or the game window in front. They were checked by hand in a career game on 2026-12-09, with the save
folder and the profile put back afterwards:

- The mod's open, arrival and close saves, loaded in a running game and after a fresh start: the map's music and rooms
  put back after a save made with the map open, Shepard out of any cutscene, and the next opening on the saved spot.
  STATE-01 and SPOT-14 to SPOT-16 only make the director read the game's state again.
- A dock at Noveria clearing the saved spot, and an older save of the same career or a save of another career opening
  the game's way.
- A close from Better Normandy Cockpit's seat, and its save loaded with Shepard in the cockpit.
- Enter, the controller's A and the mouse while the game's saving box shows. SAVE-08 checks only that the travel box
  search passes the saving box by.
- The Mission lines row in Mod Settings, turned off and on (since 2026-12-11 `27-settings-page.yaml` does it too, in a
  game from a test save, and checks the row's place and values but not the map after it), and pictures of the lines
  at every level, on an edge arrow and as +2 more.
- The lines in Russian and Japanese games, and a test text in two of the mod's Russian strings.
- A after a reopen on the relay in a French game (SPOT-09 runs in English).

Not run in game yet, by hand or here: the saving box showing while the ship already flies with the mouse; the mod's
lockdown refusal with a real save (this PC has saves from the first lockdown only, and there the game's own console
refuses the map first) and its error sound heard; a +N more box on an edge arrow; and Galaxy Map Trackers installed
beside the mod.

## Steps not proven in game yet

A step built on something read from the code but not yet seen in the game is `optional`: when it fails, the check goes
on and the report shows it as a warning. Each one carries a comment that starts with `# inferred:`, so
`grep -n '# inferred' tests/game/*.yaml` gives the current list. Once a run shows one holds, remove its `optional` and
turn its comment into `# proven in game <date> (was inferred): ...`.

On 2026-12-07, 48 such steps held in every run that reached them and became hard checks, and the full run after that
passed all 64 checks. Ten stay soft on purpose, because what they read depends on timing or on a path the game takes
only sometimes. The work of 2026-12-08 added eight more, listed after these, still marked `# inferred`. The full run
of 2026-12-09 reached all eighteen and none failed; the eight can become hard checks once a second run agrees:

- `20-pax-system`: nothing of the mod's ship and sound package left in memory 75 seconds after a close (the game frees
  it at its own pace); the way out by the map's own zoom (a cut is the fallback); the game's cluster step held on the
  dive back from the relay (a plot event in the cluster makes it run).
- `21-relay`: the same cluster step, the dive not stopping at cluster view, and the landing within 0.05 map units of
  its aim (parking is the fallback when the zoom cannot be aimed).
- `22-pax-flight`: the fade-out left on the whoosh's player (depends on whether the last whoosh had ended); the map in
  mouse mode at the button check.
- `23-cluster-travel`: the cluster step held on a dive.
- `24-robust`: the controller's B closing the game's pause menu, which only runs when an extra Esc paused the game.

Added on 2026-12-08:

- `20-pax-system`: a clean state after a close needs no repair when the director reads it again; the words of the
  line that clears the spot in the save.
- `21-relay`: the mod's repair of A after a reopen on the relay (a run where the game does not blank A proves less).
- `24-robust`: the lower deck unloaded while the map's rooms are on.
- `25-mission-lines`: the four reads of the game's frame times for ML-08.

Added on 2026-12-11, with the mission lines off by default; each held in that day's run, and stays optional until a
second run agrees:

- `_gmn.yaml`: the mod's own profile guard (`EnsureProfileLoaded`), called by `LINES_ON` before it notes the setting.
- `27-settings-page`: Mod Settings found closed before the file opens it; the mod's "Profile not saved" line after
  each press (it shows only when the profile names a last save, as one that has played a career does).

The rest of `27-settings-page.yaml` and ML-09 in `25-mission-lines.yaml` are hard checks; all passed in their first
run, on 2026-12-11. So did `LINES_ON` and `LINES_BACK`, which call the mod's static `GetPercent`, `SetPercent` and
`IsMissionLinesOn` on its settings class's default object, as the noting and putting back of `27-settings-page.yaml`
do. If such a call ever fails, every check that turns the lines on fails with it (`21`'s jump, `23`'s two line
checks, and the whole of `24` and `25` through their setup).

## The mission lines' cost

ML-08 (`lines-cost` in `25-mission-lines.yaml`) only records numbers, as the runner cannot do sums: frame counts and
the game clock while the ship flies at cluster view, twice with the mission lines on and twice off, with the game's
frame rate cap off. After a run that reached it, apply its bars with the helper beside this file:

```
python3 -I tests/game/ml08_cost.py <the run's folder or its results.json>
```

It prints each sample and the lines' extra time per frame. Exit code 0 is a pass, 1 a fail (more than 1.0 ms a frame),
2 a warning (more than 0.3 ms), 3 no numbers in the file, and 4 inconclusive: both ways ran at a common refresh rate,
so a cap (vsync or a frame limiter) may hide a small cost. Turn that cap off and run the check again.

## Writing a check

- Give every check and every step a `say`: one plain sentence that a player understands. The run's summary is made
  from them.
- Quote log texts from `src/*.uc` exactly, and match them without `^`: the log line starts with the object that wrote
  it. Put a `mark: flush` step right before an `assert_log`, since the game writes its log out only every few seconds.
- Open the map with `OPEN_MAP` and close it in the check's `cleanup` with `CLOSE_MAP`, so the next check starts clean.
- Never close the map from a request: no `InvokeMethod` of `_root.exitGalaxyMap` and no controller X through
  `HandleInputEvent`. Close it with `CLOSE_MAP`, or press X with `PAD_X`: both ask the director (`AskTestPress`), which
  makes the press at the start of its next tick. MeleBridge runs a request at the first ProcessEvent after it comes,
  which can be the update of one of the map panel's handlers, and a close there crashes the game
  (`MassEffect1.exe+0x1a6037`, three times on 2026-12-08). Esc through `PRESS` is a real key and safe.
- End a check with `use: GMN_CLEAN`, and a file with a ROBUST-01 check that uses `GMN_FILE_CLEAN`. A new failure line
  of the mod goes into `gmn_failed` in `_gmn.yaml`, never into a copy of the pattern. A normal fallback stays out of it.
- Never save, load a save, start or close the game, or change a setting that the game writes to the profile. A setting
  changed in memory with `live_set`, or with the mod's own `SetPercent` (which never saves), is fine when the check
  puts it back at its end and in its cleanup (or the file's teardown). The one exception is `27-settings-page.yaml`, in
  its own game start: it presses the settings page's rows, so the mod's settings code runs and asks for a profile save,
  which the mod refuses in a game from a test save.
- Never read or set the profile's whole `IntStats` list. A read returns at most 64 items of a list, then a line that
  says how many more, and a set keeps a list's length; the list is longer (164 entries on this PC). Read or set one
  slot, `IntStats[111]`, on a list that reaches it, or call the mod's `GetPercent` and `SetPercent` on `${settings}`,
  which also work on a shorter list.
- The mission lines are off by default. A check that needs them starts with `use: LINES_ON` and ends with
  `use: LINES_BACK`, with `LINES_BACK` in its cleanup too, or, for a whole file, `LINES_ON` last in the setup and
  `LINES_BACK` in the teardown, as `24-robust.yaml` does. `25-mission-lines.yaml` also ends its last check that needs
  them with `LINES_BACK`, so a put-back that fails fails a check.
