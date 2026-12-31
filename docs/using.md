# Using Galaxy Map Normandy

This guide is for players. To install or uninstall the mod, see the [README](../README.md#install).

## What the mod changes

The galaxy map has four levels: the galaxy, a cluster, a system and a planet. The mod changes the cluster and system
levels, and the way you travel from one cluster to another:

- A lit SR-1 Normandy takes the place of the orange ring that marks the map cursor. The ship follows the cursor and
  turns its nose toward where it flies. Its engines glow, and blue beams trail behind them as it speeds up, as in
  Mass Effect 2.
- The ship has a flight sound, made from the Mass Effect 3 travel sound.
- The mouse works as in Mass Effect 2, with an arrow pointer and the Enter Orbit button.
- The mass relays work as in Mass Effect 2 and 3: you leave a cluster through its relay
  ([Mass relays](#mass-relays)).
- A system has an edge, as in Mass Effect 2: a green circle that you fly past to leave the system
  ([The system's edge](#the-systems-edge)).
- The map opens where you left the ship, as in Mass Effect 2, and your saves keep that spot
  ([Where the map opens](#where-the-map-opens)).
- At a dock, Zoom Out in the planet's view leaves the dock, with the game's scene of the Normandy leaving
  ([Leave a dock](#leave-a-dock)).
- Small blue boxes under the names on the map list the missions that wait there, in the journal's own words. They are
  off until you turn them on in the settings ([Mission lines](#mission-lines)).
- The game autosaves when the map opens, when the ship reaches another system, and when the map closes, as in Mass
  Effect 2. You can turn that off in the settings ([Autosaves](#autosaves)).
- While the Normandy is locked down, the map takes the ship nowhere ([Locked down](#locked-down)).
- With Better Normandy Cockpit installed, the map has two tabs, Instant Travel and Live Travel. In Live Travel the ship
  flies to the place you pick in real time ([Live travel](#live-travel)).

The game's 2D "you are here" marker, a small ship outline in a ring, is gone at cluster and system level, where the
ship flies. The name labels stay. The marker shows at galaxy level. During a live flight the moving ship shows there
instead. The game draws neither in planet view.

## Live travel

Live travel needs **Better Normandy Cockpit**, in a version with live travel. With it installed, the galaxy map has two
tabs at the top centre. Without it the map shows no tab, no live flight ever starts, and the settings page has no Trip
pace row.

- **Instant Travel** is the map as it always was: pick a planet, a system or a cluster and you are there at once. The
  rest of this guide describes it.
- **Live Travel** sends the ship to the place you pick in real time. You can walk around the Normandy or watch from the
  cockpit during the flight.

The map opens on Instant Travel, or on Live Travel when a live flight is under way. Changing tab never sends the ship
anywhere.

The tabs show at galaxy level, at cluster level and in system view, once the map stands still. They do not show at a
dock or in a planet's view. If the ship is docked, first choose **Zoom Out** and let the departure finish.

When Live Travel cannot be chosen, its tab is dim and choosing it plays the map's error sound. That happens at galaxy
level in Instant Travel, on the way through a relay: go back down to the ship first. It also happens while the Normandy
is [locked down](#locked-down). If you choose Instant Travel while you look at another place, the view goes back to the
ship.

### Set a course

| What you want to do | Controller | Keyboard | Mouse |
|---|---|---|---|
| Go to Live Travel | RB | F | Click the Live Travel tab |
| Go to Instant Travel | LB | F | Click the Instant Travel tab |
| Pick a place | Move the stick to it | Move the cursor with the arrow keys | Click it once |
| Send the ship there | A | Enter | Click Set Course |
| Go into the picked cluster or system to choose something closer | Y | Page Down | Click it a second time, or click Zoom In |
| Go one view back | B | Page Up | Click Zoom Out |
| Close the map | X | Esc | |

The map's own orange ring, with its long lines, is the cursor here, as in the game without the mod. The name of your
pick turns orange, and an orange dotted line shows the route. A place is picked when the ring has been on it for a
quarter of a second. A press of A or Enter before that picks it at once, and the ship leaves as soon as the route is
ready. With the mouse you can also hold the left button to move the ring. A click on the map never sends the ship.

One line under the name of the place says how long the flight takes, or why the ship cannot go there:

| Line | What it means |
|---|---|
| Flight time 1:25 | the time the flight takes |
| You are here | the ship is already there. The mass relay counts from close by, since every jump ends beside it |
| Not scanned yet | nobody has scanned this object. Scan it in the Instant Travel tab, where Y is the game's own Scan |
| No route | the map found no open route there |
| Travel locked | the Normandy was [locked down](#locked-down) while you were choosing, and no flight starts |

You can pick a planet, a station, a star system or a cluster. A star system means a spot by its star, and a cluster
means its mass relay. In system view you can also pick the relay, but not the star. To stop at a planet in another
cluster, zoom out to the galaxy, then zoom into the cluster and into the system, and pick the planet there. The map
works out all the jumps for you. Zoom In works only with the ring on a cluster or a system.

At the planet the ship is parked at, A, Enter and the centre button are Enter Orbit.

The map chooses the fewest open relay links to a single destination. You do not need to choose each stop. A
system in the same cluster needs only the faster-than-light drive. For a different cluster, the ship first
flies to the local relay system if necessary. Between consecutive jumps it makes a wide turn through the next
system and flies back to its relay. The final flight takes you to the chosen orbit or spot. The map uses the
relay links installed with your game, so two players can get different routes.

### During the flight

Leave the map open to watch the flight. Close it with **X** or **Esc** to walk around while the ship flies. You
can start at the cockpit console and return to the aisle behind the pilot, or walk forward from the CIC to watch through
the windows.

With the map open, a box under the tabs shows the place and the time left.

| What you want to do | Controller | Keyboard | Mouse |
|---|---|---|---|
| Arrive Now: skip the rest of the flight | Y | R | Click Arrive Now |
| Stop the ship where she is and take her back | LB | F | Click the Instant Travel tab |
| Send her on again after that | RB, then A | F, then Enter | Click the Live Travel tab, then Set Course |

Arrive Now puts the ship at her destination as soon as the map stands still.

If you stop the ship inside a tunnel or a relay jump, she stops at the exit. Right after Set Course, she stops once the
view is back at her. When you go back to Live Travel, the place she was flying to is picked again. If it is not in view,
the box under the tabs shows its name and the flight time. The map forgets the place when you close it.

After the arrival and its autosave you can pick the next place: the Live Travel tab stays on.

In the cockpit, click the right stick or press **N** while looking through the windows to identify planets. The grid
and names follow your view. Use the same control again to hide them. If you already bound **N** to a game action, it
keeps that action.

Before a jump the pilot aims past the tips of the relay. The rings come into view through
the left window. The ship turns gently and flies beside the arms. The last turn and launch
take five seconds. The map follows the ship to the tips. Close it to watch the same pass
through the cockpit windows. You hear the original relay
charge through either view. Its blast coincides with the start of the tunnel.

On local flights the cockpit engine sound rises with speed and fades as you approach your
stop. The **Flight sound volume** setting controls it along with the map and relay sounds.

During a jump or flight between systems, two amber arcs show where the Normandy is on the map.
The small point between the arcs shows where the ship is heading.

### The flight time

The flight time rounds to five seconds. The map counts down the remaining time during a flight.
The flight time includes the approach and every crossing. It excludes time waiting for
the player to reach the cockpit, pauses and incoming calls. **Trip pace** changes the speed in systems. A jump
always includes eight seconds at full warp. Above 100% the ship picks up speed for a second at the start of each
stretch and slows for a second before its end, so a 40-second flight takes about 22 seconds at 200%,
12 at 400% and 5 at 1200%. Live flights play neither the relay movie nor the flyby movie.

### At the destination

The game can still call you at your destination. If the map was closed, that call can wait until you open it
again, or until a later arrival when the flight ended at the Citadel, where the ship docks first. The ship stays parked
where it finished. A landing still needs you to enter orbit and choose **Land**, except at the Citadel.

**A flight to the Citadel docks by itself.** When the ship arrives and nothing else is going on, the map closes if it is
open, the screen fades to black and the game's docking scene plays, as after **Land**. The game autosaves after that
scene, as it always does. The landing waits while you talk, look through a menu or look at another view of the map. To
call it off on the way, stop the ship. With the map open you also have about a second after she arrives to fly her away
with the stick or the left mouse button. Zoom Out and Set Course do nothing in that second. With the map closed there is
no such choice. To visit Widow without docking, pick the Widow system itself, not the Citadel. Until the first Citadel
story is over and while the Normandy is locked down, the ship stays in orbit instead. The docking was tested in the game
on 28 December 2026, before the map had tabs: on foot, from a chair, with the map open and from a loaded save. With the
tabs, it was tested on 30 December 2026 with Arrive Now and the map open. Those two story limits have not been tested.

The planets move slowly around their star. The ship icon stays beside your destination while the cockpit shows a
twelve-minute lap. Opening the map after arrival holds the lap and the planets while you browse. You can leave or land
at any point. At a relay or a star, the Normandy stays where it stopped.

In Sol, look for the small orbit line around Earth. Luna follows it once every 90 minutes
relative to the Sun. Pick Luna like any other world. The route leads to the place the ship will
meet it. The flight between Earth and Luna usually takes 30 to 34 seconds. The map rounds
the time it shows to the nearest five seconds.

When the parked Normandy symbol would cover either world, a short line points back to its
position. Move the cursor onto the world you want and check its name before choosing
**Set Course** or **Land**. At a stop in open space the clock holds if Luna gets too close.
Choose a new course to leave the stop.

### Live flights and saves

Saving in orbit keeps the part of the lap you reached. A save in flight resumes at the last
travel update. Time away from the game does not advance the flight or the planets. An older
saved flight or visit in Sol keeps the earlier motion until the next visit.

If you remove Better Normandy Cockpit during a flight, the mod forgets the saved flight. The ship is then simply in the
last system she reached.

## Mass relays

Each cluster has one mass relay, in one of its systems: the relay system. You leave a cluster only through its relay,
as in Mass Effect 2 and 3.

### Leave a dock

Docked at the Citadel, Noveria or Feros, the map opens in the view of the dock's planet, as in the normal game. Zoom
Out there (Esc, B on a controller, or the Zoom Out button) leaves the dock:

1. The planet's panel slides out, and the map starts to zoom out.
2. The screen goes black, and the game's scene of the Normandy leaving dock plays, about 17 seconds.
3. The map comes back on the planet, finishes its zoom out, and stops in the dock's system view (Widow, Pax or
   Theseus), with the ship beside the planet. The Normandy is no longer docked.

From there the map works as it does in space. The airlock is locked when you close the map. To dock again, enter the planet's orbit and pick Land: the game loads, plays its docking
scene and autosaves, as in the normal game.

The controller's X still closes the map with the ship docked. With keyboard and mouse, the dock planet's view has no
button or key that closes the map, as in the normal game, so leaving that view with Zoom Out also leaves the dock. You
cannot look around the galaxy from a dock without leaving it.

While the game has the Normandy locked down, Zoom Out at a dock works as in the normal game, and the ship stays docked
([Locked down](#locked-down)). It does the same when the mod cannot start the scene, for example because another mod
changed the map's travel scenes ([Zoom Out did not leave the dock](#zoom-out-did-not-leave-the-dock)). In the view of
any other planet, Zoom Out works as in the normal game.

### Leave a cluster

1. Go to the relay system. From another system, first fly out past the green circle to cluster level
   ([The system's edge](#the-systems-edge)). There, the relay system's banner shows Mass Relay under the system's
   name. Pick it as you would any other system, and the Normandy travels there.
2. In system view, the relay is LE1's relay model, with a soft blue glow in its hub that blue rings grow out of, its
   two rings turning through the glow, and a faint blue streak, under a Mass Relay banner. It sits on its own orbit line
   round the star, as in Mass Effect 2 (Widow has none, as in Mass Effect 2). When the relay is off the screen, its banner
   goes off with it, as a planet's does. Move the cursor onto the relay: the banner turns orange, and the Enter Orbit
   button reads Plot Mass Relay Jump.
3. Click the relay or the button, or press Enter, or A on a controller. The map pulls out to galaxy level in half a
   second, with the cursor on your cluster.
4. Pick another cluster, and the relay movie plays. If the Normandy is still docked, which happens only when Zoom Out
   did not leave the dock ([Zoom Out did not leave the dock](#zoom-out-did-not-leave-the-dock)), the scene of it leaving
   plays first. The map comes back in system view, with the ship parked beside that cluster's relay. With **Mass relay
   movie** off, the jump has no movie. With Better Normandy Cockpit, the Live Travel tab flies the ship there live
   instead ([Live travel](#live-travel)). The first time you reach the Armstrong Nebula, the map stops at cluster level
   for Hackett's call first, as in the normal game.

At galaxy level, Esc, B on a controller or a pick of your own cluster takes you back down to your relay, with no movie.
The map zooms toward your cluster for half a second, as in Mass Effect 2, then goes straight into the relay system's
view, with the ship already beside the relay.

### The system's edge

In system view, a thin green circle runs round the system, half as far again from the star as the widest orbit the map
shows (in Widow, the Citadel's), as in Mass Effect 2. Fly the ship past the circle, and the map zooms out to cluster
level with the ship on the system you left. Esc closes the map there ([Back](#back)).

On the circle, a green arrow points toward each other system of the cluster that cluster level shows. Each arrow has
a blue banner with that system's name, and the banner of the relay system's arrow reads Mass Relay under the name. A
system that the map hides at cluster level gets no arrow. The arrows only show the way: to go to a system, fly out and
pick it at cluster level.

When you pick another system at cluster level, its view starts with the ship just inside the circle, on the side of
the system you came from, with nothing selected. The view zooms straight in on the ship, as in Mass Effect 2: the ship
is at that spot from the first frame of the system, the star stays off the middle of the screen, and the circle and
the arrows are there from the start. The names come as the zoom ends, about a second after the pick, and the view
then stays still. In Widow, a small system, the zoom is short. If the relay or a planet is in the way of the start
spot, the ship starts a little further round the circle. The ship keeps clear of the whole relay, so at big relay
sizes a start from the relay's side can be well round the circle: in Widow at 200%, about 80 degrees. After a jump
through a relay, the ship still parks beside the relay, inside the circle. In Widow from 150%, where the big relay
nearly reaches the circle, the ship parks a little round the relay, on the star's side of it.

### Back

| Where | Esc | B on a controller |
|---|---|---|
| Galaxy level, after the relay | back down to your relay | back down to your relay; its prompt reads Cancel |
| Cluster level | closes the map | no action |
| System view | closes the map | no action |
| Planet view | at a dock: leaves the dock (the scene of the Normandy leaving, then system view); elsewhere: up to system view, as in the normal game | the same; its prompt reads Zoom Out |

Back down to your relay goes straight from galaxy view into its system view ([Leave a cluster](#leave-a-cluster)).
**X** closes the map at every level. Fly past the green circle to leave a system
([The system's edge](#the-systems-edge)).

In the Live Travel tab, Esc closes the map and B goes one view back while the ship stays put. At galaxy level B does
nothing there, and the bar shows no B. During a live flight, Esc and X close the map and the ship keeps flying
([Live travel](#live-travel)).

### Inside a cluster

A move to another system of your cluster has no travel prompt and no flyby movie, as in Mass Effect 2 and 3. At a dock
the ship leaves before that, when you zoom out of the planet's view ([Leave a dock](#leave-a-dock)). Only when Zoom
Out did not leave the dock does the move play the scene of the Normandy leaving.

### Locked down

The game counts the Normandy as locked down at two times in the story: before the first Citadel story is over, and
from the grounding after Virmire to the escape from the Citadel. The game keeps you away from the map then: with a
real save from before the first Citadel story was over, the CIC console refused to open the map (2026-12-09), and
with a real save from the lockdown after Virmire Shepard could not reach the Normandy (2026-12-18). If the map is open
anyway, the mod takes the ship nowhere while the lockdown lasts:

- On the relay, the Enter Orbit button does not read Plot Mass Relay Jump, and the controller's A shows no jump. A
  click, Enter or A on the relay plays the map's error sound, and nothing moves.
- At cluster level, a pick of another system plays the same sound. If the game's travel question comes up anyway, the
  mod answers No before it shows.
- If the lockdown starts while the map is at galaxy level, a pick of a cluster only zooms in, as in the normal game.
- Zoom Out at a dock leaves the ship docked ([Leave a dock](#leave-a-dock)). Esc, B and X work as usual.
- With Better Normandy Cockpit, the Live Travel tab cannot be chosen, and a live flight under way stops where the ship
  is, or at the exit of a tunnel or a relay jump.

### The banners

At cluster level, the relay system's banner reads from the top: its name, Mass Relay, then its notable planet when it
has one, such as Pax, Mass Relay, Noveria. It reads the same whether the system is selected or not, as in Mass
Effect 2. In system view, the relay's banner is LE1's own planet banner: blue, and orange while the cursor is on the
relay, as LE1's banners do. The banners of the green arrows are the same banner, and they stay blue.

### Clusters from other mods

A cluster that another mod adds gets its relay in its first system, the one with the lowest number. Tested with one
cluster of the Spectre Expansion Mod.

### The Mass relay movie setting

The setting turns off the movie of a jump to another cluster. The jump still happens. It works the same with and
without Better Normandy Cockpit. The scene of the Normandy leaving
a dock still plays when you zoom out at the dock ([Leave a dock](#leave-a-dock)), with the setting off too (tested on
2026-12-05). Moves inside a cluster have no flyby movie, whatever the setting. A flight from the Live Travel tab plays
no movie either, whatever the setting.

### The Mass relay size setting

The setting makes the relay smaller or bigger in system view, from 50% to 200%. At 100% the relay is a little
smaller next to the ship than Mass Effect 2 draws its relay; 125% is about its size. The area where the cursor is on
the relay, and the distance at which the ship parks beside it after a jump, grow and shrink with the relay. At 200%
the whole relay is on the screen when the ship parks beside it, in each of the ten systems tried at that size, and
with the cursor on it in Pax and Knossos. In Utopia, from 175%, the tips of the relay's prongs reach the arrow toward
Asgard.

### What was tested

The mass relays were tested in LE1 on 2026-11-12: from Noveria's dock and in space, with jumps to most of the game's
clusters and to one cluster of the Spectre Expansion Mod, in English and French. The mouse was used, and the
controller's buttons were sent to the game as input events. Not run: the Citadel and Feros docks. The Mass relay size
setting was tested at 50%, 100% and 200% in Pax, Sol and Knossos, with the cursor on the relay, jumps and the parking at
each size.

On 2026-12-18 the relays were played by hand with an Xbox controller, on a build without live travel. On the relay, the
A prompt read Plot Mass Relay Jump, and A pulled out to galaxy level. At galaxy level, B read Cancel and went back to
the relay. At cluster level and in system view, no B prompt showed. X read Exit and closed the map. The in-game tests of the same day ran the Enter key,
sent to the game window as key messages (they had pressed Enter on the relay since 2026-12-07). On the relay, Enter
pulled out to galaxy level as A does, in the same time: 0.51 s against 0.50 s, from the first line the mod logs for the
press to galaxy level. With the cursor on empty space it did nothing. At galaxy level it went back down to the relay on
your own cluster, and jumped on another cluster. The tests also ran the five clusters the test save has not opened, such
as the Local Cluster and Sentry Omega. None was drawn at galaxy level. Enter, A and a click where Sentry Omega would be,
and Enter where the Local Cluster would be, started nothing, and the Normandy stayed in its cluster. In the same
opening, Enter on an open cluster jumped there, with the relay movie.

The relay's place was tested in LE1 on 2026-11-23, in English, in the relay system of each of the 27 clusters (the
game's and the Spectre Expansion Mod's): an arrival, the cursor on the relay and the cursor on the star, at 75%, in
eight of them at 100% and ten at 200%, and in Hong and Utopia at 150% and 175% too. Each relay sat on its spot, the
cursor on it took the relay and not a planet, and none had to turn. A test edit that put a relay on a planet turned it
clear; with a turn limit too small for that, the relay stayed on the planet and the game log said so. Entering Utopia
from Asgard and picking Sol again started the ship clear of the relay. Not run: other languages, a real controller, and
the 50% and 125% sizes with the new places.

The system's edge was tested in LE1 on 2026-11-13, in the Pax and Strenuus systems, in English: the way out past the
circle, the side the ship starts on, a start after an arrival scene, Back in system view and in planet view, the map
closed and opened again, a trip through the relay, a hidden system that gets no arrow, Mass Relay under the relay
system's arrow banner, and the B prompt in system view. In Widow on 2026-11-23: the circle, the relay and the entry
measured from the Citadel's orbit, the parking at every size from 50% to 200% inside the circle, the way out past the
circle, entries from two sides at 75% and 200%, the edge turned on with the ship outside the circle (it waits until the
ship has been inside), Back from planet view, the map closed and opened again, the map's pause flag set by hand (a
pause from a game scene was not run), and Back closing the map. Widow is the only system its cluster shows, so it has
no arrow. Later that day, in Widow: the parking at 150% to 200% beside the relay on the star's side, entries from the
relay's side at 75% to 200% (and in Hercules at 200%) clear of the relay, the way out at 200% with the cursor over the
relay, and the circle drawn again when a planet the map hides was shown. Not run: the way out with the controller's
stick.

Where the map opens (the map opening again where the ship was left) was tested in LE1 on 2026-11-25, in English: docked
at the Citadel and at Noveria, and in space in Pax and Strenuus. The map opened again on the same spot, facing the same
way, in system view and in cluster view, with no pan. The spot also came back after a close at galaxy level (with the
pad's X close: Esc there goes back to the relay), with the cursor on the relay, and with a planet selected. The map
forgot the spot after a move to another system and after a jump. A spot past the system's circle was set by hand,
because flying out past Widow's circle leaves the system at once. The test found one fault, every time: after the map
opened at a dock, the planet's panel slid in over the map a moment later and stayed, with its Travel and Zoom Out
buttons. This version fixes it: a second test the same day opened the map 10 times at a dock, and the panel's text and
buttons showed in no frame. Its Zoom Out button could still fade out for a fifth of a second. That is fixed too, and a
third test showed it no more. Not run: the zoom sounds and the controller.

A close in a planet's view was tested in LE1 on 2026-12-02, in Sol, as after a landing on Luna. Before the fix the map
opened in Luna's view again after a close in Jupiter's. Now it opened in system view with the ship beside Jupiter and
Jupiter selected, and did the same for Saturn, Luna and Deimos, with the ship still on its way to the planet, and with
the planet at the edge of the selection's range. Luna's own view still came back after a close with nothing picked. The
controller's X was sent by script.

The controller's B and Esc were tested in LE1 on 2026-11-25, docked at Noveria, in English and French, with a jump to
Newton. B did nothing at cluster level, in system view with the circle and with the cursor on the relay, and the bar
showed no B there. Esc closed the map in those three places. At galaxy level after the relay, B and Esc went back to the
relay, and the bar read Cancel and Exit (Annuler and Sortir in French). In planet view, B and Esc went up to system
view, and B read Zoom Out. X closed the map at galaxy level, cluster level and system view. B and X were right after the
map closed and opened again, and after a jump. On the relay, the A prompt read Plot Mass Relay Jump (Saut cosmodésique
in French). With the mod's handler forced to fail ([Back at cluster level goes up to the
galaxy](#back-at-cluster-level-goes-up-to-the-galaxy)), B read Exit in system view and closed the map. The
controller's buttons were sent to the game as input events, and its bar was switched on by script. The same day the
rule was checked by hand with a real Xbox controller, and again on 2026-12-18, both times on builds without live
travel. Not run: the close sounds and the mouse.

The way down to the relay was tested in LE1 on 2026-11-25, in English, with frame captures and the mod's own trace.
Back with B and with Esc, a pick of your own cluster with the mouse and with A, jumps with the movie off and on, a jump
from Noveria's dock, and the relay at 50% and 200% all went from galaxy view, or the movie, straight into system view:
no frame showed cluster view, and none had the star in the middle of the screen. The tests ran in Pax, Utopia, Widow,
Hercules, Hong and Arcturus. The first visit to the Armstrong Nebula played Hackett's call at cluster level, then went
straight into the relay system's view. After each landing the view stayed still. The Hercules quest's highlight stayed
after the arrival, the map opened again where it was closed, the green circle came up and the ship could leave past
it, and Esc pressed four times during the zoom closed the map once the zoom had ended. In Widow, whose relay is close
to its star, the zoom starts nearer the relay, so it is short. The relay shows from the second frame of the zoom, and
the ship starts very small. With the game's zoom at galaxy level first, now the default, Back with B and a jump with
the movie off were tested the same way, about a second each; a pick of your own cluster takes the same way as Back.
The controller's buttons were sent to the game as input events. The sounds were checked by ear in game the same day.
On 2026-12-18 B on a real Xbox controller did the same by hand: it read Cancel at galaxy level and went back to the
relay. A game pause during this zoom was tested the same day (below).

The way into a system picked at cluster level was tested in LE1 on 2026-11-25, with frame captures and the mod's own
trace, against the version before it. The picks were Strenuus from Pax, Pax from Strenuus, Strenuus again from inside
it, Widow, Strenuus after leaving Noveria's dock (the undock scene and a call from Hackett came between cluster and
system view), and Strenuus after a planet view in Pax. In each, the ship was at its start spot from the first frame of
the system that the captures caught, and kept its place on the screen. Once the zoom ended, the view did not move. In
Pax, Strenuus and after the dock, the star never came nearer the middle than about a sixth of the screen's width. In
Widow the zoom is short, and the star starts about an eighth of the screen's width off. The version before showed the
star in the middle for most of that zoom, then cut to the edge and eased there. Also run: the way out past the circle;
Esc just after the zoom, which closed the map, and the map then opened again at the start spot; Esc during the zoom,
which did nothing, and the zoom ended as usual; B sent as a controller button, which did nothing; the new zoom turned
off, which gave one cut and no easing; and the edge turned off, which gave the game's own zoom. An arrival after a
jump, the way back from a planet view and the map opening in system view were as before. The game ran at about 21
frames a second in these tests and the captures caught about 13, so a single frame could fall between them. A travel
that starts a plot conversation was played by hand the same day, and the ship was at its spot from the start.

On 2026-12-18 a system picked by hand with A on an Xbox controller zoomed in smoothly, with no camera jump.
The in-game tests of that day paused the game for 3 seconds in each half of this zoom and of the way down to the
relay, as the Steam overlay pauses it: they sent the game's own event for an outside screen opening over it, the one
the overlay sends, then the event for its close. Each zoom stood still during the pause, then ended as usual, on the
ship at its start spot or parked beside the relay, with no cut. Esc during both zooms did not pause the game or close
the map in the middle of the zoom. Taking the focus from the game window during both zooms, then giving it back before
the zoom ended, did not pause the map either. Not run: a real Steam overlay.

Leaving a dock was tested in LE1 on 2026-12-04 and 2026-12-05, with frame captures and the mod's log. Esc left the dock
at the Citadel, Noveria and Feros. The screen went black about half a second after the press, with no frame of system
view before it. The map came back about 18 seconds after the press and settled in the dock's system view within about a
second, with no planet panel and no Land button. A jump through the relay afterwards played the relay movie only, about
9 seconds from the pick. The Zoom Out button and the controller's B, both sent by script, left the dock too. On the
first test, B's return showed Land on the controller's A for about half a second while the map zoomed out. This version
hides A until that zoom has left the planet's view, and a second test showed no Land. Also passed: X closing the map
with the ship docked, and Esc followed by X a tenth of a second later (the map closed, still docked); Enter, A and Y
doing nothing; the map closed on the first frame of system view, with Shepard standing in the CIC; a save made after
leaving the dock, loaded at a new start (the airlock locked, the map in Widow's system view, Land offered on the
Citadel); a Land on the Citadel that docked the ship again, and a second departure after it; Esc during the scene with
Pause Anytime installed, whose pause screen held it for 41 seconds before it ended as usual; the scene with the game
window in the background; French and Russian; and each case where the mod leaves the ship docked, forced in a running
game. On 2026-12-05 these passed too: thirty presses of Esc in a row (one scene, then undocked); X pressed every 0.3
seconds after Esc (an X before the zoom closed the map with the ship still docked, and later ones did nothing until the
map had settled in system view); and the Mass relay movie setting off (the scene played, and a jump afterwards played
no movie). The game crashed once, a few seconds after a Land on the Citadel had docked the ship again and three minutes
after the scene had ended. The mod logged nothing before it, and the cause is not known.

One rare case takes another path. If the game stalls just as the zoom out starts, the mod starts the scene from system
view, where the game accepts X for a moment. Twelve tests forced this case on 2026-12-05, eleven at the Citadel and one
at Noveria. Four times X closed the map as the scene started: the scene played to its end, Shepard was back in the CIC,
and the Normandy was no longer docked. The other presses of X, from a few hundredths of a second to 12 seconds into the
scene, did nothing, and the map came back undocked.

On 2026-12-18, at Noveria's dock, B on an Xbox controller left the dock by hand, and so did a click on the Zoom Out
button with the mouse. X closed the map with the ship still docked. The in-game tests of the same
day took the focus from the game window twice during the scene, as an Alt+Tab does. The first time it went away a
little over a second into the scene and came back about three and a half seconds later, while the scene still played.
The second time it went away about three seconds before the scene's end and came back about two and a half seconds
after the map had returned. The scene played to its end without a stop, the map came back on time over Pax with the
ship undocked, and the map worked as usual afterwards. The game ran in a window, which a helper of the test minimized
and restored; no key was pressed. Not run: a real Alt+Tab key press, a full-screen game, and the Steam overlay during
the scene.

The lockdown was tested in LE1 on 2026-12-08 and 2026-12-09, in English, with its story flag set by script: in a test
game at the Citadel's dock (the relay in Widow), in the Pax cluster (picks of Strenuus with Enter and with a click sent
by script, and the game's own travel question, answered No), and with the lockdown started at galaxy level; and in a
career game, where a pick of a cluster only zoomed in and the travel question never showed. Each time the ship stayed
where it was. The error sound started each time, but the game was muted, so nobody heard it. On 2026-12-09 a real
save from the first lockdown, before the first departure, was loaded: the game's own console refused the map, so the
mod had nothing to refuse. On 2026-12-18 a real save from the lockdown after Virmire was loaded on the Citadel: the
game kept Shepard from reaching the Normandy, so again the mod had nothing to refuse. Not run: the mod's refusal with a
real save, the error sound heard, a real mouse click and a real controller.

The A prompt after the map opens again on the relay was tested in LE1 on the same days, in English: in the in-game
tests and in a career game at Pax and Widow, A read Plot Mass Relay Jump from the first frame the test read it. On
2026-12-09, in a French career game, A read Saut cosmodésique from a quarter of a second after the map came back on the
relay to the end of the six seconds checked. The controller's buttons were sent by script, and with no controller
connected its bar was shown by script for the picture. On 2026-12-18 a real Xbox controller showed Plot Mass Relay
Jump on the relay, by hand. Not run: a reopen on the relay with a real controller.

## Where the map opens

Close the map in system view or cluster view, and it opens there again, with the ship on the same spot and facing the
same way. You may see the game's own view for one or two frames before the map jumps to your spot. If you close the
map at galaxy level, it opens at the last spot the ship had in a cluster or a system.

Docked, the map always opens in the view of the dock's planet, as in the normal game, because Zoom Out there leaves
the dock ([Leave a dock](#leave-a-dock)).

If you close the map in the view of a planet you picked (X on the controller), it opens in system view with the ship
at that planet.

After a travel the map opens where the game puts it. A travel is a move to another system, a jump, or a landing.

Your saves keep the spot. The mod writes it into the game's story values each time the map closes, so a save made after
that holds it, the mod's own autosaves included ([Autosaves](#autosaves)). Load such a save, and the map opens on that
spot, as long as the ship has not travelled since the spot was taken. A save from v1.5.1 or before holds no spot.

This was tested in LE1 on 2026-12-09, in a career game in English, by loading the mod's own autosaves, both in the
running game and after a fresh start of the game. The saves came from a close in system view and in cluster view, a
close with X in a planet's view, an arrival in another system, and a close from Better Normandy Cockpit's seat. Each
time, the map opened on the saved spot, facing the same way. After the ship docked at Noveria, the save held no spot,
and the map opened where the game puts it. An older save of the same career, made before this version, and a save of
another career also gave the game's normal opening.

Going back to the spot plays the map's zoom sound once for each level it moves: none when you left the ship in system
view, one to cluster view, and one more when the map opened in a planet's view after a landing. This has not been
tested in game yet ([What was tested](#what-was-tested)).

## Mission lines

Small blue boxes under the names on the map list the missions that wait there. They are the boxes of the relay's Mass
Relay line. The words are the game's own: each box reads the journal's title for the mission's current step, so the
boxes follow your language with no translation.

The boxes are off by default. To turn them on, open the mod's settings page ([Settings](#settings)) and pick the
Mission lines row, right under Mass relay movie, so that it reads On. The boxes show the next time you open the map.

- At galaxy level, the boxes hang under the name of each cluster where a mission waits.
- At cluster level, they hang under the name of each system where a mission waits. Under the relay system they come
  after Mass Relay and the planet's line, such as Pax, Mass Relay, Noveria, then Noveria: Peak 15.
- In system view, the banner of each green arrow at the edge carries the missions that wait in the system it points
  to.

A place shows at most three boxes, and the place under the cursor up to six; an arrow shows at most two. When more
missions wait, the last box reads +2 more, +3 more, and so on. Missions from the journal's Missions tab come first, then
assignments. A title too long for the widest box is squeezed sideways to fit. Where the map draws no name for a place
that has missions, the mod draws the place's name in a blue box of its own, with the missions under it.

A mission shows only where the game's map would let you go: on a planet you can land on, in a system the map shows.
The boxes follow the game. A mission that a call on arrival gives you is there when the map comes back, and a finished
one is gone within about two seconds. The boxes hide while the map zooms and during a live flight. In the Live Travel
tab, the line about your pick comes first under the name, and the place's boxes move one row down.

The mod knows where 76 of the journal's quests wait: the game's own, Bring Down the Sky's, the LE1 Community Patch's
and Pinnacle Station's. A quest that waits on the Normandy or in many places at once, such as a collection, has no box,
and neither have other mods' quests. Galaxy Map Trackers writes words under the map's names; no box repeats those
words. The two mods were run together on 2026-12-18 (below).

The mission lines were tested in LE1 on 2026-12-08 and 2026-12-09, in English: in the in-game tests, with a Noveria
mission given by script, at galaxy and cluster level and on the arrows at the edge; and in a career game, where Pax
showed Noveria: Peak 15 and Noveria: Matriarch Benezia under its Mass Relay and Noveria lines, and Strenuus showed
Missing Person. After a jump and after a move to another system, the mission that the arrival's call gave got its line
(checked through the mod's log). Turned off, no box showed. With the boxes on, a frame took no measurable extra time
(5.723 ms on, 5.724 ms off, at about 175 frames a second).

On 2026-12-09 pictures of a career game showed the boxes at galaxy level, at cluster level with the cursor on a system
and off it, and on the arrow from Strenuus to Pax, which read Pax, Mass Relay, Noveria: Peak 15 and Noveria: Matriarch
Benezia. A +2 more box showed under Widow at cluster level and under the Serpent Nebula at galaxy level. The boxes
lined up with the game's own lines, such as Mass Relay and Citadel, and overlapped nothing. None stayed on the screen
during a relay movie, a zoom out or a close. The Mission lines row read On; Off took every box away at cluster level
and in system view, and On brought them back. In Russian and Japanese games the boxes showed the journal's titles in
those languages, and a long title was squeezed and kept its left edge. Not run: French, German, Italian, Spanish and
Polish, and a +N more box on an arrow (no system in the test career had more than two missions behind one arrow).

On 2026-12-18 an in-game test ran the mod beside Galaxy Map Trackers 1.3, with the boxes on. It gave the game three
missions in the Horse Head Nebula, two of them ones Galaxy Map Trackers names too, so that a name could show twice:
Noveria: Quarantine at Noveria, Missing Person in Strenuus and UNC: Hostile Takeover in Fortuna. The ship jumped through
the relays to Attican Beta and back. At galaxy level, the Horse Head Nebula showed Galaxy Map Trackers' Missing Person
with the mod's Noveria: Quarantine and UNC: Hostile Takeover boxes under it, and after the jump Attican Beta showed UNC:
Lost Module once. At cluster level, with the cursor at each of five spots, Pax showed Mass Relay, Noveria and Noveria:
Quarantine, Strenuus showed Missing Person and Fortuna showed UNC: Hostile Takeover, each once. In the Pax system after
the jump back, no label over Pax named another place or its mission: UNC: Hostile Takeover, the name v1.5 put over Pax,
hung only under the arrow to Fortuna. The test read the words under each of the map's names and the mod's boxes, not
the names themselves, and counted a label wherever it was, on the screen or not. The Pax view was checked only that
way: its picture, taken more than a minute after the landing, shows only part of the labels. Neither mod logged a
script error. The test used a build made a few hours before the full test run's, with the same scripts.

## Autosaves

The mod makes the game's own autosave at three moments, as Mass Effect 2 does:

- When the map opens, about half a second after it stands still.
- When the ship reaches another system with the map open, about half a second after it has landed there and the map
  stands still, after any call or relay movie. Flying out past the green circle and picking the same system again is
  no arrival, and neither is leaving a dock, as the ship stays in the same system.
- When the map closes, about half a second after the close, once Shepard can move again.

To turn these three off, open the mod's settings page ([Settings](#settings)) and pick the Map autosaves row, right
under Mission lines, so that it reads Off. The game still makes its own autosaves, such as the one when the ship docks,
and the map still opens where you left the ship.

The game's small saving box shows for about a third of a second with each one. The game keeps one autosave for each
career, so each of these replaces the last autosave, the game's own included. While you hold the mouse button to fly,
the save waits until you let go: a save that came during a mouse flight stopped the ship until the next press.

No save is made:

- when the Map autosaves row reads Off;
- when the game's own Autosave option is off;
- during the relay movie: the jump's save comes once the ship is parked in the new cluster. A save made during the
  movie would hold the new system too early, and in a test it loaded with no music;
- when the map closes for a landing: the game saves on the planet;
- in a game loaded from a developer save, which belongs to no career;
- while a conversation or a cutscene runs, or while the game refuses a save. The close's save waits up to six seconds
  for that, then gives up.

A save made with the map open loads with Shepard at the map's console and the map closed, as every LE1 save does. Such
a save also holds the map's music and leaves some of the ship's rooms unloaded. Right after the load, the mod puts the
ship's music back and runs the map's own close step, which brings those rooms back. The map then opens on the ship's
spot ([Where the map opens](#where-the-map-opens)).

The autosaves were tested in LE1 on 2026-12-08 and 2026-12-09, in a career game in English: the save on open; on
arrival, from Pax to Strenuus and back, and after jumps with the relay movie on and off (nothing written during the
movie, the save after the landing); none on a pick of the ship's own system or on leaving a dock; on close, with Esc in
Widow's system view and with the controller's X in Noveria's planet view; and none with the Autosave option off. In ten
rounds of picks made right as a save was written, every pick travelled and no box stayed on the screen.

On 2026-12-09 the saves were loaded, both in the running game and after a fresh start of the game. A save made with
the map open loaded with Shepard at the console and the ship's own music. The rooms the map had unloaded came back, and
the elevator and the comm room worked as usual. A close save loaded with Shepard where the map was left, out of any
cutscene: in the cockpit after a close from Better Normandy Cockpit's seat. Each time, the map then opened on the saved
spot. Quitting the game with the map open wrote no save. When the ship docked at Noveria, the mod made no save, and the
game made its own on arrival. Enter and the controller's A worked while the saving box showed, and nothing stuck. The
mouse pointer moved across the box, and a left button held down across it was not lost: the ship, which sat on a
planet, waited its usual quarter second, then flew. On 2026-12-18 a save that came while the ship already flew with the
mouse stopped the ship until the next press. A save now waits while the left button is down. Tested by hand the same
day over six arrivals in four systems, the ship kept flying with the button held, and in a recorded flight the save came
half a second after the button was let go.

## Controls

These controls work at cluster level and in system view. With Better Normandy Cockpit they are the controls of the
Instant Travel tab. The Live Travel tab has its own ([Set a course](#set-a-course)).

### Mouse

| Input | What it does |
|---|---|
| Move the mouse | moves the arrow pointer |
| Hold the left button | the ship flies toward the arrow |
| Let go of the left button | the ship comes to a stop |
| Click the left button | selects what is highlighted |
| Click the Enter Orbit button | does what the button says |

The arrow appears on the ship when you start to move the mouse. It appears there again each time you move to another
level of the map. It moves like a desktop pointer without acceleration and stays on the screen.

While you hold the left button, the ship flies toward the arrow. The further away the arrow is, the faster the ship
flies, up to its top speed. It slows down as it gets close to the arrow, as if you eased a controller stick back. The
Flight speed setting changes how fast it flies.

A click is a press shorter than 0.25 s. It selects what is highlighted under the ship, as a click does in the normal
game. A longer press only flies the ship. When the ship is on something a click selects, it waits 0.25 s before it
flies, so a click does not move it. Anywhere else it sets off at once, and a click makes a short move. A stutter in the
game does not turn a click into a flight.

### The Enter Orbit button

The button shows at the bottom centre of the screen when the ship is on something you can enter. It offers what the
controller prompts offer there:

| Button | When it shows |
|---|---|
| Enter System | at cluster level, on a system |
| Enter Orbit | in system view, on a planet |
| Scan | on something you have not scanned yet |
| Plot Mass Relay Jump | in system view, on the mass relay |

The button does not show on things you cannot enter, such as an asteroid belt. It also hides while the map zooms from
one level to another.

A click on the button counts when you let go on it, however long you hold it. If you move the arrow off the button
before you let go, nothing happens. A press on the button never flies the ship.

It is the game's own button, the one LE1 shows in planet view, in the game's Domyouji font. Under the arrow it turns
brown and gold and its words turn white, as on the game's other buttons. With Myriad Pro Begone, which uses Domyouji
across the interface, the button matches the rest of it.

#### Languages of the button

The words are the ones Mass Effect 2 uses in each language. The mod follows the game's text language.

| Language | Enter System | Enter Orbit | Scan |
|---|---|---|---|
| English | Enter System | Enter Orbit | Scan |
| French | Entrer dans le système | Entrer dans l'orbite | Scanner |
| German | System anfliegen | Umlaufbahn anfliegen | Scannen |
| Italian | Entra nel sistema | Entra nell'orbita | Scansione |
| Spanish | Entrar en el sistema | Entrar en órbita | Explorar |
| Polish | Przejdź do układu | Wejdź na orbitę | Skanuj |
| Russian | Вход в систему | Выход на орбиту | Сканирование |
| Japanese | 星系に進入 | 軌道に入る | スキャン |

The longest words, such as the French Entrer dans le système, make the button a little wider.

The relay's banner and its button use Mass Effect 2's words too:

| Language | Banner | Button |
|---|---|---|
| English | Mass Relay | Plot Mass Relay Jump |
| French | Relais cosmodésique | Saut cosmodésique |
| German | Massenportal | Massenportal-Sprung |
| Italian | Portale galattico | Pianifica salto |
| Spanish | Relé de masa | Fijar destino en el relé |
| Polish | Przekaźnik masy | Skok przez przekaźnik |
| Russian | Ретранслятор | Применить |
| Japanese | マス リレイ | マス リレイを使用する |

Only the English and French words were seen in the game.

### Controller

Y is the game's own Scan. With Better Normandy Cockpit, RB goes to the Live Travel tab and LB back to Instant Travel. A
on the relay pulls out to galaxy level. B works as in the [Back](#back) table. Where B does nothing, the bar at the
bottom of the screen shows no B.
At galaxy level after the relay, B reads Cancel and X reads Exit. On the relay, the A prompt reads Plot Mass Relay Jump,
also when the map opens again with the cursor on the relay, unless the Normandy is locked down
([Locked down](#locked-down)).

The stick moves the map cursor, and the ship follows it. The Flight
speed setting changes how fast the stick moves the cursor. At 100%, the map cursor moves at a little over half its
speed in the normal game at cluster level, and at about three quarters of it in system view. 200% at cluster level
and 125% in system view are close to the normal speed. In system view the stick should take the ship out past the
green circle as the mouse does, but that was not tested.

When you move the stick, the arrow hides until you move the mouse again. As soon as you touch the controller, the game
shows its controller prompts and the Enter Orbit button hides. A click or a key press brings the button back, but a
mouse move alone does not.

### When the arrow and the button hide

- While another window is open on top of the map, such as a message box. The left button then works as in the
  normal game, so you can click that window.
- In planet view, and at galaxy level in Instant Travel. The mouse and the left button work there as in the normal game.
  In the Live Travel tab the arrow shows at galaxy level too.
- During a live flight the arrow stays, for the tabs and Arrive Now, and the button hides.
- After you use the controller, as described above.

## Sound

A whoosh plays each time the ship sets off. While the ship flies, an engine and a drive play. They get higher and louder
as the ship goes faster, and they fade out when it stops. These map sounds fade out when you close the map.

During a live flight inside a system, you hear the same engine and drive in the cockpit. The sound fades as you slow
down, leave the cockpit, or return to the map.

During a relay jump of a live flight, the charge sound takes over. It continues when you close the map and fades away
inside the tunnel. **Flight sound volume** adjusts the engine, drive and relay in both views.

## Settings

### Open the settings

Pause the game, open Mod Settings and pick Galaxy Map Normandy. Mod Settings is the Mod Settings Menu of the LE1
Community Patch, and the mod's row is on its first page.

### The settings page

The page has Flight sound volume first, then Mass relay movie, Mission lines, Map autosaves, Mass relay size, four
settings for cluster level, the same four for system view, and Restore defaults. With Better Normandy Cockpit
installed, a Trip pace row comes after Mass relay size. The rows carry the level in their names, such as Cluster: flight
speed and System: flight speed. Each setting shows its value on the right, such as 100% or On.

| Setting | What it changes |
|---|---|
| Flight sound volume | how loud the engines and relay charge are on the map and in the cockpit |
| Mass relay movie | On or Off: whether the relay movie plays when you pick another cluster at galaxy level |
| Trip pace (only with Better Normandy Cockpit) | the speed of the next live flights inside systems, from 75% to 275% in steps of 25, then 400%, 600%, 800%, 1000% and 1200% |
| Mission lines | On or Off: whether the blue mission boxes show ([Mission lines](#mission-lines)) |
| Map autosaves | On or Off: whether the mod autosaves when the map opens, on arrival in another system and when the map closes ([Autosaves](#autosaves)) |
| Mass relay size | the size of the mass relay in system view |
| Flight speed | how fast the ship and the map cursor move |
| Turn rate | how fast the ship's nose turns toward where it flies |
| Ship response | how closely the ship follows the map cursor |
| Ship size | the size of the ship |

Flight speed works for the controller and the mouse alike. What is selected follows the map cursor, so it moves at
the flight speed too. In system view the camera follows the ship, so a higher flight speed also moves the view faster.

With a low ship response, the ship glides behind the map cursor. With a high one, it stays on the cursor.

### Steps and Restore defaults

Each setting opens a list of steps: 50%, 75%, 100%, 125%, 150% and 200%. 100% is the mod's default and is
marked (default). For the flight speed, 100% is slower than in the normal game. The step in use is green and marked
Current, and the list opens on it. Pick a step to use it. Back returns to the settings page.

Flight sound volume has its own list, from 0% to 140% in steps of 10%. 0% turns the flight sound off.

Mass relay size has its own list too, from 50% to 200% in steps of 25%.

**Mass relay movie**, **Mission lines** and **Map autosaves** have no list: pick the row to switch it between On and
Off. Mass relay movie and Map autosaves are On by default, and Mission lines is Off. With Map autosaves Off, the mod
makes no autosave, also when a live flight arrives with the map open. The game still makes its own.

**Restore defaults** is the last row of the page: scroll down for it. It sets the speed, size, response, sound volume
and trip pace to 100%, turns the mass relay movie and the map autosaves on, and turns the mission lines off.

### Languages of the pages

The pages follow the game's text language: English, French, German, Italian, Spanish, Polish, Russian or Japanese. The
mod's name, on its row in Mod Settings and at the top of its pages, follows the language too, but no language has a
translation of it yet, so it reads Galaxy Map Normandy. The percents follow the language as the game writes them:
French shows 100 %, the other languages 100%. No native speaker has reviewed the translations. The Mission lines row
and the +2 more box read in English in every language for now (seen in a Japanese game on 2026-12-09).

A translation mod can replace every word of the pages, the Enter button and the relay's banner. The string ids and the
files are in [translating.md](translating.md).

### Where your choices are kept

The mod keeps your choices in the game's gamer profile. This is the file `Save\ME1\PROFILE\GamerProfile.pcsav` in
`Documents\BioWare\Mass Effect Legendary Edition`. So your choices are the same for every career and every save. The mod
writes the file as soon as you pick a step, one of the three On or Off rows or Restore defaults. It does not write it
when the game in play has no career in the profile, as with a game loaded from a developer save: the choice then holds
until the game closes.

Your choices apply the next time you open the galaxy map.

## Known issues

- In system view the game's camera follows the cursor. The ship stays near the middle of the screen while the system
  moves under it. Mass Effect 2 keeps that view still.
- What is selected follows the map cursor, which the mod hides. The ship eases after the cursor, so on a fast move the
  highlight can change a moment before the ship gets there.
- Over a bright nebula, as in the Widow system, the relay's long streak hardly shows.
- The jump of v1.5 was run with two clusters of the Spectre Expansion Mod, and the mass relays with one. Galaxy Map
  Trackers (LE1) worked before v1.5. With the jump, v1.5 could show one of its mission names over the Normandy's
  system, such as "UNC: Hostile Takeover" over Pax. v1.5.1 hides that wrong label, tested in the game with Galaxy Map
  Trackers 1.3. v2.0, which has no live travel, was run with Galaxy Map Trackers 1.3 on 2026-12-18, with jumps
  through the relays and the mission lines on: each mission showed once, and none over the wrong place
  ([Mission lines](#mission-lines)). A build with live travel, from before the map had tabs, was also tested with Galaxy
  Map Trackers installed, including travel through two relays, route previews and the mission boxes. Other galaxy map
  mods have not been tested.
- At galaxy level, the mission boxes of a cluster near the right edge of the screen can run past it, as Hades Gamma's
  did in a test. Move the view to read them.
- At a dock, keyboard and mouse cannot close the map in the planet's view without leaving the dock: Zoom Out is the
  only way out of that view. The controller's X closes the map with the ship still docked.
- If you remove the mod, an autosave it made with the map open still holds the map's music and leaves some of the
  ship's rooms unloaded. After you load it, the galaxy map's music plays on the ship. Open the map at the console and
  close it once to put both right. Seen in a test with a build that did not yet repair this.

## If something is wrong

Close the game before you change anything in ME3Tweaks Mod Manager (M3).

### No ship on the map

The ship shows only at cluster level and in system view. If the orange ring shows there instead (the Live Travel tab
shows it on purpose), the game did not load the mod. The LE1 Community Patch loads it with the Normandy, through its
Sideloader, and the mod needs version 2.0 or later. In M3, select your LE1 game, click Manage Target and check that
`DLC_MOD_GalaxyMapNormandy` and `DLC_MOD_LE1CP` are both installed. Then install the mod again.

### No Galaxy Map Normandy row in Mod Settings

If you find no Mod Settings when you pause the game, the LE1 Community Patch is missing. Install version 2.0 or later.
If Mod Settings opens without a Galaxy Map Normandy row, install the mod again with M3.

### A setting changes nothing

Your choices apply the next time the map opens. Close the map and open it again.

### No arrow or no Enter Orbit button

Move the mouse to bring the arrow back. After you use the controller, click or press a key to bring the button back.
The button shows only when the ship is on something you can enter, or on the mass relay. Both hide while another
window, such as a message box, is open on the map.

### No tabs on the map

The Instant Travel and Live Travel tabs show only with Better Normandy Cockpit installed, in a version with live travel.
In M3, check that it is installed in your LE1 game. They also do not show at a dock, in a planet's view, or in an
opening where [the mod could not take over Back and Select](#back-at-cluster-level-goes-up-to-the-galaxy).

With a logger ASI, the game log has a line that starts with `Live: link`. When it contains `LK_NoCockpit`, the mod did
not find Better Normandy Cockpit, or found a version without live travel. When the tabs come up, the log has a line that
starts with `Tabs: shown`.

### Picking a cluster only zoomed in

The jump did not start, and the map works as in the normal game: pick a system there to travel, with the game's
prompt. With a logger ASI, the game log has a line that contains `Jump to Active_World` or `No system to arrive at`.

### Back at cluster level goes up to the galaxy

In that opening of the map, the mod could not take over Back and Select, so they work as in the normal game: Back goes
up to galaxy level, and picks there are the normal game's. Another mod that uses the same handler number on the map
would cause this. With a logger ASI, the game log has a line that contains `Sink:`. This case was tested by forcing it
in a running game. A click on the relay should still pull out to galaxy level, but that was not tested.

Without that handler the mod cannot tell B from Esc. In system view with the green circle, both close the map, and B's
prompt reads Exit. With a logger ASI, the game log then has a line that contains `Pad B: closes the map, as Esc does`.
B was tested this way on 2026-11-25, by forcing the case in a running game.

### No green circle in system view

Without the circle, Esc and B in system view go up to cluster level, as in the normal game, so you can still leave the
system. With a logger ASI, the game log has a line that contains `fail open` when the mod tried to make the circle and
could not. This case was not tested.

### The map opens where the game puts it

The map opens where the game puts it after any travel, and after you load a save made before the ship last travelled, or
made with v1.5.1 or before. Otherwise, with a logger ASI, the game log has a line that contains `Spot:` and `fail open`
that says why the spot was not put back. A test saw that line when the mod's wait for the map was set to 0 seconds.
After a load, a line that starts with `Spot: the save's spot` says why the spot in the save was not taken.

### No mission boxes

The boxes are off until you turn them on. Check that the Mission lines row reads On, and that the journal has a
mission whose place the map lets you reach ([Mission lines](#mission-lines)). With a logger ASI, the game log has lines
that start with `Missions:`. One that contains `draws none` says why the boxes are off.

### No autosave from the map

The Map autosaves row of the mod's settings page must read On, the game's own Autosave option must be on, and the game
must belong to a career. With a logger ASI, the game log has a line that starts with `Autosave:` for each save the mod
decided on, and says whether it was written, and if not, why.

### Zoom Out did not leave the dock

If Zoom Out at a dock went up to system view with the Normandy still docked, the mod did not start the scene of it
leaving, and the map worked as in the normal game. The ship then leaves dock at your next travel, as in the normal game.
With a logger ASI, the game log has a line that starts with `Undock:` and says why, such as the game's lockdown or
another mod's change to the map's travel scenes. The map keeps no spot while the ship is docked, so it opens in the
planet's view again next time, and Zoom Out tries again.

### The planet's panel stays over the map

After a landing, when the map opens on your spot from the planet's view, the planet's panel, with its buttons, should
not show. If it does, Esc still closes the map. With a logger ASI, the game log has lines that start with `Spot:` and
say whether the mod saw the panel come and removed it. Please report it ([Report a problem](#report-a-problem)).

### Report a problem

Open an issue on [GitHub](https://github.com/Maxgoods62/mele-galaxy-map-normandy/issues) with the Bug report form.
Give the mod version, the Community Patch version and your other mods. For an install problem, add the M3 log (Help >
Mod Manager Logs & Game Diagnostics). For a problem in the game, a screenshot helps.
