# How Galaxy Map Normandy works

This page is for modders. The player guide is [using.md](using.md).

The mod replaces no game file or class. It adds the DLC folder `DLC_MOD_GalaxyMapNormandy` (mount 7422), and its
code is UnrealScript, the game's script language.

## Optional view of a confirmed flight

The matching live travel cockpit advertises `FlightPlanV1`. Its pilot can ask for points on the
confirmed route from the invisible `GMN_FlightPlan` actor. The map is the sole writer.
Both mods include the same small `NormandyTravelAPI.NormandyFlightPlanV1` class in their
on-demand packages. A change to its layout or calls requires a new class name. When both
source trees are present the build compares the two copies.

The actor identifies the current game, trip and marker. An updated checkpoint keeps the trip
identity. `ChartAt` uses the smoothed marker curve and only accepts times in the current system.
Its direction gives the ship's heading. The displacement between nearby positions gives its
actual travel direction. The record releases the route on arrival, keeps the orbit clock through
deck changes and holds it during a pause or while browsing the map. A route that is only picked never
replaces it.

Overlapping planet stops allow at least 30 seconds for the turn and transfer. Both legs scale
by the same factor. If the normal curve detours more than four parking radii, the map also tries
a direct 34-second bend. It starts tangent to the first circle and finishes 35° past the direction
to the second planet. The map checks clearance along the entire curve before adopting it. If that
fails the ordinary route remains available.

On a course leaving orbit for a relay or another system the map includes time for the initial
turn and for cruising at the selected pace. An approach ending at a berth has three additional
seconds to brake. A moving launch reaches the same gate at the original final speed. The fixed
five-second launch and all subsequent legs keep their times. Bit 7 of integer 779 distinguishes
the new timing on a saved trip. The original markers still work independently.

### Moving planets and saved visits

The matching cockpit also advertises `FlightPlanV2`. Both packages carry the same optional
extension. The map runs one clock and owns the save fields. The cockpit can offer a numerical
copy of its curve for the current confirmed section. This lets a stop on the way recover the ship's
height and heading even if the windows have since been hidden. The map checks the plan, system,
section and duration before accepting it. No reference back to the cockpit goes into the record.

At dispatch the map starts from the original chart and turns bodies around the star. Neighbours
in the same radial band share a year. A gap of 25 map units allows a new band. From
outside in, the bands make one, two or three turns in 24 hours of active time. The periods are
for viewing. They do not measure story time. The centre, belts, stations and unavailable rows
without a usable path keep their positions.

The approach follows the departing body's motion and eases into the target's motion. It uses
the elapsed time of the trip, including earlier systems. At the ends the position and velocity
match the moving bodies. The same turn applies to the route on the map, markers and cockpit. A relay
approach reaches a stationary frame before the capture. The map allows a departure turn, a
cruise at the chosen pace and time to brake. A longer original estimate still applies.

The planner's 24 approach directions rotate with the destination. Otherwise a planet and its
moon can move together and the planner still picks a different side of the planet. On a
local journey from another band or from rest, a close neighbour within two parking radii
adds ten seconds to the approach. This leaves room to turn past the neighbour. A transfer
between the close pair itself still uses the short journey rules above.

### A selectable moon

The new pair advertises `FlightPlanV3`. Both packages keep the two previous interfaces.
The new calculation needs the Sol system, Earth and Luna with their original world codes,
row numbers, a shared year, a separation close to nine and a usable plane. It starts with
the installed chart. The horizontal map uses the projection of the same inclined circle
as the sky. A missed check leaves the original paired motion in place.

One revolution relative to the Sun takes 5,400 seconds. Sixteen fit in the saved day.
The plane contains the initial Earth–Sun line and turns with Earth. This deliberately
gives both a solar and a lunar alignment every cycle. Heights of 6.9 and 6.6 chart
units at the start match the cockpit. The map and markers always stay flat.

The earlier calculation keeps the Earth–Luna line fixed in the frame that turns with
Earth's year.
`LunarDelta` supplies the extra displacement and its derivative since dispatch. `Carry`
blends that motion in for arrivals and out for departures. The blend has zero first and
second derivatives at both ends. Include earlier jumps in elapsed time, and use only
the local section to compute the blend. The dots, the flight markers and a stop on the way use
the same correction. `ChartAt` stays in the original frame for the cockpit to solve.

If a short transfer would take a long detour or more than 34 seconds, try both sides
before keeping the longer plan. The orbit entry comes from the actual end point and
centre. The map can keep its own tangent on the opposite bend. Allow the same ten
extra seconds to approach either member of this moving pair from a third world within
the same band. A longer local departure from Luna gets eight seconds to clear the pair.

The map camera tests objects in table order. Its normal selection radius can cover
Earth and Luna at once, or Luna and Mercury near takeoff. While the cursor is near
the pair and two icons are in reach, limit the native check to the nearer one.
Restore the original range before the director's next reads and on exit. Only the
mesh and its exhausts move aside when the parked symbol overlaps a globe. A line leads back to
the unmodified ship actor. The camera, orbit and cursor retain their real positions.
A route confirmation rechecks the selected world. The guide and temporary placements
are limited to the current camera and menu.

### Save fields

The original travel fields remain in integers 768–779. The optional block uses these integers.

| Integer | Meaning |
|---|---|
| 757–759 | X, Y and height in ten-thousandths of a map unit for an open-space start or stop. Cleared on leaving that mode. |
| 760 | Completion stamp with the low 20 bits of the trip serial. The map writes 768 last. |
| 761 | Elapsed visit time in milliseconds, or the phase of the departure orbit while travelling. |
| 762 | Orbit entry or departure heading plus one. In mode 5 the orbit entry can differ from the map tangent in 772. For a free position the low 16 bits hold the heading and the high 16 bits hold pitch in hundredths of a degree plus 9000. |
| 763 | Time of dispatch or arrival in milliseconds within a day. When docked this is the stored system time. |
| 764 | Elapsed surface rotation at the start of the visit, in milliseconds. |
| 765–766 | Origin and destination to match against the saved trip. |
| 767 | 1 for a fixed visit, 2 for a moving system, 3 for time alone after ending a visit and 4 for a free position. On lunar courses and visits, 5 and 6 replace 2 and 4. |

During flight, time comes from the confirmed route. After arrival the clock advances during
ordinary play, including time on another deck. A game pause or browsing the map holds the visit.
Docking clears the route and keeps the date. When the game confirms takeoff, the usual parked
return places the ship beside the moving dock. On opening a system the map moves only verified
icons, including matching rings. It releases its changes when the camera or system changes.

A free stop holds the clock before an inward pass by Luna gets within one map unit.
A new course can depart. Returning from Luna by Mako leaves the active and previous
worlds at 30110. With a saved date and no active trip, the map resumes an orbit beside
Luna as the Normandy loads. A port still waits for the game's undocking event.
A saved V2 flight finishes on its original plan. A V2 visit to Sol keeps its old
motion until the next visit.

An unrecognised stamp or a mismatched trip leaves the original record in charge. A save without
the extra fields begins its first orbit at the entry heading. The extra clock is active only with
the matching pair. The old marker and stop fields keep their original units.

## What loads and when

The build makes these packages (`.pcc` files, which hold the game's objects):

| Package | Holds | Loaded |
|---|---|---|
| `Startup_MOD_GalaxyMapNormandy` | the director, the sink handler, the ship light, the settings helper, and the small base classes of the mission lines, the mass relay and live travel | at startup |
| `DLC_MOD_GalaxyMapNormandy_GlobalTlk*` | the mod's name, the settings strings, the number patterns, the button's words, the relay's words, live travel's words and the "+{0} more" box, one per language code, with two talk tables each (`GlobalTlk_tlk` and `GlobalTlk_tlk_M`) | at startup |
| `GalaxyMapNormandy_NOR10` | an empty level with one director actor, and two packages of classes: `GalaxyMapNormandyMissions`, the mission lines' class and their table ([Mission lines](#mission-lines)); `GalaxyMapNormandyMassRelay`, the class that draws the mass relays ([Mass relays](#mass-relays)) | with the Normandy's levels |
| `GalaxyMapNormandy_Live` | live travel's classes, in the package `GalaxyMapNormandyLiveTravel`, and the flight plan interfaces shared with the cockpit | by the director, by path at its first tick, only when Better Normandy Cockpit is installed ([The lock](#the-lock)); held as long as the director lives |
| `GalaxyMapNormandy_SFX` | the SR-1 mesh, the engine trail, the sound cues, the relay's model, core, glow and flare sprites, the arrow of the system's edge | by the director, while the galaxy map is open or engine sounds are audible in the cockpit. The director releases the references after the sounds fade |
| `ModSettings_Submenus_GalaxyMapNormandy` | the settings pages | when the player opens them |

`AutoLoad.ini` names the startup package and the talk table, the game's string table. Its `NameStrRef` is 74220000,
the string with the mod's name. ME3Tweaks Mod Manager (M3) lists the mod in its Submit mod information form only when
it has one. The LE1 Community Patch (LE1CP) has a Sideloader, which loads extra level files into a map. M3 merges
`ConfigDelta-GalaxyMapNormandy.m3cd` into the game's config at install. It makes the Sideloader load the mod's level
with every level whose name starts with `BIOA_NOR10`.

The director is an actor, an object in a level that runs every frame. It leaves the game's galaxy map handler in
place, because a subclass of that handler broke zooming out of the planet view.

What stays loaded from boot is the startup package and the talk table. Their DataSize (column 6 of the toolkit's
`lectool pkglist`, what the game holds in memory) was measured on the build of 2026-12-31. The startup package takes
267,565 bytes and the largest talk table package, Japanese, takes 8,240 bytes. The two together take 275,805 bytes.
`build.sh` checks two limits of 300,000 bytes: the startup package alone, right after it is compiled, and the startup
package plus the largest talk table package, after the talk tables are built (step "boot memory"). It warns above
290,000 and writes the three numbers to `bootmem.txt` in the build folder. The startup package holds:

| Part | Bytes |
|---|---|
| The director, with its defaults | 244,127 |
| Live travel's base class | 8,573 |
| The settings helper | 6,816 |
| The mission lines' base class | 3,606 |
| The mass relay's base class | 1,865 |
| The sink handler | 1,500 |
| The ship light | 998 |
| The package and its referencer | 80 |

In these classes a comment inside a function body counts in DataSize, about one byte a character, while a comment
above a function costs nothing. The build blanks indented comment lines in the compiled copy of the
director. This saved 23,086 bytes while keeping the original source and compiler line numbers.

The classes that do the work load with the Normandy's levels, in `GalaxyMapNormandy_NOR10`: the mission lines' class
and table (89,409 bytes with the copy of their base) and the mass relay's class (52,961 bytes with its bases'
copies). At its first tick the director finds each by its path in that package and holds the class for the rest of its
life. A class it cannot find leaves that part out (a `-> ML_Missing` or `-> RL_Missing` line): no mission lines, or the
game's own relay travel. The relay class moved there from the startup package on 2026-12-09, which took it out of the
boot set.

Live travel's classes are only in `GalaxyMapNormandy_Live`, a package of about 493,000 bytes in the build of 2026-12-30.
The level package holds none of them, so a player without Better Normandy Cockpit never loads them.

## Live travel

