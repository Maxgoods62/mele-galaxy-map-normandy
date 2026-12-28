Live travel tools
=================

Check the current map and cockpit
---------------------------------
Run from this directory with Python and NumPy:

  python3 -I -B check_routes.py
  python3 -I -B check_routes.py --arrivals
  python3 -I -B check_motion.py --orbits --cockpit <path to Better Normandy Cockpit's src directory>
  python3 -I -B check_motion.py --arrivals --all-paces
  python3 -I -B check_routes.py --cockpit <path to Better Normandy Cockpit's src directory>

The check reads both layouts in data/, the map settings, the approach curves and the
in-game trip lengths. It checks every pair of relay hosts, then tests the seven relay sizes.
It checks each crossing against the host's star and planets and projects it onto the standard
16:9 system camera. It checks the direction at entry, the bow heading, the parallel stretch and
the position at the tips just before full warp. It tests the view from the cockpit too.
Both the rings and the end of the long arms must stay to the left of the bow. The last command checks the cockpit locations
and timing too. The check writes no files.

The motion check follows the two markers the cockpit reads. It compares speed and
heading on the two sides of a sample boundary. It checks the bow as the ship closes on
the relay, including slow turns, the approach lane and the handover to the charge.
The ship on the map still follows the original route clock. The cockpit gets a smooth
position and velocity from the same curve and a separate heading. The game checks in
28-live-routes.yaml read both sides of actual planned transfers before launch.

The current game builds the curve in the system as it plans the trip. The older crossing
study below still produces reference paths into the ring. The game no longer loads its
generated class. Use check_routes.py to check the route alongside the arms.

The optional --arrivals sweep is slower (about two minutes). It checks the reference planner at
normal pace on entry from each neighbouring system and from the local relay. Each approach gets
the same initial heading choices as the live planner. It tests the paths to the system star,
planets, stations and scan targets for tight turns and crossings of solid surfaces. It skips
the plot marker for Liara (F1671 is false when viewing Artemis Tau) and zero-scale labels.
On 2026-12-12 this covered 634 approaches on the original map and 753 on the expanded map.
Use --all-paces to repeat the arrival check with every Trip pace up to 100%. Faster steps fly
the 100% plan with a faster clock, so they add no routes. The fast check skips the arrival sweeps.

The game reads its installed charts, checks the player's unlocked destinations and plans from
there. The offline checks cover the supplied layouts. For actual map input and arrival events,
run the routes start in ../../tests/game. The optional --flights input of check_routes.py accepts
search results from the game. It compares all the pairs on that save's open charts.

With the matching cockpit build, check a DebugLogger capture of complete jumps with
--sound-log <path>. Include an ordinary flight and a pause during the approach. The check
expects one cue per launch unless the flight stopped for a hold, then verifies the time at
release, including the offset into the original recording on resume.

Original route study and table generator
----------------------------------------

