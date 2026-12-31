# Changelog

The builds under "Development builds" were made for testing between 2026-10-28 and 2026-11-06. The last of them, v0.27,
became v1.0 with the changes marked v1.0 in that list. The version number is `modver` in `mod/moddesc.ini`.

## v2.1 (not released yet)

With Better Normandy Cockpit installed, in a version with live travel, the galaxy map has two tabs at the top centre:
**Instant Travel** and **Live Travel**. LB and RB on a controller, F on the keyboard or a click on a tab change between
them. Without Better Normandy Cockpit there is no tab and no live flight, and the map works as in v2.0.

Instant Travel is the same map as without the cockpit mod. Plot Mass Relay Jump and a pick of another cluster jump
through the mass relay: the relay movie plays, or no movie with **Mass relay movie** off. A pick of another system in
your cluster takes you there at once. Y is only the game's own Scan.

In Live Travel you pick a planet, a star system or a cluster, and A, Enter or the **Set Course** button sends the ship
there in real time. The game's own orange ring is the cursor there, a line under the picked name gives the flight time,
and an orange dotted line shows the route. A star system means a spot by its star, and a cluster means its mass relay.
Y, Page Down or **Zoom In** looks closer. B, Page Up or **Zoom Out** goes one view back. X on a controller or Esc closes
the map. Changing tab never sends the ship anywhere.

You can walk around the Normandy during the flight, or watch it on the map or through the cockpit windows. On the map a
box under the tabs shows the place and the time left. **Arrive Now** (Y, R or its button) puts the ship at her
destination as soon as the map stands still. LB, F or a click on Instant Travel stops the ship where she is and gives
her back to you. Inside a tunnel or a relay jump she stops at the exit. Until you close the map, RB, then A, sends her
on again.

A flight can cross other systems and clusters. Each relay crossing takes the ship
through the host system. Only the destination runs the normal arrival, even with the map closed.

The Normandy comes around the ring end of each mass relay and flies alongside the arms
before every live jump. The system view follows the ship to the tips. The turn and the burst
of speed into the tunnel take five seconds in total. Setting a course to the relay itself
parks the ship beside it. When a flight between systems leads into a relay approach,
the cockpit shows the relay at its proper size and angle as the tunnel opens.

The original stereo relay sound plays during a live jump.
It follows the ship across the map and cockpit views and resumes after a hold.
**Flight sound volume** also adjusts the relay and the new cockpit engine sound on local flights.

A new setting, **Trip pace**, changes the speed of live flights inside systems, from 75% to 1200%. Its row shows only
with Better Normandy Cockpit. Above 100% the ship flies the same course as at 100%, up to that many times as fast. It
still starts, stops and meets a relay gently, and tunnels and relay jumps keep their length.

A flight to the Citadel ends in the dock. When the ship arrives, the screen fades to black and the game's docking
scene plays, whether the map is open or closed. The landing waits for a conversation, a menu or a pause to end. A flight
you stop on the way does not dock. Saves made on the way or in orbit keep the landing. If the story does not let you
land, the ship stays in orbit.

If you remove Better Normandy Cockpit during a flight, the saved flight is forgotten and the ship is in the last system
she reached.

With v2.0's **Map autosaves** setting off, a live flight makes no autosave either when it arrives with the map open.
This has not been run in the game yet.

For translators: live travel adds the ids 74220038 to 74220040, 74220043, 74220045 to 74220048, 74220051, 74220056,
74220057, 74220080, 74220081, 74220085, 74220086 and 74220088 to 74220090, and 74220022 has new English text. See
[the full list](docs/translating.md). A translation mod made from an earlier version lacks the new ids: build its files
again from this version's.

What the mod loads at game start, its classes and its strings, takes about 276 KB instead of v2.0's 286 KB (measured on
2026-12-31: 267,565 bytes of classes and 8,240 of strings in Japanese, the largest language). The code that draws the
relays now loads with the Normandy's levels, as the mission lines' code already did, and live travel's code only when
Better Normandy Cockpit is installed.

## v2.0 (2026-12-24)

The mass relays work as in Mass Effect 2 and 3: a cluster's relay is the only way out of it.

- Each cluster has one mass relay, in one of its systems. In that system's view, the relay is LE1's relay model, with
  its two rings turning through a blue glow in its hub and a faint long streak, under a Mass Relay banner. With the
  cursor on it, the banner turns orange and the Enter Orbit button reads Plot Mass Relay Jump. Select it, and the map
  pulls out to galaxy level in half a second. Pick another cluster to jump there: the relay movie plays, and the map
  comes back in system view, with the ship parked beside that cluster's relay. In v1.5 galaxy level was open from
  anywhere, and the jump arrived at cluster level.
- The relay sits where Mass Effect 2 and 3 put it: right of the star on the screen, a little past the outermost planet
  (1.15 times the widest orbit; in nine systems that Mass Effect 3 also has, about as many widest orbits out as there).
  Widow's relay now sits a little past the Citadel, instead of twice as far out. Where a planet would be in the way, the
  relay turns off it. Tested in LE1 on 2026-11-23 in the relay system of every cluster at 75%, in eight of them at 100%
  and in ten at 200%, and in Hong and Utopia at 150% and 175% too.
- The relay sits on its own orbit line, as in Mass Effect 2: a line round the star through the relay, in the colour
  and width of the map's own orbit lines, lit while the cursor is on the relay as a planet's line is. Widow has none, as
  in Mass Effect 2, which draws none in a system with a nebula. Mass Effect 3 shows no such line.