Live travel exists only when Better Normandy Cockpit is installed ([The lock](#the-lock)). The map and the cockpit run
independently. Only the map writes travel data. The director talks to the live classes through
`GalaxyMapNormandyLiveBase`. The current camera view can differ
from the ship's location while a player looks for a place to go.

### The lock

`GalaxyMapNormandySettings.CockpitThere` looks for the empty function
`BetterNormandyCockpit.BetterNormandyCockpitDirector.LiveTravelV1`. The cockpit mod's class loads at game start, so the
answer is the same for the whole session, and the order of the two mods does not matter. A version of the cockpit mod
without live travel lacks the function and counts as not installed.

The director asks at its first tick (`LiveStartup`) and logs the answer in a `Live: link` line:

| State | What it means |
|---|---|
| `LK_None` | not asked yet |
| `LK_OnDemand` | the cockpit mod is there, and the live object was made from `GalaxyMapNormandy_Live.pcc`, loaded by its path (`LiveClassPath`) |
| `LK_NoCockpit` | no cockpit mod with live travel: the package is not loaded and no live object is made, so the map has no tab, no live key and no live flight |
| `LK_Missing` | the cockpit mod is there, but the live package or its class was not found |
| `LK_Released` | the director is going away and let go of the live object |

The settings page asks the same question and adds the Trip pace row only on a yes.

A save made during a live flight, or parked after one, still holds the flight. In `LK_NoCockpit` the director clears it
(`LiveForget`): ints 769 to 779, the date and the free spot beside them in 757 to 767 when they belong to that flight,
then one more on the serial in 768, last. Int 13 stays, so the ship is in the last system she reached. The director
checks each tick, because a load can bring such a save back. In `LK_Missing` it clears nothing.

### Cockpit sound

When the map is closed, the live flight tells the director the speed of the ship in its
system. The director plays the same engine and system drive as the map on separate audio
components. A smooth rise in pitch and volume follows the speed of the flight clock.
The map's volume setting scales both layers. The opening whoosh belongs to flying by hand.

The cockpit sound is audible only near the windows.
The speed goes to zero during a hold, in the tunnel, when the relay recording begins and on
leaving the cockpit. The director fades both layers and clears their sound references.
The independent map sound can stop or restart without cutting off the cockpit’s loops.

### Why these controls

The [original controller guide](https://download.microsoft.com/download/F/9/9/F99AB8F0-5191-4EDD-B312-7A9B9E4784FA/MassEffect_MNL_EN-PEGI.pdf#page=7)
uses A for the selected place. The [Mass Effect 2 guide](https://eaassets-a.akamaihd.net/eahelp/manuals/mass-effect-2-manuals_PC.pdf#page=9)
describes steering the ship and choosing Enter Orbit. The Instant Travel tab keeps both. A means go in both tabs, and
in Live Travel looking closer and wider is on Y and B.

[Starfield shows the route before the jump](https://www.gamesradar.com/starfield-fly-grav-jump/).
Here, picking a place shows its route and flight time, and A sends the ship there.

The [Xbox navigation guide](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/112)
recommends consistent prompt positions. Its [UI context guide](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/114)
asks that players can tell what will happen before pressing a button. So the lit tab says which way of travelling is on,
and the buttons say Set Course, Zoom In, Zoom Out and Arrive Now. There are no hint sentences.

### The tabs and their keys

`GalaxyMapNormandyTabs` keeps which tab is lit, in one state, `ELiveTab` (`TB_Instant`, `TB_Live`). `SetTab` is its only
writer and logs each change in a line that starts with `Tabs:`. `GalaxyMapNormandyPlanView` draws the two tabs, Instant
Travel and Live Travel, at the top centre of the map. The map opens on Instant Travel, or on Live Travel when a live
flight is under way. After an arrival Live Travel stays lit. Changing tab never starts a flight.

The tabs show once the map has stood still for the first time in an opening, at galaxy, cluster and system level. They
do not show in planet view, at a dock, or in an opening where the sink failed its self-test ([Back and Select: the
gate](#back-and-select-the-gate)).

The tab is what the player chose, and each tick brings the map in step with it (`Follow`). With Live Travel lit, the
player looks for a place in a plan (`EPlan` in `GalaxyMapNormandyPlanView`). The plan opens as soon as nothing that
passes by itself is in the way: a zoom, an arrival, its autosave (for 4 s at most, `SaveSeconds`), a landing that is due
or the ship on its way to its spot. Until then `bPlanDue` holds, and a press on the map does nothing. With Instant
Travel lit, the plan closes. When the map shows another place at that moment, it first goes back to the ship.

`TakeCommand` refuses Live Travel, with the map's error sound, when a plan could not open by waiting: the Normandy is
locked down, the map is at galaxy level in Instant Travel (on the way through a relay), or it shows another place than
the ship's. The tab is then drawn at 35% (`OffAlpha`). If such a reason comes up while Live Travel is lit and no plan or
flight is on, the tab goes back to Instant Travel after 3 s (`StuckSeconds`). Instant Travel is refused only while the
ship is docking.

`GalaxyMapNormandyKeys` takes the extra buttons and keys. Nothing of it is loaded at boot.

| Input | What it does |
|---|---|
| LB, RB | Instant Travel, Live Travel |
| F | changes to the other tab |
| Page Down, Page Up | Zoom In, Zoom Out in the Live Travel tab |
| R | Arrive Now during a live flight |

The keys are rows that the class adds to the player input's own lists, `StaticConsoleBinds` for LB and RB and
`StaticPCBinds` for the keyboard. They are there only while the tabs show and the map's panel has the focus. `Take` is
the only code that adds them and `Drop` the only code that takes them out. The game already has rows for LB and RB; the
class's rows stand after them, so they win, and the game's work again once they are gone. The game sometimes empties the
two rows out of its controller list by itself. `PadStands` looks for them each tick, and `Take` puts them back while the
tabs still show. A keyboard key that already has a row stays with its owner, and the button or tab then shows no letter
for it.

Each row sends `BIOGUI_EVENT_ON_ENTER` or `BIOGUI_EVENT_ON_EXIT`, one to three times. Nothing in LE1 uses these two
events and the movie never gets them. The sink counts them (`NoteKey`), and the next tick knows the key from the count.

Y and B do the same as Page Down and Page Up in the Live Travel tab, and Y is Arrive Now during a flight. In Instant
Travel, Y is only the game's own Scan. In Live Travel, X and Esc close the map. During a flight B does nothing.

On 30 December 2026 these ran with a real Xbox controller: LB and RB on the map and during a flight, the left stick, A
at system and galaxy view, B out to galaxy view and during a flight, X during a flight, and Y as Arrive Now. Y as Zoom
In was only sent by script.

### Browsing and picking a place

`GalaxyMapNormandyNavigation` remembers the ship's offset and heading when the player starts to look for a place. Zoom
Out goes up one level. A downward step checks the target against both the map actors and the live data tables.
The system, planet and cluster events keep their original enabled flags around a single native camera
tick. The camera gets the target as its own active world for the step into a system. The script puts
the ship's active world and the previous pause flag back immediately. The selected display objects and
viewed world follow the camera, so the remote system has its own title, planet names and positions.
Going back to the ship's system rebuilds the ship's own view. Closing the map ends the look at another system too.

Cluster coordinates have a different scale. The director keeps the cluster position for
the way back. Navigation uses the last position in the ship’s own system for a departure,
or the parked position when available. A save opened at cluster level can lack both.
In that case the route uses the current orbit or the same outer starting point as a resumed
flight.

`GalaxyMapNormandyPlanView` follows the pick. It draws the line under the name and the route. The ring is the game's own
cursor: while a place is being picked the director shows its mesh (`PlanPicking`), and hides it again when a course is
set, during a flight and in the Instant Travel tab, where the ship stands in for it. The stick and the arrow keys move
the ring, and so does the mouse while its left button is held longer than a click. The place under the ring is picked
once the ring has rested on it for a quarter of a second (`PreviewDelay`), or at once on A or Enter. Each pick requests
one route. A failed search stays failed until the pick changes.

A star system picked at cluster level means a spot by its star, and a cluster picked at galaxy level means its mass
relay. In system view the planets, the stations and the relay can be picked, but not the star. The relay has no planet
actor. It uses the same point and radius as the model, and a selected object takes priority over it.

Set Course is on A, Enter and the centre button as soon as the pick stands. A press before the route is ready is kept,
and the ship goes when it is. At the planet the ship is parked at, the same controls are Enter Orbit: the plan closes
and the director sends the game's own Select. Zoom In works only with a cluster or a system under the ring.

The line under the name says `Flight time` with the time, `You are here`, `Not scanned yet` or `No route`, and nothing
while the route is being built. When a lockdown starts during a plan, the line says `Travel locked` and Set Course goes.
With the mouse, one click moves the ring onto a place and a second click on a picked cluster or system goes into it.
Clicking a place uses the point on the ring's plane and the game's selection range, or the relay's own range. A click on
the map never sends the ship.

The controller and mouse take their primary label from the same action. The game can reset
a label on every camera update. The map checks the controller bar after that update,
when drawing, and only writes a label or changes visibility when needed.

The map skips route points behind the camera or too far outside the view to project reliably.
Only the distance to the next dot carries over between segments. Each frame has a budget of
1,024 dots, including hidden samples on the approach. This keeps invalid screen positions
out of the game's line drawing code and bounds the work when the camera moves.

### Ending a flight early

During a flight a box under the tabs shows the place and the time left. Arrive Now (Y, R or its button) ends the flight
at its destination. The press is kept until the map stands still. Then `ArriveNow` puts the trip's clock at the end of
its last leg and parks the ship there as the flight would have. When that is in another system, int 13 changes first,
and the camera then goes up and down to the parked ship. A press is dropped when the flight ends before it runs.

LB, F or a click on the Instant Travel tab stops the ship where she is and gives her back to the player (`EndTrip`).
She stays where the map shows her. Close to a planet the cockpit's path leaves the map's by several units, so its spot
counts only for a stop with the map closed (`TakeStop`).
Inside a tunnel or a relay jump she has no place in a system, so the stop waits for the exit. Right after Set Course it
waits until the camera is back at the ship.

The tabs keep the place she was going to (`BackDest`) until the map closes. Going back to Live Travel picks it again,
and pressing A sends her on. When that place is out of view, the box under the tabs shows its name and the flight time
until the ring moves on.

### Paths and timing

`GalaxyMapNormandyChart` reads the installed cluster, system and relay tables. It uses label numbers in
world codes and actual table row numbers for foreign keys. A breadth-first search reads each link in
both directions, with a stable tie break by cluster number. An unavailable host cannot be an intermediate
stop. If there is no path through the open charts, a second search can use the two original Citadel
connections to Exodus and Horse Head. This covers expansions in which the replacements for both Citadel
links require charts that the player has not acquired. A failed search leaves the course unconfirmed.

`GalaxyMapNormandyRoute` still plans a single system and the final orbital approach. For longer trips
`GalaxyMapNormandyCourse` builds an itinerary, then samples each leg through the same pose interface.
Orbit starts test the nearby star and companions. The in-system transfers test alternative curved paths
against the bodies of the current system.

### Approaching a mass relay

The ring centre is the fixed point on the map. The two long arms extend along the model's negative
X axis. Starting at the ring and looking toward the tips, the ship flies on the right, with the
relay on its left. Both the turn and the gap follow the player's relay size setting.

The ship can start from an orbit, an arbitrary point or the edge of a system. The planner tests
a set of bends from that point to the ring end of the relay. At an intermediate stop it tests 24
wide turns from the receiving relay through the system. Each candidate is a cubic Bézier curve.
The two handles control how far the ship goes into the system and where it lines up for the final
turn. The planner checks the actual star, planets and stations on the installed map. This replaces
the precomputed paths that ended at the hub. A forward and backward pass over the chosen curve
limits speed according to the heading change and available braking distance.

Every launch ends the same way. A trip that starts very close to the ring, such as from a ship
parked beside the relay, enters here, using the map's usual two-second transition from the old spot. The five seconds from capture
to the tunnel are split across the local leg and the start of the jump. The last 3.65 seconds
of the local leg include a 3.4-second turn to the right, then a quarter second straight.
The ship then accelerates along the same line for the first 1.35 seconds of the jump. Its speed rises
from about 6 to 58 map units per second at normal relay size. The ship reaches the tips as
the cockpit enters the tunnel. The map uses the same position and heading until it zooms out.
A course that ends beside the relay keeps the existing parking approach.

### Where the pilot aims

The speed comes from the flight path. The bow can turn ahead of that path as the ship drifts
through a bend. In the relay's frame the ship enters 31 units behind the ring, 22 to its right.
It aims at a fixed point in open space 100 units ahead of the ring and 6.5 to its right. The
ship and the target lie on the same line at release. These offsets scale with the relay.

`SteerRun` works back from the required entry heading and limits how quickly that heading
changes. It also limits how far the pilot can turn ahead of the direction of travel.
The map and the cockpit receive the same bow heading. The ring starts about 29 degrees to
the left. The bow has only 6.75 degrees left to turn when the relay takes hold. At the fastest
part of this turn the view rotates about 3.2 degrees per second. The moving arms and the
change in perspective give the sense of passing the structure.

For short crossings the clock eases through the wide turn among the planets to keep the
30-second minimum at normal pace. That adjustment leaves the speeds at both ends unchanged.
Trip pace affects travel to the relay. The final five seconds always run at the same speed.

### Fast trips

Up to 100% the pace is part of the plan. A faster plan would gain little, because its turns, its shortest times and the
cockpit's curve need their seconds. Above 100% the map plans at 100% and runs the clock of the trip up
to 1.25 to 12 times as fast. `PlanAhead` turns a frame into plan seconds. The rate rises evenly from 1 over `HurrySeconds` at the start of a
stretch of local flight and falls back to 1 before its end, or before the relay takes hold. Tunnels, launches and their
sound always run at the normal rate. The sum is exact at any frame time, and `TripSeconds` uses it for the travel time
and the time left. The moving planets, the markers and the cockpit read the same clock. A stop from full rate takes half
a second, so the ship parks near the place where the player asked for it.

### Choosing an arrival

The far end of a tunnel gives the planner a choice of heading. The first approach starts 22 degrees
off the line to the destination. If that path needs a turn tighter than 15 map units or takes more
than 70 seconds at normal pace, the planner tries 44 degrees on the other side. Only a remaining
tight turn or a failed search can start one last attempt at 44 degrees on the first side. The
planner prefers a wide turn, then fewer missed motion targets, then less travel time. It spends
one planning budget per frame. The exit and the beginning of the approach share the chosen heading.

| Kind | Flight |
|---|---|
| 1 | Departure for a planet, the system edge or the local relay |
| 2 | Cruise in a star system |
| 3 | Nine seconds to the next system in this cluster |
| 4 | Relay jump with 1.35 seconds of launch, eight at full warp and 2.25 of arrival |
| 5 | Intermediate crossing, about 30 to 40 seconds at normal pace |
| 6 | Approach to an orbit or the parking point near a relay |
| 7 | From the receiving relay to the edge of its system |
| 8 | From the entry circle to a relay in the same system |

The open map follows the local flight in system view. For long courses the camera lets the ship move
up to 21 map units away from the framing point before the game's cursor limit applies. At cluster
and galaxy level the map projects the ship
and its remaining path between the two map objects. Two short amber arcs and a point mark the ship
and its direction. These use the actual projected ship position and the cluster ship size setting.
On exit, the ship switches back to the local view when the camera enters the destination system.
The live markers still use coordinates relative to the local star. The change of coordinate system happens beneath full tunnel cover. The map cannot
commit a hop while it is paused, still opening or at the wrong level. It holds just short of halfway.

### Arrival and saves

The map updates the active system, plot int 13, once at the middle of a transit. A course within one
system leaves it alone. The previous location, int 45, stays at the last completed trip until the
destination. `GalaxyMapNormandyArrival` runs the game's system event once upon arrival, or when the
map next opens if it was closed. It checks the four movie links before redirecting them to the normal
clear-screen action. It puts the saved links back after the resume, a refused event, a close, a
timeout or destruction. A pending cluster call is checked with the destination cluster as the viewed
world. The normal arrival can pause a flight for a transmission. On resume the parked place takes
precedence over the initial cursor position chosen by the game.

Plot ints 768 to 779 retain the existing format. Int 768 is written last. Int 769 is 0 for no travel,
1 in flight, 2 stopping and 3 parked. Ints 770 and 771 name the start and goal. In flight, ints 772
to 777 are the leg number, kind, from and to systems, fraction in ten-thousandths and duration in
tenths of a second. When parked, 772 is yaw, 773 is zero, 774 is the system, 775 the kind of stop
(1 orbit, 2 relay, 3 free spot), and 776 and 777 the XY offset in tenths. Int 778 is version 1.
In 779 the low bits record a planet destination (1), a fallback path (2), a landing at the end (4),
a pending arrival (8), waiting for the cockpit (16), a jump ahead (32), and an in-flight relay destination (64).
Bit 4 in flight means that this trip ends in the Citadel's dock. On a parked ship it means that the landing is due.
The next three bytes hold pace (above 200%: 200 plus the hundreds, or 212 plus the steps of 25
over 200), leg count and an estimate of seconds after the current leg, capped at
127. The estimate is for the local resume fallback. A longer route must match its leg number, kind,
host systems and leg count to resume. The checkpoint distinguishes the two sides of the midpoint
even if rounding would otherwise give them the same fraction.

### The landing at the Citadel

A trip whose destination is the Citadel itself (10101) parks in its orbit like any other, then lands by itself.
`GalaxyMapNormandyLanding` does what the Land button does: int 13 becomes 10101 and the game moves to `BIOA_STA00`,
start point `start_NOR10_03`. Int 45 keeps the place the ship came from, since the Citadel's level plays the docking
scene only when the two differ. The game's own scene and autosave follow. A course to Widow's relay or star, a trip
told to stop (`StopTrip`, 769 = 2), a course that only passes through Widow and an undocked ship beside the Citadel
never land.

The story has to allow it: conditional 836 (the Land button's own test), bool 3214 (the first visit is over), neither
conditional 791 (the lockdown) nor 898 (the forced trip home), and int 45 neither 0 nor 10101. If it does not, the
ship stays in orbit and the log says why.

| State | What happens |
|---|---|
| `LND_Off` | no landing |
| `LND_Due` | the ship is parked, and the landing waits for `CalmSeconds` (1 s) in a row with nothing in the way |
| `LND_ClosingMap` | the map was open: it is closed as with Esc, and the game's own close turns the screen black |
| `LND_Fading` | the map was down: a fade to black, then cinematic mode as in the game's close for `BlackSeconds` (0.1 s) |
| `LND_Moving` | the screen is black: int 13 and the move, in one tick. The level goes, or `MoveSeconds` (10 s) pass |

In the way are a pause, a conversation, a scene, a menu or a message box, a black or fading screen, a save or its
notice, a moment when the game allows no save, a level on its way in or out (for 10 s at most), a new course being
chosen, an arrival that is still running, and a map that shows anything but the settled system view of the parked ship.
A reason that lasts 2 s gets one line, `Live: landing waits: a conversation`. When the calm ends before the screen is
black, the fade and the cinematic mode are undone and the landing is due again. `SetStage` is the only writer of the
state and gives the screen back on every way out.

The cinematic mode comes only under full black. It cuts to another camera in one frame, and Better Normandy Cockpit's
view from a chair ends as soon as it is on. Shepard can walk and act during the fade, so a scene, a menu, a message box
or the opening map sends the landing back to waiting. The same goes for a screen that is not black after `FadeSeconds`
(4 s). The pause menu stays shut meanwhile, by the timer the game itself uses for a second after a scene
(`StartNoBrowserWheelTimer`). The 0.1 s lets a quicksave asked for at the end of the fade finish before int 13 changes.
Cinematic mode allows no new one.

From the start of the closing to the change of level `IsBusy` answers yes, so the director writes no save and starts
nothing on the map. A landing that is only due blocks nothing: the map opens and works, and the open, arrival and
close autosaves run as usual. They come half a second after the map stands still, before the calm second is over.

| While the landing is due | Answer |
|---|---|
| The player opens the map | it waits for one calm second in the system view, then closes the map and lands. A pending arrival runs first |
| The player looks at another level of the map | it waits, and goes on once the map is back on the parked ship |
| A new course (debug calls only: in the Live Travel tab no plan opens while a landing is due) | it is cancelled for good, even if that departure fails |
| `StopTrip` on the way (LB, F or a click on Instant Travel, the lockdown, debug calls) | the ship parks where it is, or in orbit when the stop comes in the last second, with no landing |
| The player flies the ship away on the map (more than `AwayUnits`, 3 map units; the ship parks 14.6 from the Citadel, so flying up to it to open its own view counts too) | cancelled |
| The player lands by hand, or another writer changes int 13 | the park ends, and the landing with it |
| The elevator takes the director's level away | bit 4 stays in the contract, and the next director takes the landing up again |
| A quicksave or an autosave | the save holds bit 4, and the load arms the landing again |
| Shepard dies | no landing, and the load decides |
| The story starts to forbid it | cancelled, and the parked block is written again without bit 4 |
| The level never changes | int 13 goes back to 10100, the screen comes back, and the ship is parked in the same orbit with no second try |

When Better Normandy Cockpit's seat console opened the map, its camera cover goes black as the map closes and the
level changes before it brings Shepard back. If the landing goes back to waiting at that point, the console first ends
its normal return.

The loading screen shows the fly-by movie, `UCW_Loading_Flyby`. The game prepares it when the map opens, but any
loading screen since then puts the relay movie back, so the landing prepares it again.

With the map closed the landing comes first, and an arrival event still waiting for the map is dropped with the park. Its
messages stay due for a later arrival.

Tested in LE1 on 28 December 2026, before the tabs: landings at 175, 400 and 1200 %, on foot and from a chair, with the
map open and closed, from a save made while the landing was due, and after a conversation. A trip to Widow's star did
not land. Not tested: the story's refusals, a calm that ends in the middle of the fade, and a level that never changes.
`tests/game/31-citadel-landing.yaml` tests the landing with the map closed, and passed the same day. With the tabs, one
landing was tested on 30 December 2026, with Arrive Now and the map open.

### Cockpit data

With a compatible Better Normandy Cockpit, the hidden `GalaxyMapNormandyRelayPoint` actor holds the
current relay offset in its location. Its velocity contains the system code, a presence flag and an
update time. On a launch approach its acceleration points from the rings towards the tips.
Its length is the relay size setting as a factor. When the drive leads straight into a launch
approach, the map supplies that same vector as soon as the destination system takes over under
cover of the tunnel. It stays zero on a planned stop at a relay. In that case the subject marker
supplies the hub position and the parked heading as the drive ends. With no flight under way, a position
measured on the open map takes priority over the computed one. During a flight the relay stays where
the flight was planned to pass it, with the planets at the flight's own date. The marker has no mesh or collision.

The two existing flight markers carry the ship pose and its subject. The pose
marker holds the serial. The subject marker holds the same writer and the time of the frame, the
fraction where the relay begins charging and the heading one second ahead. The receiver reads these
values in the later tick group. Only the plot fields go into a save.

Only the Live Travel tab starts a live trip. A relay pick in Instant Travel is always the direct jump
(`FireJump`), with or without the cockpit mod. The following
sections describe the original map controls and the direct travel code used outside a live trip.

## Each frame while the map is open

The director ticks after the input is read and before the galaxy camera moves the cursor, the orange ring
(`TG_PostAsyncWork`). While the map is closed, it advances any live trip, cleans up, drops the spot where the map would open again when
the Normandy travels ([Where the map opens](#where-the-map-opens)), writes the spot into the plot table, makes the
close's autosave ([Autosaves](#autosaves)), and, once per director (a load makes a new one), repairs what a save made
with the map open left on ([After a load](#after-a-load)).

The map has four levels: galaxy, cluster, system and planet. At cluster and system level, the director spawns the ship
and hides the ring's mesh, except while a place is being picked in the Live Travel tab ([Browsing and picking a
place](#browsing-and-picking-a-place)). It scales the camera's cursor speed (`m_fMovementScalar`) by its own flight
speed and the player's setting. The ship chases the ring under a speed cap and turns toward where it flies.

Zooming in from galaxy level, the game aims the zoom and puts the ring on the camera's `m_pSelectedSystem`, or on the
cluster's first system when that is empty. While the cluster that holds the Normandy is highlighted at galaxy level, the
director sets `m_pSelectedSystem` to the Normandy's system. On any other cluster it is left empty, as in the normal game.

Plot int 13 (`Active_World`, cluster * 10000 + system * 100 + planet) gives the labels of the cluster and system rows in
the galaxy map tables (`Cluster08`, `System02`). The system row names the system's actor (its `Name` string id). The
label alone is not enough: every cluster's second system is tagged `System02`. The game lays the cluster out before it
reads the actor's location, and the systems of other clusters wait hidden at the origin.

When that zoom ends, the director checks that the ring is on the Normandy's system. If it is not (no row found, a
map changed by another mod, or a game path that ignored `m_pSelectedSystem`), the ring and the ship move there and
the camera pans after the ring. Without the tables, the system is the one shown actor with its tag: the systems of the
other clusters are hidden.

At cluster and system level, the `_alpha` of the map movie's `LocationShip` clip is set to 0. At galaxy level and in
planet view it is set back to 100, the value of a new movie. The map's interface is a Scaleform (Flash) movie, and that
clip is the 2D "you are here" marker. The movie keeps setting the clip's visibility, but never its alpha. The name
labels are another clip, so they stay.

The movie has one name label, `_root.PlanetName<i>`, for each of the first `_root.nTagCount` entries of the camera's
`m_pScaleformObjects`: 0 the selected object, 1 the Normandy's place, 2 the highlighted object, and 3 + k the object
that shows the row at index k of the `GalaxyMap_PlotPlanet` table as the game merged it (a mission name). At each change
of level the game fills entries 1 and up and sends each label its text, but it skips a label whose object already holds
a lower entry. A skipped label keeps its old text, and the game still moves it onto its object every frame, drawn over
the lower ones. The jump puts the Normandy in the new cluster while the map is still at galaxy level ([The
jump](#the-jump)). In v1.5 the jump then arrived at cluster level, and the label of a mission row on the Normandy's
system kept its galaxy-level text: the last mission row of the cluster. With Galaxy Map Trackers that put "UNC: Hostile
Takeover" over Pax (a player's report, v1.5). The dive after a jump through the mass relays steps through cluster level
too, on its way into system view ([The dive](#the-dive)); the hide below was tested in game in v1.5.1, whose jump is
v1.5's, and with the dive on 2026-12-18 (below). Every frame the director hides a label from entry 3 on whose object
holds a lower entry from 1 on, as every label is in a new movie; the game shows it again when it sends it text at a
later change of level. Entry 0 does not count: the game does not send the row labels again when the selection moves.
Only `_visible` is changed, and it holds: the movie sets a label's visibility only when the game sends it text, and its
per-frame `updateSystemSelectors` only moves labels. The movie's `setSelectorState` would also turn off the controller's
A and Y prompts (read in the movie's code, not seen in game). The director logs each label it hides. On 2026-12-18 an
in-game test ran the dive beside Galaxy Map Trackers 1.3. On the jump back into the Horse Head Nebula the director hid a
stale Missing Person label on Pax (`System01`) during the dive, before the landing, and a read of every label's second
line in Pax's system view, from about 10 s to 80 s after the landing, found no other place's name or mission there. The
read counts a label anywhere on the movie's stage, not only on the screen, and never reads the title line. That test ran
on a build made before the last autosave change (`MapSettled`) was committed, with that change in it: its
`Startup_MOD_GalaxyMapNormandy.pcc`, which holds every class, is byte for byte the full test run's, and the two packages
that differ, `GalaxyMapNormandy_NOR10.pcc` and `GalaxyMapNormandy_SFX.pcc`, hold the same exports at the same sizes.

### Mass relays

[using.md](using.md#mass-relays) says what the player sees. Each cluster has one relay system: the system that
`ClusterHosts` names ([tuning.md](tuning.md#mass-relays)), or, for a cluster with no entry there, such as one another
mod adds, its first system. The relay is not an object of the map but a point in the relay system's view (`RelaySpot`).
As in Mass Effect 2 and 3, it sits right of the star on the screen, 1.15 times the widest orbit the map shows in the
system out ([below](#the-widest-orbit-the-map-shows), `RelayOrbitShare`). `RelayBearings` and `RelayOrbitShares` give a
cluster its own direction and distance where Mass Effect 3 puts that relay elsewhere, a planet is in the way, or an
arrow of the system's edge would be under the tips of the relay's prongs at the bigger sizes (Hong). If a planet's
selection area still comes within the hover radius plus `RelayClearMargin` (2) of that point, the director turns the
bearing a degree at a time, either way in turn, up to `RelayTurnLimit` (45 degrees). It works the point out again only
when the system (a planet's `Active_World`, kept after a landing or while docked there, counts as its system), the
number of its objects, its widest orbit, the cluster's entries, `RelayOrbitShare`, `HoverRadius`, `RelayClearMargin`,
`RelayTurnLimit` or the relay size change, and logs a line that starts with `Relay: cluster` each time. With
Better Normandy Cockpit the planets move, so it also works the point out at each opening of the map and when the planets
take their places of the day. During a live flight the relay stays where the flight was planned to pass it, until the
map is opened again after the flight. The relay sits
up to 1.237 times the widest orbit out (Vetus): past the map's own cursor reach of 1.2 times that orbit, but within the
hover radius of it, so the cursor still reaches the relay with the edge turned off. The cursor is on the relay when the
ring is within `HoverRadius` (32) of that point and nothing is selected. The map never selects the relay, so the
director tests the hover and takes the press itself. The Mass relay size setting scales the hover radius and the parking
with the model: at 200% the cursor is on the relay within 64 units.

While the relay shows in system view, the director also draws its orbit line, as Mass Effect 2 does
(`PlanetMassRelayCircle`; Mass Effect 3's code has a "Mass Relay Circle" too, but its map shows no line through the
relay): a copy of the map's own orbit line (`OrbitLine`, the template the edge's circle copies too,
[below](#the-systems-edge)), centred on the star, through the relay. It keeps the template's colour, as LE1's own lines
do, with a Width of `RelayCircleWidthShare` (3) times its scale and an Intensity of `RelayCircleIntensity` (1), as the
map gives its own. While the cursor is on the relay its Intensity is `RelayCircleLitIntensity` (10), as the map lights
the line of the planet it selects (`SetRelayCircleLit`, from `SetRelayHovered`). The radius is measured flat, as the
planets' orbits are (`WorkOutShownOrbit`).
`UpdateRelayCircle` runs at the end of `UpdateRelay` each active tick. It draws the line again only when the star, the
system or the relay's distance from the star changes, and `DropRelayCircle` takes it down whenever the relay stops
showing in system view (a zoom, a trip, cluster view), at the relay press, when the map has no panel, and when the map
pauses or closes (`Cleanup`). A system whose row in the map's system table sets `ShowNebula` (in LE1 only Widow) gets no
line, as in Mass Effect 2, unless `bRelayCircleInNebula`. The game log gets `Relay: orbit line <distance> from the star` each time it is drawn,
`Relay: orbit line down (<why>)` when it comes down, and `Relay: no orbit line …` for a nebula system or a failed copy;
after a failed copy the director tries again only once the relay has left system view.

#### The widest orbit the map shows

The map's own widest orbit, the camera's `m_fMaxOrbitDistance`, comes from every Planet row of the system in its
tables, rows it never shows included. Widow has one: its Planet02 is a placeholder twice as far out as the Citadel
(117.1 against 55.9), hidden and never selectable. So the relay, the parking, the edge's circle, arrows and reach, and
the entry measure from the widest orbit the map can show instead (`ShownOrbit`). That is the farthest Planet actor of
the system view, measured flat, leaving out a hidden actor whose row the map never shows. A row never shows when its
`OrbitRing` is not 2 and both its visible and its usable condition are function 975, which is always false, or -1
(`NeverShownRow`). The director finds an actor's row by the actor's name, `<name id>_<index>`, and checks that row's
name, label and system, else it looks the row up by its system and label. A row it cannot read counts, so a failed
read gives the map's own widest orbit, as before. The director also keeps the map's own value when it finds no Planet
row, when the farthest row is not at the map's widest orbit (the list is not the one the map measured), and when the
row it would leave out is not the farthest, or every row would be left out.

The director works the value out again only when the system, the star, the number of objects, the map's orbit, the
planet, system or cluster table, the farthest Planet actor, its index or whether it is hidden change, and logs a line
that starts with `Orbit:` each time. In Widow the line says `the widest orbit the map can show is` and names the
Citadel's orbit and the placeholder's row. Elsewhere it says `every row can show`. The other cases have their own
words: `is not the farthest of its` for a list that does not match the map's orbit, and `a row the map never shows,
but not the farthest` for a left-out row that changes nothing; both end with `the edge measures from the map's`. Of
the 317 Planet rows of the game's tables, with LE1CP and the Spectre Expansion Mod's rows merged in, only Widow's
placeholder never shows (read on 2026-11-23). So every other system measures from the map's own orbit, as before.

The director tracks a trip through the relay in one state, `ERelayTrip`. `SetTrip` is its only writer. Each change
logs a line that starts with `Trip:`, and the change back to `RT_None` puts back what the trip wrote.

| State | What happens |
|---|---|
| `RT_None` | no trip |
| `RT_Rising` | the pull-out from the relay to galaxy level |
| `RT_Galaxy` | galaxy level, reached through the relay |
| `RT_Sent` | the jump's travel event is sent |
| `RT_Away` | the travel has paused the map |
| `RT_Diving` | the way down from galaxy level into the zoom into the relay system's view |
| `RT_Parking` | only when that zoom could not be aimed: system view settles, then the ship parks beside the relay |
| `RT_Landing` | that zoom, aimed at the ship already parked beside the relay; it ends when the zoom does |

`RT_Landing` comes last so that the other states keep their numbers in the trace. `TripTimeout` (6 s of open map)
ends a pull-out, a dive, a landing or a parking that stalls, and `RT_Sent` keeps v1.5's `JumpSentTimeout`.
`RT_Galaxy` and `RT_Away` have no limit: the player can stay at galaxy level as long as they like, and the movie
outlasts any timeout. A trip also ends when the map closes (its panel leaves the game's list of panels)
or opens again with a new panel. Each way out leaves the map as the game would have it.

A map that opens at galaxy level, because the game found no cluster for the Normandy, stays as in the normal game for
that whole opening: no relay, no gate, no jump and no edge round a system (`NoteOpening`, not tested). With
`bClusterJump` off, the map travels as in the normal game, apart from the Mass relay movie setting.

#### Moving between levels

The galaxy camera changes level only in its own native tick. Since v1.5 the director ends half of a zoom at once: it
sets the camera's zoom time to almost nothing, with the bits that say which half runs (`m_bFirstStage`,
`m_bTransitionDown`), and runs the camera's tick itself (`CamStep`). The game's own camera tick of that frame comes
after the director's, so the frame already shows the new level.

The pull-out (`RT_Rising`, `RiseChain`) makes three such steps in one director tick: it ends the zoom out of system
view, its half at cluster level, and the first half of the zoom out of cluster level. Before that it sets the camera's
cluster to the Normandy's cluster and the camera's system to the relay system, so the cursor lands on the Normandy's
cluster. Only the galaxy half of the zoom is left to run: 0.5 s, with no blur and no frame of cluster view (measured
2026-11-12). With `RiseMode` 1, the game's own Back starts the zoom instead, and the director cuts the rest near the
end of its first half: 1.0 s, with the game's blur at system level.

The dive is the same chain the other way round ([below](#the-dive)). In one director tick it steps into cluster
level, ends that half, selects the relay system and starts the zoom into system view. The first frame drawn is already
in that zoom, with no frame of cluster view. The map's zoom sounds of the two steps play in that one frame, where
earlier builds played them 0.3 s apart. They were checked by ear in game on 2026-11-25 and sound right.

The camera settles at galaxy level in its own tick, after the director's, so the next frame's input reaches the map
before the director sees the settled zoom. `PromoteRise` runs at the top of the director's tick, before the command
the sink noted, and moves the trip to `RT_Galaxy` once the zoom has settled or a pick has started the next one. From
the press on, Back at galaxy level returns to the relay; a Back while the zoom runs is refused, as the game refuses its
own Back then.

#### The dive

The dive (`RT_Diving`, `UpdateDive`) follows Back at galaxy level, a pick of the Normandy's own cluster there, and the
jump's travel. It has three steps, `EDiveStep`:

1. `DS_ToCluster`: after the jump's travel, the map is back at galaxy level with the first half of the zoom still to
   run, and v1.5's `EndGalaxyZoom` ends it. A pick of the Normandy's own cluster has started the game's zoom too, which
   ends the same way. After Back, the director selects that cluster and makes a step into it.
2. `DS_WaitResume`: only when the cluster's `ClusterTransition` event runs ([below](#the-clustertransition-event)).
3. `DS_ToSystem`, in the same tick when there is no wait: the director ends the zoom's half at cluster level, finds the
   relay system's actor in the map's list of selectable objects (`m_pDynamicObjects`, by its tag and its name's string
   id), selects it and makes a step into system view. Then it aims that zoom at the ship
   ([The landing](#the-landing)).

When the director cuts a zoom that the game started (the own pick, a jump with the movie off), the game's blur
Matinee of 1.09 s has started too ([The jump](#the-jump)), and it would peak over the zoom into system view. The
director moves it to its end at the cut. Its Kismet may start later in that frame, so a Matinee that is not playing
yet is tried again on each tick of the trip, until it is seen playing or the trip ends (`StartBlurSkip`,
`RetryBlurSkip`). Each outcome logs a line that starts with `Dive:`. After the relay movie there is nothing to do: the
blur was skipped when the travel paused the map.

With `DiveMode` 1, the game's own zoom at galaxy level runs first, as in Mass Effect 2: on Back with the cursor on the
Normandy's cluster (the director sends the game's own Select through the movie), on a pick of that cluster, and on a
jump with the movie off. The dive cuts it `DiveChainAt` (0.05 s) before its end, never under two frames, and the blur
plays. That takes about one second from the press instead of half a second. After the movie the cut comes at once in
both modes, since Mass Effect 2 shows no galaxy frame after its movie. `DiveMode` 1 is the default; with 0 the dive
cuts at once, in half a second.

Docked, or after a landing, the camera's `m_nActiveWorld` holds a planet. A zoom into that planet's system would
then count as a travel there (`SystemTransition`, with its arrival events again). For the dive, the director writes
the system's own value, and it puts plot int 13's value back when the trip ends. A zoom into any other system than the
camera's would be a second travel, so the dive stops at cluster view instead. That would happen in another mod's
cluster whose lowest system in the tables is hidden: the jump went to that system, and the dive found another one.
Tested only with a faked camera value (2026-11-12).

Every zoom start clears the map's highlighted world (`m_nHighlightWorld`), which an arrival event may just have set,
such as the Hercules quest's 110301. The dive keeps it, and the landing puts it back if the map has none then. Seen in
game on 2026-11-25: after a Hercules arrival, 110301 stayed after the landing.

#### The ClusterTransition event

Each step from galaxy into cluster level fires the map's `ClusterTransition` event (a `BioSeqEvt_GalaxyMap` in the
`GalaxyMap` sequence of `BIOA_NOR10_03_DSG`). Its Kismet goes through `SeqAct_Gate_4`, pauses the map
(`BioSeqAct_PauseGalaxyMap_3`), turns cinematic mode on (`BioSeqAct_BioToggleCinematicMode_5`), logs twice
(`SeqAct_Log_2`, `SeqAct_Log_6`) and enters the `TransitionEvents` sequence by its Cluster input. There
`BioSeqAct_PMCheckConditional_3` checks conditional 1064, "SP114 - entered Armstrong cluster". True plays Hackett's
call on the first visit to the Armstrong Nebula. False finishes the sequence at once (`SeqAct_FinishSequence`). Then
cinematic mode goes off (`BioSeqAct_BioToggleCinematicMode_7`) and the map resumes (`BioSeqAct_PauseGalaxyMap_6`),
which rebuilds the map's actors. So apart from the call, the chain only pauses and resumes the map. Earlier builds
waited 0.3 s at cluster view for it, and that cluster view showed.

`StepToCluster` makes the director's step with the event turned off (`bEnabled` false) for that one native call, and
turns it on again right after. Nothing runs between the two writes, so the event is never queued, and no frame, save,
pause or close sees it off. `StepToCluster` is the only writer of `bEnabled`. A held step skips the Resume, so the
director sets the camera's `m_nExitMap` to -1 itself, as the Resume does at every cluster entry.

It holds the event only when `ClusterEventIdle` finds that the event's Kismet would start nothing. That check reads the
whole chain above, op by op: each op's class, each link's target and input, and that no op links anywhere else. Then it
reads the conditional from `BioSeqAct_PMCheckConditional_3` itself, and it must be false. The chain was read in LE1CP's
copy of the package, the one the game loads with LE1CP; the game's own copy has the same chain (2026-11-25). With no
event, or a disabled one, there is nothing to hold: the game's own step fires nothing either.

The event runs as in the normal game when conditional 1064 is true, when the chain is not the game's (another mod
changed it), or with `bHoldClusterEvent` off. The dive then waits at cluster view (`DS_WaitResume`) until the map
pauses for the call, until the Resume has run, or for `DiveClusterTime` (0.3 s) of open map. The director tells that
the Resume ran from the engine's count of its runs (`ActivateCount` of `BioSeqAct_PauseGalaxyMap_6`). The map's actors
cannot tell: the rebuild keeps the same cluster, system and planet actors (read live before and after a Resume). With
the conditional false, the whole chain runs within the frame, so the wait ends on the next tick, after one frame of
cluster view. The dive then goes on from cluster view, and its landing is aimed as usual.

Three safety nets cover a hold that goes wrong:

- The event fired although it was held (its `TriggerCount` moved): the dive waits as above.
- The conditional turned true during the step itself (the step writes plot int 105): the director fires the event
  itself (`FireClusterEvent`), as `FireJump` does for `SystemTransition`, and waits.
- The dive stops at cluster view after a held step (no relay system shown yet at the cut, a relay system that is not
  the Normandy's system, a step that does not end): the director fires the held event late, so the cluster's event
  still runs as the game's own step would have run it.

Each of these logs a line that starts with `Dive:`. On 2026-11-25 the hold, the event turned off by hand,
`bHoldClusterEvent` off and Hackett's call all ran as described here, and the event read enabled again after each
dive. The safety nets were never needed in the tests, and they were not forced.

#### The landing

Right after the step into system view, `AimDive` parks the cursor and the ship beside the relay (`ParkSpot`, below).
The game's zoom is still aimed at the star or a planet, so the director rewrites it to end on the parked ship:

- The settled camera for a cursor at `Place` sits at `E = K + 0.5 (Place - C)`, where `K` is the place of the camera
  object and `C` the place of the centre object (the star). It looks at `0.9 Place + 0.1 C`. That is the camera's own
  settled framing, read in its native tick and checked against live numbers to 0.03 units.
- The zoom's second half moves the camera by `2 T²` times `m_vZoomDelta` in all, where `T` is the zoom's time
  (`DiveSystemTime`, 0.5 s, the game's own), and the camera reads the delta every tick. So a start `S` in
  `m_vZoomLocation` and a delta of `(E - S) / (2 T²)` end the half exactly on `E`.
- `S` lies on the line from the relay through `E`, `DiveSystemReach` (2) times the end distance to the relay out. The
  zoom's rotation (`m_rZoomRotation`) is the settled one.

The camera then moves straight in toward the relay with the view held still. The relay keeps its place on the screen
while the planets stream out from it, and the first settled tick moves nothing. This is Mass Effect 2's dive, as frame
captures of LE2 show it: no frame of cluster view, the title going straight from the galaxy's to the system's, a zoom
into system view of about 0.5 s that moves straight in with a fixed rotation, the relay at its final place from the
first frame, the star off the centre and out of the picture within about 0.2 s, and the banners at the zoom's end.
Mass Effect 2 then pulls back by 7 to 10% and drifts a little. LE1's zoom ends still, on its own framing, which follows
the cursor.

The star's track on the screen is a straight line out from the relay's place, and the farther out the zoom starts, the
nearer the star starts to the screen's centre. Where the star would come within `DiveStarClear` (0.11) screen widths
of the centre, sideways, in some frame, `ClearReach` starts the zoom nearer the relay, down to `DiveReachMin` (0.25),
and logs `Relay: the zoom starts nearer the relay`. Widow's relay sits 64 units from its star, the others 150 to 175.
At the 75% relay size and a reach of 2, Widow's star came within 0.04 screen widths of the centre (measured on screen),
so its zoom starts at 0.45 there, and Hercules's at 1.92. At 100% the ship parks farther from Widow's relay, and the
zoom starts at the floor of 0.25, with the star 0.09 screen widths off the centre, under `DiveStarClear`
(2026-11-25). In the other systems tested, the reach stayed 2.

The zoom into a system picked at cluster view uses the same aim (`AimZoom`) and the same `ClearReach`, on the line
through the ship ([The system's edge](#the-systems-edge)). It measures the star's distance from the centre in any
direction, not only sideways, because there the star leaves the screen downward, past the centre.

For that tick the ship is hidden and its level set to system level, as for the kept spot, so the same tick shows it on
the cursor at system view's size. The relay is not drawn on that tick: its flare and glow face the view point of the
last frame drawn, which is still the galaxy's. From the next tick it is drawn on the zoom's line (`bRelayInDive`),
never hovered, and its banner and orbit line wait for the zoom's end. In the tests the relay appeared on the second
frame of the zoom, about 17 ms in, and the ship grew from tiny over about 150 ms. The trip is then `RT_Landing`. The
`Relay: dive aimed` line gives the start, the end, the relay's place, the time, the reach, where the game's own zoom
would have ended, and the camera's planar pitch.

On the first settled tick, `Land` checks the result. If the relay's place moved more than `LandTolerance` (2 units)
during the zoom, the ship parks again (`Park`) with one cut of the camera, and the trip ends with `re-parked`. The
relay can move when the zoom's end shows planets that change the widest orbit shown. A cursor moved during the zoom is
put back. Then the highlight goes back, the mouse arrow and the flight heading are set again from the parked framing,
and the log reads `Relay: landed, the camera <distance> from the parked framing`. In the tests that distance stayed
under 0.02 units. A Kismet pause during the zoom keeps the trip, and the landing comes after the map resumes.

During the landing, Back already does what it does once the ship has landed, where the edge can come up
(`G_SystemClose`). Esc closes the map. B stays hidden. The game refuses the close while the zoom runs, as it refuses
its own Back then. An Esc in the first settled frame reaches the director before the landing, so `TakeBackClose`
lands first and notes the spot, and the map opens again on the parked spot.

When the zoom cannot be aimed (no fresh zoom half, no cursor, centre, camera object, ship or spot), the log says
`Relay: the zoom into system view is not aimed` and why, and the trip goes to `RT_Parking`. The game's own zoom runs,
then the ship parks once system view settles. `Park` now also puts the camera's eased place (`m_vLastCameraLocation`)
where the camera settles for the parked cursor, as the kept spot does ([Where the map opens](#where-the-map-opens)).
So the view cuts once to the parked framing, instead of easing there for two seconds while its rotation jumps at once.
No way was found to make the aim fail in a running game, so this path was not run. The re-park in `Land` uses the
same `Park`, and it was run, with the relay moved 37 units by a test edit during the zoom.

The spot (`ParkSpot`) starts `ParkDistance` (51.2) across the relay's bearing, on the `ParkSide` side, then steps
`ParkStep` (12.8) at a time toward the star, for up to 12 tries, until it is clear (`ParkClear`): outside the hover
radius, outside the scan range of every planet and of the star, and within the parking's limit. The limit is the
smaller of the map's own cursor reach (1.2 times its widest orbit) and `EdgeShare` (1.5) minus `ParkEdgeMargin`
(0.25), so 1.25 times the widest orbit the map shows: the ship stops at least a quarter of an orbit inside the edge's
circle. When no step is clear, the spot turns round the relay `ParkSwingStep` (15 degrees) at a time from across the
bearing toward the star, up to 180 degrees, `ParkSwingShare` (1.1) times the hover radius from the relay: just outside
the hover area, so the ship stays beside the relay. At `ParkDistance` the turn would put it beside the star instead.
When none of those is clear either, the ship goes on the star side of the relay, within the limit. All the distances
but the limit are times the Mass relay size setting, so a bigger relay parks the ship farther out. The ship faces
`RelayYaw` plus a quarter turn, and nothing is selected (`PutShipAt`).

The game log gets a line that starts with `Relay: parked` when the spot is found, at the start of the zoom. It gives
the distance from the relay (with the hover radius), from the star (with the limit and the circle), from the nearest
planet (with the scan radius), the try that was taken (`try N`, `swung N deg round the relay`, or `nothing clear: on
the star side of the relay`, followed by `NOT CLEAR` when even that spot is not clear), the relay's bearing (and the
table's), and its share of the widest orbit the map shows (with the map's own). Only Widow needs more than the steps
today: from 150% every step lies `ParkDistance` times the size (76.8 at 150%) off the relay's line, farther from the
star than the parking's limit (69.9), so the ship parks 30 degrees round the relay. Checked in game at every size from
50% to 200% on 2026-11-23.

#### The jump

In the normal game, a pick at galaxy level only zooms in, and the travel to another cluster starts at the system pick,
through the galaxy map's Kismet (`BIOA_NOR10_03_DSG`, sequence `GalaxyMap`). Its `SystemTransition` event runs the
travel: pause the map, the undock scene when docked, the relay movie in `TravelScene`, plot int 45
(`Previous_Active_World`) := 13, the arrival events, and the map rebuilt. With `bUndockOnZoomOut` on, the Normandy
leaves a dock when the player zooms out of the dock planet's view ([Leaving a dock](#leaving-a-dock)), so a jump plays
the undock scene only when that did not happen.

The director starts that same travel at the pick of another cluster, in `RT_Galaxy` only, on the first frame of the
game's zoom into it (`FireJump`). While the Normandy is locked down, `FireJump` refuses before it writes anything, and
the game's zoom into the cluster goes on ([Locked down](#locked-down)). Otherwise it sets plot int 13 to the cluster's
relay system and plot int 105 (`Current_Galaxy_Viewing`) to the same cluster and system. As the game does for a system
pick, it then turns `WorldInfo.bPlayersOnly` off and activates the `SystemTransition` event. The map pauses on the next
frame, still at galaxy level, so the cluster does not show before the undock scene or the movie. The pause keeps the
zoom where it was, and the dive starts from there when the travel ends. With the movie off, undocked and with no arrival
event, the travel pauses and resumes the map within one frame, and the director sees only that plot int 45 has changed.

The game blurs its zoom with a Matinee of 1.09 s that the pick starts (the `ZoomTransition` event of
`BIOA_NOR10_03_GM_LAY`): the blur is strongest in the middle, where the cluster replaces the galaxy. Kismet goes on
while the map is paused, so that blur would lie over the start of the undock scene. Once the travel has paused the map,
the director moves the Matinee to its end, which takes the blur off.

The map's rebuild after the travel writes plot int 13 back from the camera's cluster and system when they do not match
it. So the director also sets the camera's cluster (`m_pSelectedCluster`) to the picked one, which the game does itself
only half a second later, and the camera's selected system stays empty. The relay system may have no actor yet (the
game makes a cluster's systems when it builds the cluster), so the director checks only that the map's tables have its
row.

If the map does not pause within `JumpSentTimeout`, or it paused for something else and the travel never ran, the
director puts plot int 13 back, with the camera's copy of it. While the map is still at galaxy level it also puts back
plot int 105 and, during the first half of the zoom, the camera's cluster: past that, the game has written them
itself. The travel is done when plot int 45 changes to the target. The event is not sent when two frames or less are
left of the zoom's first half: the game would build the cluster in that same frame and start its `ClusterTransition`
event, and the two events would run together (read in the game's code, not seen in game). One case is not covered: if
the game loses focus in the single frame between the send and the pause, it stops its Kismet but not the zoom, and both
events run when it has focus again.

The director finds the event as the game does: it walks the game sequence, the sequences in it and the streamed levels'
sequences. For a cluster with no entry in `ClusterHosts`, the jump goes to the cluster's first system in the map's
tables: the lowest system number among the system rows of that cluster. The relay's banner and the dive take the
lowest-numbered system that the map shows and can select (`HostActorAt`). The two are the same system unless the other
mod hides the first one. A cluster with no system row logs a line once and stays as in the normal game.

#### Back and Select: the gate

The map's Scaleform movie sends each press to the game as a short string: `Chr(1)`, a handler's id, then the command.
The galaxy map's handler is 7: Back is 4, Select 3 and Scan 5, and 7, 7, 1 closes the map. The movie reads
`_global.com.UnrealMessages.BackGalaxy` (B, Esc) and `SelectGalaxy` (A, Enter) at each press, and a mouse click at
galaxy level sends `_root.leftClickAction`. The director points these strings where it needs them, in one state,
`EGate`. `SetGate` is the only writer: it writes the map's live panel only, and only on a change. A pause or a close
puts the game's strings back on a panel that is still live (`DropGate`).

| Gate | When | Back | Select |
|---|---|---|---|
| `G_Vanilla` | any other time | the game's | the game's |
| `G_ClusterClose` | cluster view of the Normandy's cluster, settled, its relay system found | to the sink (13): Esc closes the map, B does nothing | to the sink (12) while another system is selected |
| `G_RelayHover` | system view, settled, cursor on the relay | to the sink (13), B does nothing and Esc closes | to the sink (10): the relay press |
| `G_SystemClose` | system view, settled, the edge up ([The system's edge](#the-systems-edge)), when `G_RelayHover` does not hold; also during the landing's zoom where the edge can come up ([The landing](#the-landing)), and during the zoom into a system picked at cluster view (`EG_Landing`) | to the sink (13) for B and Esc as above when available, else the map's own Close | the game's |
| `G_GalaxyReturn` | galaxy level, reached through the relay | to the sink (11): back to the relay | to the sink (11) while the Normandy's cluster is selected |
| `G_Plan` | the Live Travel tab with its plan on or about to open, or the camera on its way back to the ship | to the sink (13): B goes one view up, Esc closes the map | to the sink (15): Set Course or Enter Orbit; Scan goes to the sink too (14), as Zoom In |
| `G_Trip` | a live flight on the open map | to the sink (13): Esc closes the map, B does nothing; without the sink the map's own Close | to the sink (15), which does nothing; Scan goes to the sink too (14), as Arrive Now |

`leftClickAction` gets the same string as Select, or Scan on a planet still to scan, as the movie would have it. In
`G_RelayHover`, unless the Normandy is locked down, the director also turns on the controller's A prompt with string
74220035 (`UpdatePadPrompt`, through `setButtonActive` and `setButtonText`). It was seen on 2026-11-25, in English and
French, with the controller's bar switched on by script. `SetGate` also sets the controller's B prompt ([The
controller's B](#the-controllers-b)).

The camera ticks after the director, and the movie's `setSelectorState` ends with `setButtonActive('A', <a name is
selected>)`, which is false on the relay. After a reopen with the cursor on the relay, that blanked A right after the
director's single write, and A stayed blank until the cursor left the relay. So the director now waits for
`_root.bInitializeGalaxy` before its first write, reads A back after each write (`ReadBackPadA`), and on later ticks
shows A again whenever the game hid it or another word was read back (`KeepPadA`), at most `PadARepairsMax` (5) times
from the first write. While another panel or a box has the focus (a message box, the game's saving box), it writes and
counts nothing. Each repair logs a line that starts with `Pad A:`. Tested on 2026-12-08 and 2026-12-09 in English, in
the in-game tests and in a career game at Pax and Widow: A read Plot Mass Relay Jump from the first read after the
opening. On 2026-12-09, in a French career game, a reopen on the relay logged `Gate: G_Vanilla -> G_RelayHover` and,
36 ms after the opening, `Pad A: the game hid A on the relay, shown again (1 of at most 5)`; all 41 reads from 0.24 s
to 6 s after the map's camera came back had A visible with Saut cosmodésique. No controller was connected
(`bUsingGamepad` false), so the bar was shown by script for about a second for the picture. On 2026-12-18 a real Xbox
controller showed Plot Mass Relay Jump on the relay, by hand. Not run: a reopen on the relay with a real controller.

The sink is `GalaxyMapNormandySink`, a `BioSFHandler` with handler id 90. The director adds it once to each new map
panel, at the end of its handler list, because the camera reads the first handler. The game hands a command to the
last handler in the list whose id matches (read in the game's code). The sink only notes the command, and the director
acts on it at the top of its next tick (`TakeSinkCommand`). The sink's `Update` and `HandleButtonRefresh` are empty,
and its `HandleInputEvent` only takes notes: where a Back came from ([The controller's B](#the-controllers-b)), and for
live travel the press and release of Select, the arrow keys and the extra keys ([The tabs and their
keys](#the-tabs-and-their-keys)). The base class would send every mouse event to the movie a second time.

To send a command as the movie would, the director swaps the movie's `CloseGalaxyMapGui` string for it, calls
`_root.exitGalaxyMap`, which sends that string, and puts the Close back (`SendMovieCommand`). The handler runs inside
the call. When the command is the Close itself, the game closes the map inside the call and lets the panel's movie go,
so `SendMovieCommand` writes nothing back: a write to that panel crashes the game, as a test build did on 2026-11-25. It
sends nothing to a panel the game has marked for removal (`bToBeRemoved`). When the sink is added, a self-test sends it
command 99 this way. Until that command has come back, `G_ClusterClose`, `G_RelayHover` and `G_GalaxyReturn` are not
used, so the map fails open: Back at cluster level goes up to galaxy level as in the game. The tabs do not show either,
so there is no `G_Plan`. `G_SystemClose` does not wait for the self-test: until it passes, Back there is the map's own
Close, for B and Esc alike. If another handler on the panel already has id 90, the sink stays out for that opening. Both
cases log a line that starts with `Sink:`. The self-test passed at every opening in the tests, and the failure was
tested by forcing it (2026-11-12).

Each press first passes `PressAllowed`: the map settled and not paused, no message box, the panel live, the target live
in `m_pDynamicObjects`, and the trip in the state the press expects. A failure does nothing and logs a line that
contains `refused`. The relay press is also refused when something got selected in the frame of the press.

The director's own mouse click and the Enter button call `Press`, which does what Select would do in the current
gate. When a relay press changes the level, the director's tick ends there, as after a press from the sink, so no
frame shows the ship at galaxy level.

One gap is accepted (review of 2026-11-12): after a zoom out of system view into the Normandy's cluster, a Back in the
first settled frame can still be the game's own. It goes up to galaxy level with no trip, and the map then works as in
the normal game.

#### The controller's B

In Instant Travel, B stays hidden in the normal system and cluster views.
The movie sends the same Back for B and for Esc, so
the sink tells them apart by the input that came first. The game calls each handler's `HandleInputEvent` before it hands
the key to the movie, in the same call (read in the game's code). The sink notes `BIOGUI_EVENT_BUTTON_B` as the
controller, and `BUTTON_START`, `KEY_ESCAPE` (Esc sends both) and `MOUSE_BUTTON_LEFT` as another input, in one state,
`EBackSource` (`SetBackSource`). Stick events leave it as it is, since a stick sends one every frame it moves.

In `G_ClusterClose`, `G_RelayHover`, `G_SystemClose` and `G_Plan`, once the sink is proven, Back names sink command 13
(`CloseBack`). The sink notes that Back apart from the other commands (`BackPending`), so a Select of the same frame
does not replace it. It counts as the controller's only when every Back waiting came from B. At the top of its next
tick, before the other sink commands, the director takes it (`TakeBackClose`):

- From B, the director leaves the map open. In `G_Plan` it goes one view up, or does nothing at galaxy level.
- In `G_Plan` while the camera is on its way back to the ship, B and Esc both close the map as soon as it is there.
- Otherwise, from anything else or with no input seen, the director sends the map's own Close through the movie
  (`SendMovieCommand`), so the game closes the map with its own checks (no box up, no zoom running). The map closes
  inside that call. The director then drops a Select of the same frame and stops the map's drawing for that frame
  (`BackClosed`), touches the panel no more, and cleans up at the next tick, as after the movie's own Close. Cleanup
  thus runs one frame later than when the movie closed the map itself. A refused Close lets the tick go on.
- After a change of gate, a Back still waiting does nothing.

These actions log a line starting with `Back`, `Plan:` or `Pad B:`. `TakeBackClose`, a pause, a close and a new panel
clear both tags. A Back that never reaches command 13, such as B in planet view, leaves the input tag as it is, and the
next B, Esc or click writes it again before the movie sends anything.

The B prompt is one state, `EPadB`. `SetPadB` is its only writer, and `SetGate` calls it with what Back does there.
Each change logs a line that starts with `Pad B:`.

| State | When | B on the bar |
|---|---|---|
| `PB_Vanilla` | any other time, and in `G_Plan` with the plan open, at cluster level and in system view | the game's own, 136914, Zoom Out |
| `PB_Plan` | `G_Plan` or a live flight at galaxy level | none; X reads 136915, Exit |
| `PB_Hidden` | Back goes to sink command 13, in `G_Plan` while the plan is not open yet or the camera is on its way back to the ship, and while the map moves between those places (a zoom, the relay's pull-out, dive or landing, the way out past the edge), and at galaxy level during the game's own zoom under a jump or a `DiveMode` 1 dive | none |
| `PB_Cancel` | `G_GalaxyReturn` | 168246, Cancel; X reads 136915, Exit |
| `PB_Exit` | a live flight or `G_SystemClose` without a proven sink | 136915, Exit |

The bar is the movie's `com.XController` in `_root.xControllerMC`. Its `setButtonActive` only dims a button, so the
director hides B's clip itself (`_visible`). It finds the clip as the movie's `getButton` does, through `m_ButtonMap`,
which swaps A and B when the game sets `_global.bSwapXandO` (not tested). No code of the game's writes that `_visible`,
and the game writes B's label only when the movie starts (`InitializeGalaxyMapGui`), so `SetPadB` waits for
`_root.bInitializeGalaxy` and then writes each change once. The game writes X at each change of level, blank at galaxy
level although X closes the map there. In `PB_Cancel` and `PB_Plan` the director shows Exit on X through the movie's
`updateControllerButton` (`SetPadX`), and shows it again each time it finds the game blanked it (`KeepPadB`), at most
`PadXRepairsMax` times. Leaving them, X gets what the game would show at that level. `DropGate` puts the game's bar back
on a live panel: B shown with Zoom Out, X as the game shows it, and A shown if the director hid it after a departure
([Leaving a dock](#leaving-a-dock)). In the Live Travel tab, Y reads the mod's 74220080, Zoom In, with a cluster or a
system under the ring, and A reads Set Course or Enter Orbit. During a flight, Y reads Arrive Now (`UpdatePads`). 168246
is the Cancel of the game's squad selection box, and it reads Cancel in both talk tables of all eight languages.

This was tested in LE1 on 2026-11-25, docked at Noveria, in English and French, with a jump to Newton. The controller's
buttons were sent as input events, its bar was switched on by script (`HandleButtonRefresh`), and Esc was sent to the
game's window as a key. Passed: B did nothing in the three close gates, with its clip hidden; Esc closed the map there,
with the same cleanup as an X close; B and Esc at galaxy level went back to the relay, with Cancel and Exit on the bar
(Annuler and Sortir in French); planet view kept Zoom Out for B and Esc; X closed the map at galaxy, cluster and system
level; the bar after a close and a reopen, and after a jump; and `bSinkProven` forced off at `G_SystemClose`, where B
read Exit and closed the map. Esc and Enter sent back to back on the relay closed the map with no pull-out, but that
both came in one frame is not proven. After a reopen on the relay, A had no label in 2 of 2 tries, until the cursor left
the relay and came back; `KeepPadA` fixes that ([Back and Select: the gate](#back-and-select-the-gate)). With the bar
switched on by script while the map was in mouse mode, the Enter button was drawn over A's label; with a real controller
the button should hide (not tested). The same day the rule was checked by hand with a real Xbox controller, and again
on 2026-12-18, both on builds without live travel. Not run: the close sounds, the mouse in the close gates and the swapped layout.

#### Inside a cluster

A pick of another system of the Normandy's cluster goes through `ClusterPick`. The director sends the game's own
Select through the movie, and the handler puts up the travel prompt. In the same tick, before the box is drawn, the
director hides the box (`HideMessageBox`) and answers Yes (`AnswerPrompt`, which calls `TravelConfirm(TRUE, 0)`).
Frame captures on 2026-11-12 showed no frame of the box. This does not need the sink. `UpdatePrompt` is a backstop for
the movie's own mouse path: a box that comes up at cluster level of the Normandy's cluster, with no trip, gets the same
answer. While the Normandy is locked down, both answer No instead ([Locked down](#locked-down)).

`FindMessageBox` finds the box among the handlers of the game's message box panel. It passes over the game's saving
box (`CurrentGame.m_CurrentSaveMessageBox`) and any panel on its way out (`bToBeRemoved`). In a study on 2026-12-08,
before this check, a save written 12 ms after a pick left the travel box on the screen (1 run in 4), and every autosave
after that did nothing for the rest of the session, a load included. The likely cause: the director found the saving
box first and answered it. With the check, ten rounds of picks made right as a save was written all travelled, and no
box stayed up; `SAVE-08` in the in-game tests checks that the saving box is passed over.

`TravelScene` holds two rows that the director rewires each time the map becomes active (`UpdateTravelLinks`),
outputs 1 and 3 of each:

| Row | Vanilla target | The director's target |
|---|---|---|
| `SeqCond_CompareInt_1`, clusters | `BioSeqAct_BioToggleCinematicMode_1`, the relay movie | `BioSeqAct_BlackScreen_2` while the Mass relay movie setting is off |
| `SeqCond_CompareInt_0`, systems | `BioSeqAct_BioToggleCinematicMode_4`, the flyby movie | `BioSeqAct_BlackScreen_2` while relays are on |

`BlackScreen_2` is the step after the movies. It turns off the black screen an undock leaves on, so neither row ever
goes to the sequence's end, which would leave the screen black for good. For the travel that leaves a dock on Zoom Out,
output 2 of the systems row (the same system) goes to `BlackScreen_2` too (link R2, [Leaving a dock](#leaving-a-dock)).
The director changes an output only when it is a single link, to input 0, of the vanilla op or `BlackScreen_2`. Anything
else is another mod's change of the scene, left alone and logged once. Each op is found by its full path and checked to
be in the scene: `UndockingScene` has a `SeqCond_CompareInt_0` too. When the map closes, both rows get their vanilla
targets back. A pause leaves them, because the scene runs during the travel's pause. Loading the level restores them
too.

#### Locked down

Conditional 791 (`Normandy_Locked_Down`, `!b3214 || (b3214 && b4388 && !b4392)`) is true before the first Citadel story
is over and from the grounding after Virmire to the escape from the Citadel. The game keeps its lockdown off the map
itself (the airlock, the mechanic and, before the first departure, the CIC console: seen below; after Virmire a real
save on the Citadel could not reach the Normandy, 2026-12-18), and its map has no such check. The mod's travel does
not go through the game's checks, so a map reached anyway would carry the ship away.
`TravelLockWhy` asks the conditional each time it is needed (`LockdownConditional`; 0 turns the check off) and keeps no
state. While it holds:

- `RelayPress` refuses the press on the relay, and `ClusterPick` the pick of another system, before anything is sent;
- `FireJump` refuses the jump when the lockdown began after the relay press, at galaxy level: the trip ends, and the
  game's own zoom into the picked cluster goes on, as for a cluster with no jump;
- `UpdatePrompt` answers No to a travel box at cluster level, in any cluster, with no trip running (a box of the movie's
  own mouse path, or one in a cluster the game zoomed into after a refused jump). The game can list its box a frame
  late, so the director looks for it on every tick the game waits on one until it finds it (`ELockBox`: `LB_None`,
  `LB_Searching`, `LB_Answered`; `SetLockBox` is the only writer and logs `Travel box:`). A wait that ends with no box
  found logs `no message box found, left up`, which the in-game tests count as a failure;
- the Enter button and the A prompt on the relay stay hidden;
- `UndockWhy` refuses the departure ([Leaving a dock](#leaving-a-dock)).

Each refusal logs `Travel refused (<what>): conditional 791 (Normandy_Locked_Down) is true` and plays `RefuseSound`
(`GuiError`, the sound the game's map plays for a Select it refuses) through the handler. The map stays where it is. A
vanilla opening (galaxy level) and the game's own Back stay the game's.

Tested on 2026-12-08 and 2026-12-09 in English, with bool 4388 set in memory: the relay in Widow at the Citadel's dock,
picks of Strenuus by Enter and by a scripted click with the game's travel box answered No, and a lockdown started at
galaxy level, in the in-game tests; and in a career game, where a pick of a cluster only zoomed in and the system pick's
box was answered No before any frame drew it. The `GuiError` cue started each time; the game was muted, so nobody heard
it.

On 2026-12-09 every save on the test PC was scanned: none had the second lockdown (4388 on, 4392 off), and the only ones
with 791 true were from before the first departure (3214 false). One of them was loaded, and Shepard was moved to the
CIC by script. The console's own Kismet ran conditional 812, found bool 3214 false, ran transition 3649 and started the
popup conversation `nor00_popup_text_dlg` with a sound. The map never opened. So the game's own check refuses the map in
the first lockdown, and the mod's refusals could not be reached with a real save. After Virmire a real save could not
reach the Normandy either (2026-12-18, above). Not run: the error sound heard, a real mouse click and a real controller.

#### The relay's look

`GalaxyMapNormandyRelay` draws what the director asks for each tick: the relay in system view, the banners at cluster
level, or nothing. The director calls its `Draw` from its HUD draw, which it registers on every tick of the open map,
whatever the input device.

In system view the relay has four parts:

- A flare: a copy of the map's star flare (the `BioSunActor` tagged `SystemLensFlare` in `BIOA_NOR10_03_GM_LAY`),
  spawned with that flare as its template and its owner. A `BioSunActor` spawned from its class never draws. The copy
  gets its own tag, `GalaxyRelayFlare`. Of its six sprite rows, tinted blue, three are off (intensity 0, hidden): the
  halo, the ring and the small hot core, which drew over the model and looked pasted on it. Faint star rays and two
  passes of the long streak are left. When the camera is closer than a row's `FullDistance` (176 for the rays, 128 for
  the streak), that row dims with the square of the distance, so a close camera, as at Knossos, keeps the rings in
  view.
- The body: LE1's relay model (`BodyScale` 0.032, 1.6 times the size of the first builds), lit on the `Unnamed_6`
  channel by the ship's light. Its two rings turn, as on LE2's map. A small anim tree made in script holds one
  `SkelControlSingleBone` per ring bone (`RingBone01`, `RingBone02`), and each tick sets its angle from the world's
  clock (`Rings`: 0.5 turns a second each). The inner ring hangs in the outer one, so the pair tumbles like a
  gyroscope. The rest of the model keeps its pose, and no asset loads for this.
- A steady core in the hub, over the growing rings below: a particle system, `RelayCore`, spawned in an
  `EmitterSpawnable` (`CoreScale` 1.6). It is a copy of the ship's engine trail that the build makes (see [ASSETS.md](ASSETS.md)): a wide faint halo and a
  small bright ball, cyan-white, with the trail's beam turned off. It stands on the hub's centre, which is the model's
  origin, where both ring bones sit, moved toward the camera by `CoreFront` (3) plus `CoreAhead` (1): one unit in front
  of the rings below, on the same point of the screen. Its sprites are additive and depth-tested: the parts of the rings
  nearer the camera than the core pass in front of it and the rest pass behind, so the rings read as dark outlines
  turning through the glow. With the rings held still, shots with the core on and off differ only round the relay. The
  core loads by its path when the relay is made, only while the ship holds `GalaxyMapNormandy_SFX.pcc`, and goes with
  the model. When it does not load, or one of its emitters has no material, one log line says why and the relay draws
  without it. `CoreScale` 0 turns it off and loads nothing.
- Blue rings that grow out of the hub, as LE2's galaxy map draws them in its relay's core: a particle system,
  `RelayGlow_PS`, spawned in its own `EmitterSpawnable` `CoreFront` (3) in front of the hub's centre, one unit behind
  the core. It is Ilos's relay glow (`RingActivation`) trimmed by the build to the rings of LE2's `Mass_Relay_Mini` (see
  [ASSETS.md](ASSETS.md)): rings, five a second, that grow out of the centre in one to two seconds while they fade in
  and out, so the core seems to pulse. They draw with LE2's own material (from LE3's map), whose `Depth` of -1 lets
  them draw over the model behind them, while the parts nearer the camera still cut them. Ilos's second ring flipbook and sparks
  stay on, as Ilos has them. LE2 also draws a soft glow there, sprites that grow and fade over four to five seconds;
  LE1 draws that glow's material white whatever the particles' colour, so the hub read as a white disc, and it is off. Its size is `GlowShare` (LE2's 0.3386) of the
  model's scale. It warms up for five seconds when it is made, so it is full when the relay shows, and it goes with the
  model. Rings that do not load are logged once and the relay draws without them. `GlowShare` 0 turns them off and
  loads nothing.

The core and the rings are both see-through, and the game draws such things one after the other, the farthest first.
At the same spot the order changed by itself, as the rings' bounds move a little with their sprites; while LE2's soft
glow was drawn too, the hub flickered from white to blue (tested in LE1, 2026-11-13). The core stands one unit in front,
so it is always drawn last.

The flare stands `FrontShare` (0.42) of the way from the relay toward the camera, on the same point of the screen: a
solid model at the flare's point would fade it.

The Mass relay size setting (`RelayScale`, 0.5 to 2) multiplies every size of the relay: the model, the flare, the
core, the glow and their distance in front of the hub, and the rows' `FullDistance`. It also multiplies the director's
`HoverRadius`, `ParkDistance` and `ParkStep`, so the cursor finds the relay and the ship parks clear of it at any size.
The director reads it each time the map opens, and the relay is made again then, so a new size shows at the next
opening.

The banners are private copies of the movie's own `PlanetName` banner, made with `_root.attachMovie` at depths 1040000
to 1040003. The system view's banner holds string 74220034, on frame 4 (blue), or on frame 5 (orange) while the cursor
is on the relay. It is placed each frame from `Canvas.Project` and leaves the screen with the relay, as the map's own
planet banners do; it hides only when the relay is behind the camera, and in a frame where a zoom or a pause has
started since the director's tick, as the map's own banners do.

At cluster level the relay system reads as in LE2: its name, Mass Relay, then its notable planet. The map draws a
selected system's name with the planet in a box under it (frame 3), an unselected system's planet alone (frame 4), and
nothing for an unselected system with no planet. So the relay class writes words into the map's own banner clips. A
selected system's box reads Mass Relay, and the class's planet box goes under it. An unselected system's frame-4 clips
read the system's name, with the Mass Relay box and the planet box under them. With no planet, the Mass Relay box goes
under the map's banner, or under the class's own blue banner with the system's name when the map draws none. Each word
written keeps what the map had there, its text and its background frame, and goes back as soon as a frame stops asking
for it: on a view change, a release, a new panel, or a frame with no relay system. A clip that the map has written over
itself is only forgotten (`SyncSwaps`, `RestoreNatives`). Frame captures at about 30 frames a second, so about every
second game frame, showed the right order in every frame they caught (2026-11-12). Every movie call goes to the map's
live panel only.

After `ClipAttachTries` (3) failed attaches in a row on one panel, a banner stays out until the map opens again. An
attach that works starts the count over, since every pause of the map takes the clips out.

The model, the glow and the two flare sprites are in `GalaxyMapNormandy_SFX` ([ASSETS.md](ASSETS.md#the-mass-relay)).
The relay loads them by path the first time it shows, and only while the director holds that package for the ship.
When the map pauses or closes, the director's cleanup releases the relay: its actors are destroyed, its clips leave
the movie and its references go, so the package is freed with the ship's. No class default points at an asset.

#### The system's edge

[using.md](using.md#the-systems-edge) says what the player sees, and [tuning.md](tuning.md#the-systems-edge) has the
values. The edge is part of the relays' travel: there is none with `bClusterJump` off, or in a map that opened at
galaxy level. `bSystemEdge` turns it off alone.

The director keeps the edge in one state, `EEdge`. `SetEdge` is its only writer, and each change logs a line that
starts with `Edge:`.

| State | What happens | What `SetEdge` undoes on the way out |
|---|---|---|
| `EG_Off` | no edge | nothing |
| `EG_Building` | the circle and the arrows are made, within one tick | what was made, unless the edge arms or waits |
| `EG_Armed` | the edge is up: the cursor's reach is written, the banners show and Esc closes the map | the circle, the arrows, their banners and the written reach (`DropEdge`) |
| `EG_Waiting` | as `EG_Armed`, but the ship was already past the circle when the edge was built, so the way out stays shut until the ship or the cursor has been inside | as `EG_Armed` |
| `EG_Leaving` | the ship flew out, until cluster view settles | nothing: the zoom is the map's own |
| `EG_Entering` | a system was picked at cluster view, until its zoom into system view is aimed, or else until its system view settles | its note of the panel the pick was made on |
| `EG_Landing` | the zoom into a system picked at cluster view is aimed at the entry spot; the circle and the arrows are up and the cursor's reach is written; no banners, no way out | as `EG_Armed`, unless it lands to `EG_Armed` or `EG_Waiting` |

A settled system view builds the edge (`BuildEdge`), and so does the aim of a picked system's zoom (below), once the
director holds `GalaxyMapNormandy_SFX` for the ship, because the arrow's mesh is in that package. A zoom, a pause,
another system or the close of the map takes an armed edge down, and the next settled system view builds it again. So
does a change of the widest orbit the map shows: `UpdateEdge` compares it with the one the circle was drawn for
(`EdgeOrbit`) on each settled tick. A trip through the relay wins over the edge: `SetTrip` takes the edge down when a
trip starts, no entry starts while one runs, and the parking's spot beside the relay stays. Apart from the landing
([The landing](#the-landing)), `G_SystemClose` holds only in `EG_Armed`, `EG_Waiting` and `EG_Landing`, so Back is the
game's own again as soon as the edge is down.

`BuildEdge` goes to `EG_Waiting` instead of `EG_Armed` when the ship and the cursor are both past the circle
(`ShipPastCircle`): with the edge turned on while the ship is out there, or when a pause ends there. Without it the ship
would leave at once. `EG_Waiting` does each tick what `EG_Armed` does but the way out, and arms once the ship or the
cursor is inside the circle. A switch between the two keeps the circle and the reach. While it waits, the cursor can go
no farther than the edge's reach, just past the line, and the ship rests there until the player brings the cursor in.
The director does not pull the cursor in itself: the edge would arm as soon as the cursor is inside, and a mouse pointer
or a stick still held outward would then take the ship straight out.

The circle needs no asset. The level has a template actor for the map's orbit lines, tagged `PlanetCircleTemplate`, and
`MakeCircle` finds it by that tag, as the map's own code does. It spawns an actor at the star with the template's mesh,
rotation and depth group. The map scales that ring mesh by a tenth of an orbit's radius, so the circle's scale is a
tenth of `EdgeShare` (1.5, Mass Effect 2's ratio) times the widest orbit the map shows (`EdgeOrbit`). Its line is a new
instance of the template's material, with `Colour` set to `EdgeColour` (green) and `Width` to `EdgeWidthShare` (3) times
the scale, the map's own rule for an orbit's line.

The game's camera keeps the cursor within 1.2 times its `m_fMaxOrbitDistance` of the star, and the map sets that
value to its own widest orbit at each level change. While the edge is up, the director writes `EdgeReach` (1.6) times
the widest orbit the map shows, divided by 1.2, into that value, when the edge arms and again on each settled tick.
The cursor then reaches 1.6 shown orbits, just past the circle, and the mouse's target is held to the same limit. In
most systems that raises the value. In Widow it lowers it, from 117.1 to 74.5, so the cursor stops at 89.5 and can no
longer reach the placeholder's spot, which the map would select with nothing drawn there. The camera's view with the
cursor on the Citadel was the same with either value (checked 2026-11-23). `BuildEdge` notes the map's value
(`EdgeMapOrbit`), and `DropEdge` puts it back if the camera still holds the written one. `TrueOrbit` returns the map's
value while the written one is in the camera, so nothing measures from the written value.

The ship is out when both it and the cursor are farther from the star than the circle, measured flat (`ShipPastCircle`),
with nothing selected and the cursor off the relay (`ShipOutside`). The cursor's test keeps the ship, which trails the
cursor, from leaving as the cursor comes back in off the relay. `LeaveSystem` then sets the gate back to `G_Vanilla` and
sends the game's own Back through the movie (`SendMovieCommand`), so the map zooms out with its own blur and puts the
cursor on the system it left. With `EdgeExitMode` 0, or when that Back starts no zoom, the director cuts to cluster
level instead (`CamStep`). `EG_Leaving` ends when cluster view settles. It also ends after `EdgeLeaveTimeout` (3 s of
open map), or when system view is settled again because no zoom ran.

`MakeArrows` reads the rows of the camera's cluster in the map's system table. Each other system gets an arrow if its
live actor is in `m_pDynamicObjects` (found by its tag and its name's string id, as the relay system is), shown and
selectable. A system the map hides gets none, as in Mass Effect 2. The arrow's bearing is the one the two systems have
at cluster view. It comes from the two actors, which stay where the cluster laid them out while the map shows a
system. If the actor of the system on show is not found, it comes from the `X` and `Y` of the two rows. The arrow
stands on the circle at that bearing with its tip turned outward, at `ArrowScale` (0.35) in every system.

The mesh is Mass Effect 3's galaxy map arrow, `GMN_ExitArrow` in `GalaxyMapNormandy_SFX`
([ASSETS.md](ASSETS.md#the-edges-arrow-gmn_exitarrow)). The director loads it by its path the first time it builds an
edge after the map opens or comes back from a pause, and lets go of it with the ship's mesh when the map pauses or
closes. It adds about 89 KB to that package and nothing to what loads at startup. With no table row or no mesh the
edge still arms, with its circle and no arrow, and the `Edge:` line of the arming says which.

The banners are nine more copies of the movie's `PlanetName` banner, in `GalaxyMapNormandyRelay`: `gmnEdge0` to
`gmnEdge7` at depths 1040004 to 1040011, and `gmnEdgeSub` at 1040012. On each settled tick the director hands
`ShowEdge` the arrows' points, their systems' name ids and the index of the relay system's arrow. Each banner is on
frame 4 (blue) with the system's name, the game's own string, and `Draw` puts its tip on the arrow's point each frame,
as for the relay's banner. `gmnEdgeSub` is the Mass Relay box (string 74220034) under the banner of the relay system's
arrow. With eight clips, a ninth arrow would have no banner. A system whose name string is empty has none either, and
that logs a line.

An entry starts at the pick of a system at cluster view: when the travel prompt is answered (`ClusterPick`,
`UpdatePrompt`), or when the director sees the map's zoom from cluster view down into a system. `BeginEntry` notes the
ship's heading and the system the ship comes from, the camera's `m_nActiveWorld`. `EG_Entering` then waits for the
zoom's second half, at system level, through the pause of the travel, as long as the map's panel stays open.

The camera starts that half in its own tick: it builds the system, sets the zoom's time to 0.5 s and aims the half at
the star, in a frame that draws none of it. The director ticks before the camera, so its next tick is the one moment
to change the half before any of it shows. `UpdateEdge` knows that tick by the zoom: system level, the second half, on
the way down, the time still 0.5 and the map not paused. The camera's first tick of the half lowers the time, so this
holds on one tick only, and an aim that failed is never tried again in the middle of the zoom. A paused map holds the
time at 0.5, so after a scene of the travel (the undock scene, a call) the aim comes on the first tick after the map
resumes. On that tick `AimEntry`:

1. finds the entry spot (`EntrySpot`, below), `EntryShare` (1.25) times the widest orbit the map shows from the star,
   and logs it in the `Edge: entry` line;
2. aims the half at the settled framing for a cursor on that spot, on the line through the ship (`AimZoom`, as in
   [The landing](#the-landing)), so the ship holds its place on the screen while the system grows round it;
3. puts the cursor and the ship on the spot, clears the selection and turns the ship to face into the system
   (`PutEntry`). The ship is hidden for that tick and its level set to system level, so the same tick shows it on the
   cursor at system view's size;
4. builds the circle and the arrows at once (`BuildEdge`), and the state is `EG_Landing`. That writes the cursor's
   reach too, so the camera does not pull the cursor in from the spot when the zoom ends.

The zoom starts `EntrySystemReach` (2) times the end distance out from the ship. Where the star would come within
`EntryStarClear` (0.15) screen widths of the centre in some frame, in any direction, `ClearReach` starts it nearer the
ship, down to `EntryReachMin` (0.25), and logs `Edge: the zoom starts nearer the ship`. The bar is never more than 0.8
of the star's distance from the centre at the zoom's end. Without that cap, in a system whose star rests within 0.15
screen widths of the centre, no shorter zoom would help, and the zoom would keep its full length. In Widow the star
rests 0.17 off, so the bar is 0.13 there. In the tests the reach stayed 2 for Strenuus entered from Pax. It was 0.54
for Pax entered from Strenuus, 0.55 for Strenuus picked again from inside it, and 0.25 in Widow, where the star starts
0.12 screen widths off, under its bar. The `Edge: entry aimed` line gives the start, the end, the ship's place, the
time, the reach, where the game's own half would have ended, and the camera's planar pitch.

So the circle and the arrows show from the zoom's first frame, as Mass Effect 2 draws them, and the arrows' banners
and the way out wait for its end. In the relay system the relay is drawn on the zoom's line from the second frame,
never hovered, and its orbit line comes at the end, as in the dive (`bRelayInDive`).

On the first settled tick, `LandEntry` checks the result. When the widest orbit shown, the system or the circle changed
during the zoom, the edge comes down, the ship goes in again at the new spot with one cut of the camera
(`PlaceEntry`), and the edge is built again, all in that tick. That did not happen in the tests. A cursor moved more
than `LandTolerance` (2 units) is put back. The mouse arrow and the flight heading are set again from the landed
framing, the log reads `Edge: landed, the camera <distance> from the entry framing`, and the state goes to `EG_Armed`,
or `EG_Waiting` when the ship is past the circle. The banners show from the next tick. In the tests the camera ended
less than 0.01 units from the entry framing and did not move afterwards.

During the zoom the gate is already `G_SystemClose`. An Esc in the first settled frame reaches the director before the
landing, so `TakeBackClose` lands the entry first and notes the spot, as for the dive (read in the code). In the test
the Esc came just after the landing, and the map opened again on the entry spot. An Esc during the zoom is refused by
the game, and the zoom goes on.

When the zoom is not aimed (`bEntryAim` off, no cursor, centre or camera object, no orbit, no ship or no spot), the log
says `Edge: the zoom into system view is not aimed` and why, and the game's own zoom runs. On the first settled tick
`PlaceEntry` puts the ship on the spot and the camera's eased place (`m_vLastCameraLocation`) where the camera settles
for it. So the view cuts once to the entry framing (`Edge: the camera cuts <distance> to the entry framing`), instead
of easing there for two seconds while its rotation jumps at once. `BuildEdge` follows in the same tick. This was run
with `bEntryAim` off. When the edge cannot be built at the aim, the spot is pulled in to 0.99 of the map's own cursor
reach on the same bearing, and the zoom is aimed again in that tick, so the camera's clamp at the zoom's end moves
nothing (`Edge: no edge, so the entry comes in`). That path was not run.

The side of the entry is the bearing from the star toward the system the ship came from, taken as the arrows' bearings
are (`EntrySide`). The ship's heading at the pick was not reliable for this: once the ship has flown past the system
it picked, its nose can point anywhere. Only when the ship came from no other system of the cluster, as when the
player goes back into the system they just left, is the side the one opposite that heading (seen on 2026-11-25, with
Strenuus picked again from inside it). The spot is on the cursor's plane through the star, since the map's cursor can
still be off that plane at the aim or on the first settled tick. A spot within `EntryRelayShare` (1.25) times the
relay's hover radius, or within a planet's selection range, turns round the star by `EntryTurnStep` (10 degrees), one
way then the other, for up to 18 tries. The hover radius is a flat disc, but the relay's model reaches about one hover
radius toward the camera, below its hub on the screen, so a spot just outside the disc could put the ship on the
relay's foot.

An entry is dropped when the map goes to galaxy level or planet view, closes, opens again on a new panel, or stays
open for `EntryTimeout` (6 s) without a settled system view. During its zoom (`EG_Landing`), the circle and the arrows
come down with it when the map leaves system level, pauses or closes, a relay trip starts, `bSystemEdge` or the relays
are turned off, no ship is there at the landing, or the zoom has not ended after `EntryTimeout`. If the map stays open,
the zoom still ends on the ship. A system view that comes after that starts with the ship where the map puts the
cursor, and the edge is built as in any system view. A pause during the zoom was tested on 2026-12-18 by
`tests/game/26-pause-zoom.yaml`, in two runs: the Steam overlay's pause, made by calling the game's external-UI event
(`ProxyOnExternalUIChanged(true)`, which sets `WorldInfo.Pauser`, then `false`) for 3 s in each half of this zoom and of
the dive ([The dive](#the-dive)). The camera's place, zoom time and state stood still during the pause, the director's
`TickCount` did not move, and each zoom then landed on its aimed framing with no cut and no travel. Esc during both
zooms did not pause the game or close the map in the middle of the zoom. In the second run, the window's focus was lost
in the first half of each zoom and given back in the second half (the window minimized and restored by a helper outside
the runner), and the map never paused. No real Steam overlay was opened.

The edge fails open. If the camera has no centre object or no orbit, if no actor with a mesh has the template's tag,
or if the spawn fails, the state goes back to `EG_Off` with a log line that contains `fail open`, and the director
does not try again until the map has left system view. Back then stays the game's own and goes up to cluster view, so
the player is never shut in a system. These failures were not forced in a test.

The edge was tested in LE1 on 2026-11-13, in Pax and Strenuus, and in Widow on 2026-11-23 with the widest orbit the
map shows, `EG_Waiting` and the parking's limit. The aimed entry was tested on 2026-11-25 in Pax, Strenuus and Widow,
from Noveria's dock and in space. [using.md](using.md#what-was-tested) lists what was run and what was not.

### Where the map opens

The game opens the map where plot int 13 (`Active_World`) puts the Normandy. Docked, int 13 names the planet (Noveria
is 80101), and the map opens in planet view. It still names the planet after a landing: back from Luna it is 30110, and
the map opens in Luna's view. Otherwise int 13 names the system, and the map opens in system view, with the cursor on
the planet nearest the star that the map shows. A pick of a planet does not change int 13, and the game keeps nothing
of it once the map closes (read in the game's code). Mass Effect 2 opens its map where the ship was left, and the mod
does the same.

`NoteKeptSpot` keeps four things on each settled tick at cluster or system level: the level, the ship's offset from
the level's centre object (the cluster's or the system's sphere), the ship's facing, and int 13. A settled tick has no
zoom, no pause, no message box and no relay trip, the edge is not being built, left or entered, no entry is waiting
to land (`EG_Landing`), and the ship is shown. At cluster level only the Normandy's own cluster counts, and in system
view only its own system. Galaxy level keeps what was noted last, because the ship has not moved.

Docked at a dock in `Docks` with `bUndockOnZoomOut` on, the map keeps no spot, so a docked opening stays in the dock
planet's view, where Zoom Out leaves the dock ([Leaving a dock](#leaving-a-dock)). `NoteKeptSpot` notes nothing while
int 13 names such a dock (the map reaches a docked system view only after a refused undock), and `ArmKeptSpot` drops a
spot noted before, by an older build or with the value off, with the line `Spot: KS_Noted -> KS_None (docked at
Active_World 10101: Zoom Out leaves from the planet view)`.

The controller's X also closes the map in planet view, and nothing can be noted there: there is no cursor or ship, the
camera's centre object is another sphere, and the close destroys the map's planets before the director's next tick. So
the spot is noted on the way in. For the first half of the zoom into the planet's view (about 0.5 s) the map is still at
system level, and `NoteKeptSpot` keeps the cursor's offset, as the ship may still be on its way to it. The map then
opens in system view with the ship beside the planet, and the game selects that planet again, as it did from the same
place. The planet's centre would not do: from Luna's centre the game selects Earth, which is 9 units away, and the
planet's sphere hides the ship. Mass Effect 2 opens in the planet's own view, one step further in.

When the map opens again with the same int 13, the spot waits for the map's first settled tick: the first tick after
the map clears its pause flag (`m_bPaused`), which the movie's first frame does. The ship stays hidden until then.
In the test, that showed one frame of planet view before the cut in a docked opening, and one or two frames of the
game's own view before the jump to the spot in a system-view opening. Neither pans: the view jumps. On that tick,
before the relay, the edge and the gate, `UpdateKeptSpot` does three things:

1. When the map opened in planet view, it leaves it (`LeavePlanetView`). That is a cut to system view in two zoom steps
   (`CamStep`, as the relay's pull-out does it). `DropPlanetPanel` closes the movie's planet panel as Back closes it
   (`closePlanetPanel`), then removes it at once (`hidePlanetPanel`), so it never sends its end event (`ClosePlanet`),
   which would start a zoom up. It also calls `doneOpenPlanetPanel`, which turns the movie's keys on again in case the
   panel turned them off, and it hides the PC Back button (`backAnim`, Zoom Out) at once, as the movie itself does at
   every level but planet. The handler's `m_bInPlanetPanel` and `m_bClosingPlanet` go back to false. Then the
   director watches for the game's late planet panel (below).
2. When the spot is at cluster level, it cuts up to cluster view the same way (`CutToCluster`), with the Normandy's
   cluster and system selected, as the map's own Back leaves it.
3. It puts the cursor and the ship on the spot (`PlaceKept`): on the cursor's plane through the centre, with nothing
   selected, and the ship facing as it did. It sets the camera's eased position (`m_vLastCameraLocation`) to where the
   camera settles for that cursor, so the view does not pan there. It also tells the ship code that this level is its
   own (`LastState`), so the check after a zoom in from galaxy level (`CheckZoomEnd`) does not move the cursor to the
   Normandy's system when the last opening closed at galaxy level.

The rest of the tick then works on the new level: the relay and its banner, the edge, the gate and the "you are here"
marker. The edge is built in that tick, and it is `EG_Waiting` when the spot is past the circle. The gate is worked out
for the new level in the same tick ([Back and Select: the gate](#back-and-select-the-gate)): with the relays on
(`bClusterJump`), Esc closes the map in system view while the edge is up, and, once the sink has passed its self-test,
at the Normandy's cluster when its relay system is found and in system view with the cursor on the relay. In every other
case Back goes up a level, as in the game. After the edge, `ClampKept` pulls the spot in to the cursor's reach (1.2
times `m_fMaxOrbitDistance`) if it is past it. That happens when the reach changed since the close: the edge was up then
and is not now, or, in Widow, where the edge's reach is smaller than the map's own, the other way round. There is no
zoom and no blur, but each level a cut crosses plays the map's zoom sound once (read in the game's code; nobody has
listened for it yet).

The game's opening in planet view (after a landing, or docked with `bUndockOnZoomOut` off) also asks the movie to show
the planet's panel. `ActivateGalaxyMap` calls the camera's "show planet panel" (0xc50180), which puts a
`displayPlanetPanel` call in a list of the panel's calls to make later. In the test the movie made it about 0.1 s after
the cut, after the director had removed the panel. The panel slid in over the restored view and stayed, with its Travel
and Zoom Out buttons, 7 times in 7. So from the cut on, the director watches the movie (`WatchLatePanel`). On each tick,
before the relay trip and the restore, it reads the movie's level, `_root.guiLevel`. Only planet view sets it to
`planet`: the camera shows the panel only at the end of a zoom into a planet. When the map is at galaxy, cluster or
system level and the movie's level is `planet`, the director removes the panel as the cut did (`DropPlanetPanel`), once,
and logs a line that starts with `Spot:` and gives the seconds since the cut. If the panel came before the cut, the cut
has removed it, and the watch waits until the map closes. The watch also ends when the map closes, when the player zooms
into a planet (that panel is the right one), and at a new opening. A Kismet pause keeps the same movie, so the watch
goes on after the Resume. While a message box is open, the director waits, because the removal turns the movie's keys
back on. The watch is one value, `LatePanelWatch`: the panel it watches, or none. `SetLatePanelWatch` is its only
writer. This passed in LE1 on 2026-11-25: in 10 docked openings at Noveria and the Citadel, the movie made its call 2 to
5 ticks after the cut (0.04 to 0.09 s), the director removed the panel each time, and no frame showed its text, picture
or Travel button. One frame showed the panel's edge, and the Zoom Out button faded out over up to 0.2 s. Since then
`DropPlanetPanel` hides that button at once (`_root.backAnim._visible`). A third test the same day, three docked
openings at Noveria with frame captures, showed neither the button nor the panel's edge, and a planet view picked
afterwards still had its Zoom Out button. Those tests were docked. On 2026-12-05, after a landing on Luna, the director
removed the late panel 0.02 s after the cut.

The director keeps the spot in one state, `EKeptSpot`. `SetKeptSpot` is its only writer, and each change logs a line
that starts with `Spot:`.

| State | What happens | What `SetKeptSpot` undoes |
|---|---|---|
| `KS_None` | No spot. The map opens where the game puts it | The spot's values are cleared |
| `KS_Noted` | A spot is kept, and noted again on each settled tick and on the way into a planet's own view | Nothing |
| `KS_Waiting` | The map opened again with the same int 13. The ship stays hidden until the first settled tick. A Kismet pause keeps this state until the Resume; a close goes back to `KS_Noted` | Nothing: the next tick that reaches the ship shows it on the cursor |
| `KS_Placed` | The tick of the restore, from the placement to the reach check | Nothing |

The spot is dropped in these cases:

- int 13 changes: a move to another system of the cluster, a jump, a landing, or a plot change;
- the map opens with another int 13, or at galaxy level (`bVanillaOpening`);
- the director is destroyed.

#### The spot in the save

The director lives in the Normandy's level, so a load, a landing or a dock makes a new one, which knows nothing. So the
spot also goes into the plot table, which every save holds, in five plot ints of the mod's own, 752 to 756:

| Int | Holds |
|---|---|
| 752 | the level: 0 none, 2 cluster view, 3 system view; any other value reads as none |
| 753 | int 13 when the spot was noted |
| 754, 755 | the ship's offset from the level's centre object, in tenths of a map unit, signed |
| 756 | the ship's yaw without the map's `YawOffset`, `(KeptYaw - YawOffset) & 65535` |

`StoreKeptSpot` is their only writer. It runs on the first closed tick after the map closes or pauses (the game saves
only with the map closed), when `DropStaleSpot` sees int 13 change, and before each of the mod's autosaves
([Autosaves](#autosaves)). It writes only what changed, 752 last on a set and first on a clear, never while int 13 reads
0 (a load clears the plot table first), never on every frame (each plot write runs the plot's listeners) and never from
`Destroyed`, and logs `Spot: in the save (...)` or `Spot: none in the save (...)`.

A new director reads the save once (`TakeSavedState`, below): it waits for int 13, for the pawn, and up to 10 s for the
end of cinematic mode. Then `TakeStoredSpot` takes the spot as `KS_Noted` when 752 is 2 or 3, 753 equals int 13 and
`bRememberSpot` is on, with the line `Spot: KS_None -> KS_Noted (from the save: ...)`. Otherwise the ship has travelled
since, the line says `the save's spot ... is not kept: int 13 is <n>`, and the block is cleared. From there the spot is
the session's kept spot, and the next opening puts it back as above. A save from v1.5.1 or before holds 0 in 752.

A second landing on the planet int 13 already names keeps the spot from the first, so the map opens beside that planet
in system view. That gap is accepted.

On 2026-12-08, 752 to 759 were free in the game's data, in the installed mods and in the known lists of mod plot ids.
The kept spot uses 752 to 756. [Live travel](#moving-planets-and-saved-visits) uses 757 to 779.
The kept spot was tested on 2026-12-08 and 2026-12-09
in the in-game tests, by making the director read the save's values again (`bSaveRead` false) in system view and in
cluster view, and with 753 set to another system; and in a career game, where the close and arrival autosaves wrote 752
to 756.

Real loads were tested on 2026-12-09, in a career game in English, in the running game and after a fresh start of the
game. The saves were the mod's own: close saves at level 2 and level 3 (Esc in Widow, Esc from Better Normandy
Cockpit's seat, and the controller's X in a planet view at Strenuus, which stored the system-view spot the ship came
from: 752 = 3, 753 = 80200), open saves and arrival saves. Each load logged `Spot: KS_None -> KS_Noted (from the save:
...)`, and the next opening put the ship on the stored offset and yaw exactly, such as (21.2, -184.3) and yaw 1199
after a fresh start. A dock at Noveria cleared the block at once (`Spot: KS_Noted -> KS_None (Active_World 80100 ->
80101: the Normandy travelled)`, then `Spot: none in the save (int 13 changed)`): the game's own autosave on arrival
held 0 in 752 to 756, and after the undock the map opened beside Noveria, not at the old Pax spot, though int 13 was
80100 again. A save of the same career made before this build, in the system of the spot then in memory, and a save
of another career both gave `KS_None` and the game's opening, and the other career's open and close saves held 0 in
752 to 756.

During a load in the running game, the director being torn down logs `Spot: KS_Noted -> KS_None (Active_World <n> ->
0: the Normandy travelled)`, and once logged `Autosave: AS_None -> AS_Arrival (Active_World 80200 -> 0)`. It wrote no
save, and the new director read the save right; only the log misleads.

The restore fails open. In any of these cases the state goes back to `KS_Noted` with a log line that contains `fail
open`:

- the map does not settle within `SpotTimeout` (2 s);
- a relay trip or the edge is already running;
- a message box is open;
- the map is at a level other than system view or planet view when it settles;
- a cut does not end.

The map then stays where it is, and the ship shows on the map's own cursor. The next settled tick notes that spot
instead.

With `bUndockOnZoomOut` on, a docked map cannot reach cluster view without leaving the dock. With it off, or after a
refused undock, it can, and the camera's `Active_World` still holds the planet. The game's code reads that a pick of
the Normandy's own system there sends `SystemTransition` with int 13 unchanged: `UndockingScene` finds the same system
and ends, so no departure plays and the Normandy stays docked. This was not tested.

This was tested in LE1 on 2026-11-25, docked at the Citadel and at Noveria, and in space in Pax and Strenuus. Passed:
the spot in system view and in cluster view, from a dock and in space, with the same place and facing and no pan (the
camera's place was the same on every tick of a trace); the drop after a move to another system and after a jump; a
close at galaxy level after the relay's pull-out, which brought back the spot from before it (closed with the movie's
own close, the pad's X: Esc there goes back to the relay); a close with the cursor on the relay and one with a planet
selected; `bRememberSpot` off, and `SpotTimeout` at 0, which failed open; and a spot past the circle, `EG_Waiting` and
the pull-in to the cursor's reach, with the spot set by hand. That last case cannot be reached by flying in Widow: past
the circle the ship leaves the system at once. One check failed: the late planet panel above. Its fix passed a second
test the same day. Not run: the zoom sounds, which need someone to listen, the controller, a Kismet pause before the
first settled tick, `bSpotFromPlanetView` off, the other ways to fail open, and a pick of the Normandy's own system
after a cluster spot was put back at a dock. [using.md](using.md#what-was-tested) lists what was tested.

Until 2026-12-02 a close in the view of a picked planet dropped the spot, as the test of 2026-11-25 seemed to show that
the game then opens with the cursor on that planet. It had picked Yunthorl, the planet nearest its star, where the game
always puts the cursor. The spot noted on the way in was tested in LE1 on 2026-12-02, in Sol, with int 13 at 30110 (Luna)
and at 30100, at about 21 frames a second, with the controller's X sent by script. Passed: Jupiter, Saturn, Luna and
Deimos, each selected again from the same place; a pick with the ship 75 units behind the cursor; a pick at the edge of
the selection's range; two more openings with no move; a way back up to system view and a close there; and Luna's own
view after a close with nothing picked. Not run: a real controller, and a planet whose view starts a story event.

### Leaving a dock

[using.md](using.md#leave-a-dock) says what the player sees. In the normal game the Normandy leaves a dock only through
a travel. The map's `SystemTransition` event runs `UndockingScene`, which plays the dock's departure when plot int 45
(`Previous_Active_World`) names the dock (conditionals 1187 for the Citadel, 1189 for Noveria, 1188 for Feros) and the
travel goes to another system: int 13 / 100 differs from int 45 / 100. The zoom out of a planet's view, from level 4 to
3, fires no Kismet event and writes no plot int (read in the game's code). So the director watches the camera, and on
the player's zoom out of a dock planet's view it starts that same travel itself, to the dock's own system, with three
links of the scene changed for that one travel.

`Docks` lists the three docks `UndockingScene` knows: the Citadel 10101 (persistent map `BIOA_STA00`, departure level
`BIOA_STA30_02_CIN`), Noveria 80101 (`BIOA_ICE00`, `BIOA_ICE20_01leave_DSG`) and Feros 110101 (`BIOA_WAR00`,
`BIOA_WAR20_01_CIN`). Everywhere else Zoom Out stays the game's.

#### The trigger and the checks

A docked opening shows the dock planet's view. On a settled tick there (level 4, no zoom, no pause) with int 13, int 45,
int 105 (`Current_Galaxy_Viewing`) and the camera's `m_nActiveWorld` all naming a dock of `Docks`, the director runs its
checks. When they pass, the undock state goes to `UD_Watching`. While they refuse, they run again at most every
`UndockRetryInterval`. A reason that cannot change while the map is open (the map, its levels, its Kismet) is not
checked again before the next opening.

Esc, B and the PC Zoom Out button all send the movie's Back. In planet view the movie slides the planet panel out
(`closePlanetPanel`, about 0.4 s), then sends `ClosePlanet`, which starts the game's zoom out. On the zoom's first tick
(level 4, `m_fZoomTime` not 0, the first half, upward) the director fires (`FireUndock`). It reads no input, so the
three presses work the same. When no tick saw the zoom's first half, as after a frame longer than that half, it fires
on the first settled tick of system view while still `UD_Watching` (the catch-up). The game refuses its Close while a
zoom runs (read in the game's code), so the controller's X cannot close the map between the main fire and the travel's
pause. After a catch-up fire there is no zoom: X closed the map in that window of one or two frames, and in the first
frames of the map's pause for the departure ([What was tested](#what-was-tested)). So that fire also writes the camera
([The fire and the links](#the-fire-and-the-links)).

The checks (`UndockWhy`), in this order:

- int 13 is a dock of `Docks`;
- no relay trip, no system edge, no kept spot being put back, no message box, and a player pawn;
- conditional 1042 (`Normandy_is_docked`, which the airlock reads) is true;
- conditional 791 (`Normandy_Locked_Down`) is false (`TravelLockWhy`, [Locked down](#locked-down)). The game leaves a
  dock only by a travel pick, which its lockdown blocks, so a Zoom Out does not get past it either;
- the dock's own conditional (1187, 1189 or 1188) is true, or `UndockingScene` would play no scene;
- the persistent map is the dock's, and the departure level is in its streaming levels;
- the `SystemTransition` event is found, leads only to `SeqAct_Gate_5`, and is enabled, and that gate is open;
- the five marker ops below are found;
- R1 and R2 are the game's, and `UndockingScene`'s compare sends its outputs 1 and 3 (the systems differ) to the
  departure, as the game does. Anything else is another mod's change, left alone.

On a refusal the director writes nothing, and the game's zoom out goes on: the Normandy stays docked in the dock's
system view. At the zoom it logs `Undock: not made at Active_World <dock>: <reason>; the game zooms out and the
Normandy stays docked`, once per opening and reason.

#### The fire and the links

`FireUndock` sets links R1 and R2, and R3 when it is the game's. It writes int 13 and int 105 to the dock's system
(10100 Widow, 80100 Pax, 110100 Theseus), turns `WorldInfo.bPlayersOnly` off and activates `SystemTransition`, as
`FireJump` does. Int 45 still names the dock, so `UndockingScene`'s conditional is true, and its compare finds the same
system. The travel's Resume rebuilds the map from int 13, which sets the camera's `m_nExitMap` to -1 and its
`m_nActiveWorld` to the system, so the map's Close no longer writes the dock back into int 13 (read in the game's code).
A fire with no zoom running (the catch-up) also writes the system into the camera's `m_nActiveWorld` at once, the value
the Resume would give it: the game accepts Close before the Resume then, and Close writes that value into int 13.
Without this write, such a close left the Normandy docked after its departure ([What was tested](#what-was-tested)).
With a zoom running, the game refuses Close, and the director leaves the camera alone. After the travel, ints 13 and 45
both hold the system, and conditional 1042 is false.

The links, read in LE1CP's `BIOA_NOR10_03_DSG`, sequence `GalaxyMap`:

| Link | Output | The game's target | The director's target | Why |
|---|---|---|---|---|
| R1 | `UndockingScene.SeqCond_CompareInt_0` output 2 (same system) | `SeqAct_FinishSequence_0` | `BioSeqAct_SetStreamingState_4` | the departure starts |
| R2 | `TravelScene.SeqCond_CompareInt_0` output 2 (same system) | `SeqAct_FinishSequence_0` | `BioSeqAct_BlackScreen_2` | the departure's black goes off; without R2 the screen would stay black |
| R3 | `GalaxyMap.SeqAct_SetInt_0` output 0 (after int 45 := int 13) | `TransitionEvents` input 1 (System) | `BioSeqAct_BioToggleCinematicMode_7` input 1 (Disable) | the dock's own system plays no arrival messages; they stay pending for the next arrival |

The game's and the director's targets take the same input on each link. `UndockLink` is the only writer of the three.
It changes an output only when that output has one link, to the game's target or the director's, at that input. Any
other link is another mod's: it is left alone with the line `Undock: link R<n> left alone: another mod changed it`.
R3 is optional: without it the chain runs `TransitionEvents` as the game does. The links are their own record, so the
director keeps no copy of them. `UpdateTravelLinks` changes only outputs 1 and 3 of `TravelScene`'s compares, so R2
does not clash with it, and R3 adds a link into `BioToggleCinematicMode_7` without changing the links that
`TransitionEvents` sends there.

The director follows the travel by the `ActivateCount` of five ops, read at the fire:
`GalaxyMap.BioSeqAct_PauseGalaxyMap_0` (the map paused), `UndockingScene.BioSeqAct_SetStreamingState_4` (the departure
started), `TravelScene.BioSeqAct_BlackScreen_2` (the departure's black is off), `GalaxyMap.SeqAct_SetInt_0` (int 45 :=
int 13) and the map's Resume.

#### States and log lines

The undock is one state, `EUndock`. `SetUndock` is its only writer, and each change logs a line that starts with
`Undock:`.

| State | What happens | What `SetUndock` undoes |
|---|---|---|
| `UD_None` | Nothing to do | Coming from `UD_Sent` or `UD_Away`, it ends the travel (`EndUndock`, below) and clears the fire's values |
| `UD_Watching` | Docked, the dock planet's view has settled in this opening, and every check passed. The zoom out fires | Nothing |
| `UD_Sent` | The links are set, ints 13 and 105 hold the system, and `SystemTransition` was sent. The director waits for the map's pause, at most `UndockSentTimeout` (2 s) of active map, and leaves the rest of its tick alone | Nothing |
| `UD_Away` | The travel paused the map and plays the departure. The director waits for its Resume, with no deadline while the map is paused. On every entry it moves the zoom's blur Matinee to its end, as for the jump | Nothing |

The main path logs, at the Citadel:

```
Undock: UD_None -> UD_Watching (docked at Active_World 10101 in the dock planet's view: Zoom Out leaves the dock)
Undock: link R1 UndockingScene.SeqCond_CompareInt_0 output 2: SeqAct_FinishSequence_0 -> BioSeqAct_SetStreamingState_4 (...)
Undock: UD_Watching -> UD_Sent (the player's zoom out of the dock planet's view: Active_World 10101 -> 10100, level 4, zoom 0.5000 left, ...)
Undock: UD_Sent -> UD_Away (the map paused for the departure)
Undock: UD_Away -> UD_None (undocked: Active_World 10100, Previous_Active_World 10100, 17.0965 s after the fire)
```

R2 and R3 log the same kind of line as R1 at the fire, and all three again when they go back.

`EndUndock` runs on the way to `UD_None` from `UD_Sent` or `UD_Away`. Before the departure has started, it puts back
ints 13 and 105 where they still hold the director's write, and the camera's copy of int 13 if a Resume copied it
(`RevertUndock`, with a line `the departure did not start`). Once the departure has started, the plot stays: the
Normandy has left. R1 always goes back. R2 stays until `BlackScreen_2` has run, and R3 until `SeqAct_SetInt_0` has run,
each with a line, because the chain still on its way needs them. At each new opening, `RepairUndockLinks` puts back any
link of the director's. It keeps R2 and R3 only while the departure op has run more often than `BlackScreen_2`, which
means a departure is under way. A director made during a departure (its level loaded again) meets that chain at its
first opening.

#### Every way out

- The travel's Resume, with int 45 at the system: `undocked`, the normal end.
- `SystemTransition` does not start, or the map does not pause within `UndockSentTimeout` of active map: `UD_None`,
  the plot goes back, and the game's zoom ends in the dock's system view with the ship docked.
- The map closes before the pause: the plot goes back. After a fire on the zoom, the map's Close writes the dock back
  into int 13 as well. After a catch-up fire it writes the system, and the director's next tick puts the dock back. If
  the close's airlock check ran before that tick, the airlock would stay shut until the next close or level load. This
  close was never seen: in the tests, X before the fire closed the map with no departure, and X after it came once the
  map had paused.
- The map closes during the departure: the director leaves the plot as it is, and R2 and R3 stay until their ops run.
  The line is `the departure started as the map closed` or `the map closed during the departure`. This can only follow
  a catch-up fire, since the game refuses its Close during a zoom. In the tests the departure played on the closed map
  and the Normandy ended undocked: ints 13 and 45 at the system, and `DisableDoor` on the airlock at the close
  ([What was tested](#what-was-tested)).
- An active map before the Resume (never seen): the director waits up to `UndockSentTimeout` of such ticks, logs
  `the map is active before the departure's Resume`, then ends.
- A pause screen during the departure: the departure waits, and so does the director, with no deadline while the map
  is paused. One line comes after `UndockAwayLogTime` (60 s), `still away`, and nothing is undone.
- A new opening, or the director destroyed (a save load, leaving the ship): `UD_None`, and the links are repaired as
  above.
- `bUndockOnZoomOut` turned off live: `UD_Watching` ends on the next tick. A travel already sent runs to its end.

While a travel runs (`UD_Sent`, `UD_Away`) the kept spot is not put back. The gate stays `G_Vanilla` at level 4, so
Back is the game's and B keeps Zoom Out. The edge, the relay, the dive and the jump do not change. The jump's own docked
case still runs when the ship is docked at a relay pick, which needs `bUndockOnZoomOut` off or a refusal. After the
undock the airlock locks when the map closes (the game's `re_CheckAirlock` takes `DisableDoor`), and a Land on the dock
planet docks again the game's way: a load of the hub map, the docking scene and the game's autosave.

#### The return

The Resume rebuilds the map at level 4 with the zoom out still frozen in its first half, and the game finishes it:
the dock planet's view for about half a second, then the dock's system view, with the cursor and the ship on the dock
planet. On the return the game stalls for 0.24 to 0.32 s; the hub map's Kismet loads the Normandy's deck levels again
around then. The stall falls on the black or on the planet view.

During that zoom the game's camera labels the controller's A "Land", as on the zoom out of any planet the ship can land
on. The game refuses A while a zoom runs, and the movie took the planet panel and its PC Land button away before the
fire, so the bar would offer a Land that does nothing. From the return tick until the zoom leaves the planet's view,
the director hides A's clip (`_visible`, which no code of the game's writes, as for B), then shows the game's A again.
`SetPadAPanel` is the only writer, and each change logs a line that starts with `Pad A:`. A pause, a close or a new
panel shows A again.

#### What was tested

This was tested in LE1 on 2026-12-04 and 2026-12-05, with the log, a trace of each tick, and frame captures at about
47 frames a second. The controller's buttons were sent to the game as input events, its bar was switched on by script,
and the PC Zoom Out button was pressed by calling the movie's `backOnPress`. Passed:

- Esc at the Citadel and at Noveria, and at Feros, docked by a Land in the same game. The fire came on the zoom's first
  tick, about 0.4 s after the press, and the black 0.09 to 0.13 s after the fire, with no frame of system view before
  it. The map came back 16.5 to 17.6 s after the fire and settled in the dock's system view within about a second,
  with no panel and no Land button. Ints 13 and 45 held the system and int 105 the dock planet, each marker op ran
  once, and the three links were back to the game's. The last build passed this again at the Citadel.
- A relay jump after the undock: the relay movie only, about 9 s from the pick, with no second departure.
- The PC Zoom Out button and the controller's B. The first build showed "Land (A)" on the bar for about 0.45 s after
  B's return. Since then the director hides A, and a second test showed no Land in any frame, after Esc, B and the
  button. The game's own zoom out of a planet the ship can land on still shows Land, as in the normal game.
- No fire: a docked opening left alone; X in the planet view (the map closed, `EnableDoor`, still docked); Esc then X
  0.1 s later (the map closed before the zoom, still docked); Enter, A, E and Y; Zoom Out in the Citadel's orbit after
  an undock (the plain zoom); `bUndockOnZoomOut` off.
- The kept spot: no cut in a docked opening; a spot set by hand, dropped at a docked opening; the kept spot after an
  undock.
- Each refusal, forced in a running game: the event disabled; outputs 1 and 2 of `UndockingScene`'s compare pointed
  elsewhere; another map name in `Docks`; int 45 changed; the lockdown; and R3 changed by hand, where the undock ran
  without it and `TransitionEvents` ran once.
- A travel that never starts (`Gate_5`'s output disabled): `UD_Sent -> UD_None` after 2 s, the plot put back, still
  docked.
- Esc during the departure, with Pause Anytime installed: its pause screen held the departure for 41 s, and the undock
  ended after the resume.
- The departure with the game window in the background, about ten times.
- Thirty presses of Esc, about 0.1 s apart, through the slide, the zoom and the black: one fire, one departure,
  undocked 18.5 s after the fire. With Pause Anytime installed, the presses during the black paused and resumed the
  game, and the undock ended as usual.
- The controller's X every 0.3 s after Esc. From 0.1 s after Esc, the first X came in the slide and closed the map
  before the zoom, still docked. From 0.5 s after Esc, every X during the frozen zoom and the departure was refused, the
  undock ended 17.1 s after the fire, and the first X in the settled system view closed the map.
- The Mass relay movie setting off: undocked 17.1 s after the fire, the black gone, Widow's system view. A relay jump
  afterwards played no movie.
- The catch-up, forced by calling `LeavePlanetView` in the docked view: undocked, with one frame without the star flare
  and a stall of about 0.25 s. A fire with the zoom's second half running at level 3: undocked.
- A departure on a closed map, made by hand with `bUndockOnZoomOut` off: the three links set, X closed the docked map,
  then the travel was sent with ints 13 and 105 at Widow. The departure played and the game gave control back: cinematic
  mode was off, and Esc opened the Mission Computer. No airlock check ran after it, so the plot ended undocked with the
  airlock still enabled. The director never left that state in the tests.
- Esc on the first settled frame of system view: the map closed, and Shepard stood in the CIC with the crew there.
- A Land on the Citadel after an undock docked the ship again, and a new Zoom Out left again.
- A save made after an undock and loaded at a new start: the Citadel's map, the airlock locked, ints 13 and 45 at Widow,
  the map in Widow's system view, and Land offered on the Citadel.
- French and Russian: the bar's words were the game's. The mod has no new string.
- The landing opening at Luna, the kept spot in space, the relay jump in space and B at galaxy level, as before.

At Feros, `UndockingScene`'s `ForegroundStreamingDone` event fired twice, so its remote event to the departure ran
twice. One departure played. Those are the game's nodes, and the normal game was not compared.

Seen once: the game crashed about 6 s after a Land on the Citadel had docked the ship again (the second load of the
Citadel's map in that session), 3 minutes after the undock had ended. No line of the mod's came before it, and the
cause is not known.

X after a catch-up fire, found and fixed on 2026-12-05. The catch-up was forced as above, and X sent at once or up to
25 ms later, ten times. Nine times the map closed after the fire, the departure played to its end on the closed map,
and the Normandy stayed docked: ints 13 and 45 at the Citadel, `EnableDoor` on the airlock, and the line
`Active_World kept at 10101`. The map's Close had written the camera's `m_nActiveWorld`, still the dock, into int 13.
With the fire's camera write, twelve tries, each on a fresh boot (eleven at the Citadel, one at Noveria), all ended
undocked:

- X sent with the fire closed the map three times at the Citadel and once at Noveria. The departure played on the
  closed map, ints 13 and 45 held the system (`Active_World kept at 10100`, 80100 at Noveria), the airlock ran
  `DisableDoor` at the close, control was back in the CIC, and the map opened again in the system view.
- X 3 to 25 ms after the fire, and 1, 5 and 12 s into the departure, was refused while the map was paused. The map came
  back 17.1 s after the fire, undocked.
- With `Gate_5`'s output disabled, a catch-up fire that never paused the map put ints 13 and 105 and the camera back to
  the dock after `UndockSentTimeout`. X then closed the map with the ship docked (`EnableDoor`).

After a departure on a closed map, R2 and R3 stay changed until the next opening puts them back, and int 105 holds the
system rather than the dock planet. The map opens in the system view either way. On the main path the game refuses X
until the zoom ends after the return (the X test above).

A guard that drops the map's Close between a catch-up fire and the pause was planned in case a departure on a closed
map left the player stuck. It was not built: the departure on a closed map above gave control back. It would not have
covered a close while the map is paused for the departure.

On 2026-12-18, by hand at Noveria's dock: B on a real Xbox controller and a real mouse click on Zoom Out each left the
dock, and X closed the docked map with the ship still docked. The same day `tests/game/28-focus-departure.yaml` took the
focus from the game window twice during the departure, with `keep_ticking` off from the first loss to the last return:
from 1.3 s to 4.8 s into the 16.3 s scene, and from 2.8 s before the scene's end to 2.6 s after the map's Resume, which
came 16.44 s after the fire with the window still away. The game took no hold, the Matinee ran its full length, and the
departure ended undocked. The game ran in a window (about 1550x900), which a helper outside the runner minimized and
restored.

Not run: a real Alt+Tab key press or a full-screen game; the Steam overlay during the departure; and A pressed while it
is hidden.

### Autosaves

[using.md](using.md#autosaves) says what the player sees. Mass Effect 2 and 3 autosave when their map opens, on entry
into another system, on a relay jump and when the map closes. LE1's map Kismet has no save op, and the game never saved
on a map travel. The director makes the game's own autosave, the call `BioSeqAct_AutoSave` makes:
`CurrentGame.AutoSave(TRUE, AutoSaveNotice)`, into the career's single autosave slot. In a study on 2026-12-08 that call
wrote in under 0.1 s, and it checked nothing: it wrote during the relay movie, and 0.35 s after a close, both times
while the game's own `IsAbleToSave` said no. So the director makes the checks itself.

The autosave is one state, `EAutoSave`. `SetAutoSave` is its only writer, and each change logs a line that starts with
`Autosave:`. A later state replaces a waiting one, so one save covers both. Nothing changes the game before the save
itself, so no state has anything to undo.

| State | Armed | Fires |
|---|---|---|
| `AS_None` | | |
| `AS_Open` | at the end of `NoteOpening`, with `bAutoSave` and `bAutoSaveOnMap` on | after `AutoSaveSettle` (0.5 s) of settled ticks |
| `AS_Arrival` | on a settled tick where int 13 / 100 differs from `AutoSaveWorld`, the system the map opened or last arrived in | the same |
| `AS_Close` | on the first closed tick, when the opening's panel left the game's list within `AutoSaveCloseLag` (0.5 s) of the galaxy mode's end | `AutoSaveCloseDelay` (0.5 s) after the close, once `SaveBlocked` gives no reason; dropped after `AutoSaveCloseTimeout` (6 s) |

A settled tick (`MapSettled`) has no pause, no zoom, no message box, no relay trip, no departure sent or under way, no
edge being built, left, entered or landed on, no kept spot waiting or being placed, the mouse's left button up
(`LeftButtonDown`, read from `PressedKeys` in the same frame), and live travel holding nothing (`AutomationBlocked`: no
busy trip, no landing under way, no course being chosen, the trip view off). An unsettled tick starts the wait again. So
an arrival's save comes after the landing, after the relay movie, and after the system's own Kismet, such as a call,
which pauses the map. It never comes during the movie: the jump writes int 13 before the movie, and in the study a save
made then loaded with no music. A move out past the edge and back into the same system keeps int 13, and a departure
from a dock keeps the system, so neither is an arrival. The button counts because a save made while the ship flew with
the mouse stopped it until a new press (2026-12-18, by hand): the held press was lost when the saving box came up, most
likely as the box took the interface's focus (inferred). The pad's stick is read again every frame, so a pad flight went
on.

A Kismet pause keeps the map's panel, so a departure, a landing's travel or a call arms no close save. A panel that
leaves later than `AutoSaveCloseLag` after the mode's end left after such a pause, and logs `the map closed during a
pause: no save`. A landing writes a planet code into int 13: when int 13 names a planet other than the last settled
place, the close save is dropped with `(a landing)`, since the game saves on the planet.

`SaveBlocked` gives the reason a save must wait, or nothing: no game, player, pawn or `Active_World`; no interface
manager; cinematic mode or a conversation (`MassEffectGuiManager.IsInConversation`); the game saving, or its last saving
box still up (`m_bSavingGame`, `m_fAutoSaveGUITimer`); or the game's `IsAbleToSave` saying no. Then `FireAutoSave`:

1. writes the spot into the plot table (`StoreKeptSpot`, [The spot in the save](#the-spot-in-the-save));
2. writes nothing when the player's Map autosaves setting is off (`IsMapAutoSaveOn`, [Settings](#settings)): `not
   written: the Map autosaves setting is off`. It asks here, as each save comes due, not with the other settings at the
   opening: that read comes after the opening has made its save due. It asks before the career, so the in-game tests,
   whose games have no career, see the setting's answer;
3. writes nothing when the game in play has no career in the profile, as after a load from a developer slot: `not
   written: no career in play (a developer save)`. The game's own save reads the career list then, and that crashed
   the game once ([Settings](#settings));
4. writes nothing when the game's Autosave option (option 25, `OPTION_TYPE_AUTO_SAVE`) is off;
5. writes nothing when `bAutoSaveDryRun` is on, which only the tests set;
6. else calls `AutoSave`, and logs `written` or `the game's AutoSave call said no`.

It logs one line, such as `Autosave: AS_Open -> AS_None (the map opened: written after 0.5011 s)`.

With `AutoSaveNotice` on, the game shows its saving box with each save, for about 0.3 to 0.4 s by its timer. The travel
box's search passes it over ([Inside a cluster](#inside-a-cluster)), and `KeepPadA` writes nothing while it has the
focus.

#### After a load

A save made with the map open, the open and arrival saves, holds what the map had on. A new director reads the game's
state once (`TakeSavedState`): it waits for int 13, the pawn, and up to 10 s for the end of cinematic mode, and logs
`Save state: read after <n> ticks, Active_World <w>`. With the map closed (no galaxy mode and no map panel, paused or
not), it puts back what the map's close does:

- Music: int 74 (`CurrentMusicState`) at 8 is the galaxy map's music. The close sets 0 (`SeqAct_SetInt` #5698,
  "Restore default music"), and the deck's `BioMusicVolume` reads int 74 on a 1 s timer, so the ship's music comes
  back. The line is `Music: int 74 was 8 (the galaxy map's music) with the map closed; set to 0 as the map's close
  does`.
- Streaming: `stream_GalaxyMap` on keeps the map's deck in and other rooms out. The director runs the map's own close
  step, `CloseStreamOpPath`: Kismet #1133 in `BIOA_NOR10_03_DSG`, sequence `GalaxyMap`, `BioSeqAct_SetStreamingState_2`
  ("Unload in the Galaxy Map"). It never makes a copy: that step also touches the level's streaming trigger again and
  runs LE1CP's Sideloader. A missing or changed step is logged and left alone. Its loads can show LE1's Loading box for
  a moment.

With the map open, or still in cinematic mode after 10 s, it repairs nothing and says why. Then it takes the spot from
the save ([The spot in the save](#the-spot-in-the-save)). Without the repair, a save made with the map open loaded with
the galaxy map's music in the CIC and the lower deck unloaded, until the map was opened and closed once (study of
2026-12-08). A save from an older build is put right the same way.

#### What was tested

In LE1 on 2026-12-08 and 2026-12-09, in a career game in English: the open save, written 0.50 s after the map settled;
arrival saves from Pax to Strenuus and back, 0.50 s after the landing, with ints 752 to 756 set; jumps with the relay
movie on and off, with nothing written during the movie and the save after the landing; no save for a pick of the ship's
own system or for a departure from a dock; close saves 0.50 s after Esc in Widow's system view and after the
controller's X in Noveria's planet view, with cinematic mode off; and, with option 25 set to 0 in memory, no save at
all. In ten rounds of picks made right as a save was written, every pick travelled, no box stayed up, and 31 saves were
written. The in-game tests check each save decision and when it comes, in the log, while the career guard and the dry
run stop the write; the repair after a load was run by setting int 74 to 8 and running the map's opening step by hand,
then making the director read the state again (`bSaveRead` false). A manual repair in the study brought `mus_normandy_1`
back about 2.4 s after the step, and the ride down in the elevator and the comm room were as usual.

The Map autosaves setting was tested in a career on 2026-12-31, in space over Pax. With it on, the opening and the close
each wrote the career's autosave file. With it off, the opening, an arrival from Pax in Strenuus and the close each
logged `not written: the Map autosaves setting is off` and left the file unchanged. The choice held after a restart of
the game, and with the setting on again, the next arrival and close wrote the file.

On 2026-12-09, in the same career, the saves were loaded, in the running game and after a fresh start of the game:

- The open save, loaded after a fresh start: `Save state: read after ...`, the `Music:` line and `Streaming:
  stream_GalaxyMap was on with the map closed; the map's own close step run`. `mus_normandy_1` played at every poll
  and int 74 read 0. `BIOA_NOR10_03_GM_LAY` was unloaded and the levels of decks 4 and 5 visible, the same set as after
  a close save. The elevator from the crew deck to the cargo deck opened its doors after 11.6 s, and the comm room was
  as usual. The same save loaded in the running game gave the same lines and result.
- Arrival saves, loaded in the running game and after a fresh start, gave the same repair. One load was made with the
  map open: it took 2.7 s and left Shepard at the console, out of cinematic mode. Quitting the game with the map open
  wrote nothing, so the arrival save stayed the newest.
- Close saves after Esc, after the controller's X in a planet view, and after Esc at Better Normandy Cockpit's seat
  loaded with Shepard out of cinematic mode. Better Normandy Cockpit moved Shepard to the cockpit 0.12 s before the
  write, so the save loaded with Shepard there.
- A dock at Noveria: the mod wrote no save, and the game's own autosave on arrival followed. The director made in the
  dock's level waited the full 10 s for the docking cutscene and logged `Save state: music and streaming left as they
  are, cinematic mode still on after 10.0017 s`, as meant for an arrival that is not a load; music and decks were right,
  and int 74 read 0.
- Keys while the saving box shows: Enter and the controller's A during the box went on to the relay's pull-out
  (`RT_Rising -> RT_Galaxy`) and left no box waiting (`m_bWaitingForMsgBox` false), also on an arrival's box; A's word
  stayed visible in every sample. With real mouse input (the game in front), the pointer moved across the box, and a
  left button held from 150 ms before a save was not lost. The box was on the screen for about 50 ms in the frame
  captures. The ship sat on a planet, so it left about 0.3 s after the write (the click wait of 0.25 s) and flew past
  the edge.

On 2026-12-18 a save that came while the ship already flew with the mouse stopped the flight until the next press, so
a save now waits while the left button is down; by hand after that change, over six arrivals in four systems, the ship
kept flying with the button held. Not run: the three Council holo levels, which the open-map save of the study lacked,
were loaded in no state of this career, so that part of the repair has nothing checked.

### Mission lines

[using.md](using.md#mission-lines) says what the player sees. LE1 keeps no list of what waits where that script can
read: the journal's quest maps are native. So the build makes one.

#### The data

[`src/missions/places.tsv`](../src/missions/places.tsv) is made by hand: one line per place where a journal quest
waits, with the quest's open tasks that wait there, the place (a planet `ccsspp`, a system `ccss00` or a cluster
`cc0000`), a plot bool that takes the place off once true, and the evidence. It has 91 places for 76 quests.
`tools/missions/goals.py` reads the quest maps and the galaxy map's tables from the game's backup, LE1CP 2.0 and
Pinnacle Station (DLC_MOD_Vegas 2.2.1), through the toolkit's lectool and mele-mcp, and writes `quests.tsv`, `goals.tsv`
(333 goals) and `worlds.tsv` beside it; those are committed, and the build never reads the game's quest maps. At build
time `tools/missions/make_table.py` checks the four files and writes `build/missions/GalaxyMapNormandyMissionTable.uc`,
an abstract class whose defaults hold two arrays:

- `Places`, in display order (main missions first, then quest id, then place): the quest, a bit mask of its tasks, the
  place, the until bool, up to two gates, the quest's goals, and whether the quest is in the journal's Missions tab.
  A gate is one of the map's own conditional tests for the place: its `UsablePlanet` (landing) test, or the `Visible`
  test of its planet, system or cluster row. 52 places have one, such as the Citadel (F836), Noveria (F1009), Virmire
  (F1008 and F699), Feros (F981), Ilos (F1007), Therum (F1402) and Depot Sigma (F1717 and F1237);
- `Goals`: each goal's conditional or bool, and its title's string id.

The build stops, naming the file and line, on a quest missing from `goals.tsv`, a task past 30 or a Complete task, an
unknown place, a goal after the first with no test, a goal with both tests, or an empty English title. `--mutations`
breaks a copy of the data in each of those ways and checks that each is caught; all 14 were.

#### Where the code lives

The lines' class, `GalaxyMapNormandyMissionLines`, is compiled with the table into the package
`GalaxyMapNormandyMissions` inside `GalaxyMapNormandy_NOR10.pcc`, so the Sideloader loads it with the Normandy and
nothing of it loads at boot (89,409 bytes of DataSize, 38,400 of it the table). It extends `GalaxyMapNormandyLinesBase`,
a small class in the startup package. The level package carries a copy of that base class, which the game resolves to
the one in memory, and the lines' class names neither the director's nor the relay's class, which would pull copies of
them in; `build.sh` checks both.

At its first tick each director looks for the class by its path, `LinesClassPath`, and keeps it (`EMissionLink`:
`ML_None`, `ML_Level` found, `ML_Missing` not found; `SetMissionLink` logs `Missions: link`). On each tick of the open
map, right after the relay's helper, it checks the lines object's class (`UpdateLinesClass`): that class while the
player's setting is on, the tests' knob `bMissionLinesForceOff` is off and the opening is not vanilla, else a plain
`GalaxyMapNormandyLinesBase`, which draws nothing. The player's setting, `bMissionLines`, is off until the player
turns on the Mission lines row ([Settings](#settings)); the director reads it at its first tick and again at each
opening. An object of the other class lets go of its clips and is replaced.
Either way the relay notes on that object, every frame, where each stack of its banners ends (`NoteStack`), so what
hangs under a stack can follow it (`StackEnd`). Each new object logs `Missions: <object> draws the mission lines` or
`draws none: <why>`. Each HUD draw runs `ClearStacks`, then the relay's `Draw`, then `DrawLines`.

#### What waits where

`Recompute` takes one snapshot of the plot table and the journal (`SFXSaveGame.SavePlotData`, read only, as Quest
Tracker reads it). A place is lit when its quest is in the journal, the quest's latest task is one of the place's
tasks, its until bool is not set, and its gates pass (`CheckConditional`). A quest that is not installed, such as
Pinnacle Station's without it, has no journal entry, so its tests are not run. The line's words are the title of the
quest's latest goal whose test is true, else of its first goal, as Quest Tracker picks it, read from the talk tables:
the game's own words in every language. A title that reads empty gives no line and is logged once.

The data is one state, `EMissionData` (`MD_None`, `MD_Dirty`, `MD_Fresh`; `SetData` logs `Missions:`). It is worked out
on the first tick the lines are wanted after an opening, a Kismet pause (an arrival's call) or a new map panel, and
again every `RecheckSeconds` (2 s) while the map is calm. Only a change is logged: `Missions: + quest <q> at <place>
(<words>)`, `- quest`, or `* quest ... now reads`.

#### Where they hang

At galaxy view the places are the clusters the map shows (actors tagged `ClusterNN` in the camera's
`m_pScaleformObjects`), at cluster view the shown systems of that cluster (`SystemNN`), and in system view the relay's
edge banners, each for the system its arrow points to. A planet's line shows under its system, and under its cluster at
galaxy view; a cluster's own line shows only at galaxy view. Each place's lines hang under the first of these drawn in
that frame:

1. a stack of the relay's for the place: the relay system's Mass Relay and planet boxes at cluster view (that place
   never falls through), or an edge arrow's banner in system view;
2. the map's own banner of the place, `_root.PlanetName<k>`, found as the relay finds its system's banner;
3. with `bOwnBanners` on, a name banner of the mod's own, named from the map's cluster or system table.

No line repeats words already shown above it: the relay's boxes, the sub line of the map's banner, where Galaxy Map
Trackers writes its words, or the place's name. A place shows at most `MaxLines` (3), the place under the cursor
`SelectedMaxLines` (6) and an arrow `EdgeMaxLines` (2). Past that, the last box reads string 74220072 with the count put
in by `Repl` (digits only); an empty string gives the English `MoreFallback` and a log line.

#### The clips

A line is a copy of the movie's own `PlanetName` symbol on frame 3 (`LineFrame`), with only its blue sub box shown, as
the relay's Mass Relay box; a name banner uses frame 4 (`NameFrame`). Each place's boxes sit in one empty clip of their
own (a container), so a frame moves one clip per place. The mod keeps Scaleform depths 1042000 to 1042199: containers
`gmnMis0` to `gmnMis63` at 1042000 to 1042063 (`_root.createEmptyMovieClip`), boxes `l0` to `l7` inside each,
`LinePitch` (35) apart (`attachMovie("PlanetName", ...)`), and name banners `gmnMisName0` to `gmnMisName15` at 1042100
to 1042115. Live travel keeps 1042200 to 1042299, above these, so no line box covers the line under the pick (1042200)
or the box under the tabs (1042201). The pick's line takes the first row under the name, and the place's own boxes move
one row down (`LineWorld`). A study on 2026-12-08 proved the container route on the map's panel. Clips are made when
first needed, at most `AttachBudget` (8) a frame, with `ClipAttachTries` (3) tries `ClipAttachDelay` (1 s) apart. Words
wider than `LineMaxWidth` (476) are squeezed sideways in their field, to no less than `LineShrinkMin` (75%), and the
field keeps its left edge. Each container and box is one state, `EMissionClip` (`MC_None`, `MC_Hidden`, `MC_Shown`),
with `SetClip` and `SetBox` its only writers.

The lines hide in any frame where the camera zooms, the map is paused, or a relay trip or a live flight runs. The panel
is checked once a frame (`FramePanel`): a call on a closed movie's panel crashes the game (0x1aead0). A close, a Kismet
pause, a change of class or the director's end takes every clip out of a panel that still runs and marks the data dirty
(`ReleaseLines`); a new panel at the next opening starts with no clips.

#### What was tested

In LE1 on 2026-12-08 and 2026-12-09, in English. The in-game tests give the game the Noveria quest "Quarantine" (bool
2606) and check the lines at galaxy view, at cluster view under the relay's stack, and on the edge arrows in Pax and in
Strenuus; that a close takes every clip out and the next opening brings them back; that the arrival call's mission gets
its line after a jump and after a move inside the cluster; that the lines off leave a plain base object and no clip; and
the cost per frame, `ML-08`: 5.723 ms a frame with the lines on and 5.724 ms off, at about 175 frames a second, so no
measurable cost (earlier runs: -0.005 and +0.000 ms). A test title wider than the widest box was squeezed to 83.6% and
started where the other boxes did. A career game showed Pax's Mass Relay, Noveria, Noveria: Peak 15 and Noveria:
Matriarch Benezia, Strenuus with Missing Person under a name banner of the mod's own, and a cluster with four missions
at galaxy view; 73 closes of the cluster view with lines crashed nothing.

On 2026-12-09, pictures in a career game, cropped 1:1: at galaxy view, every cluster with a mission had its lines (log
`Missions: lines at level 1: 10000 (4) 80000 (3) 90000 (2) 110000 (1) 170000 (1)`), and the Serpent Nebula two lines and
a +2 more box. At cluster view, Widow selected showed Mass Relay, Citadel and all four missions, and unselected two
missions and +2 more, left edges on the native name box. In Strenuus' system view, the arrow to Pax read Pax, Mass
Relay, Noveria: Peak 15 and Noveria: Matriarch Benezia, at `EdgeMaxLines`. Frame bursts of a relay jump, a zoom out to
cluster view and a close showed no box left behind, and the close logged `Missions: released (the map paused or closed):
5 stacks and 1 name banners taken off the map`. At the landing in Pax's cluster view, the game's own Pax banner shows
for one frame (about 20 ms) before the relay's Mass Relay box and the lines. In Mod Settings the Mission lines row read
On with its description; Off logged `draws none: the player's option is off` and took the lines away at cluster and
system view, On brought them back, and each press wrote `GamerProfile.pcsav`. In Russian (`RA`) and Japanese games the
journal's titles drew in Cyrillic and Japanese, not as boxes or question marks, and a long title was squeezed and kept
its left edge. In Japanese the mod's 74220070 to 74220072 showed the English that `JA.tsv` holds. In Russian a test text
in `RU.tsv` for 74220070 and 74220072 showed on the row, as the pane's title, and in the box as `TESTRU72 +2`, and
74220071 showed its English; the test text was then reverted. At galaxy view the lines of a cluster near the screen's
right edge, such as Hades Gamma, can run past it until the view moves. Not run: French, German, Italian, Spanish and
Polish, and a +N more box on an arrow (no system of the test career has more than `EdgeMaxLines` missions).

On 2026-12-18 an in-game test ran the lines beside Galaxy Map Trackers 1.3, with three quests in the Horse Head Nebula
(bools 2606, 7011, then 5007 and 5881: Noveria: Quarantine, Missing Person, UNC: Hostile Takeover; Galaxy Map Trackers
names the last two too) and a jump to Attican Beta and back. At galaxy view and at five cursor spots of cluster view,
each mission's words showed once, and no label's second line and no box showed another place's words (the read never
takes a label's title, and counts a label anywhere on the movie's stage); the line of a place whose words Galaxy Map
Trackers already writes (Attican Beta's UNC: Lost Module) was dropped as above. The map had 69 labels: 3 plus 66 rows of
the merged `GalaxyMap_PlotPlanet` (6 of the game's, 1 of Bring Down the Sky's, 59 of Galaxy Map Trackers'). Neither mod
logged a script error. One warning: the lines' list of lit places held Noveria (80101) and Fortuna (80301) but not
Strenuus (80200), though `places.tsv` has a line for quest 9258 there (task 0), so only Galaxy Map Trackers named
Missing Person; not looked into yet. The test's build had the same classes as the full test run's ([Each frame while
the map is open](#each-frame-while-the-map-is-open)).

### Plot values

What the mod reads and writes in the plot table, which every save holds:

| Value | Read | Written |
|---|---|---|
| int 13 `Active_World` | where the ship is, everywhere | the jump and the departure ([The jump](#the-jump), [Leaving a dock](#leaving-a-dock)) |
| int 45 `Previous_Active_World` | the end of a travel | never (the game's travel writes it) |
| int 74 `CurrentMusicState` | after a load | after a load, 8 to 0 ([After a load](#after-a-load)) |
| int 105 `Current_Galaxy_Viewing` | the departure's checks | the jump and the departure |
| ints 752 to 756 | after a load | the kept spot ([The spot in the save](#the-spot-in-the-save)) |
| ints 757 to 779 | live travel, after a load and during a flight | live travel ([Save fields](#save-fields), [Arrival and saves](#arrival-and-saves)); without Better Normandy Cockpit, only to clear a saved flight ([The lock](#the-lock)) |
| conditional 791 `Normandy_Locked_Down` | before each travel | |
| conditionals 1042, 1187, 1188, 1189 | the departure's checks | |
| quest progress, the mission table's bools and conditionals | the mission lines | |

### Mouse and controller

The controller keeps the game's own control, apart from what the gate changes ([Back and Select: the
gate](#back-and-select-the-gate), [The controller's B](#the-controllers-b)) and live travel adds
([The tabs and their keys](#the-tabs-and-their-keys)), and a stick move hides the arrow. Mouse
movement goes to the director's arrow pointer instead of the ring. While the left button is held, the arrow's offset
from the ring becomes a virtual stick. The director writes it where the game reads mouse movement (`m_fCursorDeltaX/Y`).
The game then moves the ring as it does for the controller, so selection and the system camera work as usual.

The left button selects on press, which would zoom in at the start of every flight. At cluster and system level, and at
galaxy level in the Live Travel tab, the director blanks that binding, and a short click selects instead. When a press
starts on something a click would select, the virtual stick waits until the press is longer than a click, so a click
leaves the ring where it is. Anywhere else the stick starts on the first frame. In the Live Travel tab it always waits,
and moves the ring while the ship stays put. During a live flight a click on the map does nothing. At other levels, or
when another panel has focus, the binding comes back and the arrow hides.

The Enter Orbit button runs the test the game runs before it obeys the controller's A button. It stays hidden while the
map is in controller mode. The button is the map's own Back button: each time the map opens, the director has the map's
Scaleform movie make a copy of that symbol (`_root.attachMovie("backAnim", "gmnEnter", 999000)`). The copy brings LE1's
art, hover look, fades and font (`$AeroLight`, which a font mod such as Myriad Pro Begone may change), and it sits in
the movie's layers, so a window on top of the map covers it. No movie file is changed. The director sets the copy's
place, words and frames through the panel, and tests the arrow against it in the movie's 1280 x 720 stage units. Its
words are Mass Effect 2's, strings 74220025 to 74220027 of the mod's talk tables, and 74220035 on the relay. In the Live
Travel tab it reads Set Course or Enter Orbit. The two tabs, Zoom In, Zoom Out and Arrive Now are copies of the same
symbol, made by `GalaxyMapNormandyPlanView` at depths 999001, 999002, 1500001 and 1500002.

## The ship's light

Spawned actors land in the hub's persistent level, and nothing lights that level out in the map scene. The Normandy's
own sky light reaches only the NOR10 design levels. So the ship brings `GalaxyMapNormandyShipLight`, a sky light (a
light with no position) attached to the director. It reaches only the `Unnamed_6` lighting channel, which only the
ship's mesh has. Channels can't change at runtime, so the class sets them in its defaults.

## The engines

The SR-1's material has its own switch for the glow of the rear nozzles, `Vfx_engine`. The director gives the ship its
own copy of that material, a material instance, and raises the glow while the ship flies.

Four copies of `EngineTrail` sit on the nozzles, as parts of the ship actor, so they follow the ship's size. It is the
engine trail of the Normandy on the Mass Effect 3 galaxy map, which looks like Mass Effect 2's: a halo, a bright core
and a beam. The effect takes the length of its beam from its `Size` parameter, and the director sets that each frame.
At rest the halos stay and the beams are gone. The build copies the effect from LE3
([ASSETS.md](ASSETS.md#the-engine-trail-enginetrail)).

Glow and beams follow the engine's thrust, which follows the ship's speed as a share of full speed, as the flight
sound does. [tuning.md](tuning.md#engines) has the values.

## Settings

`GalaxyMapNormandySettings` stores the choices in the gamer profile's `IntStats` list, a list of whole numbers that
grows when a slot past its end is written. Slots 100 to 103 hold the cluster flight speed, turn rate, ship response and
ship size, and slots 104 to 107 hold the same four for system view, each as a percent of the director's default. Slot
109 holds the flight sound volume plus 1, so that 0% can be stored. In those nine slots, 0 or a missing slot means
100%. Slot 108 is 1 when the mass relay movie is off, and 0 or missing when it is on. Slot 110 holds the mass relay's
size in percent. Only 50 to 200 in steps of 25 counts there; anything else, 0 and a missing slot included, reads as
100%, so a value another mod left in the slot cannot size the relay. Slot 111 turns the mission lines on only when it
holds exactly 1; 0, a missing slot and any other value mean off, the default. Slot 112 turns the mod's autosaves off
only when it holds exactly 1; 0, a missing slot and any other value mean on, the default. Restore defaults writes 0 in
every slot, so each setting goes back to its default: the percents to 100%, the mass relay movie on, the mission lines
off and the autosaves on. Slot 170 holds the trip pace, and its row is on the page only when `CockpitThere` says yes.
LE1CP keeps its FOV in slot 0. The game has one profile, so a choice holds for every career and save.

The game writes the profile file only now and then, so the menu writes it after each change, as the Options screen
does. It never saves a profile the game has not read from disk yet, as that would replace the player's options and
careers. It also makes no save when the game in play has no career in the profile, which is the case of a game loaded
from a developer slot (`BioLoadGame`): the game's own save then reads the career list without finding the character, and
it crashed once that way (2026-11-09). The choice then holds until the game closes. The director reads the settings
each time the map opens, and Map autosaves as each autosave comes due ([Autosaves](#autosaves)).

The `.m3cd` adds a row to the root page of LE1CP's Mod Settings Menu, and the row names the page class. The pages'
base class is LE1CP's `ModSettingsSubmenu`. The menu package carries a copy of it, and the game still uses the
patch's own class ([ASSETS.md](ASSETS.md#the-community-patch-settings-page-class)).

The strings are in [`src/tlk/`](../src/tlk), one file for each of the eight languages. Each line is a string id, a
tab and the text, in UTF-8, and lines that start with `#` are comments. The ids start with 7422, the mod's mount. They
are 74220000 to 74220037, 74220058, 74220059, 74220070 to 74220072, and live travel's: 74220038 to 74220040, 74220043,
74220045 to 74220048, 74220051, 74220056, 74220057, 74220080, 74220081, 74220085, 74220086 and 74220088 to 74220090.
74220020 is no longer used, 74220073 to 74220079 are kept for the mission lines, and the other ids up to 74229999 for
later strings. Every file must have exactly the ids of `INT.tsv`, or the build stops. The mission lines' own words are
the game's journal titles and place names, read from its talk tables, so they need no ids here.

The page classes use a string as `$<id>`, and the `.m3cd` row uses 74220000 for its name and 74220022 for its
description. When a field has literal text, the menu shows it instead of the string id, so a word that should follow
the language must not be a literal. The code writes only digits. A percent comes from the patterns 74220028 and
74220029, and the page classes put the number in with `Repl`. To add a string, give it the next free id in all eight
files.

## Translate the mod

The string ids, the files for each language and how to make a translation mod are in
[translating.md](translating.md).

## Sound

The build makes LE1 sound cues from the ME3 galaxy map travel sound. It always makes the original sound
(`c_travel_whoosh`, `c_travel_loop`), and also the variant that the director's `FlightSound` names
([ASSETS.md](ASSETS.md#flight-sound-variants)).

ME2 and ME3 play this sound through Wwise, which pitches and filters it live. LE1 plays sound through ISACT, so
`flight_sounds.py` bakes the fixed pitch, filters and reverb into the variant's waves. The director sets pitch and
volume from the ship's speed, and the Flight sound volume setting scales that volume. If a variant's cue doesn't
load, the director plays the original sound.

A flight starts with a whoosh. The loops rise with speed, and fade out once the ship stops or the map closes. ISACT
plays a loop wave once, so the director restarts each loop with a crossfade. [tuning.md](tuning.md) has the values.

### Live relay sound

Better Normandy Cockpit supplies a stereo recording of the relay. The flight owns its audio
component, so switching between the map and cockpit does not restart the charge. The cue loads
by name as the ship closes on the relay. Only a jump has the charge. A flight that parks beside
the relay and a local flight make no request for it.

The five-second turn and launch include 0.8 seconds before the recording begins. The flash is
4.20 seconds into the sound, on frame 126 of the original sequence. The cue starts 80 ms ahead
of the picture to allow for the LE1 mixer. Its tail plays into the eight-second tunnel. No
movie starts. The map's Flight sound volume also controls the relay. The departure whoosh
and both map engine loops fade out as the relay takes over. The model's thrust still follows
its speed, and the loops can return when the recording ends.

LE1 restarts an ISACT wave when asked to pause it. As the ship slows for a hold the recording
fades out. A flight resuming during the sound can load the same recording from a later whole
second. The timing calculation includes the time the ship spends getting back up to speed.
For a hold just before release it counts only the part of that acceleration before the ship
reaches the tips. The recording always plays at its original pitch. Cancelling a course or
losing the level stops it and releases the component.

## Files

| Path | What it holds | More |
|---|---|---|
| `src/GalaxyMapNormandyDirector.uc` | the director, with its values in `defaultproperties` | [tuning.md](tuning.md) |
| `src/GalaxyMapNormandyRelay.uc` | the relay's look: model, flare, glow and banners, and the banners of the system's edge, compiled into `GalaxyMapNormandy_NOR10` | [tuning.md](tuning.md#the-relays-look) |
| `src/GalaxyMapNormandyRelayBase.uc` | the startup part of the relay: what the director gives it (itself, the lines, the map's handler and camera, the relay's size) and the calls the director makes | [What loads and when](#what-loads-and-when) |
| `src/GalaxyMapNormandySink.uc` | the handler that takes the movie's presses for the director | |
| `src/GalaxyMapNormandyLinesBase.uc` | the startup part of the mission lines: where the relay's stacks end | [Mission lines](#mission-lines) |
| `src/missions/GalaxyMapNormandyMissionLines.uc` | the mission lines, compiled into `GalaxyMapNormandy_NOR10` | [tuning.md](tuning.md#mission-lines) |
| `src/missions/places.tsv` | where each journal quest waits, made by hand | [Mission lines](#the-data) |
| `src/missions/quests.tsv`, `goals.tsv`, `worlds.tsv` | the quests, goals and places that `places.tsv` names, made by `tools/missions/goals.py` from the game | [Mission lines](#the-data) |
| `tools/missions/goals.py`, `make_table.py` | read the game's journal data; check the data and write the mission table at build time | [Mission lines](#the-data) |
| `src/GalaxyMapNormandyLiveBase.uc` | the startup part of live travel: what the director gives it and the calls the director makes | [Live travel](#live-travel) |
| `src/GalaxyMapNormandyLive.uc` | the live flight and its save fields, compiled with the live classes below into `GalaxyMapNormandy_Live` | [Live travel](#live-travel) |
| `src/GalaxyMapNormandyTabs.uc`, `GalaxyMapNormandyKeys.uc` | which tab is lit, and the map kept in step with it; the extra buttons and keys while the tabs show | [The tabs and their keys](#the-tabs-and-their-keys) |
| `src/GalaxyMapNormandyPlanView.uc`, `GalaxyMapNormandyTripView.uc`, `GalaxyMapNormandyNavigation.uc` | the pick and its route on the map, the tabs and live travel's buttons; a flight on the open map; looking at other systems and clusters | [Browsing and picking a place](#browsing-and-picking-a-place) |
| `src/GalaxyMapNormandyChart.uc`, `GalaxyMapNormandyCourse.uc`, `GalaxyMapNormandyRoute.uc` | the relay links, the whole course, the curves in one system | [Paths and timing](#paths-and-timing) |
| `src/GalaxyMapNormandyOrbits.uc`, `GalaxyMapNormandyFlightPlan.uc`, `NormandyFlightPlanV1.uc` to `V3.uc` | the moving planets, and the flight plan the cockpit reads | [Optional view of a confirmed flight](#optional-view-of-a-confirmed-flight) |
| `src/GalaxyMapNormandyArrival.uc`, `GalaxyMapNormandyLanding.uc` | the arrival, and the landing at the Citadel | [Arrival and saves](#arrival-and-saves) |
| `src/GalaxyMapNormandyShipLight.uc` | the ship's sky light | |
| `src/GalaxyMapNormandySettings.uc` | the settings in the gamer profile, and the question whether Better Normandy Cockpit is there | |
| `src/ModSettingsSubmenu_*.uc` | the settings page, and the steps of one setting | |
| `src/sound/flight_sounds.py` | the waves of the flight sound variants | [ASSETS.md](ASSETS.md#flight-sound-variants) |
| `src/tlk/*.tsv` | the mod's name, the settings strings, the number patterns, the button's words, the relay's words and live travel's, one file per language | [translating.md](translating.md) |
| `mod/moddesc.ini` | the mod's description for M3 | [building.md](building.md) |
| `mod/README.txt` | the read-me in the download | |
| `mod/.../AutoLoad.ini` | the startup package, the talk table, the mod's name, the mount | |
| `mod/.../ConfigDelta-GalaxyMapNormandy.m3cd` | the Sideloader level and the menu row | |
| `build.sh`, `build.env.example` | the build and its settings | [building.md](building.md) |
| `package.sh` | zips the built mod for tests | [building.md](building.md) |
| `scripts/release.sh` | checks and publishes a release; the steps are at the top of the script | |
| `scripts/protect-repo.sh` | locks the GitHub repo once, when it goes public | |
| `docs/`, `README.md` | these pages, and the front page | |
| `CHANGELOG.md` | the version history | [CHANGELOG.md](../CHANGELOG.md) |
| `LICENSE`, `NOTICE` | the GPL, and what it doesn't cover | |
| `.gitignore`, `.github/` | what git leaves out, and the bug report form | |

The toolkit's release kit renders `scripts/protect-repo.sh`, so it is not edited here. The toolkit's
[releasing page](https://github.com/Maxgoods62/mele-maxgoods-toolkit/blob/main/docs/releasing.md) says how the
releases work and how to check a download.

## What is not in git

No package or sound file is in git, and neither are `build/` and `dist/`. The packages are build output, and
`GalaxyMapNormandy_SFX` holds content taken from the games. The menu package holds LE1CP's class. `build.sh` makes
them from the player's own game files, which [ASSETS.md](ASSETS.md) lists. The mission table class is build output
too (`build/missions/`). `build.env` holds one machine's paths.