The original live_travel.py tool plans Galaxy Map Normandy's live trips the way the final design (sections 5.4 to 5.8) describes them, from the
galaxy map tables in data/ and the relay settings in ../../src/GalaxyMapNormandyDirector.uc. No game, no game files.

  crossings  every relay-system crossing (27 SEM relay systems, plus the vanilla ones whose shown planets differ)
             at yaw caps 8, 10 and 12 deg/s, plain and hero; S1's pass criteria and the whole-stay lines; the run-time
             fallback; a pace check
  openlegs   the eight sample trips S1-S8 with the open-leg rules of 5.5, and their totals
  poses      20 Hz pose files for Better Normandy Cockpit's offline tests
  bake       generated/GalaxyMapNormandyCrossings.uc, the crossings as default arrays, and a shape-only variant
  all        the four, in that order
  stage1     Stage 1's reference legs (not in "all"): the gate trips inside one system (G1 Earth to Jupiter; G2a from
             a free spot in the Pax system view to Veles; G2b from the Veles orbit to Noveria), planned, split into
             legs and sampled every 0.5 s the way GalaxyMapNormandyRoute does it (Route.Finish, Route.PoseAt's
             256-entry tables): reference-legs.txt and reference-legs.json, with the tolerance a game run must meet.
             G2a starts where a trip from Fortuna enters Pax, nose to the star; --g2a-start x,y,yaw_deg gives it the
             spot a game run logs instead. The file ends with the re-plan of each gate trip after a load (from the
             resume spot: 1.25 widest orbits out on the destination's bearing turned -20 deg, nose to the star)
  sweep      every in-system trip of the sem layout (not in "all"): each orbit to each other orbit, and a free start
             at the resume spot to each body, with Stage 1's rules: sweep.txt (pass counts, the reasons, time
             percentiles, the slowest trips) and sweep.json (one row a trip)
  near       free starts beside the star and beside the big planets of every system (not in "all"), 0 to 1.3 keep-outs
             out, 8 bearings and 8 noses each, to every body and to the star: near.txt (pass counts, time percentiles,
             the tightest turn, how near the drawn surface, the planner's cost) and near.json (one row a trip). One trip
             of --every N (default 211, about 2 minutes; 1 plans the whole grid, hours)

The same input gives the same bytes: no clock, no random, a fixed candidate order.

Running it
----------
Python 3.12 and numpy. Run with python3 -I so nothing from the current folder is imported. -I also leaves out the
user site, so give numpy's folder with --site, or run the python of a venv that has numpy:

  python3 -I live_travel.py --site <folder that holds numpy> --out <results folder> all
  python3 -I live_travel.py --site <...> --out <results folder> crossings
  python3 -I live_travel.py --site <...> --out <results folder> --compare <totals_final.json> openlegs
  python3 -I live_travel.py --site <...> --out <results folder> bake

Options: --data (default data/), --director (default ../../src/GalaxyMapNormandyDirector.uc; GMN's
ClusterHosts, RelayBearings, RelayOrbitShares and the other relay settings come from its defaultproperties),
--uc (where bake writes the class), --quiet. A full run takes about 7 minutes (the lobe search: 30 entries
at three caps, each lobe flown as a whole stay).

Results in the --out folder:
  crossings.json, crossings.txt   every entry, cap and mode: the loop (relay to the cut) and the leg (loop + grab)
  checks.json                     S1 counts per cap and mode, the five systems crab_check.py could not match,
                                  the fallback per system, the pace check
  openlegs.json, openlegs.txt     the trips, leg by leg, with every candidate an open leg tried
  poses/*.json, poses/index.json  the pose files
  bake.json                       the bake's counts and the table error at 256, 64 and 32 samples
  GalaxyMapNormandyCrossingShapes.uc   the shape-only variant (a proposal, not used)

Rebuilding data/
----------------
  python3 -I make_data.py <dump folder> <data folder>

The dump folder holds lectool 2da dumps of the galaxy map tables (see make_data.py's header). data/ keeps only the
columns the planner reads. "vanilla" is the base game with Bring Down the Sky; "sem" is the installed tables (LE1CP,
Spectre Expansion Mod, Pinnacle Station restored).

The rules it applies
--------------------
Turn cap: 12 deg/s (the user's pick, 2026-11-26) for the trips, the bake and the fallback check; the crossings are also
run at 8 and 10 for comparison.

Whole stay: the time the ship spends in a relay system it crosses between two jumps, from the end of the arrival
jump's exit (13.5 s into the jump, after the tunnel has faded) to the end of the grab at the
relay core (the departure jump's launch starts there). That is the whole crossing leg (kind 5). Target 30-40 s at the
12 deg/s cap (user, 2026-11-26).

Crossing (kind 5), plain (crossing.FAMILY 'lobe', the retune of 2026-11-26): the lobe of geometry.lobe, a closed loop
out of the relay and back into it whose curvature runs as sin(pi u)^q along the arc (u = arc / length), q the one
value that closes it for its corner alpha (the angle at the relay between the way out and the way back in). It turns
180 + alpha deg, is straight out of the relay and straight into the core (yaw rate 0 at both joins), and has no tight
tip: for the same depth its sharpest bend is 1.5 to 3 times wider than the teardrop's, so the ship keeps its speed
round the turn instead of pivoting. 24 points, cut for the grab on the run-in. Candidates: axes 0, 15, 30, 45, 60 and
75 deg either side of the direction to the star, depth D = 0.8-2.2 x |P| (0.2 steps), alpha 20, 25, 30, 40, 50, 60;
port first, starboard only when no port lobe is valid. Each is flown as the whole stay and scored on it (lower wins: 4
per s outside 30-40, 0.3 per s off 35, 30 per inflection, 0.1 per deg of visible turning, 0.5 per pivot second, 20 x
how far the tightest radius's share of the shown orbit is under 0.3); the best among those that pass the whole-stay
lines wins, else the best score. The lobes are flown with the cruise cap at the 50th percentile; only when none passes,
the same shapes again at the 65th, then the 80th. The winner's grab is then re-cut to start 5 s before the core.
A pivot second: in view, turning faster than 2 deg/s on a radius under 0.2 x the shown orbit.
Crossing (kind 5) with crossing.FAMILY 'teardrop' (M0), and every hero loop: the teardrop loop of 5.4 (18 points,
cut on the return arm where the relay is 0-35 deg inside and 55-95 units away), shapes in calm_loop2.py's order, port
first, starboard only when no port shape is valid. Among the valid shapes, the best calm_loop2 score among those that
meet S1's criteria wins; when none meets them, the best score. Heroes: the first four spheres or the Citadel among the
candidates, never ringed; a hero loop is chosen only when it fits 30 s (5.4.4) and crossing.HEROES is on. HEROES is
off: Batch A keeps hero loops off until they get pass lines of their own.

Run-time fallback (5.4.6), lobes: port, corner and depth from a fixed list of ten (the search's most frequent winners
first: D 1.2 |P| at 60 deg either side of the star, corner 30; ...), each at the 50th, 65th and 80th percentile; the
first leg that passes the whole-stay lines, else the best score. At most 30 speed plans.

Speed (5.8, with 5.4.5): v 45 x pace, a 8 x pace; yaw cap (12 deg/s, the user's call: curves.py YAW_CAP, the one
place it is set; GalaxyMapNormandyRoute's YawCapDeg in game); body cap 12 deg/s, measured in the cockpit frame (the
bearing's rate minus the ship's own turn), counted from 1.5 deg angular radius (full weight from 3 deg); the yaw
acceleration cap of 2 deg/s2 held in the acceleration passes (a times curvature) and then by lowering the speed where
the smoothed yaw rate still turns faster (four rounds at most, never under 0.3 of the first profile, never under
2 u/s). Lobes (Pace.flatten_first): the cruise cap is taken once, from the first profile, and kept through those
rounds; open legs and teardrops take it again each round, as in M0, which let a local slow-down lower the whole leg.

Jerk limit (spike S20, 2026-11-26; curves.py JERK_SECONDS = 0.5, Motion; the class's JerkSeconds and EaseAt). The
profile changes its acceleration at once where the passes meet a limit, and the ship used to fly it with a constant
speed between two samples, so its speed went in steps and a leg ended on a crawl and a dead stop. A leg that starts and
ends at rest now flies the profile's own motion (constant acceleration between two samples) averaged over the last
0.5 s: each change of acceleration is spread over that time, speed and acceleration are 0 together at the start and
the stop, the distance is the same and the leg takes exactly 0.5 s longer. The search, its speed rounds and its checks
keep the profile, so every trip picks the same winner; the legs' times, their tables, the poses and the trip time are
the flown motion's. A leg that starts or ends under way (crossings, later stages) keeps the profile as it is.

Grab: the leg goes on from the cut to the relay core on a degree-7 curve that starts with the loop's heading,
curvature and curvature slope and ends straight. Lobes: onto the lobe's own heading into the core, over its own arc
(the lobe's run-in), starting 5 s before the core. Teardrops: heading change 2, 1.75, 1.5 or 1.25 times the relay's
bearing off the nose; the quickest that meets S1's leg criteria wins.

Open legs (kinds 1, 2, 6, 7, 8; 5.5): no flyby, the same with a run-out (below), then one flyby of each of the
biggest drawn bodies near the way, at most 7 candidates; departures from orbit leave along the orbit with the planet
to port and must turn to starboard first; approaches end on a spiral that keeps the destination 35 deg to port; a leg
out of a relay picks its own start heading (the circle that reaches its first target with that target's heading, or
round the star when the chord crosses it). The quickest candidate that passes wins, else the one with the fewest
fails, then the fewest inflections, then the quickest.

Route rules (fix pass 2026-11-26; they replace the no-pivot rule and its glide rounds). A turn's radius (speed / turn
rate, the same as 1 / curvature for a ship that follows its path) does not change with speed, so a tight bend flown
slowly is still a turn on the spot: the rules widen the path and never slow the ship down.
- Tight turn (kinds 1, 2, 6 and 8): no turn radius under 15 map units, except in the first and last 5 s at an orbit
  ("tight turn 11.4 u at 6.2 s").
- Slow (the same kinds): a candidate whose time at any of its speed profiles passes 20 s + length / 0.8 u/s (at pace
  100 %) is out of the race; it wins only when every candidate is out. A candidate no quicker at any profile than the
  quickest that passes so far is skipped. The planner in the game stops a candidate's work at that profile.
- Run-out: a variant of the no-flyby candidate for a leg that starts and ends at rest. Its first waypoint is 15 units
  along the start heading, bent 5 deg to starboard, so the turn comes once the ship is under way. It is planned only
  when that point is clear of the star's keep-out and of every body's but the origin's, and it is out ("bends") when
  its path has more inflections than the way without it. A leg from an orbit to a stop leaves with the goal 30 deg to
  starboard (50 for a leg that ends under way).
- Start rule (geometry.start_keep; the class's StartKeep): a ship that starts at rest from a free spot beside the star
  or a planet has less room than the keep-out asks for, and a path bent out to the whole keep-out turns on the spot,
  which takes minutes. Its room is its distance from the centre, or, when the nose points toward the body, how near
  the centre a turn of radius 20 away from it passes. When that room is under the keep-out, the keep-out is 0.7 of the
  room, or a little more to stay 0.5 units off the drawn surface when the start allows (the star: up to 0.85 of the
  room; a planet: up to 0.7 of the distance). So a ship with room to spare leaves without crossing the star, one that
  stands in it flies straight out, and one right in front of it with its nose on it goes through it rather than pivot
  (its edge by up to about 2.5 units where a tighter turn would have missed it, deeper where none could).
  A start with room for the whole keep-out, and every start from an orbit, plans with the whole keep-outs.
- Approach spiral: it starts 60 deg before the orbit point, or nearer: never farther from the planet than half the
  distance from the point before it (at least 1.05 orbit radii). Of its 24 starts, the one kept gives a way in from that
  point and its heading wide enough for the 15-unit rule (the tightest point of a two-point Hermite curve), else the
  least tight, then the one that best faces the ship.
- Fallbacks (route search, 2026-11-26): when no candidate above passes a leg that ends at rest in an orbit, the planner
  tries more ways, cheapest likely winner first, and stops at the first that passes. First openleg.FALLBACKS, a fixed
  list of 18 (departure turn, run-out length and bend, a via point beside the chord, spiral arc and shrink), ordered
  by how many failing trips each one saves; at most FALLBACK_FULL (6) are built in full. Then the swings: waypoints
  along the shortest Dubins path (a turn of radius 20, then 28, a straight, a turn) from each departure in
  SWING_DEPARTURES to each of the spiral's 24 starts, shortest first, the ones whose polyline crosses a keep-out left
  out, at most SWING_TRIES (3) built in full a radius. Before a fallback is built its spline alone is screened
  (screen_candidate: more than one inflection, a first turn to port, a radius under 15 units away from the ends; keep-outs
  are left to the build's fixes): most are dropped there for a few thousand operations.
- Early out: a candidate whose path alone already fails (keep-out, inflections, first turn, turning, a radius under
  15 units at its first speed profile) leaves the race before its speed profiles ("out (geometry)"). The test is
  exact, so a trip that passed before picks the same winner. When nothing passes, the COMPLETE (2) best of those are
  run again in full, so the ship has a way to fly; when every way left is over FAIL_LONG (120 s), the 2 best
  fallbacks out on their path are run in full too.
- Cost: cost.py counts the steps the class would run for every candidate, in the same order with the same early
  stops, and Step()'s ticks at 150,000 operations a tick; the sweep prints ticks and operations per plan.
- Turns (openleg.TURN_*): a free start at rest whose destination lies 90 deg or more off the nose first tries two wide arcs
  into the approach spiral's start; a free start the start rule applies to, whose destination lies nearer the nose, tries
  them after the swings.
- Second search: a candidate that passes but takes over FAIL_LONG does not end the search, and when the winner still
  takes over FAIL_LONG, everything is searched once more with SECOND_SHARE (0.6) of every keep-out; the best of both
  searches wins. A planet close to the star or to another planet can leave no way round at the whole keep-outs.
- A trip to the star (geometry.StarSpot) ends as in an orbit of 1.6 star keep-outs, with the same approach spiral,
  fallbacks and turns as a trip to a planet.
- The sweep command plans every in-system trip of the sem layout (each orbit to each other orbit, and a free start at the
  resume spot to each body) and prints the pass counts, the reasons and the time percentiles: judge a change of these
  numbers on that, not on the gate trips alone.

S1's pass criteria: no inflection, visible turning <= 180 deg, yaw peak <= cap + 0.5, yaw acceleration <= 2 deg/s2,
crab <= 20 deg and end error <= 5 deg (BNC's view filter, cap 12, acceleration 3, look 1 s), loop 15-30 s at 10 deg/s.
Whole-stay lines (the leg kind 5): no inflection, yaw peak <= cap + 0.5, yaw acceleration <= 2 deg/s2, crab <= 20 and
end error <= 5 deg, 30-40 s at the 12 deg/s cap. Visible turning is reported, not a line: a loop out of one relay and
back into it with no S-bend turns 180 deg plus its corner at the relay.

Signature
---------
A baked entry is used only when the system's code (cluster * 10000 + system * 100) and both signature words match.
The words run over these ints, in this order:
  cluster number, system number;
  for each Planet row of the system that NeverShownRow keeps (OrbitRing 2, or a Visible or Usable test that is not a
  conditional with function 975 or -1), in table order: the row number, floor(X * 1000 + 0.5) + 100000,
  floor(Y * 1000 + 0.5) + 100000, floor(Scale * 1000 + 0.5), SystemLevelType, PlanetLevelType, OrbitRing;
  the relay spot's bearing in whole degrees, wrapped to 0-359, and floor(orbit share * 1000 + 0.5).
  A = 1, B = 0; for each v: A = (A + v) mod 65521, B = (B + A) mod 65521. SigA = A, SigB = B.
UnrealScript does this with ints as written (a % b on non-negative values); X, Y and Scale are float32 reads with at
most 3 decimals, so the rounding is exact.

Pose files
----------
One trip per file, samples at 20 Hz plus the end: [t, x, y, yaw, v, yaw1].
  t     seconds from the leg's start
  x, y  map units from the star (320 X - 165, 320 Y - 165)
  yaw   the nose's Unreal yaw, 0-65535 (atan2(y, x) * 65536 / 360 deg); BNC: yaw + 16384 is the starboard
  v     map units per second
  yaw1  the nose yaw 1 s later (the last yaw at the end), unwrapped against yaw
index.json lists each file with its system code, cap, kind, hero and duration.
