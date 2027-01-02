# Tuning

The director is the actor that runs the ship, its sound and the mouse while the galaxy map is open. Its class is
`GalaxyMapNormandyDirector`, in [`src/GalaxyMapNormandyDirector.uc`](../src/GalaxyMapNormandyDirector.uc). Every value
on this page is a property of that class, and its default is in the `defaultproperties` block at the end of the file.

You can try a value in a running game, where the change lasts for a while. To keep it, you change its default and
build the mod again. The in-game settings work on top of some of these values.

Speeds are in the game's distance units per second. Sizes in pixels are for a screen 1080 pixels high, and they scale
with the height of your screen.

## In-game settings

The Galaxy Map Normandy page of the Mod Settings Menu has four settings for each map level, and Flight sound volume for
both. Each one multiplies a director value. The page's Mass relay movie row is not a director value: it changes the
map's travel scene ([Mass relays](#mass-relays)). Neither is its Mission lines row: it picks the object the director
makes for the mission lines at each opening ([Mission lines](#mission-lines)). Nor is its Map autosaves row: the
director asks for it as each of the mod's autosaves comes due ([Autosaves](#autosaves)).

| Setting | At cluster level | In system view |
|---|---|---|
| Flight speed | `ClusterFlightSpeed` | `SystemFlightSpeed` |
| Turn rate | `TurnSpeed` | `SystemTurnSpeed` |
| Ship response | `ChaseSpeed` | `SystemChaseSpeed` |
| Ship size | `ShipScale` | `SystemShipScale` |
| Flight sound volume | the flight sound's volume ([Sound](#sound)) | the same |

Each setting is a percent of the default: 50, 75, 100, 125, 150 or 200, and Flight sound volume 0 to 140 in steps of
10. The director reads the settings once, each time the map opens. It multiplies a value by its setting whenever it
uses the value, and never writes the result back. So a value you change in a running game still gets the setting on
top. [using.md](using.md) shows the settings pages and says where the game keeps them.

Flight speed reaches further than the other settings. The flight speed value times its setting is the speed scale of
that map level, which the director keeps in `SpeedScale`. The speed scale multiplies the game's own cursor speed, the
galaxy camera's `m_fMovementScalar`. That speed moves the map cursor for the controller and for the mouse. The game
gets its own value back when the map shows the galaxy level or a planet, or closes. The speed scale also multiplies
these values:

- `ClusterMaxSpeed` and `SystemMaxSpeed`, the ship's top speeds.
- `FullSpeed` and `SystemFullSpeed`, the speeds where the flight sound reaches its top pitch and volume.
- `FlyClusterSpeed` and `FlySystemSpeed`, the top speeds of the mouse's heading model.

Turn rate scales the turn of the nose toward the ship's motion. While the mouse flies the ship in the heading model,
the nose turns at `FlyTurnRate` instead, and no setting changes that.

## Try a value in a running game

### What you need

- MeleBridge for LE1 (`MeleBridge.asi`), an ASI mod from the toolkit. It lets tools read and write objects in the
  running game. There is no prebuilt download. The
  [MeleBridge README](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/tools/mele-bridge/README.md) shows
  how to build it and install it into `Game\ME1\Binaries\Win64\ASI`, with the game closed.
- mele-mcp, the toolkit's MCP server. Its `live_find`, `live_get` and `live_set` tools talk to MeleBridge.
  `./build.sh` builds a copy into `build/tools/mele-mcp`. You call the tools from an MCP client, which is a program
  that calls a server's tools, or from WSL with the toolkit's `mcp_call.py` script.
- The game running, with a save loaded on the Normandy. The LE1 Community Patch's Sideloader loads the director's
  level, `GalaxyMapNormandy_NOR10`, with every level whose name starts with `BIOA_NOR10`.

Both tools come from [mele-maxgoods-toolkit](https://github.com/Maxgoods62/mele-maxgoods-toolkit). Its
[getting started page](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/getting-started.md) covers
the server, how to register it in a client, and the bridge. The [mele-mcp
README](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/tools/mele-mcp/README.md#live-objects-melebridge)
lists every live tool.

### Find the director

Call `live_find` with `game` set to `LE1` and `className` set to `GalaxyMapNormandyDirector`. It returns the
director's path:

```
GalaxyMapNormandy_NOR10.TheWorld.PersistentLevel.GalaxyMapNormandyDirector_0
```

### Set a value

Call `live_set` with `game`, `objectPath` (the path above), `property` (the name of the value) and `value` (the new
value as JSON). From WSL, run this in this repository's folder after `./build.sh`. `<toolkit>` is your
mele-maxgoods-toolkit checkout.

```bash
MELE_DLL="$(wslpath -w build/tools/mele-mcp/MeleMcp.dll)" \
python3 -I <toolkit>/tools/mele-mcp/scripts/mcp_call.py live_set \
  '{"game": "LE1",
    "objectPath": "GalaxyMapNormandy_NOR10.TheWorld.PersistentLevel.GalaxyMapNormandyDirector_0",
    "property": "ChaseSpeed", "value": 5.0}'
```

This halves `ChaseSpeed`, so the ship trails further behind the cursor at cluster level. If `dotnet.exe` is not on
your `PATH`, also set `MELE_DOTNET` to the WSL path of the Windows `dotnet.exe`, as in `build.env.example`.

`live_get` with the same `game` and `objectPath` reads every value back. Add `property` to read only one. A part of a
colour takes a path such as `ShipGlow.B`. Booleans are `true` or `false`, and text goes in quotes.

### How long a change lasts

`live_set` changes only the game's memory. Nothing is written to a file.

- A change holds until the Normandy's level loads again, for example when you leave the ship or load a save. The
  director then starts again from its class defaults, because the level gives it no values of its own.
- Each time the map opens, the director reads the settings again. `SetupFlightSound` then sets the sound values for
  the chosen flight sound, which are listed under [Values set when the map opens](#values-set-when-the-map-opens).
  Change those while the map is open. The change lasts until the map closes.
- `ShipGlow`, `ShipLightBrightness`, `bEngineTrails`, `EngineNozzles`, `EngineTrailRotation` and `EngineTrailScale`
  are read when the ship is made. That happens the first time the map shows
  cluster or system level after it opens. Close the map and open it again to see a change.
- Turn `bMousePointer`, `bTakeLeftButton` or `bHideRing` off with the map closed. With the map open, the left button,
  the arrow and the ring keep their old state until the map shows the galaxy level or a planet, or closes.
- While the game window is not in focus, LE1 stops its world, and the director with it. A change shows once you click
  back into the game. The toolkit's `live_keep_ticking` tool stops that pause while it is on, so the world keeps
  running with the game in the background. It is off each time the game starts.

## Make a change permanent

1. Change the value's line in the `defaultproperties` block of `src/GalaxyMapNormandyDirector.uc`.
2. Run `./build.sh`.
3. Install `dist/Galaxy Map Normandy` again with ME3Tweaks Mod Manager (M3), with the game closed.

[building.md](building.md) covers the build and the install.

`build.sh` reads `FlightSound` from its line in `defaultproperties`, and it builds only that variant's sound. Keep that
line as `FlightSound = <number>`: only spaces before it, one space on each side of `=`, and nothing after the number.
Otherwise `build.sh` stops with `no FlightSound in the director's defaultproperties`.

The sound values of variants 1 to 5 are written in the code of `SetupFlightSound`. To change one for good, edit the
variant's branch in that function. `SetupFlightSound` starts each time from the defaults of the engine loop and its
timings, then sets the variant's own values. So those defaults reach the original sound, and `LoopFadeIn` and
`LoopFadeOut` also reach variants 1 and 2. `SetupFlightSound` sets the whoosh and drive values itself, so their lines
in `defaultproperties` have no effect.

## Ship

| Value | Default | Unit | What it does |
|---|---|---|---|
| `ShipScale` | `0.06` | factor | Ship size at cluster level |
| `SystemShipScale` | `0.0375` | factor | Ship size in system view |
| `YawOffset` | `-16384` | rotation units | Turns the mesh so its nose points forward |
| `bHideRing` | `TRUE` | on or off | Hides the orange cursor ring under the ship |
| `ShipGlow` | `{R = 1.5, G = 1.5, B = 1.65, A = 1.0}` | linear colour | Ambient glow on the ship |
| `ShipLightBrightness` | `1.0` | factor | Brightness of the ship's own light |

The ship's draw scale is its size value times the draw scale of the cursor ring, divided by 1.5. The Ship size
setting multiplies the size value. In system view the planets are smaller next to the cursor than the systems are at
cluster level, so the ship is smaller there too.

A full turn is 65536 rotation units, so `-16384` is a quarter turn.

The ship has its own sky light, `GalaxyMapNormandyShipLight`. It sits on a lighting channel that only the ship's mesh
has, so it lights nothing else. `ShipLightBrightness` sets its brightness. `ShipGlow` is the ambient glow of the
ship's light environment, the part of the engine that lights one moving actor. Both are read when the ship is made.

## Engines

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bEngineTrails` | `TRUE` | on or off | Puts the halos and beams on the nozzles. Off keeps only the nozzle glow |
| `EngineNozzles` | four positions | mesh units | Where the trails sit on the SR-1 mesh |
| `EngineTrailRotation` | `{Pitch = 0, Yaw = 16384, Roll = 0}` | rotation units | Turns each trail so its beam points back |
| `EngineTrailScale` | `1.5` | factor | Size of the halos and beams |
| `EngineTrailLength` | `1.0` | factor | Beam length at full thrust |
| `EngineGlowRest` | `1.0` | factor | Nozzle glow at rest. The game's own value is 1 |
| `EngineGlowFlight` | `12.0` | factor | Nozzle glow at full thrust |
| `EngineRiseTime` | `0.3` | seconds | Time from rest to full thrust |
| `EngineFallTime` | `0.6` | seconds | Time from full thrust to rest |

Thrust is the ship's speed as a share of full speed, the share the flight sound uses (see
[Flight and timing](#flight-and-timing)). At 0 the nozzles glow at `EngineGlowRest` and the beams have no length. At 1
they glow at `EngineGlowFlight` and the beams are `EngineTrailLength` long. Between the two, glow and length go up in a
straight line. Thrust moves toward the speed's share over `EngineRiseTime` or `EngineFallTime`.

`EngineNozzles` are positions in the SR-1 mesh's own units, before the ship's size is applied. X is across the ship, Y
along it, where the nozzles are at -166, and Z is up. The four defaults are the SR-1's four rear nozzles. The trails are
parts of the ship actor, so the ship's size scales them, `EngineTrailScale` included.

`EngineTrailLength`, `EngineGlowRest`, `EngineGlowFlight`, `EngineRiseTime` and `EngineFallTime` are read each frame.
The other engine values are read when the ship is made.

## Ship motion

At cluster level and in system view, the game moves the map cursor for the controller and for the mouse's virtual
stick. The ship chases the cursor and turns toward where it flies.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `ChaseSpeed` | `10.0` | interp speed | How tightly the ship follows the cursor, cluster level |
| `TurnSpeed` | `6.0` | interp speed | How fast the nose turns, cluster level |
| `SystemChaseSpeed` | `10.0` | interp speed | `ChaseSpeed` in system view |
| `SystemTurnSpeed` | `12.0` | interp speed | `TurnSpeed` in system view |
| `ClusterMaxSpeed` | `1300.0` | units/s | Ship top speed, cluster level |
| `SystemMaxSpeed` | `250.0` | units/s | Ship top speed, system view |
| `ClusterFlightSpeed` | `0.5625` | fraction | Game cursor speed, cluster level |
| `SystemFlightSpeed` | `0.75` | fraction | Game cursor speed, system view |
| `LookFloor` | `0.25` | fraction | How near to straight down the camera may look on a flight toward the bottom of the screen: its distance, flat, from the spot it looks at stays over this much of its height (76 degrees down) |
| `LookEase` | `0.5` | fraction | Under this much of its height, that distance closes ever slower (63 degrees down) |

`ChaseSpeed` and `TurnSpeed` are speeds for the engine's `VInterpTo` and `RInterpTo` functions. Each frame, these move
the ship's place or its heading part of the way to the target. A higher value closes the gap faster. The Ship
response and Turn rate settings multiply them. Outside the heading model, the nose only turns while the ship moves
faster than `MoveSpeedStop`.

In system view the camera follows the cursor, so a slow turn shows as the ship swinging around the middle of the
screen. This is why `SystemTurnSpeed` is higher.

The top speeds are a last guard: the ship never flies faster, whatever moves the cursor. The speed scale multiplies
them. `ClusterFlightSpeed` and `SystemFlightSpeed` are fractions of the game's own cursor speed.
[In-game settings](#in-game-settings) says what else they scale.

## Sound

The ship starts to fly when its speed goes above `MoveSpeedStart`. It stops after `StopDelay` seconds below
`MoveSpeedStop`, so a short wobble neither restarts nor cuts the sound. A start plays the whoosh and starts the loops:
the engine, and with variants 1 to 5 the drive too. The loops get higher and louder as the ship goes faster. When the
ship stops, they fade out and the whoosh plays to its end.

### Flight and timing

| Value | Default | Unit | What it does |
|---|---|---|---|
| `FlightSound` | `5` | 0 to 5 | Which flight sound plays |
| `MoveSpeedStart` | `20.0` | units/s | Above it, the ship starts to fly |
| `MoveSpeedStop` | `10.0` | units/s | Below it, the ship counts as slow |
| `StopDelay` | `0.15` | seconds | Time spent slow before the flight stops |
| `RestBeforeSound` | `0.0` | seconds | Rest needed before a start plays the whoosh |
| `FullSpeed` | `550.0` | units/s | Speed where the loops reach their top |
| `FlightSystemFullSpeed` | `120.0` | units/s | Full speed in system view, variants 1 to 5 |
| `bLoopRestart` | `TRUE` | on or off | Restarts each loop with a crossfade |

`FlightSound` 0 is the original sound. Variants 1 to 5 are other mixes of the same travel sound: 1 is the ME3 mix, 2
the ME2 mix, 3 Deep rumble, 4 Soft hum and 5 Bright thrusters. [ASSETS.md](ASSETS.md#flight-sound-variants) describes
them. `build.sh` builds the original sound and the variant that `FlightSound` names, and no other. So a new variant
needs a new build. A live change takes effect the next time the map opens. If you set a variant the build left out,
the director plays the original sound.

The loops and the whoosh start on every start of a flight. A whoosh still playing from the start before fades out
over `LoopFadeOut`. Set `RestBeforeSound` above 0 to play the whoosh only after the ship has rested that long.
After the map changes level, the first start always plays it.

The Flight sound volume setting, `FlightVolumeScale`, multiplies the volume the director gives the whoosh and the
loops, after the speed curve. It never changes the values in these tables. LE1 plays no sound louder than its wave:
the cue's volume times the sound's volume stops at 1.0. With Bright thrusters (loop cues 0.5, whoosh 0.678) and the
original sound (cues 0.5), every step up to 140% still makes each sound louder. Other variants have louder cues: the
whoosh of variant 2 stops getting louder at about 136% at cluster level, and that of variant 3 at about 118%.

The loops follow the ship's speed as a share of full speed. The speed scale multiplies `FullSpeed`. In system view,
`SystemFullSpeed` takes its place when it is above 0. Variants 1 to 5 set it to `FlightSystemFullSpeed`, because the
ship flies far slower in system view. They copy it when the map opens, so a live change to `FlightSystemFullSpeed`
shows the next time the map opens. To try a value with the map open, set `SystemFullSpeed`.

LE1's sound engine, ISACT, plays the wave of a loop only once. With `bLoopRestart` on, the director starts the loop
again on a second sound before the end, and crossfades the two.

### Values set when the map opens

Each time the map opens, `SetupFlightSound` sets these values for the chosen flight sound. A live change lasts until the
map closes. The defaults below are the values of the original sound. Bright thrusters (5), the sound the mod plays, has
values of its own, such as `LoopFadeIn` 0.08 and `LoopFadeOut` 0.4. [Make a change permanent](#make-a-change-permanent)
says which of them the variants keep.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `LoopPitchMin` | `0.95` | factor | Engine pitch at rest |
| `LoopPitchMax` | `1.1` | factor | Engine pitch at full speed |
| `LoopVolumeMin` | `0.75` | factor | Engine volume at rest |
| `LoopVolumeMax` | `1.0` | factor | Engine volume at full speed |
| `LoopCurve` | `0` | 0, 1 or 2 | How the engine rises with speed |
| `LoopFadeIn` | `0.15` | seconds | Fade-in of the loops |
| `LoopFadeOut` | `0.5` | seconds | Fade-out of the loops |
| `LoopRestartTime` | `2.2` | seconds | Play time before a loop restarts |
| `LoopCrossfade` | `0.3` | seconds | Length of a restart's crossfade |
| `SystemFullSpeed` | `0.0` | units/s | Full speed in system view, 0 for `FullSpeed` |
| `Loop2PitchMin` | `1.0` | factor | Drive pitch at rest |
| `Loop2PitchMax` | `1.0` | factor | Drive pitch at full speed |
| `Loop2VolumeMin` | `1.0` | factor | Drive volume at rest |
| `Loop2VolumeMax` | `1.0` | factor | Drive volume at full speed |
| `Loop2Curve` | no line, so `0` | 0, 1 or 2 | How the drive rises with speed |
| `WhooshClusterPitch` | `1.0` | factor | Whoosh pitch, cluster level |
| `WhooshSystemPitch` | `1.0` | factor | Whoosh pitch, system view |
| `WhooshClusterVolume` | `1.0` | factor | Whoosh volume, cluster level |
| `WhooshSystemVolume` | `1.0` | factor | Whoosh volume, system view |

Pitch and volume are multipliers, and 1.0 leaves the sound as it is. The drive plays only with variants 1 to 5.
Variants 1, 2 and 5 have a second drive sound for system view, and variants 3 and 4 play one drive at both levels.

`LoopCurve` and `Loop2Curve` shape the rise of a loop from rest to full speed. 0 is a straight line between the two
multipliers. 1 rises fast and then levels off, like the Log3 curve of Wwise, the sound engine of ME2 and ME3. 2
follows a quarter of a sine wave, like the Sine curve of Wwise. Curves 1 and 2 work on the pitch in cents and on the
volume in decibels, as Wwise does.

`LoopRestartTime` counts the loop's own play time, so a loop at a higher pitch reaches it sooner. The loop waves of
the variants are 16 seconds long, so the variants restart them after 15.5. `LoopFadeOut` also fades the loops and the
whoosh when the map closes.

## Mouse

With `bMousePointer` on, the mouse works as in ME2. An arrow pointer moves freely, holding the left button flies the
ship toward it, and a short click selects.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bMousePointer` | `TRUE` | on or off | The ME2 control with an arrow pointer |
| `bTakeLeftButton` | `TRUE` | on or off | Frees the left button for flying |
| `ClickTime` | `0.25` | seconds | A shorter press is a click |
| `PointerGain` | `1.0` | pixels per count | Arrow speed |
| `PointerSignX` | `1.0` | 1 or -1 | Direction of the mouse's X axis |
| `PointerSignY` | `-1.0` | 1 or -1 | Direction of the mouse's Y axis |
| `PointerSize` | `24.0` | pixels | Arrow size |
| `PointerMargin` | `8.0` | pixels | Closest the arrow gets to the screen edge |
| `PointerFill` | `{R = 255, G = 255, B = 255, A = 255}` | colour | Arrow fill, white |
| `PointerOutline` | `{R = 0, G = 0, B = 0, A = 255}` | colour | Arrow outline, black |
| `bVirtualStick` | `TRUE` | on or off | Flies through the game's stick control |
| `StickRadius` | `150.0` | pixels | Arrow distance for a full stick |
| `MouseStickCluster` | `1.75` | stick | Largest virtual stick, cluster level |
| `MouseStickSystem` | `0.85` | stick | Largest virtual stick, system view |

With `bMousePointer` off, the mouse control of the normal game stays, slowed down by the
[limiter](#limiter-bmousepointer-off). The Enter Orbit button needs `bMousePointer` on.

In the normal game, a press of the left button selects what is highlighted. That would zoom in at the start of every
flight. With `bTakeLeftButton` on, the director blanks that binding at cluster and system level, and a press shorter
than `ClickTime` selects instead. If the press starts on something a click would select, the ship waits `ClickTime`
before it flies, so a click does not move it. Each frame adds 0.05 s at most to the press, so a slow frame does not turn
a click into a flight. The binding comes back at the galaxy level and in the planet view, and when the map closes. It
also comes back while another panel, such as the travel prompt, is on top. With `bTakeLeftButton` off, every press
selects.

`PointerGain` 1 moves the arrow one pixel for each raw count from the mouse, like a desktop pointer without
acceleration. The arrow appears on the map cursor when the mouse moves. Moving the controller stick hides it until the
mouse moves again. -1 in `PointerSignX` or `PointerSignY` turns that axis around.

While the left button is held, a virtual stick points from the map cursor toward the arrow. The ship stays close to
the cursor. The game's cursor control then moves the cursor as it does for the controller. With the arrow
`StickRadius` pixels from the cursor, the stick is a full controller stick, 1.0. Further out the stick grows, up to
`MouseStickCluster` or `MouseStickSystem`. Closer in it shrinks, so the ship slows down as it reaches the arrow. The
Flight speed setting scales this too, through the game's cursor speed. With `bVirtualStick` off, the
[heading model](#heading-model-bvirtualstick-off) flies the cursor instead.

### Enter Orbit button

The button is LE1's own galaxy map button, the Zoom Out button of the planet view. Each time the map opens, the
director attaches a copy of it into the map's Flash movie and gives it its words. The movie draws it with its own art,
hover look and font (`$AeroLight`, which LE1 draws with Domyouji), so it matches LE1's other buttons, with or without a
font mod such as Myriad Pro Begone. It shows when the ship is on something the map can enter, as the controller's A
prompt does. It stays hidden while the game shows the controller prompts, and those stay until you click or press a
key. Moving the mouse alone does not end them.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bEnterButton` | `TRUE` | on or off | Shows the button |
| `ButtonCentreX` | `640.0` | stage units | Middle of the button, across |
| `ButtonY` | `655.1` | stage units | Top of the button |
| `ButtonDepth` | `999000` | depth | Layer in the movie |
| `ButtonLabelRoom` | `135.0` | stage units | Widest label that fits the button |
| `ButtonMaxWiden` | `1.25` | factor | Most the button widens for a longer label |
| `ButtonAttachTries` | `3` | count | Tries to attach the button each time the map opens |
| `ButtonAttachDelay` | `1.0` | seconds | Wait between two tries |
| `ButtonShrinkTime` | `1.0` | seconds | Longest wait for the hover look to shrink back |
| `ButtonHoverSound` | `"PCMouseHover"` | sound | Plays when the arrow moves onto the button |
| `OrbitLabel` | `"Enter Orbit"` | text | Label in system view if the mod's string is empty |
| `SystemLabel` | `"Enter System"` | text | Label at cluster level if the mod's string is empty |
| `ScanLabel` | `"Scan"` | text | Label on something still to scan if the mod's string is empty |

The movie's stage is 1280 by 720 units. The game shows it whole and centred on the screen, so at 1920 by 1080 a unit
is 1.5 pixels. With `ButtonY` 655.1 the button sits just above the bottom edge.

`ButtonDepth` 999000 puts the button under the map's labels and rings, as LE1's own buttons are. 1500000 puts it over
them. The planet view's panel covers it either way. The director reads `ButtonDepth` when it attaches the button, so
close the map and open it again to see a change. It places the button again each time it shows it, so a change to
`ButtonCentreX` or `ButtonY` shows the next time the button appears.

A label wider than `ButtonLabelRoom` makes the button wider, up to `ButtonMaxWiden` times, and squeezes the words
into it if they are wider still. `ButtonMaxWiden` 1 keeps the button at its normal width.

If the button is not in the movie after `ButtonAttachTries` tries, there is no button until the map opens again. The
game log then has a line that contains `Enter button:`.

A press on the button counts only if you also release it on the button, however long you hold it. A click there does
what the A prompt does. On something still to scan, it scans.

The words are the mod's strings 74220025 (Enter System), 74220026 (Enter Orbit) and 74220027 (Scan), in the game's text
language. They hold Mass Effect 2's words for these buttons. The director reads them when it makes the ship.
`OrbitLabel`, `SystemLabel` and `ScanLabel` are used only when a string gives nothing. The game log then has a line
that contains `Enter button: strings`. On the mass relay the button reads string 74220035, Plot Mass Relay Jump
([Mass relays](#mass-relays)).

The rest of the button's values describe LE1's movie: `ButtonSymbol`, `ButtonName`, `ButtonArtLeft`, `ButtonArtTop`,
`ButtonArtWidth`, `ButtonArtHeight`, `ButtonYScale`, `ButtonFieldMid`, `ButtonFieldScale`, `ButtonMouseOffFrame` and
`ButtonFadeBackFrames`. Leave them as they are. The comment above them in `src/GalaxyMapNormandyDirector.uc` says what
each one is.

### Heading model (`bVirtualStick` off)

With `bVirtualStick` off, the director flies the map cursor itself while the left button is held. The nose turns
toward the arrow at a limited rate and the ship thrusts along it, so a reversal is a tight U-turn. It brakes to stop
on the arrow, and it coasts to a stop when you let go.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `FlyClusterSpeed` | `150.0` | units/s | Top speed, cluster level |
| `FlySystemSpeed` | `105.0` | units/s | Top speed, system view |
| `FlyAccelTime` | `0.35` | seconds | From rest to top speed |
| `FlyDecelTime` | `0.5` | seconds | From top speed to rest |
| `FlyTurnRate` | `440.0` | degrees/s | How fast the nose turns |
| `FlyTurnSpeedMin` | `0.6` | fraction | Least share of top speed while turning |

The speed scale multiplies both top speeds. The ship flies slower the further its nose points from the arrow, but
never below `FlyTurnSpeedMin` times its top speed. `FlyDecelTime` also sets how hard the ship brakes on its way to the
arrow. In this model the nose follows the flight heading, so `TurnSpeed` and the Turn rate setting do not apply while
the mouse flies the ship.

### Limiter (`bMousePointer` off)

With `bMousePointer` off, the game moves the cursor by the raw counts from the mouse. That makes the mouse much faster
than the controller. The limiter scales the counts down and caps their rate.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bLimitMouse` | `TRUE` | on or off | Turns the limiter on |
| `MouseScale` | `0.4` | factor | Factor on the raw mouse counts |
| `MouseMaxRate` | `480.0` | counts/s | Cap on the scaled counts |

## Mass relays

Each cluster has one mass relay. A press on it pulls the map out to galaxy level, a pick of another cluster there is
the jump, and the map then dives into that cluster's relay system, with the ship already parked beside the relay.
[how-it-works.md](how-it-works.md#mass-relays) says how.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bClusterJump` | `TRUE` | on or off | Turns the relays and the jump on. Off, the map travels as in the normal game, apart from the Mass relay movie setting |
| `ClusterHosts` | 22 numbers | system numbers | The relay system of each cluster |
| `RelayBearings` | 60 numbers | degrees | The relay's direction from the star of its system, for each cluster: 0 is +X in the map's world, right of the star on the screen, and 90 is +Y |
| `RelayOrbitShares` | 60 numbers | factor | How far out the relay sits for each cluster, in widest orbits the map shows in its system; 0 takes `RelayOrbitShare` |
| `RelayOrbitShare` | `1.15` | factor | How far out the relay sits where `RelayOrbitShares` has 0 or no entry |
| `RelayTurnLimit` | `45` | degrees | How far the director may turn the relay from its bearing to keep it off a planet |
| `RelayClearMargin` | `2.0` | units | Room kept between a planet's selection area and the relay's hover area |
| `bRelayCircle` | `TRUE` | on or off | Draws the relay's orbit line in system view: a line round the star through the relay, as Mass Effect 2 draws one (Mass Effect 3 shows none) |
| `bRelayCircleInNebula` | `FALSE` | on or off | Draws the orbit line in a system that shows a nebula too (Widow). Mass Effect 2 draws none there |
| `RelayCircleWidthShare` | `3.0` | factor | Width of the orbit line, as a multiple of its scale. The map's own orbit lines use 3 |
| `RelayCircleIntensity` | `1.0` | factor | Brightness of the orbit line. The map's own lines use 1 |
| `RelayCircleLitIntensity` | `10.0` | factor | Brightness of the orbit line while the cursor is on the relay. The map lights a selected planet's line at 10 |
| `HoverRadius` | `32.0` | units | The cursor is on the relay within this distance |
| `ParkDistance` | `51.2` | units | How far beside the relay the ship parks |
| `ParkStep` | `12.8` | units | How far the parking moves the ship toward the star at each try, until the spot is clear |
| `ParkEdgeMargin` | `0.25` | factor | How far inside the edge circle the ship parks at least, in widest orbits the map shows: the parked ship stays within `EdgeShare` minus this, and within the map's own cursor reach |
| `ParkSwingStep` | `15` | degrees | When no step toward the star is clear, how far the parking turns the spot round the relay at each try, up to 180; 0 turns that off |
| `ParkSwingShare` | `1.1` | factor | How far from the relay the parking turns the spot, in hover radii |
| `ParkSide` | `1.0` | 1 or -1 | Which side of the relay the ship parks on |
| `RelayYaw` | `-12800` | 65536 a turn | The relay model's yaw: the parked ship faces it plus a quarter turn |
| `TripTimeout` | `6.0` | seconds | Longest time for the pull-out, the zoom before a jump, the dive, the landing or the parking |
| `JumpSentTimeout` | `2.0` | seconds | Longest wait for the jump's travel to start |
| `JumpChainAt` | `0.1` | seconds | With the relay movie on, the jump's travel starts when the game's zoom toward the picked cluster has this long left, never under 3.5 frames |
| `RiseMode` | `1` | 0 or 1 | 1 starts the pull-out with the game's own zoom out of system view; 0 cuts to its galaxy half at once, as v2.0.0 did |
| `RiseChainAt` | `0.05` | seconds | With `RiseMode` 1, the cut comes when the zoom's first half has this long left |
| `DiveClusterTime` | `0.3` | seconds | Longest wait at cluster view during the dive, when the cluster's own event runs and the map is not seen to pause or resume |
| `bHoldClusterEvent` | `TRUE` | on or off | Holds the map's `ClusterTransition` event off for the dive's own step into cluster level, when its Kismet would start nothing. Off is for tests: the event runs as in the normal game, and the dive shows one frame of cluster view |
| `DiveMode` | `1` | 0 or 1 | 1 lets the game's own zoom at galaxy level run first, as Mass Effect 2 does, and cuts it near its end; 0 cuts from galaxy level straight into the zoom into system view |
| `DiveChainAt` | `0.05` | seconds | With `DiveMode` 1, the cut comes when the game's zoom at galaxy level has this long left, never under two frames |
| `DiveSystemTime` | `0.5` | seconds | Length of the dive's zoom into system view. 0.5 is the game's own; 0 keeps the game's |
| `DiveSystemReach` | `2.0` | factor | How far out that zoom starts, on the line through the relay, in multiples of the camera's end distance to the relay. 2 is the length of the game's own zoom; less puts the star farther off the centre at the start; 0 takes 2 |
| `DiveStarClear` | `0.11` | screen widths | The least the star stays off the screen's centre, sideways, in every frame of that zoom. Where it would come nearer, the zoom starts nearer the relay. 0 turns that off |
| `DiveReachMin` | `0.25` | factor | The nearest to the relay that `DiveStarClear` may start the zoom, in the unit of `DiveSystemReach` |
| `LandTolerance` | `2.0` | units | How far the relay's spot or the cursor may move during that zoom before the landing parks the ship again, or the cursor during the zoom into a system picked at cluster level before it is put back |
| `bRelayInDive` | `TRUE` | on or off | Draws the relay during that zoom, and during the zoom into the relay system when it is picked at cluster level, as Mass Effect 2 does. Off, it shows once the zoom ends |
| `GalaxyMapPath` | the `GalaxyMap` sequence | object path | Where the director reads the `ClusterTransition` event's Kismet |
| `RelayLabel` | `"Plot Mass Relay Jump"` | text | The Enter button and the A prompt on the relay if string 74220035 is empty |
| `PadARepairsMax` | `5` | count | With the cursor on the relay, how many times the director shows Plot Mass Relay Jump on A again after the game blanks it, from its first write |
| `RefuseSound` | `"GuiError"` | sound | Plays when the director refuses a travel while the Normandy is locked down (`LockdownConditional`, [Leaving a dock](#leaving-a-dock)): the sound the game's map plays for a Select it refuses. `""` is silent |
| `RelayHoverSound` | `"GalaxyMapHighlightPlanet"` | sound | Plays when the cursor comes onto the relay: the sound the game's map plays when it comes onto a planet. `""` is silent |
| `TravelScenePath` | the `TravelScene` sequence | object path | Where the director changes the movie and flyby links |
| `TraceTime` | `0.0` | seconds | For tests: logs one line per frame for this long at 60 frames a second, with the camera and its place, the trip, the gate, the edge, the kept spot, the undock, the ship (`shown` or `hidden`, and where), the star (`centre`), the zoom's start, step and rotation (`zl`, `zd`, `zr`), the camera's eased place (`last`), the view's rotation (`povrot`), the `ClusterTransition` event's `bEnabled` and `TriggerCount` (`cte`), the landing's spot (`land`), the entry's spot during its zoom (`eplace`), the map cursor's draw scale (`rscale`), the trip the dive came from (`dtrip`) and the camera's planar pitch (`pitch`) |

`ClusterHosts` has one number per cluster, in the order of the cluster numbers, counted from 0: the number at index
8 is for `Cluster08`. Each number is the relay system, the 02 of `System02`: the system where the relay shows and the
Normandy arrives after a jump. The defaults are the systems that hold the clusters' mass relays: the first system of
most clusters, and another one in six clusters, such as system 7 in cluster 9. For a cluster with no entry, or with 0,
the jump goes to the cluster's first system in the map's tables, and the relay shows in the lowest-numbered system that
the map shows. A cluster that another mod adds is in that case. An entry of -1 gives the cluster no relay and no jump:
a pick only zooms in. So does a cluster with no system in the tables, and the game log then gets a line that contains
`No system to arrive at`. The director checks that the system has a row in the map's tables, not that the map shows
it: in the normal game and with LE1CP every relay system shows when its cluster does.

`RelayBearings` and `RelayOrbitShares` have one number per cluster in the same order. The relay sits where Mass Effect 2
and 3 put theirs: right of the star on the screen, 1.15 times the widest orbit the map shows out (`RelayOrbitShare`).
Thirteen clusters have their own entries:

- Where Mass Effect 3 has the same relay system, its bearing and share, such as 6 degrees and 1.101 in Arcturus.
  Hercules keeps 1.21, not Mass Effect 3's 1.265, so that the relay's hover area stays inside the edge circle at 100%.
- A bearing turned off a planet, so that the relay stays clear of it up to the 200% size: 18 degrees in Utopia, 358 in
  Newton, 330 in Acheron, 333 in Vetus and 353 in Pranas. At 18 degrees Utopia's relay clears the arrow toward Asgard
  up to 150%; the tips of its prongs come within a few pixels of it at 175% and cross it at 200%. 28 degrees clears it
  at every size, 10 degrees further from Mass Effect 3's bearing.
- Sol: 20 degrees, toward Pluto, which the sequels' relay sits next to (LE1's Pluto is lower down).
- Hong: 8 degrees. Mass Effect 3 has no Hong; at 0 degrees the tips of the relay's prongs come within a few pixels of
  the arrow toward Vamshi from 150% and reach the line to its banner at 200%.
- Widow has none. The widest orbit in its tables comes from a row the map never shows, twice as far out as the
  Citadel. The director measures from the widest orbit the map shows, the Citadel's, so the default 1.15 puts the relay
  where the sequels have it ([how-it-works.md](how-it-works.md#the-widest-orbit-the-map-shows)).

If a planet's selection area still comes within the relay's hover area plus `RelayClearMargin`, as it can in a system
that another mod adds, the director turns the relay a degree at a time, either way in turn, up to `RelayTurnLimit`. Each
time it works the relay's spot out, the game log gets a line that starts with `Relay: cluster` and names the nearest
planet and any turn. Above 100% the hover area can reach past the edge circle: in Hercules, Newton, Refuge and Vetus at
125%, and in most systems at 200%. In Widow it does from 75%. While the cursor is on the relay, the ship does not leave
the system. The defaults were checked in game in every cluster's relay system on 2026-11-23.

The parking keeps the ship inside the edge circle, at least `ParkEdgeMargin` widest orbits from it. When no step
toward the star is clear, it turns the spot round the relay `ParkSwingStep` degrees at a time, `ParkSwingShare` hover
radii from it, and when none of those is clear either, it puts the ship on the star side of the relay. Only Widow
needs that today: from 150% every step lies `ParkDistance` times the size (76.8 at 150%) off the relay's line, farther
from the star than the parking's limit (69.9), so the ship parks 30 degrees round the relay (seen in LE1 at 150%, 175%
and 200%). `ParkEdgeMargin` and `ParkDistance` decide that; `HoverRadius` does not. The game log's `Relay: parked` line
says which try the parking took.

Keep `ParkEdgeMargin` between 0 and `EdgeShare`: at `EdgeShare` or above, the limit is 0 or less and no spot is clear
(the `Relay: parked` line then ends with `NOT CLEAR`). Keep `ParkSwingShare` above 1, or every turned spot is on the
relay. Both come from the code and were not tried.

The dive's zoom into system view ends on the ship parked beside the relay
([how-it-works.md](how-it-works.md#the-landing)). Where the star would come within `DiveStarClear` of the screen's
centre, the zoom starts nearer the relay, and the game log has a line that starts with `Relay: the zoom starts nearer
the relay`. In the tests at the 75% relay size that was Widow, at 0.45, and Hercules, at 1.92. At 100% Widow's zoom
starts at `DiveReachMin`, 0.25. `DiveMode` 1 and `bHoldClusterEvent` off were run in LE1 on 2026-11-25. Other values
of `DiveSystemTime`, `DiveSystemReach`, `DiveStarClear`, `DiveReachMin`, `LandTolerance` and `bRelayInDive` were not
tried.

`HoverRadius`, `ParkDistance` and `ParkStep` are for the relay at the 100% Mass relay size. The director multiplies
them by the setting (`RelayScale`, 0.5 to 2), as the relay multiplies its own sizes, so a bigger relay has a bigger
hover area and parks the ship farther out. The setting is read when the map opens.

The director reads `bClusterJump`, `ClusterHosts`, `RelayBearings`, `RelayOrbitShares`, `RelayOrbitShare`,
`RelayClearMargin`, `RelayTurnLimit` and `HoverRadius` each frame, and checks the relay against the planets again only
when one of them, the relay size, the system or its number of objects changes. It reads `bRelayCircle` and
`bRelayCircleInNebula` each frame: turned off, the orbit line comes down at the next frame. `RelayCircleWidthShare` is
read when the line is drawn, so a new width shows once the line is drawn again (another system, or the relay back in
system view). `RelayCircleIntensity` and `RelayCircleLitIntensity` are read when the line is drawn and each time the
cursor comes on or off the relay. It reads `ParkDistance`, `ParkStep`, `ParkSide`, `ParkEdgeMargin`, `ParkSwingStep` and
`ParkSwingShare` when it parks the ship, `RiseMode` at the press, and `RiseChainAt` and `JumpChainAt` on each tick of
the zoom they end. It reads `bHoldClusterEvent` at each dive's step into cluster level, `GalaxyMapPath` each time it
reads the map's Kismet, `DiveMode` at the press and on each tick of the dive at galaxy level, `DiveChainAt` on those
ticks, `DiveSystemTime`, `DiveSystemReach`, `DiveStarClear` and `DiveReachMin` when the zoom into system view starts,
`LandTolerance` at the landing and `bRelayInDive` each frame. It reads `TravelScenePath` each time the map becomes
active. The timeouts count seconds of open map. When `TripTimeout` runs out, the trip ends where the map is, and the
director puts back what the trip wrote. When `JumpSentTimeout` runs out, the jump is dropped, the game zooms into the
cluster as in the normal game, and the game log gets a line that contains `the map did not pause for the travel`. Every
change of a trip logs a line that starts with `Trip:`.

### The system's edge

In system view a green circle marks the system's edge, with an arrow toward each other system of the cluster. The ship
leaves the system past the circle, and a system picked at cluster level starts with the ship just inside it.
[how-it-works.md](how-it-works.md#the-systems-edge) says how. There is no edge while the relays are off
(`bClusterJump`).

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bSystemEdge` | `TRUE` | on or off | Turns the edge on. Off, Back in system view goes up to cluster level, as in the normal game |
| `EdgeShare` | `1.5` | factor | Radius of the circle, in widest orbits the map shows in the system: Mass Effect 2's ratio. The arrows stand on the circle, and the ship leaves past it |
| `EdgeReach` | `1.6` | factor | How far from the star the cursor can go while the edge is up, in widest orbits the map shows. The map's own reach is 1.2 of its own widest orbit |
| `EdgeColour` | (0, 1, 0) | colour | Colour of the circle |
| `EdgeWidthShare` | `3.0` | factor | Width of the circle's line, as a multiple of the circle's scale. The map's own orbit lines use 3 |
| `CircleTemplateTag` | `PlanetCircleTemplate` | actor tag | The level's orbit line actor that the circle is a copy of |
| `ArrowScale` | `0.35` | factor | Size of the arrows, the same in every system |
| `ArrowMeshPath` | `GalaxyMapNormandy_SFX.GMN_ExitArrow` | object path | The arrow's mesh |
| `EdgeExitMode` | `1` | 0 or 1 | 1 leaves the system with the game's own zoom out and its blur; 0 cuts to cluster level |
| `EdgeLeaveTimeout` | `3.0` | seconds | Longest wait for cluster level after the ship has left |
| `EntryShare` | `1.25` | factor | How far from the star the ship starts in a system picked at cluster level, in widest orbits the map shows |
| `EntryRelayShare` | `1.25` | factor | How far from the relay the start spot has to be, in hover radii: the relay's model reaches about one hover radius toward the camera, below its hub |
| `EntryTurnStep` | `1820` | 65536 a turn | How far the start spot turns round the star at each try, one way then the other, until it is clear of the relay and the planets: 10 degrees |
| `EntryTimeout` | `6.0` | seconds | Longest wait for system view after a system is picked, and again for the end of its aimed zoom |
| `bEntryAim` | `TRUE` | on or off | Aims the zoom into a system picked at cluster level at the ship's start spot: the view zooms straight in on the ship, already there, and nothing moves once the zoom ends. Off, the ship goes in once system view settles, with one cut of the view |
| `EntrySystemReach` | `2.0` | factor | How far out that zoom starts, on the line through the ship, in multiples of the camera's end distance to the ship. 2 is the length of the game's own zoom; 0 takes 2 |
| `EntryStarClear` | `0.15` | screen widths | The least the star stays off the screen's centre, in any direction, in every frame of that zoom. Where it would come nearer, the zoom starts nearer the ship. The bar is lowered to 0.8 of the star's distance at the zoom's end when that is less. 0 turns that off |
| `EntryReachMin` | `0.25` | factor | The nearest to the ship that `EntryStarClear` may start the zoom, in the unit of `EntrySystemReach` |
| `BackCloseLabel` | `"$136915"` | string id | The game's Exit: the controller's X label at galaxy level after the relay, its B label in system view when the sink failed its self-test and B closes the map, and the word on the Exit button at a dock |
| `BackVanillaLabel` | `"$136914"` | string id | The game's Zoom Out: the B label the director puts back when B is the game's again |
| `PadCancelLabel` | `"$168246"` | string id | The game's Cancel: the B label at galaxy level after the relay, where B goes back to the relay |
| `PadXRepairsMax` | `5` | count | At galaxy level after the relay, how many times the director shows Exit on X again after the game blanks it |

The widest orbit the map shows is the farthest planet the system view can show. It differs from the map's own widest
orbit only in Widow, where the map's comes from a row it never draws: 117.1 against the Citadel's 55.9
([how-it-works.md](how-it-works.md#the-widest-orbit-the-map-shows)). So Widow's circle is 83.9 from the star, and its
cursor stops at 89.5 while the edge is up.

Keep `EdgeReach` above `EdgeShare`, or the cursor stops short of the circle and the ship cannot leave. Keep
`EntryShare` below `EdgeShare`, or the ship starts outside the circle and leaves at once. Keep `EntryRelayShare` at 1
or above, or the ship can start with the cursor on the relay. All three come from the code and were not tried. A
bigger `EntryRelayShare` turns the start spot farther from the side the ship came from: at 1.25 and 200%, a ship that
comes into Widow from the relay's side starts 80 degrees round the star from it (seen in LE1).

The zoom into a system picked at cluster level ends on the ship at its start spot
([how-it-works.md](how-it-works.md#the-systems-edge)). Where the star would come within `EntryStarClear` of the
screen's centre, the zoom starts nearer the ship, and the game log has a line that starts with `Edge: the zoom starts
nearer the ship`. In the tests that was Pax entered from Strenuus, at 0.54, Strenuus picked again from inside it, at
0.55, and Widow, at `EntryReachMin`, 0.25: there the star starts 0.12 screen widths off the centre, under its bar of
0.13. Strenuus entered from Pax kept 2. `bEntryAim` off was run in LE1 on 2026-11-25. Other values of
`EntrySystemReach`, `EntryStarClear` and `EntryReachMin` were not tried.

The director makes the circle and the arrows each time system view settles: after a zoom into the system, on the way
back from a planet, after a pause. In a system picked at cluster level, and on the way down to a relay, it makes them
when the zoom starts, so they show during it. A change of `EdgeShare`, `EdgeReach`, `EdgeColour`, `EdgeWidthShare` or
`ArrowScale` shows the next time it does. `EdgeShare` is also read each frame for the way out, so until then the ship
leaves at the new distance while the circle still shows the old one. `ArrowMeshPath` is read when the mesh loads: once
per opening of the map, and again after a pause. The arrows take their green from their own material, and no value here
changes it.

`bSystemEdge` is read each frame, `EdgeExitMode` when the ship leaves, and `EntryShare`, `EntryRelayShare` and
`EntryTurnStep` when the ship is placed in a picked system. `bEntryAim` is read on the first tick of the zoom into a
picked system, `EntrySystemReach`, `EntryStarClear` and `EntryReachMin` when that zoom is aimed, and `LandTolerance`
when it ends. The two timeouts count seconds of open map. When one runs out, the edge goes back to `EG_Off`, and the
next settled system view builds it again. Every change of the edge logs a line that starts with `Edge:`.

`BackCloseLabel`, `BackVanillaLabel` and `PadCancelLabel` are read when the controller's B prompt changes to a state
that shows them, so a new value shows the next time that happens. Each change of the prompt logs a line that starts
with `Pad B:`. [how-it-works.md](how-it-works.md#the-controllers-b) says when B shows and what it does.

### The relay's look

The relay's model, core, glow, flare and banners belong to a second object, of the class `GalaxyMapNormandyRelay` in
[`src/GalaxyMapNormandyRelay.uc`](../src/GalaxyMapNormandyRelay.uc). Its defaults are at the end of that file. The
director makes the object the first time the map opens, and it stays until the Normandy's level loads again. Its path
for `live_get` and `live_set` is:

```
GalaxyMapNormandy_NOR10.TheWorld.PersistentLevel.GalaxyMapNormandyDirector_0.GalaxyMapNormandyRelay_0
```

| Value | Default | Unit | What it does |
|---|---|---|---|
| `BodyScale` | `0.032` | factor | Size of the relay model at the 100% Mass relay size |
| `BodyRotation` | yaw `-12800` | rotator | Turn of the relay model |
| `BodyGlow` | (0.2, 0.22, 0.38) | colour | Ambient glow of the relay model |
| `FlareScale` | `0.024` | factor | Size of the flare |
| `FlareRows` | six rows | sprite, tint, intensity, scale, distance | The flare's rows: halo, ring, hot core, star rays, then the streak twice |
| `Rings` | two rows | bone, control name, axis, turns a second | The two rings that turn: the outer one on `RingBone01`, the inner one on `RingBone02`, each 0.5 turns a second |
| `CorePath` | `GalaxyMapNormandy_SFX.RelayCore` | object path | The steady core's particle system |
| `CoreScale` | `1.6` | factor | Size of the steady core in the hub; 0 turns it off |
| `CoreFront` | `3.0` | units | How far the growing rings stand from the hub's centre toward the camera. Nearer, they and the core cover the turning rings; at 0 the hub hides much of them |
| `CoreAhead` | `1.0` | units | How much nearer the camera the core stands than the growing rings, so that the game always draws it after them ([how-it-works.md](how-it-works.md)) |
| `GlowPath` | `GalaxyMapNormandy_SFX.RelayGlow_PS` | object path | The growing rings' particle system |
| `GlowShare` | `0.3386` | share | Size of the growing rings as a share of `BodyScale` (LE2's share); 0 turns them off |
| `FrontShare` | `0.42` | share | How far the flare stands from the relay toward the camera |
| `FadeStep` | `0.03` | share | Smallest change of a fading row's intensity |
| `TagRestFrame` | `4` | banner frame | The relay's banner at rest (blue) |
| `TagHoverFrame` | `5` | banner frame | The relay's banner with the cursor on it (orange) |
| `ClipAttachTries` | `3` | count | Failed attaches in a row before a banner is left out |
| `ClipAttachDelay` | `1.0` | seconds | Wait between two tries |
| `RelayLabel` | `"Mass Relay"` | text | The relay's banners if string 74220034 is empty |

The first three rows of `FlareRows`, the halo, the ring and the hot core, are off (intensity 0): the core and the
growing rings light the hub instead. The star rays have a `FullDistance` of 176, and the two streak rows 128: when the camera is
closer to the relay than that, the row dims with the square of the distance.

The Mass relay size setting multiplies `BodyScale`, `FlareScale`, `CoreScale`, `CoreFront`, `CoreAhead` and every
`FullDistance`, and so the growing rings too (`BodyScale` times `GlowShare`). The values in the table are for 100%.

The core's colours are not values here: the build sets them in its copy of the engine trail (`build.sh`, step 6), and
they can be changed live on `GalaxyMapNormandy_SFX.RelayCore.ParticleModuleColorOverLife_0` (the wide halo) and
`ParticleModuleColorOverLife_2` (the bright ball), `ColorOverLifeRw.LookupTable[0]`, while the map is open.

The growing rings' values are LE2's, set by the build on its copy of Ilos's glow (`build.sh`, step 6). Live, on
`GalaxyMapNormandy_SFX.RelayGlow_PS`: `ParticleModuleColorOverLife_3.ColorOverLifeRw.LookupTable[0]` and `[1]` are the
two ends of the rings' colour. New sprites take a change; they live up to two seconds. The soft glow LE2 also draws,
`ParticleSpriteEmitter_0`, is off: live, `bEnabled` true on its two LOD levels (`ParticleLODLevel_0` and
`ParticleLODLevel_1342`) brings it back, white, until the effect loads again (see [how-it-works.md](how-it-works.md)).

The scales, `GlowShare`, `CoreFront`, `CoreAhead`, `FrontShare`, `FullDistance`, the rings' turns and the banner frames
apply at once. The model, `CorePath`, `GlowPath`, whether there is a core or a glow at all (`CoreScale` or `GlowShare`
0) and the rest of the flare's rows are set when the relay is made, the first time it shows after the map opens or comes
back from a pause. Close the map and open it again to see a change there. When a banner is left out, the game log has a
line that contains `made no clip`.

## Where the map opens

The map opens where the ship was left at cluster or system level, or at the planet whose view was open, as in Mass
Effect 2. The spot also goes into the save, in plot ints 752 to 756, and a load takes it back while the ship has not
travelled. [how-it-works.md](how-it-works.md#where-the-map-opens) says how.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bRememberSpot` | `TRUE` | on or off | Opens the map again where the ship was left. Off, the map opens where the game puts it, the spot kept so far is dropped, and a load does not take the save's spot |
| `bSpotFromPlanetView` | `TRUE` | on or off | After a landing, or docked with `bUndockOnZoomOut` off, the game opens the map in planet view. On, the map leaves it for the spot. Off, a planet-view opening drops the spot. Docked with `bUndockOnZoomOut` on, the map keeps the planet view either way |
| `SpotTimeout` | `2.0` | seconds | Longest wait, in seconds of open map, for the map's first settled tick. Past it the map stays where the game opened it |

## Leaving a dock

Docked at the Citadel, Noveria or Feros, the player's zoom out of the dock planet's view plays the game's departure
scene, and the Normandy is no longer docked. [how-it-works.md](how-it-works.md#leaving-a-dock) says how.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bUndockOnZoomOut` | `TRUE` | on or off | Turns the undock on. Off, Zoom Out at a dock goes up to system view with the ship docked, as in the normal game, and a docked opening goes to the kept spot again (`bSpotFromPlanetView`) |
| `Docks` | 3 rows | list | The docks the departure scene knows, one row each: `World`, the dock planet's `Active_World` (10101, 80101, 110101); `MapName`, the persistent map docked there (`BIOA_STA00`, `BIOA_ICE00`, `BIOA_WAR00`); `DepartureLevel`, the level that holds its departure (`BIOA_STA30_02_CIN`, `BIOA_ICE20_01leave_DSG`, `BIOA_WAR20_01_CIN`); `LeaveConditional`, the conditional `UndockingScene` checks for it (1187, 1189, 1188) |
| `DockedConditional` | `1042` | conditional | The game's `Normandy_is_docked`, which the airlock reads. No undock while it is false |
| `LockdownConditional` | `791` | conditional | The game's `Normandy_Locked_Down`. No undock, relay press, pick inside the cluster or jump while it is true ([how-it-works.md](how-it-works.md#locked-down)); 0 turns the check off |
| `UndockSentTimeout` | `2.0` | seconds | Longest wait, in seconds of active map, for the map's pause once the departure is sent, and for its Resume when the map is active during the departure. Past it the undock ends, and the plot goes back if the departure has not started |
| `UndockRetryInterval` | `0.1` | seconds | Time between two runs of the checks while they refuse, in a docked planet view |
| `UndockAwayLogTime` | `60.0` | seconds | One log line when the departure has not ended this long after it was sent. Nothing is undone |
| `ExitClip` | `"_root.planetPanelMC.surveyAnim"` | movie clip | The movie's own Land or Survey button, which the dock planet's view shows as Exit with keyboard and mouse ([how-it-works.md](how-it-works.md#the-exit-button)) |
| `UndockScenePath` | the `UndockingScene` sequence | object path | Where the director finds the departure's Kismet in the map's `GalaxyMap` sequence |

The director reads these values each time it uses them. A change to `bUndockOnZoomOut` while the map shows a docked
planet view applies on the next tick; a departure already sent runs to its end. A check that refused for a reason the
open map cannot change (the map, its levels, its Kismet) runs again only at the next opening, so close the map and open
it again after a change to `Docks` or `UndockScenePath`. Each change of the undock logs a line that starts with
`Undock:`.

## Autosaves

The game's own autosave when the map opens, on arrival in another system and when the map closes.
[how-it-works.md](how-it-works.md#autosaves) says how.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `bAutoSave` | `TRUE` | on or off | Turns all of the mod's autosaves on. The player's Map autosaves setting off, the game's own Autosave option off, or a game with no career, also stops them |
| `bAutoSaveOnMap` | `TRUE` | on or off | Also saves when the map opens and on arrival in another system, with the map open. Off, only the close saves |
| `AutoSaveNotice` | `TRUE` | on or off | Shows the game's saving box with each save |
| `AutoSaveSettle` | `0.5` | seconds | How long the open map stands settled before the open or arrival save |
| `AutoSaveCloseDelay` | `0.5` | seconds | The close's save comes no sooner than this after the close |
| `AutoSaveCloseTimeout` | `6.0` | seconds | The close's save is dropped when the game still refuses a save this long after the close |
| `AutoSaveCloseLag` | `0.5` | seconds | How long after the galaxy mode ends the map's panel may leave and still count as the close. A panel that leaves later left after a Kismet pause, which makes no save |
| `CloseStreamOpPath` | the map's `BioSeqAct_SetStreamingState_2` | object path | The map's own close step that streams its deck out, which the director runs once after a load of a save made with the map open |

The director reads these each time it uses them. Each change of the autosave state logs a line that starts with
`Autosave:`, and its last line says whether the save was written and, if not, why. `bAutoSaveDryRun`, false, is for
tests: with it on, every check runs and nothing is written.

## Mission lines

The blue boxes under the names on the map that list the missions waiting there.
[how-it-works.md](how-it-works.md#mission-lines) says how. The director has one value for them:

| Value | Default | Unit | What it does |
|---|---|---|---|
| `LinesClassPath` | `GalaxyMapNormandy_NOR10.GalaxyMapNormandyMissions.GalaxyMapNormandyMissionLines` | object path | The lines' class, which the director looks for once, at its first tick |

The player's Mission lines setting is off by default, so the map draws no lines until the player turns that row on.
The director reads the setting at its first tick and again each time the map opens (`bMissionLines`).

`bMissionLinesForceOff`, false, is for tests: on, the map draws no lines from its next tick, whatever the player's
setting, and the profile is not changed.

The rest belong to the lines object, of the class `GalaxyMapNormandyMissionLines` in
[`src/missions/GalaxyMapNormandyMissionLines.uc`](../src/missions/GalaxyMapNormandyMissionLines.uc), with its defaults
at the end of that file. The director makes it the first time the map opens, and a new one each time the lines turn on
or off, so its name can change: `live_get` on the director with `property` set to `Lines` gives its path. With the
lines off, the default, the object is a plain `GalaxyMapNormandyLinesBase` and has none of these values: turn the
Mission lines row on before you try them. A change applies at once while the map is open, and lasts until the object
is replaced or the Normandy's level loads again.

| Value | Default | Unit | What it does |
|---|---|---|---|
| `MaxLines` | `3` | count | The most boxes under a place, the last one "+N more" when more missions wait |
| `SelectedMaxLines` | `6` | count | The same for the place under the cursor |
| `EdgeMaxLines` | `2` | count | The same on an arrow at the system's edge |
| `bOwnBanners` | `TRUE` | on or off | Draws the name of a place with missions whose name the map does not show, in a blue banner of the mod's own |
| `LineFrame` | `3` | banner frame | The frame of the map's `PlanetName` symbol for a box: the blue sub box alone |
| `NameFrame` | `4` | banner frame | The frame for the mod's own name banner: blue, as the map's banner of a place not selected |
| `LinePitch` | `35.0` | clip units | The distance from one box to the next |
| `LineMaxWidth` | `476.0` | clip units | Words wider than this are squeezed sideways; 476 is the widest box's room |
| `LineShrinkMin` | `0.75` | share | The least the squeeze keeps of the words' width |
| `RecheckSeconds` | `2.0` | seconds | How often the missions are checked again while the map is calm |
| `NativeScanInterval` | `0.2` | seconds | How often the map's own banners are read, besides each change of the cursor's object |
| `AttachBudget` | `8` | count | The most clips made or filled in one frame |
| `ClipAttachTries` | `3` | count | Failed tries per clip and map panel before it is left out |
| `ClipAttachDelay` | `1.0` | seconds | Wait between two tries |
| `MoveEpsilon` | `0.5` | stage units | A place's boxes move only when they are more than this off |
| `MoreFallback` | `"+{0} more"` | text | The last box's words if string 74220072 is empty |

`ClipScale`, `SubOffsets`, `StageWidth`, `StageHeight`, `OffStage` and `BannerFrames` are the relay's numbers for the
map's movie, and `ScanLevel` and `RelayHostWorld` are where the object starts; leave them as they are. Each change of
what waits where logs a line that starts with `Missions:`.

## Values to read

The director writes these values itself. `live_get` reads them while the Normandy is loaded, and they start over when
its level loads again.

| Value | What it holds |
|---|---|
| `TickCount` | Frames the director has run |
| `LastSpeed` | Ship speed in the last frame, in units/s, height left out |
| `PeakSpeed` | Highest `LastSpeed` so far |
| `PeakMouseRate` | Highest raw mouse rate the limiter has seen, in counts/s |
| `SpeedScale` | The speed scale of the current map level |
| `ClusterSpeedScale`, `ClusterTurnScale`, `ClusterResponseScale`, `ClusterSizeScale` | The cluster settings as multipliers |
| `SystemSpeedScale`, `SystemTurnScale`, `SystemResponseScale`, `SystemSizeScale` | The system settings as multipliers |
| `FlightVolumeScale` | The flight sound volume as a multiplier, 0.0 to 1.4 |
| `bFlying` | `true` while the ship counts as flying |
| `FlySpeed` | Speed of the heading model, in units/s |
| `VirtualStickX`, `VirtualStickY` | The virtual stick before its cap (1 is a full stick) |
| `LoadedFlightSound` | The flight sound now loaded, -1 while the map is closed |
| `Trip` | Where a trip through the relay is, from `RT_None` to `RT_Landing` |
| `DiveStep` | The step of a dive: `DS_ToCluster`, `DS_WaitResume` or `DS_ToSystem`. `DS_WaitResume` runs only when the cluster's own event runs |
| `Edge` | Where the system's edge is, from `EG_Off` to `EG_Landing` |
| `KeptSpot` | Where the kept spot is: `KS_None`, `KS_Noted`, `KS_Waiting` or `KS_Placed` |
| `KeptLevel`, `KeptWorld` | The kept spot's level (2 cluster, 3 system) and the `Active_World` it was noted with |
| `AutoSave` | The autosave due: `AS_None`, `AS_Open`, `AS_Arrival` or `AS_Close` |
| `bSaveRead` | `true` once this director has read what the save holds (the music, the streaming and the spot) |
| `MissionLink` | Whether the lines' class was found: `ML_None` (not looked for yet), `ML_Level` or `ML_Missing` |
| `Lines` | The mission lines' object of this opening |
| `LockBox` | The travel box while the Normandy is locked down: `LB_None`, `LB_Searching` or `LB_Answered` |
| `PadARepairs` | How many times A was shown again on the relay in this hover |
| `LatePanelWatch` | After a cut out of planet view, the map's panel, watched for the game's planet panel that comes late; `None` when nothing is watched |
| `Undock` | Where leaving a dock is: `UD_None`, `UD_Watching`, `UD_Sent` or `UD_Away` |
| `PadAPanel` | After a departure, the map's panel whose controller A prompt is hidden while the map zooms out of the dock planet's view; `None` when A is the game's |
| `Gate` | What Back and Select send: `G_Vanilla`, `G_ClusterClose`, `G_RelayHover`, `G_GalaxyReturn` or `G_SystemClose` |
| `PadB` | The controller's B prompt: `PB_Vanilla`, `PB_Hidden`, `PB_Cancel` or `PB_Exit` |
| `BackSource` | The input of the last B, Esc or left click the sink saw: `BS_None`, `BS_Pad` or `BS_Other` |
| `BackPending` | A Back in a close gate that waits for the director's tick, and its input; `BS_None` when none waits |
| `bSinkProven` | `true` once the sink's self-test has passed for the map's panel |
| `bRelayHovered` | `true` while the cursor is on the relay |
| `bRelayMovie` | `true` when the Mass relay movie setting is on, read when the map opens |
| `bMissionLines` | `true` when the Mission lines setting is on, read at the director's first tick and when the map opens; the setting is off by default |

A setting multiplier is the stored percent divided by 100, so 1.0 is 100%. `PeakSpeed` and `PeakMouseRate` keep
their highest value. Set one to 0 with `live_set` to measure again.
`PeakMouseRate` grows only while the limiter runs, with `bMousePointer` off and `bLimitMouse` on.