- At galaxy level after the relay, Back or a pick of your own cluster takes you back down to your relay, with no movie.
- The way down to a relay works as in Mass Effect 2. After Back at galaxy level, a pick of your own cluster, or a jump
  with the relay movie off, the map zooms toward the cluster for half a second, then cuts straight into the relay
  system's view, about a second in all; after the relay movie it cuts at once. The view zooms straight in toward the
  relay with the ship already parked beside it, the star stays off the middle of the screen, and the view then stays
  still. Before, the map showed cluster view for about 0.3 s, then a system view
  centred on the star, then moved the camera and the ship to the relay at once. The first visit to the Armstrong
  Nebula still stops at cluster level for Hackett's call, as in the normal game. Tested in LE1 on 2026-11-25 with Back,
  picks of your own cluster and jumps, from Noveria's dock and in space, in six systems and at relay sizes of 50% and
  200%. The sounds were checked by ear in game the same day. On 2026-12-18, by hand with an Xbox controller, B at
  galaxy level read Cancel and went back to the relay.
- Esc at cluster level closes the map. Before, it went up to galaxy level.
- A system's edge, as in Mass Effect 2: a thin green circle round the system, half as far again as the widest orbit the
  map shows, with a green arrow on it toward each other system of the cluster that cluster view shows, under a blue
  banner with that system's name (and Mass Relay under the relay system's name). Fly the ship past the circle and the
  map zooms out to cluster view, the ship on the system it left. A system entered from cluster view starts with the ship
  just inside the circle, on the side of the system it came from. Esc in system view closes the map; Back in planet
  view still goes up to system view.
- In Widow the circle, the start spot and the relay measure from the Citadel's orbit, the widest the map shows. The
  map's own widest orbit there comes from a placeholder row it never draws, twice as far out. After a jump the ship
  parks inside the circle at every relay size, from 150% a little round the relay on the star's side.
- A system entered from cluster view starts with the ship clear of the whole relay, not only of the area where the
  cursor takes it, so the ship no longer touches the foot of a big relay.
- A system picked at cluster level opens as in Mass Effect 2: the view zooms straight in on the ship, already at its
  start spot by the green circle, with the star off the middle of the screen and the circle and arrows there from the
  start, then stays still. Before, the system showed centred on the star for about 0.2 s, then the ship and the view
  jumped to the edge and the camera eased there. Tested in LE1 on 2026-11-25 in Pax, Strenuus and Widow, from
  Noveria's dock and in space, after a planet view, with a pick of the system the ship was in, and played by hand
  through a travel that starts a plot conversation. In Widow, a small system, the zoom is short. On 2026-12-18 a system
  picked by hand with A on an Xbox controller zoomed in smoothly, with no camera jump. The in-game tests of
  that day paused the game for 3 seconds in each half of this zoom and of the way down to a relay, as the Steam overlay
  does, through the game's own event for it (no real overlay was opened): each zoom stood still, then ended as usual,
  with no cut. Esc during both zooms did not pause the game or close the map in the middle of the zoom, and taking the
  focus away from the game window during them did not pause the map. Not run: a real Steam overlay.
- Inside a cluster, a move to another system has no travel prompt and no flyby movie, docked or not. A docked
  Normandy still plays the scene of it leaving dock when Zoom Out did not leave the dock (below).
- At cluster level, the relay system's banner reads its name, Mass Relay, then its notable planet, selected or not.
- A cluster that another mod adds gets its relay in its first system.
- A new setting, Mass relay size, makes the relay smaller or bigger in system view, from 50% to 200% in steps of 25%.
  At 100% the relay is a little smaller next to the ship than Mass Effect 2 draws it; 125% is about its size. The
  area where the cursor is on the relay and the distance at which the ship parks beside it follow the size. It is
  kept in slot 110 of the gamer profile's `IntStats` list, where only those steps count: any other value reads as
  100%. Restore defaults puts it back to 100%.
- Tested in LE1 on 2026-11-12, in English and French: jumps from Noveria's dock and in space to the game's clusters
  that the test save had open and to a Spectre Expansion Mod cluster, Back at each level, and moves inside a cluster.
  The controller's buttons were sent as input events. Not run: the Citadel and Feros docks and the Mass relay movie row
  of this build (the movie was turned off only by a live test edit). The Mass relay size row was run at 50%, 100% and
  200% in Pax, Sol and Knossos, with the cursor on the relay, jumps and the parking at each size, Restore defaults, a
  stray value in slot 110 and the French page. Shots with the hub's glow on and off, the rings held still, differ only
  round the relay.
