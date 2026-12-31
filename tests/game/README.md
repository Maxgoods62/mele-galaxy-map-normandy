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
- For live travel, Better Normandy Cockpit, in a version that shows the flights. Without it the map has no tabs and
  loads no live travel, and Mod Settings has no Trip pace row. The starts **live**, **routes** and **citadel-landing**
  need it, and so do the checks of the Live Travel tab in `21-relay.yaml` and `23-cluster-travel.yaml`. `00-smoke.yaml`
  and `27-settings-page.yaml` check the mod either way.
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

On 2026-12-30 two tabs at the top of the map, Instant Travel and Live Travel, took the place of the old Destinations
mode. That mode opened with Y or P and closed with Fly Manually, and the button that set a course read Travel. The
checks of live travel were rewritten for the tabs that day and have not run in the game since. The tabs themselves were
tried in the game that day by hand-written steps outside this folder. Every run described
below is older and is the record of its day: where it speaks of Destinations, plan mode, P or the Travel button, it
means the old interface, which the mod no longer has.

The folder holds 160 checks in twelve game starts. The nine starts that need no live travel last ran in full, with
the 120 checks they had then, on 2026-12-18: that run took 46 minutes, install and restore included, with a
build it made itself (`--build`): 118 of the 120 passed. One failure was a mistake in the test:
`32-locked-clusters.yaml` counted its own close with X as a travel, which is now fixed. The other, the on-foot check of
`28-focus-departure.yaml`, needs the game window to lose the focus, and in that start it kept it. Both starts ran again
the same morning and passed 11 of 11. The focus checks of `26-pause-zoom.yaml` and `28-focus-departure.yaml` were then
rebuilt around the focus helper ([The focus helper](#the-focus-helper)), and the pause-zoom and focus starts passed 14
of 14 with it; the files as they are now are the ones that round ran. Two starts, pause-zoom and focus, need that helper
running: without it, three of their checks fail (a control run showed it for the focus start; for pause-zoom it follows
from the same waits). On 2026-12-11 the 91 checks of five starts had taken 35 minutes, and on 2026-12-09 the 84 checks
of four starts 30 minutes.

Live travel adds two game starts, **live** (`26-live-interplay.yaml`) and **routes**
(`28-live-routes.yaml`). To check the new routes on their own, add `--runs routes`. That starts at Noveria, undocks
and runs the seven checks in `28-live-routes.yaml`. Of the four starts that came with the files of 2026-12-18,
enter-key and locked-clusters passed here on 2026-12-29, with live, routes and settings: 48 of 48 checks, over three
runs of one build, because the EA app hung between some game starts. Pause-zoom and focus have not run on this branch
yet. **citadel-landing** (`31-citadel-landing.yaml`, 9 checks with the departure before it) passed 9 of 9 on
2026-12-28, in 5 minutes.

On 2026-12-20 the controller checks covered the relay, a manual departure from the system
to the cluster, cancelling a plan from the galaxy, and the unscanned MSV Majesty. The tests sent
controller events through the game and used its own controller bar. They did not require a
physical controller. The mission line check moves toward the Pax arrow before the screenshot
because the label can be below the window at the starting point.

On 2026-12-14, before the files of 2026-12-18 came in, the branch's 119 checks in seven game starts all passed in one
run with Galaxy Map Trackers installed.
Two starts needed a retry before reaching the main menu. The tests used controller events,
including a repeat of A with no release, and keyboard input sent to the game window.
The run checked that closing Destinations restored the original bindings and that P over
the unscanned MSV Majesty left scanning to Y. No physical controller was used.

Additional checks on the old interface used the pointer coordinates of the visible buttons and planets at 16:9. Clicks
opened Destinations, zoomed out, looked inside Strenuus without travelling and started a flight to Veles from the
Travel button. A conflicting key assignment hid the shortcut without changing the original assignment.

The test runner's ordinary key step sends a press and a release. That worked for P, which opened Destinations, and it
works for Enter. It did not reproduce a held arrow key. With the game in front, holding Right moved the ring, releasing
it stopped movement and the ship stayed put. The four menu direction events also moved the ring in the game.

An earlier preview of Xawin crashed while drawing an orange dot with invalid coordinates.
After the drawing limit and screen checks were added, six consecutive Xawin previews and
cancellations passed. The routes run also checks that the approach stays visible.

On 2026-12-12, before the files of 2026-12-18 came in, the branch's 116 checks in seven game starts all passed across
the full run and a rerun of **routes** on the same game files. In the first run a pending transmission took the camera
0.1 seconds after the map opened. Polling for the camera every 0.25 seconds missed that opening, so the call and the
following preview timed out. The test now checks the opening and arrival in the log and waits for the conversation. All
eight checks in **routes** then passed, including the call, the restored orbit and the return preview. The game files
were unchanged for the rerun.

Since 2026-12-11 the mission lines are off by default, and the tests turn them on only where they need them: the
setup of `25-mission-lines.yaml`, `24-robust.yaml` and `26-live-interplay.yaml`, the jump check of `21-relay.yaml` and
the two line checks of `23-cluster-travel.yaml`. Every other file that opens the map (`00`, `10`, `20`, `22`, `29`,
`30` and the rest of `21` and `23`) runs with the lines off, unless your profile holds exactly 1 in their setting.
Before that day, with the lines on by default, every file ran with them on.

The Map autosaves setting is on by default. `10`, `20`, `21` and `23` check what the mod decides about its autosaves, so
their setup turns it on, in memory only, after noting your setting, and their teardown puts it back.

Run this folder through `e2e.py` only. `e2e.yaml` is not a test file: it tells `e2e.py` which files run in which game
start. The toolkit's `scenario.py`, given the whole folder, would run every file in one game. To run single files by
hand with it, name the files, not the folder.

Each run gets its own folder in the e2e store (`E2E_STORE`, or `MELE_E2E_STORE` in the toolkit's
`tools/mele-mcp/build.env`). Read its `summary.md` first: its first line says whether you have anything to do. The exit
code is 0 when every check passed, 1 when a check failed, 2 when something the run needs was missing (nothing was
tested), 3 when the run was stopped, and 4 when the game could not be put back as it was (the summary says how to
finish).

## The game starts

`e2e.yaml` lists them, twelve on this branch, with 49, 12, 11, 17, 10, 16, 9, 7, 10, 4, 8 and 7 checks in the order
below (160 in all). Within one start the files run in order, in the same game, and each goes on from where the one
before it left the game.

- **noveria** (slot 99): `00-smoke.yaml`, `10-noveria-dock.yaml`, `20-pax-system.yaml`, `22-pax-flight.yaml`,
  `25-mission-lines.yaml`, `21-relay.yaml`. `22` and `25` run before `21` because `21` ends with a jump out of the Pax
  cluster.
- **noveria-travel** (slot 99): `10-noveria-dock.yaml`, then `23-cluster-travel.yaml`, which travels to Strenuus. It
  needs its own game start: the Pax files need the Normandy in Pax.
- **robust** (slot 99): `24-robust.yaml` alone, so a crash from its button mashing harms no other file.
- **live** (slot 99): `10-noveria-dock.yaml`, then `26-live-interplay.yaml`, the planned trips. Its trips move the
  ship and park it at Pax's planets, and its last travel jumps out of the Pax cluster, so it gets its own game start,
  as `23` does.
- **routes** (slot 99) starts where **live** starts. It runs `10-noveria-dock.yaml` followed by
  `28-live-routes.yaml`. The Normandy leaves the Horse Head Nebula on this trip.
- **citadel** (slot 98): `29-citadel-refusals.yaml`, then `30-citadel-dock.yaml`. A Citadel save is loaded only when
  the game starts: loading it again in a running game crashed about 4 times in 10. `29` never leaves the dock, so `30`
  still has the departure to test. The Citadel files are numbered 29 and 30 so that they sort after the Noveria files.
- **citadel-landing** (slot 98): `30-citadel-dock.yaml`, then `31-citadel-landing.yaml`, which goes on from the
  undocked ship. Its landing loads the Citadel's level a second time in the same game. By hand, such a landing crashed
  the game once ([how-it-works.md](../../docs/how-it-works.md#what-was-tested)), so it has a start of its own and runs
  last in it.
- **settings** (slot 99): `27-settings-page.yaml` alone, so a Mod Settings menu left open, or a crash in the mod's
  settings code, harms no other file. It never opens the galaxy map. It is numbered 27 because the live-travel branch
  has its own `26-live-interplay.yaml`.
- **pause-zoom** (slot 99): `10-noveria-dock.yaml`, then `26-pause-zoom.yaml`, in a start of their own, so a pause or
  a slowed game clock left behind harms no other file. Its focus check needs the focus helper.
- **focus** (slot 99): `28-focus-departure.yaml` alone. It needs the Normandy still docked, so `10` does not run first,
  and it needs the focus helper.
- **enter-key** (slot 99): `10-noveria-dock.yaml`, then `31-enter-key-relay.yaml`, whose last check jumps out of the
  Pax cluster.
- **locked-clusters** (slot 99): `10-noveria-dock.yaml`, then `32-locked-clusters.yaml`, whose last check jumps out of
  the Pax cluster too.

## The focus helper

Three checks move the game window's focus for real: `focus-loss-during-zooms` in `26-pause-zoom.yaml`, and
`alt-tab-holds-the-game-on-foot` and `alt-tab-during-departure` in `28-focus-departure.yaml`. The runner cannot do that,
so a helper outside it does. It follows each new `progress.log` under the run store. On a step named `focus-away` it
minimizes the game window, as an Alt+Tab out of a full-screen game does (it first brings the window to the front if it
is not); on a step named `focus-back` it restores the window and makes it the foreground window. It logs each change of
the foreground window with the time on the clock DebugLogger writes, so its log lines up with the game's. After each of
those steps the check waits for the game's own `HasFocus` to change, so without the helper the three checks fail, in a
plain full run too: at their first `focus-away` when the game window is in front, at their first `focus-back` when it is
not. A control run of the focus start without it, on 2026-12-18, failed both Alt+Tab checks, as it should.

The helper is the PowerShell script `focusd.ps1` in this folder. Start it in the background before the run, wait until
its log has a line with `START helper`, run `e2e.py`, then create its stop file:

```
powershell.exe -NoProfile -ExecutionPolicy Bypass -File '<this folder>\focusd.ps1' \
  -Root '<e2e store>\runs\galaxy-map-normandy' -Log '<log folder>\focusd.log' -StopFile '<log folder>\focusd.stop' &
```

All three paths are Windows paths. `-Root` is this mod's folder in the run store, and the log and stop file go in a
folder of your own, outside the repo. The helper also stops by itself after `-MaxMinutes` (120 by default). It was
tested only with the game in a window (about 1550x900), never full screen. It pressed no key in that round: restoring
the window always brought it back, and its last resort, a tap of Alt, never ran. In a window, a real Alt+Tab deactivates
the window rather than minimizing it; that the game sees the same focus loss then is untested.

## What each file checks

- **`00-smoke.yaml`**, a quick first round. The mod is loaded once and running, and keeps none of its ship models or
  sounds in memory while the map is closed (VER-02). The map opens on Noveria up close and the mod's listener for the
  Back button passes its own test (OPEN-01, short). The mod found the two parts that load with the Normandy (the
  mission boxes and the mass relay), made the mass relay, and loaded its live travel only if Better Normandy Cockpit is
  installed (SMOKE-LINKS). The controller's X closes the map at the dock at once, and the Normandy stays docked
  (CLOSE-02). Over the whole file, the mod logged no failure and caused no script error (ROBUST-01). If this file
  fails, look here before the others.
- **`10-noveria-dock.yaml`**, docked at Noveria. Opening the map shows Noveria up close, ready to leave the dock with a
  zoom out (OPEN-01). Then Esc there plays the Normandy's departure: the map comes back over the Pax system 15 to 21
  seconds later, the ship is out of the dock, the three game links the mod borrowed are the game's own again, no relay
  movie played, and closing the map locks the airlock (UNDOCK-02). This check runs last because it changes the game:
  the Pax files start from it. It also checks that the opening's autosave decision came before the departure, and that
  the departure, which stays in the same system, makes no arrival autosave (SAVE-06).
- **`20-pax-system.yaml`**, undocked over the Pax system. The map opens where the ship was left, with the ship drawn and
  the game's cursor ring hidden (FLY-01). Esc closes it at once, keeps the spot and loads no level (CLOSE-01), and after
  the controller's X everything the mod changed on the map is the game's own again (CLOSE-04). A spot of your own comes
  back after a close (SPOT-01). The ship models and sounds are let go after a close and come back at the next opening
  (BOOTMEM-02). Flying past the ring at the edge of the system goes up to cluster view (EDGE-01); a close there opens
  again in cluster view, and a pick of Pax goes back to system view (SPOT-02). After a dive back from the relay, Esc
  closes the map in place (DIVE-02). The autosave on opening is decided about half a second after the map stands still
  (SAVE-01), and the one on closing after the close, with the spot written into plot ints 752 to 756 (SAVE-02, SPOT-13).
  With the Map autosaves setting off, in memory only, both decisions say that the setting is off, the spot is still
  written, and the setting on again brings the next decision back (SAVE-09). The director is made to read those ints
  again, as after a load, and takes the spot back in system view and in cluster view (SPOT-14, SPOT-15), but not a spot
  noted in another system (SPOT-16). Nobody travels in this file.
- **`21-relay.yaml`**, the mass relay over Pax. The cursor on the relay lights it up. Choosing the Live Travel tab
  there starts no jump, and back on Instant Travel, Esc closes the map (RELAY-01). A reopen on the relay shows Plot
  Mass Relay Jump on A at once (SPOT-09). Enter on the relay pulls the map out to the galaxy view (RELAY-02), and B or
  Esc there dives straight back to the relay (DIVE-01). The Live Travel tab can be chosen in system and cluster views.
  B stays hidden on Instant Travel and zooms out on Live Travel (PAD-01). A lockdown that starts at the galaxy view,
  set in memory, stops the jump before anything is written (JUMP-10). Last, a jump to the Attican Traverse with the
  relay movie turned off in memory only: no movie plays, the map lands beside the new relay, and no second departure
  from Noveria plays (JUMP-02); the arrival autosave is decided only after the landing (SAVE-05), and the mission the
  arrival's call gives gets its line (ML-04). The mission lines are off by default, so that check turns them on for
  itself, in memory only, and puts the setting back at its end. The test save has not heard the Attican Traverse's
  story transmission yet: the test checks that it still plays on arrival, and answers it with the controller's A, only
  while the game shows a conversation.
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
  At the MSV Majesty, B has no effect on Instant Travel, and choosing Live Travel there scans nothing. The normal Y
  scan works after going back to Instant Travel (LIVE-UI-03).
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
- **`26-live-interplay.yaml`**, the Live Travel tab and its trips beside the map's own features, in the live start: its
  autosaves, its kept spot, the lockdown, the mission boxes and the controller's A. Every trip is planned through the
  director's test calls to Veles or Svarog at 200 % pace, then started with Enter. After a trip that ends with the map
  open the Live Travel tab stays lit, so a check that then needs the plain map chooses Instant Travel first. Its 14
  checks, what each proves and their first results are under [The live travel checks](#the-live-travel-checks). The
  setup turns the mission lines on, in memory only, so every trip runs beside the full lines object and LIVE-LINES-01
  has boxes to hide; the teardown puts your setting back.
- **`26-pause-zoom.yaml`**, after the Noveria departure: the Steam overlay's pause (its event, called directly) in each
  half of the zoom into Pax and of the dive back to the relay, Esc in the second half of each, and the window's focus
  taken in the first half of each and given back in the second, after a check that the game pauses itself on foot
  without it (ROBUST-12, CLOSE-05, DIVE-07).
- **`27-settings-page.yaml`**, the mod's page in Mod Settings, in its own game start. Mod Settings opens without the
  pause wheel, its first page has the Galaxy Map Normandy row, and the row opens the page. The page lists Flight sound
  volume, Mass relay movie, Mission lines, Map autosaves, Mass relay size, Trip pace (only with Better Normandy Cockpit
  installed), the four cluster rows, the four system rows and Restore defaults, in that order. With their settings at 0,
  Mission lines reads Off and Map autosaves On (SETTINGS-01). Mission lines' button turns the lines on (stored 1, the row
  reads On) and off (stored 0, Off); with a stray 101 in its place the row reads Off, and one press turns the lines on
  (ML-09). Map autosaves' button turns the autosaves off (stored 1, the row reads Off) and on (stored 0, On); with a
  stray 101 the row reads On, and one press turns them off (SAVE-09). Restore defaults puts 0 in thirteen of the mod's
  settings, so the lines are off, and the relay movie and the autosaves are on, and leaves no Trip pace chosen
  (SETTINGS-07). Each press logs that the profile was not saved, as the game comes from a test save (part of
  SETTINGS-02). Esc goes back to the first page and Esc again closes the menu. The setup notes the thirteen settings and
  the Trip pace one by one, and at the end each is put back as it was and read back, in memory (the Trip pace only
  written when it changed, so the profile's list keeps its length); the teardown does it again in case a check stopped
  early. Pictures of the page with Mission lines Off and On, and with Map autosaves On and Off, are for a person to look
  at.
- **`28-focus-departure.yaml`**, docked at Noveria: two Alt+Tabs made by the focus helper during the departure scene,
  after a check that the game holds itself on foot when the focus goes; one departure, undocked over Pax (UNDOCK-16).
- **`28-live-routes.yaml`** switches between the two tabs. On Live Travel the flight time to Veles appears as the ring
  rests on it. Moving off removes Set Course. Repeating an earlier press of A cannot launch the flight. The tests show
  the controller bar with the game's own refresh function, read its labels and check that the mouse buttons disappear.
  They use controller input events and send Enter and Esc to the game window. The ring moves by script. A planet click
  uses the position of the planet as the point under the mouse. The tests then leave a planned flight to Xawin, preview
  the Pax relay and travel to Trebin through Utopia. They watch the first jump and close the map before the second.
  They check the parked orbit, both movie counters and the single arrival when the map reopens. If the developer save
  has a pending call, they answer only while a conversation is active. The return preview checks the turn at the Pax
  star. The last check reads the log for script errors.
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
- **`31-citadel-landing.yaml`**, after the departure of `30`, in the citadel-landing start. A planned trip to Widow's
  relay parks there and never lands (LIVE-LAND-01). A trip to the Citadel then arrives with the landing held back by a
  long `CalmSeconds`, in memory only: the ship waits in orbit, and saves and the map are not blocked. The Live Travel
  tab lights up but plans nothing while the landing is due, and a course the test sets all the same, through a test
  call, ends the landing for good (LIVE-LAND-02). Last, a trip with the map closed lands: one step after the other in
  the log, int 13 at 10101 when the level is asked for, the docking scene, then ints 13 and 45 at 10101 with no trip
  left in 769 to 779 (LIVE-LAND-03), and the map opens on the Citadel, docked (LIVE-LAND-04). The game saves by itself
  after a docking scene, so the test turns that event off in memory. If that step fails (a warning), the game's own
  autosave may be written, and `e2e.py` puts the save folder back.
- **`31-enter-key-relay.yaml`**, after the Noveria departure: Enter, posted to the game window, does nothing off the
  relay, does what A does on it, dives back on your own cluster and jumps on another (KEY-01 to KEY-04).
- **`32-locked-clusters.yaml`**, after the Noveria departure: the five clusters the test save has not opened are hidden
  and unusable, Enter, A and a click there start nothing, and Enter on an open cluster jumps at once with the
  relay movie, with no live flight (LOCK-01 to 03, JUMP-01).
- **`_gmn.yaml`** holds what the files share: the mod's object names, the one list of log lines that mean the mod failed
  (`gmn_failed`), and the steps to open the map, wait until it stands still, close it, press a key or a controller
  button, and check that the mod logged nothing that failed, in a check (`GMN_CLEAN`) or in a whole file
  (`GMN_FILE_CLEAN`). It also turns the mission lines on for a check that needs them (`LINES_ON`) and puts your setting
  back (`LINES_BACK`), and does the same for Map autosaves (`AUTOSAVES_ON`, `AUTOSAVES_BACK`). Files that start with `_`
  are never run on their own.
- **`_gmn_travel.yaml`**, included after `_gmn.yaml` by the travel files: the map's cursor, ship and relay, the cluster
  actors, and the steps to move the cursor, put it on the relay, pick Pax in cluster view (that pick fails at once if
  it starts a travel), and check that a close gave the map back to the game as it was.

Every file starts and ends with the galaxy map closed. Every file's last check is also ROBUST-01: over the whole file,
the mod logged no failure and caused no script error.

## The live travel checks

Added on 2026-12-09, when live travel was rebased onto relay-placement, and rewritten on 2026-12-30 for the Instant
Travel and Live Travel tabs. The texts below say what each check does now. The results after them are older: "passed
then" is the full run of 2026-12-09, their first in the game, on the old interface (plan mode, opened with Y or P) and
with every trip at 200 % pace. The checks for the tabs have not run in the game yet.

- **SMOKE-LINKS** (`00-smoke.yaml`): the mod finds the mission boxes and the mass relay in the Normandy's level, and
  makes the real mass relay, not the small stand-in it keeps loaded from boot. This proves that moving the relay out of
  the boot package works in the game. Live travel has a package of its own: with Better Normandy Cockpit installed the
  mod loads it at its first tick (`LK_OnDemand`), and without it there is no live object at all (`LK_NoCockpit`).
  Passed then with `ML_Level`, `RL_Level` and a `GalaxyMapNormandyRelay` object; the live travel code was still in the
  Normandy's level that day.
- **LIVE-SAVE-01**: choosing Live Travel and going back to Instant Travel without a course makes no autosave, and the
  close after it is decided once, as usual. Passed then, 15 s.
- **LIVE-SAVE-02**: Live Travel chosen right after the opening waits up to 4 s for the opening's autosave. With that
  autosave's own wait stretched to 6 s in memory, the plan opens first and holds the autosave, which is decided once,
  after Instant Travel is chosen. Passed then, 25 s, when plan mode opened without waiting for the autosave.
- **LIVE-LOCK-01**: with the Normandy locked down (bool 4388 set in memory, so conditional 791 is true), the Live Travel
  tab is refused, the map stays on Instant Travel and the log says why. After the close none of the mod's own keys is
  left in the game's key rows. Passed then, 12 s, with the P key in place of today's keys.
- **LIVE-LOCK-02**: a lockdown that starts with a course ready takes Set Course away, and the line under the place says
  that travel is locked. Pressing Set Course anyway logs one refusal per press, starts no trip and leaves the contract
  as it was; the place stays picked until Instant Travel is chosen. Passed then, 15 s. The error sound plays in the
  code, but no test hears it.
- **LIVE-SAVE-03**: a trip with the map open makes no autosave on the way, and one arrival autosave decision, logged
  after the trip view gives the map back. The contract then reads parked (769 = 3), the Live Travel tab stays lit and
  its plan opens again by itself, and the close after it is decided once. Passed then, 53 s.
- **LIVE-SAVE-04**: a close during a trip makes no close autosave and leaves no spot in the story values (752 = 0).
  The trip parks with the map closed and makes no arrival autosave. Passed then, 115 s.
- **LIVE-SPOT-01**: after a park, a close keeps the park as the ship's spot (752 to 756 against 776 and 777, within
  1.5 tenths of a map unit), the next opening puts the ship at the park, and a close from the Live Travel tab with the
  controller's X keeps the spot and the trip. Passed then, 77 s.
- **LIVE-SPOT-02**: as after a load, a system-view spot in the story values (the earlier park at Veles) loses to the
  trip's park at Svarog, while a cluster-view spot wins and leaves the park unchanged. Passed then, 139 s.
- **LIVE-LINES-01**: while the trip view owns the map, the mission boxes are neither wanted nor worked out again; after
  the trip view gives the map back they are wanted again, and they come back with the ring at the system's edge once
  Instant Travel is chosen. Test save 99 has no mission next to Pax, so the boxes under the edge arrows are checked only
  where one waits. Passed then, 69 s. Since 2026-12-11, with the lines off by default, the file's setup turns them on
  and this check reads them on at its opening; that version passed on 2026-12-11.
- **LIVE-LOCK-03**: a lockdown that starts during a trip stops the ship and parks the trip where it is (stopping, then
  parked). With the map open one arrival autosave decision follows, and the map then goes back to Instant Travel by
  itself. Passed then, 18 s, without the tab.
- **LIVE-LOAD-01**: with a trip parked and the map closed, the director's read of the game's state as after a load
  puts the ship's music back (int 74 from 8 to 0) and leaves the live link, the trip and the contract as they were.
  The map then opens at the park. Passed then, 85 s.
- **LIVE-PAD-01**: on the relay, A reads Plot Mass Relay Jump. The Live Travel tab takes the label away, and Instant
  Travel gives it back within 3 s, with at most 5 repairs of the label. Passed then, 16 s.
- **LIVE-MANUAL-01** (added 2026-12-29): after a planned trip to Veles, a pick of another cluster with A on Instant
  Travel is the direct jump with the relay movie. No live flight starts, ints 13 and 45 hold Attican Beta's relay
  system, and 769 is 0 (no trip). Passed on 2026-12-29, on the old interface, with Better Normandy Cockpit installed.
- **ROBUST-01**: over the whole file, no failure line and no script error. Passed then.

The file puts back every story value it changes (ints 752 to 756 and 74, bools 4388 and 2606); in the run of 2026-12-09
each one came back. `gmn_failed` in `_gmn.yaml` gained four kinds of line that day: the relay's class missing from the
Normandy's level (`RL_Missing`), live travel's class missing (`LK_Missing`, now from its own package and only with
Better Normandy Cockpit installed), and the live object's two guards against a plot table it no longer owns ("contract
not mine", "the plot table was replaced"), which only a save loaded in a running game should cause.

This file alone does not cover physical inputs, loading saves or trips outside Pax. The routes run covers
travel across systems. The hand checks below cover part of the rest.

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
- **The Citadel landing in its other forms**: with the map open, after a load of a save made while it was due, broken
  off by a conversation in the middle of the fade, and from Better Normandy Cockpit's seat. Each needs a landing of its
  own, or a real save.
- **JUMP-02 from a dock** (a jump with the relay movie off while the Normandy is docked and the dock departure is off):
  the noveria start jumps only after its departure.
- **The edge arrow in two pictures to look at** (`25`'s lines on the arrow to Strenuus, `23`'s arrow back to Pax): the
  pictures frame no arrow, in the runs of 2026-12-08 and 2026-12-09 alike. The checks themselves read the arrows' text
  from the game and passed. On 2026-12-12 a separate visual check moved the ring towards
  each arrow. Both labels were visible, including the Mass Relay line under Pax. That
  developer save had no pending Noveria mission. The automated test checked the mission
  text in the other save.

## Checked by hand

### Controls on 2026-12-18, without live travel

On 2026-12-18, on a build without live travel, these were checked by hand with a real Xbox controller and the mouse:

- On the relay, A read Plot Mass Relay Jump and pulled out to the galaxy view. At the galaxy view, B read Cancel and
  went back to the relay. At the cluster view and in system view, no B prompt showed. X read Exit and closed the map.
- A system picked with A at the cluster view zoomed in smoothly, with no camera jump.
- Docked at Noveria, B (Zoom Out) left the dock, and X closed the map with the ship still docked. A mouse click on the
  Zoom Out button at Noveria's dock left the dock too.
- A save that came while the ship flew with the mouse stopped it until the next press. After the change that makes a
  save wait while the left button is down, the ship kept flying over six arrivals in four systems.

### Live flights on 2026-12-12

The two mods ran together on the expanded map, with the old Destinations interface: P opened and closed it. These
flights used the test slots and left the careers alone.

- Cancelled from galaxy view with P and returned to Sol. Started the flight from Sol to Trebin from
  galaxy view after looking at the travel time over the planet. Followed all three jumps on the open
  map, including the turns through Arcturus and Utopia. The ship stayed on screen through both turns
  and appeared by the far relay as each zoom ended.
- Reached Terra Nova from Sol and set a new course while the map stayed open. Checked the position
  and direction marks at 50, 100 and 200 percent ship size.

- Selected the relay and a star as destinations. Parked at Charon. Selected Arcturus using the normal
  relay command, which still flew live on that build (since 2026-12-29 it is the direct jump of v2.0). Also tested a
  direct jump with no movie.
- Opened and closed the map during the tunnel. Reopened the map after arriving, including a flight to
  Earth through Arcturus. A restart of the flight code in memory during a jump resumed the same leg.
- With all charts open for this test, set a single course from Hoc to Palaven. The game log recorded the eight
  hops, in order, through Hercules, Antaeus, Utopia, Pranas, Widow, Aralakh and Aru to Trebia. The previous
  completed system stayed at Hoc. On reopening the map, Trebia ran the arrival once and the ship was beside
  Palaven. Neither the relay movie nor the flyby ran.
- The route from Yangtze to Vellamo in Amur chose the second entry heading, with a final approach
  of 53.1 seconds and a tightest turn of 20.4 map units. The same check at the Pax star from outside
  the cluster found 55.3 seconds and 18.1 map units. Both pass the minimum turn radius of 15.
- These checks did not write or reload a mid-flight career save.

### Earlier checks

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

Live travel was checked by hand later that day, on the build the full run tested, in developer save 99 and in the
career, with the save folder put back afterwards. There were no tabs yet: plan mode was a mode of its own, which the P
key opened and closed.

- One arrival autosave written when a trip parks with the map open, after the trip view gives the map back, and the
  save holds the same story values as the game. A close during a trip writes nothing; the next opening and close after
  the park write one save each.
- Saves loaded in a running game while a trip flies: a parked save, a save made during a trip with the map closed, and
  a save with no trip. The old director writes nothing and logs at most its guard line; the new one resumes, parks or
  stays idle as after a fresh start. A save made with the map open and a trip parked loads into a normal ship, with the
  ship's music, and the next opening is at the park.
- The lockdown refusing plan mode to the real P key, and Set Course to the debug call; A on the relay before, in and
  after plan mode; the mission boxes in plan mode, during a trip and after a jump; the Mission lines and Trip pace rows
  in Mod Settings, in English; the game's QuickSave key doing nothing while the map is open, in plan mode or during a
  trip.
- The 2026-12-05 checks again: undocks at the Citadel and Noveria, plan mode and a trip right after an undock, a stale
  park at a dock ended, and the relay jump after an undock with a park in place (only the relay movie plays, one
  autosave after the landing).

In such a career run, `gmn_failed` also matches two kinds of line that are expected there: the mod's real autosaves
(": written after") and the old director's guard after a load in a running game ("the plot table was replaced"). Sort
those hits by hand.

Not run in game yet, by hand or here: the mod's lockdown refusal with a real save (the game keeps the map out of reach
first: in the first lockdown its console refuses the map, and after Virmire Shepard cannot reach the Normandy) and its
error sound heard, on the relay, on the Live Travel tab or on Set Course; a +N more box on an edge arrow; A after a
reopen on the relay with a real controller; a real Steam overlay; and a real Alt+Tab key press, or any focus change
with the game full screen. For live travel this also leaves the saving box showing while the ship flies with the mouse
(checked on 2026-12-18 without live travel only); a loaded save whose contract serial (768) equals the running trip's
(it needs an edited save); the two tabs, with their keys, their buttons and the time left during a flight, by hand and
during a save; a real controller; the Mod Settings rows in French or German; the frame cost while a route is planned;
and the controller's X closing the map during a pause (the 2026-12-05 rare case, which the test press cannot reach).

## With Galaxy Map Trackers

On 2026-12-18 the mod ran beside Galaxy Map Trackers 1.3 through `e2e.py`, with a test file kept outside this folder,
since these tests cannot count on that mod being installed: `10-noveria-dock.yaml`, then a file that gives the game
three missions in the Horse Head Nebula (Noveria: Quarantine, and Missing Person and UNC: Hostile Takeover, which Galaxy
Map Trackers names too), turns the mission lines on, jumps to Attican Beta and back, and reads every label's second line
and every box at the galaxy view, at five cursor spots of the cluster view, and in Pax's system view after the jump
back. Its second round passed 10 of 10: each mission named once, no place with another place's name or mission, UNC:
Hostile Takeover only under the arrow to Fortuna and not over Pax (the 1.5 bug), and no script error from either mod.
The mod hid 10 out-of-date labels over the file, one of them during the jump back. The first round failed 3 checks from
one mistake in the test: it expected at least 72 map labels, the count of the 2026-12-13 install, which had more rows
merged into that table (Pinnacle Station's among them). This game, reset to a clean copy and given only the LE1
Community Patch, this mod and Galaxy Map Trackers, has 69: 3, plus 6 + 1 + 59 rows of the merged mission table. The test
now expects exactly 69, and the two later failures followed from the first.

Limits: the label read takes each game label's second line, never its title, and counts a label anywhere on the movie's
stage, not only on the screen; the Pax picture after the jump was taken about 80 seconds after the landing and shows
only part of the labels; and the run used a build made a few hours before the full run's, not that build. It was made
from the commit before the autosave's mouse-button change, with that change not yet committed: its
`Startup_MOD_GalaxyMapNormandy.pcc`, which holds every class, is byte for byte the full run's, and the two packages that
differ, `GalaxyMapNormandy_NOR10.pcc` and `GalaxyMapNormandy_SFX.pcc`, hold the same exports at the same sizes. One
warning: the mission lines' list of lit places held Noveria and Fortuna but not Strenuus, though
`src/missions/places.tsv` has a line for quest 9258 (Missing Person) there, so only Galaxy Map Trackers named it; not
looked into yet.

## Steps not proven in game yet

A step built on something read from the code but not yet seen in the game is `optional`: when it fails, the check goes
on and the report shows it as a warning. Each one carries a comment that starts with `# inferred:`, so
`grep -n '# inferred' tests/game/*.yaml` gives the current list. Once a run shows one holds, remove its `optional` and
turn its comment into `# proven in game <date> (was inferred): ...`.

On 2026-12-07, 48 such steps held in every run that reached them and became hard checks, and the full run after that
passed all 64 checks. Ten stay soft on purpose, because what they read depends on timing or on a path the game takes
only sometimes. The work of 2026-12-08 added eight more, listed after these, still marked `# inferred`. The full run
of 2026-12-09 on relay-placement reached all eighteen and none failed, and the run of live travel rebased onto it, the
same day, reached them again with no warning. That is the second run that agrees: the eight can now become hard
checks, which is not done yet. `26-live-interplay.yaml` has no soft step.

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
- `26-live-interplay`: the lines turned on by its setup (`LINES_ON`) and put back by its teardown, and LIVE-LINES-01's
  read of them at its opening.

The rest of `27-settings-page.yaml` and ML-09 in `25-mission-lines.yaml` are hard checks; all passed in their first
run, on 2026-12-11. So did `LINES_ON` and `LINES_BACK`, which call the mod's static `GetPercent`, `SetPercent` and
`IsMissionLinesOn` on its settings class's default object, as the noting and putting back of `27-settings-page.yaml`
do. If such a call ever fails, every check that turns the lines on fails with it (`21`'s jump, `23`'s two line
checks, and the whole of `24`, `25` and `26-live-interplay` through their setup).

The Map autosaves steps (SAVE-09, `AUTOSAVES_ON`, `AUTOSAVES_BACK` and slot 112) were added on 2026-12-31 and passed in
their first run that day. The settings start passed 7 of 7, noveria-travel 11 of 11 and noveria 47 of 48. The one
failure, `22-pax-flight/ship-follows-cursor`, was the runner's: it stood still for 1.1 s right after it moved the
cursor, longer than the 0.7 s flight it was about to look for. `10` and `22` then ran again, and the same check failed
the same way at an earlier step: 1.3 s after the cursor moved, the ship had flown 237 of its 240 map units, its normal
speed. So that check has not passed in one go with this build; every step it reached before each stop passed. The other
six starts did not run with this build. No test here loads a career: that a save file is really written, or left alone,
was checked by hand that day (see the changelog). Those runs were of v2.0, without live travel: on this branch the Map
autosaves steps came in with the merge of the same day and have not run yet.

Added on 2026-12-18:

- `26-pause-zoom`: the camera and the director standing still during the overlay's pause (`PZ_HOLD`, in each of the
  four pause checks), and the mod's line for an Esc close the game refused during each zoom's landing. All held in the
  full run and in the focus round of that day, and can become hard checks.
- `28-focus-departure`: seven steps on what the game does while the window is away during the departure (the scene's
  position read live, no hold during the scene or at its end, the end's black taken off). All held in the first run
  with real focus changes, and stay optional until a second such run agrees.

Added on 2026-12-28:

- `31-citadel-landing`: the event of the game's autosave after a docking (its path, and that turning it off stops the
  save), how the Kismet log names the start and the end of the docking scene, and the fly-by loading movie's line. All
  held in the first run, and stay optional until a second run agrees.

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
- Never write plot ints 768-779 (live travel's contract) by hand while the director's live object exists: the object
  reads a value it did not write as another director's, or as a foreign write that stops its trip. End a trip through
  the object itself, `live_call` of `${dir}>Live` `StopTrip(true, '<why>')` (`LIVE_CLEAN` in `26-live-interplay.yaml`),
  which clears 769-779 and leaves the serial in 768.
- Never read or set the profile's whole `IntStats` list. A read returns at most 64 items of a list, then a line that
  says how many more, and a set keeps a list's length; the list is longer (164 entries on this PC). Read or set one
  slot, `IntStats[111]`, on a list that reaches it, or call the mod's `GetPercent` and `SetPercent` on `${settings}`,
  which also work on a shorter list.
- The mission lines are off by default. A check that needs them starts with `use: LINES_ON` and ends with
  `use: LINES_BACK`, with `LINES_BACK` in its cleanup too, or, for a whole file, `LINES_ON` last in the setup and
  `LINES_BACK` in the teardown, as `24-robust.yaml` does. `25-mission-lines.yaml` also ends its last check that needs
  them with `LINES_BACK`, so a put-back that fails fails a check.
- With the Map autosaves setting off, every autosave decision says so and nothing else. A file whose checks expect
  another answer has `use: AUTOSAVES_ON` last in its setup and `use: AUTOSAVES_BACK` in its teardown.