- Tested in LE1 on 2026-12-18. By hand with an Xbox controller: on the relay the A prompt read Plot Mass Relay Jump and
  A pulled out to galaxy level; at cluster level and in system view no B prompt showed; X read Exit and closed the map.
  The in-game tests ran the Enter key, sent to the game window as key messages: on the relay it pulls out to galaxy
  level as A does, in the same time (0.51 s against 0.50 s, from the press's first log line to galaxy level); on empty
  space it does nothing; at galaxy level it goes back down to the relay on your own cluster and jumps on another. They
  also ran the five clusters the test save has not opened: none shows at galaxy level, Enter, A and a click where one
  would be start nothing, and Enter on an open cluster in the same opening then jumps there, with the relay movie.
- The relay's hub pulses as Mass Effect 2's does: blue rings grow out of a steady blue core, five a second, each
  fading in and out in one to two seconds. They are the rings Mass Effect 2's galaxy map draws there, with its values
  and its material (taken from LE3, which has the same one), built from the glow of the relay on Ilos. Mass Effect 2
  also draws a soft glow there, but LE1 draws its material white and the hub read as a white disc, so it is off. The
  rings follow the Mass relay size, stop with a game pause, and go with the relay when the map closes or the ship
  jumps.
- Tested in LE1 on 2026-11-12 for the breathing glow (the soft glow and the rings, before the soft glow was removed):
  Pax and Knossos at 50%, 100% and 200%, a jump, closing and reopening the map, a game pause, and shots with the glow on
  and off with the rings held still (with the glow off the hub does not move at all). Measured in Pax against a Mass
  Effect 2 capture at the same ring size, with the rings held still: the glow's edge moves about as much as Mass Effect
  2's, its white centre less, and its bright part reaches about 80 pixels out against 100. With the rings turning, their
  dark outlines through the glow move more than Mass Effect 2's do. Tested again on 2026-11-13 for a white centre that
  went out for a few frames at a time: with the core at the same spot as the glow, the game sometimes drew the core
  first and the white went out, rings moving or not. With the core one unit in front, Pax at 100% kept a white centre in
  every frame of 5 seconds, and 200% in every frame of 4; at 50% and 75% a ring's near edge dims it for one to four
  frames each half turn. Knossos, a game pause, and closing and reopening the map were run again. On 2026-11-13 the soft
  glow was turned off live in Pax and Antaeus: the hub stayed blue in every shot.
- For translators: new ids 74220034 (Mass Relay) and 74220035 (Plot Mass Relay Jump), Mass Effect 2's words for the
  relay, 74220036 and 74220037 (the Mass relay size row), 74220058 and 74220059 (the Map autosaves row), 74220070 and
  74220071 (the Mission lines row) and 74220072 (the "+{0} more" box of the mission lines), and new English text in
  74220022 (the description of the mod's row in Mod Settings). 74220070 to 74220072 hold the English text in every
  language for now. A translation mod made from an earlier version lacks the new ids: build its files again from this
  version's.
- What the mod loads at game start, its classes and its English strings, takes about 286 KB instead of 72 KB (measured
  on 2026-12-31: 280,979 bytes of classes and 4,972 of English strings; the relay work alone took about 257 KB, and the
  mission lines, autosaves, lockdown and A prompt below add the rest). The relay adds about 1.8 MB to what loads with
  the galaxy map, 4.9 MB in all; 1.5 MB of it is the growing rings' material. The mod lets go of it with the rest when
  the map closes: 75 seconds after the map closed, a test found the package, the relay's model, its core and its rings
  gone from memory.
- Building the mod needs LE2 installed beside LE1 and LE3: the relay's flare uses two sprites of LE2's galaxy map.
- The map opens where you left it, as in Mass Effect 2. Close it in system or cluster view, and it opens there again,
  with the ship on the same spot and facing the same way. After a landing, the map leaves the planet view the game opens
  it in, and removes the planet's panel that the game shows a moment later. Docked, the map stays in the planet's view,
  where Zoom Out leaves the dock (below). A travel or a jump forgets the spot; a save keeps it (below). Close
  the map in the view of a planet you picked (the controller's X), and it opens in system view with the ship at that
  planet. Tested in LE1 on 2026-11-25, docked at the Citadel and Noveria and in space, the removal of the late planet
  panel included, and on 2026-12-02 for the close in a planet's view, but not the zoom sounds or a real controller.
- The controller's B works as in Mass Effect 2. Where Esc closes the map (cluster level, system view with the green
  circle, the cursor on the relay), B does nothing and the bar shows no B: close the map with X. At galaxy level after
  the relay, B reads Cancel and goes back to your relay, and X reads Exit. Planet view keeps B's Zoom Out. Esc and the
  mouse work as before. Cancel is the game's own string 168246, so translators need no new id. Tested in LE1 on
  2026-11-25 in English and French, with the controller's buttons sent by script, then by hand with an Xbox controller,
  and again by hand on 2026-12-18.
- Docked at the Citadel, Noveria or Feros, zooming out of the planet's view (Esc, B or the Zoom Out button) now leaves
  the dock. The game's departure scene plays, and the map comes back in the system's view with the Normandy beside the
  planet, no longer docked. Before, the ship stayed docked until the next jump, which then played the departure before
  the relay movie. Land docks again, as in the game. The controller's X still closes the map with the ship docked, and
  nothing changes while the Normandy is locked down.
- Tested in LE1 on 2026-12-04 and 2026-12-05 at the three docks, in English, French and Russian, with B and the Zoom
  Out button sent by script, and with the Mass relay movie setting off. On 2026-12-18 at Noveria's dock, by hand: B on
  an Xbox controller and a mouse click on the Zoom Out button each left the dock, and X closed the map with the ship
  still docked. The in-game tests of that day took the focus from the game window twice during the scene, as an
  Alt+Tab does: once coming back while the scene still played, once coming back about 2.6 s after the map had returned.
  The scene played to its end, and the map came back on time with the ship undocked. The game ran in a window, which a
  helper of the test minimized and restored; no key was pressed. Not run: a real Alt+Tab key press, and a full-screen
  game.
- Mission lines, as in Mass Effect 2 and 3: small blue boxes under the names on the map list the missions that wait
  there, in the journal's own words, so they show in every language. At galaxy level under each cluster, at cluster
  level under each system (under the relay system, after Mass Relay and its planet), and in system view on each arrow
  at the edge, for the system it points to. At most three boxes a place, six under the cursor and two on an arrow; past
  that the last box reads +2 more, +3 more and so on. A place whose name the map does not show gets a name banner of
  the mod's own. The mod knows where 76 quests wait: the game's, Bring Down the Sky's, the LE1 Community Patch's and
  Pinnacle Station's. The lines are off by default: a new setting, Mission lines, right under Mass relay movie on the
  mod's page in Mod Settings, turns them on. It is kept in slot 111 of the gamer profile's `IntStats` list, where only
  exactly 1 turns the lines on and any other value reads as off. Restore defaults turns them off again. The lines'
  code and table, 89 KB, load with the Normandy's levels, not at game start. Tested in LE1 on 2026-12-08 and 2026-12-09
  in English, in the in-game tests and in a career game, with no measurable cost per frame (5.723 ms a frame on,
  5.724 ms off). On 2026-12-09 pictures showed the boxes at every level, on an edge arrow and as +2 more, the Mission
  lines row turned them off and on again, and Russian and Japanese games drew the journal's titles in their own letters.
  Not run: the other languages and a +N more box on an arrow.
- Tested in LE1 on 2026-12-18 with Galaxy Map Trackers 1.3, by an in-game test, with the mission lines on and three
  missions in the Horse Head Nebula: Noveria: Quarantine, and Missing Person and UNC: Hostile Takeover, which Galaxy Map
  Trackers names too. The ship jumped through the relays to Attican Beta and back. At galaxy level, and at cluster
  level with the cursor at five spots, each mission was named once, and no name had another place's name or mission
  under it (the test read the words under each name and the mod's boxes, not the names themselves). After the jump back
  into the Pax system, UNC: Hostile Takeover hung only under the arrow to Fortuna, not over Pax as in v1.5 (read from
  the map's labels; the picture shows only part of the view). Neither mod logged a script error. The test used a build
  made a few hours before the full test run's, with the same scripts.
- A new setting, Map autosaves, right under Mission lines on the mod's page in Mod Settings, turns the autosaves below
  off. It is on by default, and Restore defaults turns it on again. Off, the mod makes none of its three autosaves (map
  open, arrival, map close); the game still makes its own, such as the one when the ship docks. It is kept in slot 112
  of the gamer profile's `IntStats` list, where only exactly 1 turns the autosaves off. Tested in LE1 on 2026-12-31, in
  English, in a career: with it on, the map's opening and close each wrote the career's autosave file; with it off, the
  opening, an arrival in another system and the close left that file unchanged; the choice held after a restart of the
  game; and turned on again, the next arrival and close wrote the file. Not run: the row in the other languages, and the
  row picked by hand (the tests press it through the menu's own code).
- Autosaves, as in Mass Effect 2: the game's own autosave about half a second after the map opens and stands still,
  after the ship reaches another system with the map open (after the landing and any call, never during the relay movie,
  whose save loaded with no music in a test), and about half a second after the map closes. None with the game's
  Autosave option off, in a game from a developer save or for a landing, and none while a conversation or cutscene runs:
  the save waits for its end. The game shows its saving box with each one, and they share the career's single autosave
  with the game's own. A save made with the map open holds the map's music and leaves some rooms of the ship unloaded:
  after a load the mod puts the ship's music back and runs the map's own close step. The mod's answer to the travel
  question now passes the saving box by: in a study, a save made right at a pick left the question on the screen and
  stopped every later autosave. Tested in LE1 on 2026-12-08 and 2026-12-09 in a career game in English: open, arrival,
  jump and close saves, none with the option off, and ten rounds of picks right as a save was written, all travelling.
  On 2026-12-09 the saves were loaded in the running game and after a fresh start: a save made with the map open came
  back with the ship's music and its lower decks, and the elevator and comm room worked. Also passed: a close from
  Better Normandy Cockpit's seat, a dock at Noveria (no save of the mod's, the game's own on arrival), and Enter, A and
  the mouse while the saving box showed. A save now waits while the mouse's left button is down: one that came while
  the ship flew with the mouse stopped the ship until the next press (found by hand on 2026-12-18; the pad kept
  flying). Tested by hand in LE1 on 2026-12-18 after the change, over six arrivals in four systems: the ship kept
  flying with the mouse held, and in the mod's log one arrival's save waited about 1.2 s past its usual half second.
- Saves keep where you left the ship on the map. The mod writes the spot into the game's story values (plot ints 752 to
  756) each time the map closes, and a load takes it back while the ship has not travelled since. A save from v1.5.1 or
  before holds no spot. Tested on 2026-12-09 by loading the mod's autosaves in a career game, in the running game and
  after a fresh start: the map opened on the saved spot each time. A dock, an older save of the same career and a save
  of another career gave the game's normal opening.
- While the game has the Normandy locked down (before the first Citadel story is over, and after Virmire until the
  escape), the map takes the ship nowhere: the relay offers no jump, a press on it or a pick of another system plays
  the map's error sound, the game's travel question is answered No, and a lockdown that starts at galaxy level leaves a
  cluster pick as the game's own zoom. Before, only the departure from a dock checked the lockdown, and a relay jump
  left the Citadel anyway. Tested on 2026-12-08 and 2026-12-09 in English, with the lockdown's flag set by script. The
  error sound started but was not heard, as the game was muted. A real save from before the first departure was loaded
  on 2026-12-09: the game's own console refused the map, so the mod's refusal was not reached. A real save from the
  lockdown after Virmire, on the Citadel with the Normandy grounded, was loaded on 2026-12-18: the game kept Shepard
  from reaching the Normandy, so the mod's refusal was not reached there either.
- The controller's A prompt on the relay now reads Plot Mass Relay Jump right after the map opens again with the cursor
  on the relay. Before, it showed no word until the cursor left the relay and came back. Tested on 2026-12-08 and
  2026-12-09 in English, at Pax and Widow, and on 2026-12-09 in French. On 2026-12-18 a real Xbox controller showed the
  prompt on the relay, by hand. Not run: a reopen on the relay with a real controller.
- The in-game tests in `tests/game` ran in full on 2026-12-18: 120 checks in nine game starts, in 46 minutes. 118
  passed at once. The other two passed when their starts ran again: one after a fix to the test itself (it counted its
  own close of the map as a travel), the other once the game window really lost the focus. The focus checks were then
  rebuilt so that a helper outside the game moves the window's focus for real, and their two starts passed 14 of 14.

## v1.5.1 (2026-12-13)

After a jump, the Normandy's system shows its own label again.

- After a jump to another cluster, a label on the Normandy's system could show a name from somewhere else, on top of
  the right one. With Galaxy Map Trackers (LE1), a jump into the Horse Head Nebula showed "UNC: Hostile Takeover", a
  mission at Fortuna, over Pax, where Noveria belongs. Closing and opening the map again set it right. Reported by a
  player.
- The cause is a rule in the map's own code that the jump sets off. The map skips a label when a lower label already
  sits on the same planet or system, and the skipped label keeps its old text. The jump moves the Normandy into the new
  cluster while the map is still at galaxy level, so one label kept its galaxy-level text. The mod now hides a label the
  game skipped, and the game shows it again when it writes it next.
- So where labels lay on top of each other on one planet, system or cluster, one label shows now: the one the game
  writes for that place. With Galaxy Map Trackers and the Normandy in the Horse Head Nebula, the galaxy level shows
  only "UNC: Hostile Takeover" over the Horse Head Nebula, as a game test showed.
- Tested in game with Galaxy Map Trackers 1.3, its missions set as in the player's save: after the jump, v1.5 showed
  "UNC: Hostile Takeover" over Pax, and v1.5.1 shows Noveria there, with the cursor away, on Pax and away again. A
  second test, without Galaxy Map Trackers, writes its own words into the Horse Head Nebula's label at galaxy level and
  jumps there: v1.5 left the words switched on over Pax, v1.5.1 hides them.
- No new or changed text: translation mods made for v1.5 work as they are. The translators' page now says which file
  each language code reads (RA for Russian voices, RU for English ones) and what to check when a translation does not
  show.
- Building the mod needs the toolkit at commit de75f13 or later. The build now checks, for every language and both
  genders, that each of the mod's strings shows the text of its language file, and it runs faster.

## v1.5 (2026-11-10)

Picking another cluster is now the jump, and the ship takes far less memory.

- At galaxy level, picking another cluster is now the jump. The Normandy leaves dock if it is docked, the mass relay
  movie plays, and the map comes back at cluster level with the ship at that cluster's relay system. There is no travel
  prompt. Before, as in the normal game, the pick only zoomed in, and the movie played later, at the pick of a system
  there. Picking your own cluster and moves inside a cluster work as before. Tested from Noveria's dock and in space:
  the Citadel and Feros docks were not run.
- A cluster that another mod adds is a jump too: the ship arrives at that cluster's first system. Tested with two
  clusters of the Spectre Expansion Mod.
- A new setting, Mass relay movie, turns the relay movie off: the jump still happens, without the movie, and a docked
  Normandy still plays the scene of leaving dock. It is on by default, and Restore defaults turns it back on.
- The settings page no longer writes the profile file when the game in play has no career in the profile, as with a
  game loaded from a developer save: the game's own save could crash there. The choice then holds until the game closes.
- For translators: new ids 74220030 to 74220033 (the Mass relay movie row), and new English text in 74220018 (the
  Restore defaults description) and 74220022 (the description of the mod's row in Mod Settings). A translation mod made
  from an earlier version lacks the new ids: build its files again from this version's.
- The ship, its engine trail and its flight sounds are let go when the galaxy map closes, and the game frees them soon
  after (about a minute in a test). Before, they stayed loaded until the player left the Normandy.
- They take about 3 MB of memory instead of 28 MB. The starfield the ship's windows reflect is now compressed, 256 pixels
  a side, the size BioWare's own settings give it, instead of six uncompressed 1024-pixel images. It looks the same.
- The ship now shows Normandy retextures that use M3 texture overrides, such as the blue Alliance decals of Alliance
  Vehicle Consistency. Before, it kept the red decals.
- Building the mod needs the toolkit at commit 177b448 or later, for `lectool cubeshrink` and `lectool forcepackage`.

## v1.4 (2026-11-09)

Every word the mod shows can now be translated, and translators get a page of their own.

- The mod's name in Mod Settings (its row on the first page, the right pane's title for that row, the title of the mod's
  page and the subtitle of each setting's page) comes from the mod's strings, id 74220000, like the rest of its text.
  Before, it was fixed English text, so a translated name in the language files never showed. Reported by a
  translator.
- The percents on the settings pages take their form from the mod's strings: 74220028 holds the percent ({0}% in
  English, {0} % in French) and 74220029 the default step ({0}% (default)). Before, the code wrote 100 % in every
  language and put the word for (default) after it, so a translation could change neither the percent's form nor where
  (default) goes. English, German, Italian, Spanish, Polish, Russian and Japanese now show 100%, as the game writes a
  percent in those languages. French keeps 100 %, with a space that does not break. The descriptions of Restore defaults
  and Flight sound volume write their percents the same way. String 74220020 is no longer used.
- If the Enter Orbit button's words are missing from the strings, the game log says so when the English words stand
  in.
- A new page for translators, [docs/translating.md](docs/translating.md), tells how to make a mod that translates this
  one: the string ids, the files for each language code and the mount to beat.

## v1.3 (2026-11-08)

The game's own Enter Orbit button, and two small fixes.

- The Enter Orbit button (Enter System or Scan) is now LE1's own galaxy map button, the one the planet view shows as
  Zoom Out. It has LE1's art, hover look and font, and it sits in the map's own layers, under the labels and rings.
  Before, the mod drew a copy of LE2's button over the map with a font of its own: the panel was see-through at rest,
  two layers showed while it changed to the hover look, and a mod that changes the interface font, such as Myriad Pro
  Begone, did not change its words. The words are Mass Effect 2's, now in Russian and Japanese too. Reported on Nexus.
- The Enter Orbit button (Enter System or Scan) reacts to the arrow you see. Before, it went by where the arrow was one
  frame earlier, so a click released just after the arrow left the button could still count.
- The engine and drive sounds no longer cut out for a moment on a long flight with several quick slowdowns. They kept
  playing while the ship slowed, but that time was not counted, so their next restart could come after the sound ended.
- Building the mod no longer needs LE2: the button art is not read from it any more.

## v1.2 (2026-11-08)

A volume setting for the flight sound.

- Flight sound volume, the first row of the Galaxy Map Normandy page in Mod Settings, sets how loud the ship's flight
  sound is: the whoosh as it sets off, the engine and the drive, at cluster level and in system view. It goes from 0 %
  to 140 % in steps of 10 %. 100 % is the sound of v1.1, and 0 % turns the sound off. Restore defaults sets it back
  to 100 %.

## v1.1 (2026-11-07)

Two fixes on the galaxy map.

- The game's "you are here" marker, a small ship outline in a ring, shows again at galaxy level, as in the normal game.
  It stays hidden at cluster and system level, where the Normandy flies in its place. v1.0 hid it at every level.
- When you zoom from the galaxy into the cluster where the Normandy is, the zoom now flies to the Normandy's system and
  the ship starts there. In v1.0 the zoom went to the cluster's first system: with the Normandy at Strenuus, in the
  Horse Head Nebula, the ship showed at Pax. This works for systems added by DLC too, such as Asgard in the Exodus
  Cluster. If the zoom ever ends somewhere else, the cursor and the ship move to the Normandy's system.

## v1.0 (2026-11-06)

The first version made for players. On the LE1 galaxy map, a lit SR-1 Normandy takes the place of the orange cursor ring
at cluster and system level, with engine glow and trails as in ME2 and a sound made from the ME3 travel sound. The mouse
works as in ME2, with an arrow pointer and an Enter Orbit button, and the controller works as before. In the LE1
Community Patch's Mod Settings Menu you can set the ship's speed, turn rate, response and size. It needs Mass Effect
Legendary Edition, the LE1 Community Patch 2.0 or later and ME3Tweaks Mod Manager.

## Development builds

- v1.0: a quick click on something to select no longer moves the ship. Before, the ship set off as soon as the button
  went down, so a click shorter than 0.25 s could move the map cursor, and the selection with it, before it selected.
  Now, when a press starts on something a click selects, the ship waits 0.25 s before it flies. Anywhere else it still
  sets off at once. Each frame adds 0.05 s at most to the press, so a slow frame no longer turns a click into a short
  flight. Tested in game (2026-11-06): quick clicks on a planet and on a system select them and the ship stays still; a
  hold from a planet flies after the wait; a click in open space makes a short move and selects nothing.
- v1.0: `AutoLoad.ini` has a `[GUI]` section with `NameStrRef` 74220000, and every `src/tlk/*.tsv` file has the mod's
  name, Galaxy Map Normandy, untranslated, under that id. M3's Submit mod information form lists the mod only with it.
  Tested in game (2026-11-06): the game boots and the map works.
- v1.0: `NOTICE` names the LE3 engine trail, and it limits "personal use" to the game content in the built packages. The
  README and `README.txt` say that all of the code is written by an LLM. M3's description is a short summary.
  `README.txt` mentions the engine glow and trails, and it links the GitHub releases, which name the source of each
  version.
  `.gitignore` keeps out more game and binary file types.
- v0.27: engine glow and trails in flight (2026-11-06). The director raises the SR-1 material's own nozzle glow
  (`Vfx_engine`) on the ship's copy of the material, and puts four copies of the ME3 galaxy map Normandy's engine trail
  on the nozzles: halos at rest, and beams that grow with speed, as in ME2. `build.sh` copies the trail from LE3 with
  the toolkit's new `lectool portfx`, which also copies the LE3 material and textures that LE1 can't load. Tested in
  game (2026-11-06).
- v0.27: every start of a flight plays the whoosh. Before, it played only after a rest of 0.6 s (`RestBeforeSound`, now
  0), so a quick stop and start lost Bright thrusters' whoosh (2026-11-06). A whoosh still playing from the start before
  fades out over `LoopFadeOut` on its own component instead of being cut. LE1's `Play()` keeps the fade of a `FadeOut`
  called on a stopped component, so the next sound faded out in 0.4 s and stopped: since the close fade above, the first
  whoosh after reopening the map was silent. `PlayCue` now clears the fade before each play.
- v0.27: a slower ship at cluster level. 100 % Cluster flight speed is now the old 75 %, picked in playtests:
  `ClusterFlightSpeed` 0.5625 (was 0.75). System view keeps its speed.
- v0.27: the docs are rewritten from the code. `docs/using.md` is new, the full guide for players. `docs/releasing.md`
  is gone: the release steps are at the top of `scripts/release.sh`, and the toolkit's `docs/releasing.md` says how
  my mods are released and checked. The README is under 5000 characters.
- v0.27: the release files. `scripts/release.sh` checks a release, checks the 7z that M3 deploys against the build, and
  publishes a GitHub release that holds only `SHA256SUMS` for that 7z (its steps are at the top of the script).
  `build.sh` pins the toolkit commit (`TOOLKIT_COMMIT`) and writes `dist/build.stamp`: the mod's and the toolkit's
  commits, their uncommitted changes, the LE1 Community Patch version it read and a hash of the built files.
  `moddesc.ini`'s `[UPDATES]` section puts a `LICENSE` folder and `README.txt` in the 7z that M3 deploys, and M3 does
  not install them in the game. The zip of `package.sh` holds them inside the mod folder. `build.sh` copies only the
  files of `mod/` that git sees, and its count of uncommitted changes includes edits that git hides. `release.sh` checks
  the built folder against the commit, asks GitHub itself for `main`, the tag and the toolkit commit, and checks that M3
  made the 7z, under the name M3 proposes.
- v0.27: closing the map fades the engine, the drive and the whoosh out over `LoopFadeOut` (0.4 s for Bright thrusters).
  Before, the loops stopped at once and the whoosh played on into the close. `build.sh` stops when lectool gives a
  flight sound cue no wave of its own (a toolkit without `buildsound --unique-wave`) and when `FlightSound` names no
  variant, and it rebuilds a tool whose built file is missing. The README is shorter: how the mod works and its files
  moved to `docs/how-it-works.md`. In game: the close fade works (2026-11-05).
- v0.26: the ship plays Bright thrusters, the variant liked best in playtests, and the Flight sound row, its page and
  its strings are gone. The director's `FlightSound` (5) picks the sound, and `build.sh` builds only that variant's
  cues, so the sound package is about 2.8 MB smaller. `flight_sounds.py` still defines all five variants, and the
  original sound is still built as the fallback. In game: not tested yet.
- v0.25: a Flight sound row on the settings page picks one of six ship sounds: the original one (the default) or five
  new ones built from the same three LE3 sounds by `src/sound/flight_sounds.py`. Mass Effect 3 and Mass Effect 2 follow
  those games' own mix, read from their Wwise banks: everything pitched down and filtered, an engine note that rises
  with speed on Wwise's curve, a second loop (the drive) two octaves lower in system view, and for ME2 its short reverb.
  Deep rumble, Soft hum and Bright thrusters are variations on them. LE1 cannot pitch, filter or loop these live as
  Wwise does, so the pitch, filter and reverb are baked into 16 s loop waves and the director plays two loops at once
  with their own pitch and volume curves. Picking a sound plays a 3 to 4 s sample of it. The choice is kept in gamer
  profile slot 108. Every variant cue is built on the same template cue, so `lectool buildsound --unique-wave` gives
  each its own wave, named `<cue>:<template title>`: an LE1 wave is named `<bank>:<title>`, and the game plays the sound
  whose title, in the wave's ISACT content index, is the part after the colon. The first build renamed the waves without
  the colon and every cue was silent, the original sound's too (2026-11-05); the original cues keep the template's wave
  names, as in v0.24. In game, first build (career save, galaxy map in system view): the row and the list show, a pick
  writes the profile file, the map loads the picked sound's cues with its values, and a flight starts the whoosh and
  both loops, all silent. In playtests of the fixed build, the original sound and the variants all played (2026-11-05).
- v0.24: the settings pages and their row on the Mod Settings Menu's first page are translated: French, German, Italian,
  Spanish, Polish, Russian and Japanese, with the game's own words where it has them. The mod now has a GlobalTlk, one
  package per language file name the game looks for, built from `src/tlk/<language>.tsv`. The row's title, the mod's
  name, stays in English. The page's subtitle is one sentence shorter: two did not fit its one-line field in any
  language. "The same for every save" stays in the row's description. In game: the page, a step list and the row
  read correctly in French, Japanese and Russian.
- v0.23: the button no longer shows on top of the controller's prompts. A touch of the controller hides it; a click or
  a key brings it back. In game: works.
- v0.22: under the pointer the button is a solid brown panel with gold corners, as LE1's own buttons are, instead of an
  almost transparent amber. In game: works.
- v0.21: a mouse player gets LE2's button at the bottom centre of the screen when the ship is on something the map can
  enter: Enter System at cluster level, Enter Orbit in system view, Scan on a planet still to be scanned. It shows when
  the controller's A or Y prompt does, turns amber under the pointer and acts on a click, as a press of A does. A press
  on it does not fly the ship. Its art is LE2's PC button, read from your LE2 at build time and recoloured with the blue
  and amber of LE1's Back button, and its words are LE2's own translations. In game: works.
- v0.20: LE1's own "you are here" marker (the 2D ship outline and the ring around it) no longer shows, at any level of
  the map. The director sets the `LocationShip` clip of the map movie to zero alpha; the name labels stay.
  In game: the marker stayed gone at every level, after reopening the map and after travel, with no flash on opening.
- v0.18: each change in the menu writes the profile file at once, through the Options screen's own save
  (`BioSFHandler_PCOptions.SaveProfile`), as the LE1 Community Patch's FOV slider does. v0.17 queued the engine's
  profile save command, which only fills the save system's in-memory record; the game writes the file on its own only
  now and then, so a change could be lost when the game quit. In game: a pick wrote the file at once and was still set
  after a restart and another save.
- v0.17: the settings are kept in the gamer profile's `IntStats` list, slots 100 to 107, where the LE1 Community Patch
  keeps its FOV. The v0.15 and v0.16 builds kept them in its `IntVariables` list, and the profile file never held them.
- v0.16: the values picked in playtests of the v0.15 menu are the new defaults, so 100 % in the menu is the old 75 %
  flight speed, 125 % ship response and 75 % ship size, at cluster level and in system view: `ClusterFlightSpeed` and
  `SystemFlightSpeed` 0.75 (new), `ChaseSpeed` and `SystemChaseSpeed` 10, `ShipScale` 0.06, `SystemShipScale` 0.0375.
  Turn rates unchanged.
- v0.15: a Galaxy Map Normandy page in the LE1 Community Patch's Mod Settings Menu. Flight speed, turn rate, ship
  response and ship size, each for cluster level and system view, in steps from 50 % to 200 %, kept in the gamer profile
  for every save. Flight speed scales the galaxy camera's `m_fMovementScalar`, so the controller and the mouse speed up
  alike. In game: the menu works, and playtests tried several values.
- v0.14, rebuilt from the repo (2026-10-29): `build.sh` builds the mod from this repository and your own game files. The
  mod itself does not change: a rebuild has the same exports and the same decoded sound as v0.14. `moddesc.ini` has a
  description for players, the LE1 Community Patch 2.0 or later as the required DLC, and this repository as the mod
  site. In game: the rebuilt mod works.

### v0.14

- The mouse's virtual stick caps come from live tests: `MouseStickCluster` 1.75, so the ship is faster at cluster
  level, and `MouseStickSystem` 0.85.

### v0.13

- Virtual stick: while the left button is held, the mouse feeds a virtual controller stick, from the ship toward the
  arrow, into the game's own cursor control. The mouse now moves the ship exactly as the controller does.
- The v0.12 heading model stays in the code behind `bVirtualStick`.
- In game: right in system view, too slow at cluster level.

### v0.12

- Heading model: the nose turns toward the arrow at a limited rate (`FlyTurnRate`) and the ship thrusts along it, so a
  reversal is a tight U-turn.
- Smaller ship at cluster level (`ShipScale` 0.08) and a lower cluster speed (`FlyClusterSpeed` 150).
- In game: turns were better, but the mouse still did not feel like the controller.

### v0.11

- The arrow reads the mouse every frame and is kept as a screen position, so it moves smoothly. The vanilla game only
  passes the mouse on when its counts change from one frame to the next.
- In game: almost right in system view. Reversals slid through a stop, and at cluster level the ship was too fast and
  too big.

### v0.10

- While another panel has focus, such as the travel prompt, the arrow is hidden and the left button works as in
  vanilla.
- In game: the travel prompt worked. The arrow felt laggy, and the ship was too fast.

### v0.9

- ME2 mouse control: an arrow pointer; holding the left button flies the cursor toward it; a click shorter than 0.25 s
  selects. The left button's own binding is cleared at cluster and system level.
- In game: the travel prompt could not be clicked.

### v0.8

- The raw mouse counts are scaled (`MouseScale` 0.4) and capped (`MouseMaxRate`) before the game moves the cursor.
- In game: better, but a far target still took several swipes.

### v0.7

- The controller stick fields are rescaled while the mouse moves, to slow the mouse down.
- In game: no change, because the mouse does not go through those fields.

### v0.6

- `bLoopRestart` is on by default: the engine loop restarts on a second sound with a crossfade, so it lasts as long as
  the ship flies.
- Smaller ship in system view (`SystemShipScale` 0.05).
- The ISACT loop flag of v0.5 is gone.
- The ship's speed is capped (`ClusterMaxSpeed` 1300, `SystemMaxSpeed` 250).
- In game: the sound worked. With the mouse, the hidden cursor and the system view still moved much too fast.

### v0.5

- The ship has its own sky light (`GalaxyMapNormandyShipLight`, lighting channel `Unnamed_6`).
- Turns in system view are twice as fast (`SystemTurnSpeed` 12). `FullSpeed` is 550.
- An ISACT loop flag on the loop's wave.
- New `bLoopRestart` (off by default) restarts the engine loop with a crossfade.
- In game: the ship was much better lit. The loop flag did not make the loop repeat; `bLoopRestart`, switched on live,
  did.

### v0.4

- The cursor ring's mesh is hidden while the ship shows.
- The sound is split as in ME3: a whoosh when the ship starts to fly after a rest of at least 0.6 s, and an engine loop
  that fades in, follows the ship's speed in pitch and volume, and fades out when it stops.
- In game: the loop stopped after about 3 s, the ship looked nearly black, and turns felt rough in system view.

### v0.3

- The code moved into an actor, `GalaxyMapNormandyDirector`, in a small level, `GalaxyMapNormandy_NOR10`, that the LE1
  Community Patch's Sideloader loads with the Normandy. The vanilla galaxy map handler stays, so zooming out of the
  planet view works again. The mod requires the LE1 Community Patch from this version on.
- In game: the ship and its sound showed up at cluster level. The orange ring still showed, and the travel sound
  played as one 2.5 s clip on every small move.

### v0.2

- First script build: a subclass of the galaxy map's handler ran the code every frame.
- In game: zooming out of the planet view stopped working.
