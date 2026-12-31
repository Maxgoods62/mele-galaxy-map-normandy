Class GalaxyMapNormandyRoute extends Object;

// Live travel: the planner of a trip's legs, ported from
// the offline planner in tools/live-travel (ltlib/openleg.py, geometry.py, curves.py, route.py). This class
// plans inside one system: from an orbit (orbit_departure) or a free spot to a body of the same system (into its
// orbit, on the approach spiral) or to a spot by the star. The one open leg the offline planner builds for that (its
// kind 2, at most 7 candidates: no flyby, the same with the run-out, then one flyby of each of the biggest bodies near
// the way) is cut at the approach spiral's first point into two legs of the contract: 1 depart (2 cruise from a free
// spot) and 6 arrive, so the cockpit knows its subject (the origin, then the destination). The FTL arc, the jump, the
// crossing, the edge and the approach legs (kinds 3, 4, 5, 7, 8) are not planned here: GalaxyMapNormandyCourse, which
// extends this class, plans the trips to other systems.
// The work runs in slices (EPlanner's PN_Building in GalaxyMapNormandyLive): Step does planning steps until its budget
// of estimated float operations is spent (measured in game: about 96,000 a millisecond; 2 ms a tick is the target), never a
// clock read in between. Every pass over a path's samples, the 30 Hz grid or the obstacles is cut into chunks of about
// ChunkOps (ChunkCount gives a chunk's size, StepCost its cost), so no step costs much more than a chunk. Each candidate
// is: waypoints, up to 8 keep-out fixes (a spline and its path each), up to 4 never-straight bows, the final path, the
// speed profile with up to 4 rounds of the yaw-acceleration cap (each round a profile and its 30 Hz grid), the checks.
// Route rules (openleg.py and curves.py):
// - the run-out is a variant: the no-flyby way is planned a second time with its first waypoint RunOut units along the
//   start heading, bent RunOutBendDeg to starboard, when that point is clear of every keep-out but the origin's; that
//   variant is out ("bends") when its final path has more inflections than the plain way's;
// - the approach spiral starts no farther from the planet than SpiralShrink of the distance from the point before it,
//   and of its 24 starts the one kept gives the widest way in from that point and heading (WayInTightest);
// - the tight-turn rule: no turn radius (1 / |curvature|, the same as speed / turn rate) under MinTurnRadius, but in the
//   first and last NoPivotEdge seconds at an orbit ("tight turn"). A turn's radius does not change with speed, so the
//   cure is a wider path, never a slower ship;
// - the slow rule: a candidate whose time at any of its speed profiles passes SlowGrace + length / (SlowAverage x
//   pace) is out of the race (it counts as OutFails fails), and one no quicker at any profile than the quickest that
//   passes so far is skipped; both stop its work at that profile;
// - the start rule (StartKeep, geometry.py start_keep): a free start beside the star or a planet has less room than the
//   keep-out asks for. Its room is its distance, or, with the nose toward the body, how near a turn of StartTurn units
//   away from it passes; when that is under the keep-out, the keep-out is StartRoom of it, or a little more to stay
//   StartGap off the drawn surface when the start allows. A start with room for the whole keep-out keeps it all, and so
//   does every start from an orbit.
// Route search (openleg.py open_leg, _evaluate, _fallback_search):
// - early out: a candidate whose path alone fails (a keep-out, more than MaxInflections, from an orbit a first turn to
//   port, turning under MinTurnDeg - TurnMarginDeg, or a tight turn on its first speed profile) leaves the race before
//   its speed profiles ("out (geometry)"); a trip that passed before keeps its winner;
// - fallbacks: when no first candidate passes a leg into an orbit, the Fallback* rows in order (a departure turn, a
//   run-out, a via point, the spiral's arc and shrink), each screened on its spline alone before it is built, at most
//   FallbackFull built; then the swings, waypoints on the shortest Dubins way of each radius in SwingRadii from a
//   departure to a spiral start, at most SwingTries built a radius; the first that passes wins, and the trip then
//   leaves from its start (a fallback or a swing may leave the orbit from another spot);
// - turns last: a free start the start rule applies to tries the turns after the swings, when they did not come first;
// - relay: when still none passes and the turns' distance from the relay refused some, those are tried at TurnRelayRetry
//   of it;
// - completion: when still none passes, the CompleteCount best first candidates out on their path alone are built again
//   and run in full, and when none in the race flies in FailLong s or less, the best fallbacks and swings too; the
//   failing winner is one over FailLong s only when every one is;
// - second search: a candidate that passes but takes over FailLong s does not end the search, and a winner over that is
//   not taken yet: everything is searched once more with SecondShare of every keep-out (KeepShare), and the best of both
//   searches wins. A planet close to the star or to another planet can leave no way round at the whole keep-outs.
// Jerk limit (curves.py JERK_SECONDS, Motion, ease_motion): the speed profile
// changes its acceleration at once where its passes meet a limit, and the tables used to read it with a constant speed
// between two samples, so the ship's speed went in steps (Earth to Jupiter: 0.27 then 0.63 u/s at 2 s) and a leg ended on a flat
// 0.2 u/s and a dead stop. The winner is now flown as its profile's own motion (constant acceleration between two
// samples, the rule Timing counts with) averaged over the last JerkSeconds (EaseAt): every change of acceleration is
// spread over that time, the speed and the acceleration start from 0 and reach 0 together at the stop, the distance is
// the same and the trip takes exactly JerkSeconds longer. Only Finish uses it (the legs' times, LegArcs, PlanTime): the
// search, its speed rounds and its checks keep the profile, so every trip picks the same winner as before. The
// legs planned here all start and end at rest; JerkSeconds 0 flies the profile as it is.
// EPlanner is the planner's lifecycle, SetPlanner its one setter; ERouteStep is the cursor of the work while
// it is PN_Building (no meaning in the other states), moved by SetStep, which also sets the chunk cursor Cur to 0;
// ERouteSearch is the search's phase while PN_Building, SetSearch its one setter, ResetSearch (FreeWork) its way out. The
// winner is the quickest candidate that passes, else the one with the fewest failed checks (then inflections, then
// time): openleg.py's rule, in its order.
// Every number of the rules is a var below (live_set it on the trip's GalaxyMapNormandyRoute, then plan again). The turn
// cap (YawCapDeg, 12 deg/s; curves.py YAW_CAP offline) is set here and nowhere else; the default
// pace (100 %) is GalaxyMapNormandySettings.TripPaceDefault, which the director hands the live code, and Begin takes
// the pace. Map frame: x, y in system-view map units from the star; a heading is atan2(dy, dx) (the Unreal yaw of the
// same vector), so a heading that grows turns to starboard.

enum EPlanner
{
    PN_Idle,
    PN_Building,
    PN_Ready,
    PN_Failed
};

enum ERouteStep
{
    // a candidate's waypoints and obstacles
    RP_Candidate,
    // the keep-out fixes: a path, then its check (Cur over the obstacles, then the keep-in and the fix)
    RP_FixPath,
    RP_FixCheck,
    // the never-straight rule: a path, then its check
    RP_StraightPath,
    RP_StraightCheck,
    RP_FinalPath,
    // the path being built after one of the three above (PathNext after it): Cur over the fine parameter steps, then
    // over the arc-length samples
    RP_PathFine,
    RP_PathSample,
    // the final path's inflections and the run-out's bends test; then a speed profile: its limit (Cur over the samples,
    // as in the three passes after it), the limit eroded, then smoothed, the cruise cap and the acceleration passes,
    // their smoothing, then the timing and the skip and slow tests
    RP_FinalDone,
    RP_SpeedLimit,
    RP_SpeedErode,
    RP_SpeedGauss,
    RP_SpeedPasses,
    RP_SpeedSmooth,
    RP_SpeedDone,
    // the profile on the 30 Hz grid (Cur over the ticks): the path, the yaw rate, its smoothing, its slope; then a round
    // of the yaw-acceleration cap (Cur over the ticks, then the added limit) or the checks
    RP_Grid,
    RP_GridRate,
    RP_GridSmooth,
    RP_GridAcc,
    RP_GridDone,
    RP_YawAcc,
    // the candidate's checks (the clearances were taken at RP_GeoChecks) and the best kept
    RP_Checks,
    // the winner cut into legs, their tables
    RP_Finish,
    // the route search (openleg.py): the final path's clearances (Cur over the obstacles) and its
    // checks of the path alone, before any speed profile
    RP_GeoChecks,
    // a fallback row's start and waypoints, then the screen of a fallback's or a swing's spline before it is built
    RP_Fallback,
    RP_Screen,
    // the swings of one radius: the shortlist (Cur over the departures), the next shortlist entry and bow, its clear test
    RP_SwingList,
    RP_SwingNext,
    RP_SwingClear,
    // when none passes: the next candidate of the completion queue, run again in full
    RP_Complete,
    // the turns (RQ_Turn): their merged list (one side and radius a step), then the next entry to its clear
    // test (RP_SwingClear), its screen and its build
    RP_TurnList,
    RP_TurnNext
};

// The route search's lifecycle while PN_Building (openleg.py open_leg):
// RQ_Turn the turns, first, for a free start whose destination lies TurnFirstDeg or more off the nose (a
// relay arrival): one passes, it wins; none, the first candidates follow; RQ_Tier the first candidates (Options); RQ_Fallback the fixed fallback rows (Fallback*), only when none of those passes
// a leg into an orbit; RQ_Swing the swings of each radius in SwingRadii; RQ_Complete, when still none passes, the best
// CompleteCount first candidates that left on their path alone, run again in full; RQ_CompleteFallback, when no
// candidate in the race is FailLong s or under, the same for the fallbacks and swings; RQ_Done the winner kept. Two more
// ways through it: RQ_Turn after RQ_Swing for a free start inside a keep-out (TurnLast), and once from the end back to the
// start when the winner takes over FailLong s (SearchAgain). SetSearch is its one setter; ResetSearch (from FreeWork:
// every way out of PN_Building) clears what it holds.
enum ERouteSearch
{
    RQ_Idle,
    RQ_Turn,
    RQ_Tier,
    RQ_Fallback,
    RQ_Swing,
    RQ_Complete,
    RQ_CompleteFallback,
    RQ_Done
};

// Where a candidate comes from: a first candidate (an Options entry), a fallback row, a swing, or a turn.
enum ERouteFamily
{
    RF_Tier,
    RF_Fallback,
    RF_Swing,
    RF_Turn
};

// One Planet row of the planned system. Kind: 0 sphere, 1 citadel, 2 object (a marker), 3 belt, 4 placeholder (data.py's
// kinds). Vis: the Visible test, 0 always (F974), 1 a conditional or a bool, 2 never (F975 or -1). bNever: the map
// never shows the row (NeverShownRow). Index: the table index; RowId: the row's number (ROW); World: ActiveWorld.
struct LTBody
{
    var int Index;
    var int RowId;
    var int World;
    var float X;
    var float Y;
    var float R;
    var int Kind;
    var int Vis;
    var bool bNever;
    var bool bRinged;
    var Vector ChartCentre;
    var int Turns;
};

// A spline segment: P(u) = A + B u + C u^2 + D u^3 for u = t - T0 in [0, H] (chord-length parameter t).
struct LTSeg
{
    var Vector A;
    var Vector B;
    var Vector C;
    var Vector D;
    var float T0;
    var float H;
};

// A keep-out the path must stay out of: the star (Body -1) or a body.
struct LTObstacle
{
    var Vector C;
    var float K;
    var int Body;
};

// One leg of the plan (the contract's kinds). K0, K1: its samples on the trip's path; T0, S0: the trip time and
// arc length at its start; T, Length: its own. Subject: the body the cockpit weighs (-1 none) and its role (1 origin,
// 4 destination). Centre: the middle of its bounding box (the watch camera's framing point).
struct LTLeg
{
    var int Kind;
    var int FromCode;
    var int ToCode;
    var int K0;
    var int K1;
    var float T0;
    var float S0;
    var float T;
    var float Length;
    var int Subject;
    var int SubjectRole;
    var Vector Centre;
};

// On the map the ship can point down the launch lane while still moving
// across it. Keep the actual velocity and the bow separate for the cockpit.
// Times are seconds into the leg. Yaw and rate are in radians and radians/s.
struct MarkerKnot
{
    var Vector P;
    var Vector V;
    var float T;
    var float Yaw;
    var float Rate;
};

var transient array<MarkerKnot> KnotsForView;
var float MarkerTurnAccel;

// A swing (openleg.py swing_shortlist, _csc): the shortest way of radius R from a start pose (A, HA) to the approach
// spiral's first point W (or Lead units before it on W's heading): a turn D1 (+1 starboard, -1 port) of A1 radians round
// C1 to the tangent point T1, the straight to T2, a turn D2 of A2 radians round C2. B, HB: the orbit point the spiral
// ends at. Length: the way's length plus Lead.
struct LTSwing
{
    var float Length;
    var Vector A;
    var Vector HA;
    var Vector W;
    var Vector HW;
    var Vector B;
    var Vector HB;
    var Vector C1;
    var int D1;
    var float A1;
    var Vector T1;
    var Vector T2;
    var Vector C2;
    var int D2;
    var float A2;
    var float Lead;
};

// A turn (openleg.py turn_list): from the start pose a turn D1 (+1 starboard, -1 port) of radius R1 round C1
// for A1 radians to the joint P (heading HP), then one circular arc D2 of radius R2 round C2 for A2 radians into the
// approach spiral's first point W with W's heading HW (a bi-arc). B, HB: the orbit point the spiral ends at. Length:
// the two arcs' length.
struct LTTurn
{
    var float Length;
    var Vector C1;
    var int D1;
    var float R1;
    var float A1;
    var Vector P;
    var Vector HP;
    var Vector C2;
    var int D2;
    var float R2;
    var float A2;
    var Vector W;
    var Vector HW;
    var Vector B;
    var Vector HB;
};

// A candidate that left the race on its path alone (out "geometry"), kept so the completion can build it again (it is
// deterministic): Index the Options entry (RF_Tier) or the fallback row (RF_Fallback); Swing, Radius and Bow a swing's.
// Fails, Infl and Length rank it (openleg.py: fails, then inflections for a first candidate, then the path's length).
struct LTTried
{
    var ERouteFamily Family;
    var int Index;
    var int Fails;
    var int Infl;
    var float Length;
    var float Radius;
    var float Bow;
    var LTSwing Swing;
};

var transient EPlanner Planner;
var transient ERouteStep RouteStep;
var transient ERouteSearch Search;

// ---- tuning (geometry.py and curves.py) -----------------------------------------------------------------------------
var float YawCapDeg;
var float YawAccCapDeg;
var float BodyCapDeg;
var float MinAlphaDeg;
var float VMax;
var float AMax;
var float SmoothUnits;
var float FlattenPercentile;
var float PathStep;
var float OrbitEnd;
var float PassMin;
var float PassMax;
var float KeepIn;
var float PassAlphaDeg;
var float DepartTurnDeg;
var float RunOut;
var float RunOutBendDeg;
var float NoPivotEdge;
var float MinTurnRadius;
var float SlowAverage;
var float SlowGrace;
var int OutFails;
var float SpiralShrink;
var int WideSamples;
var float ApproachPortDeg;
var float ApproachArcDeg;
var float YawSlack;
var int MaxInflections;
var int MaxCandidates;
var float MinTurnDeg;
var float SlowSpeed;
var int YawAccRounds;
var float StarDestShare;
// The start rule (StartKeep; geometry.py START_*): the turn away from the body it counts on (units), the share of the
// room kept clear, the most of it kept clear for the star's drawn surface, and the gap off a drawn surface (units).
var float StartTurn;
var float StartRoom;
var float StartStar;
var float StartGap;
var float PlanetR;
var float ObjectR;
var float StarR0;
var float MapScale;
var float MapBias;
var string PlanetTablePath;
var string SystemTablePath;
var string ClusterTablePath;
// The jerk limit (s): the winner flown as its profile averaged over this (EaseAt); 0: the profile as it is.
var float JerkSeconds;
// The planner's budget a tick, in estimated float operations; the target cost of one chunk of a pass; and the cost
// estimates of each pass's items: a fine path step, an arc-length sample, a sample against an obstacle, a way-in point of
// the approach spiral, a sample's limit and each body's share of it, a filter tap, a sample of the cruise cap and the
// acceleration passes, a grid tick sampled, a tick of the yaw rate or its slope, a tick of a yaw-acceleration round, a
// segment piece of the flown motion's window (EaseAt, at RP_Finish).
var int StepBudget;
var int ChunkOps;
var int CostPathFine;
var int CostPathSample;
var int CostObstacle;
var int CostWaySample;
var int CostLimit;
var int CostSpeedBody;
var int CostTap;
var int CostSort;
var int CostGridSample;
var int CostGridStep;
var int CostGridFactor;
var int CostEaseSeg;
var int MaxSteps;
// The route search (openleg.py). bGeometryOut: a candidate whose path alone fails (a keep-out, more
// than MaxInflections, a first turn to port, turning under MinTurnDeg - TurnMarginDeg, or a tight turn on its first speed
// profile) leaves the race before its speed profiles (GEOMETRY_OUT). The fallback rows, tried in this order when no
// first candidate passes a leg into an orbit (FALLBACKS): the departure turn (deg; OrbitDepartureClear), the run-out's
// length and bend, a via point's distance and angle beside the chord, the approach spiral's arc and shrink (100: none);
// at most FallbackFull built in full. Swings (SwingRadii in order): from each of SwingDepartures (deg; a free spot: its
// own pose) to each of the spiral's 24 starts, the SwingList shortest kept, at most SwingTries built a radius; a waypoint
// every SwingArcStep deg of turn, none closer than SwingGap; a last turn to starboard also ending SwingLead before W; a
// same-way straight bowed by each of SwingBows; the polyline's clear test every SwingClearStep. The screen: ScreenSamples
// a segment, the tight test ScreenEdge units clear of the orbit ends. When none passes: CompleteCount candidates run again
// in full; a failing winner over FailLong s only when every one is. SecondShare: the share of every keep-out the second
// search keeps (SearchAgain). DepartSteps: OrbitDepartureClear's turns (deg).
// CostSpiralStart, CostCsc, CostClearPoint, CostScreenSample: the estimates of a spiral start of the swing list, a Dubins
// way, a clear-test point against one obstacle, a screen sample.
var bool bGeometryOut;
var float TurnMarginDeg;
var array<float> FallbackDep;
var array<float> FallbackRoLen;
var array<float> FallbackRoBend;
var array<float> FallbackViaDist;
var array<float> FallbackViaAng;
var array<float> FallbackArc;
var array<float> FallbackShrink;
var int FallbackFull;
var array<float> SwingRadii;
var array<float> SwingDepartures;
var int SwingTries;
var int SwingList;
var float SwingLead;
var array<float> SwingBows;
var float SwingArcStep;
var float SwingGap;
var float SwingClearStep;
var int ScreenSamples;
var float ScreenEdge;
var int CompleteCount;
var float FailLong;
var float SecondShare;
var array<int> DepartSteps;
var int CostSpiralStart;
var int CostCsc;
var int CostClearPoint;
var int CostScreenSample;
// The turns (openleg.py TURN_*): TurnFirstDeg the destination's least angle off a free start's nose that tries
// them; TurnSides the first turn's ways (+1 starboard, -1 port) and TurnRadii its radii, a list each; TurnScanFrom,
// TurnScanTo, TurnScanStep (deg) the first turn's angles scanned, TurnBisect the halvings that pin a root; TurnWideMin
// (units) and TurnWideShare (widest orbits) the second arc's radius bounds; TurnTries the turns built in full, at most;
// TurnArcStep (deg) and TurnSeg (units) the most between two waypoints of an arc (TurnSeg the second arc's only);
// CostTurnEval one angle of the scan or a halving (StepCost).
var float TurnFirstDeg;
var array<int> TurnSides;
var array<float> TurnRadii;
var float TurnScanFrom;
var float TurnScanTo;
var float TurnScanStep;
var int TurnBisect;
var float TurnWideMin;
var float TurnWideShare;
var int TurnTries;
var float TurnArcStep;
var float TurnSeg;
var int CostTurnEval;
// TurnRelayShare: in the relay's system a turn's waypoints stay this share of the relay's hover radius off its point
// (openleg.py TURN_RELAY_SHARE). bRelayKeep, RelayPos, RelayHoverR: the relay the caller gave (SetRelayKeep, before
// Begin).
var float TurnRelayShare;
// TurnRelayRetry: when no way passes and the relay's distance refused a turn, the refused turns are tried once more at this
// share of that distance (openleg.py TURN_RELAY_RETRY), before a way that fails a check is flown. bRelayRefused: a turn was
// refused for the relay in the running search. bRelayRetry: that second try is on, or done.
var float TurnRelayRetry;
var transient bool bRelayRefused;
var transient bool bRelayRetry;
// TurnKeepIn: widest orbits, the screen's edge for a turn's waypoints (openleg.py TURN_KEEP_IN; the build pulls the path
// in to KeepIn).
var float TurnKeepIn;
var transient bool bRelayKeep;
var transient Vector RelayPos;
var transient float RelayHoverR;

// ---- the request ------------------------------------------------------------------------------------------------
var transient int SysCode;
var transient int SysRowId;
var transient float Pace;
var transient int OriginBody;
var transient int DestBody;
var transient bool bOrbitStart;
var transient bool bCloseTransfer;
var transient bool bCelestial;
var transient bool bLunar;
var transient LunarPath Moon;
var transient int Epoch;
var transient float PreviewDelay;
var transient float PreviewTime;
var transient bool bStarDest;
var transient Vector StartPos;
var transient Vector StartHeading;
var transient Vector EndPos;
var transient Vector WPoint;
var transient int DestCode;
var transient int OriginCode;
var transient string Problem;

// ---- the system --------------------------------------------------------------------------------------------------
var transient array<LTBody> Bodies;
var transient float StarR;
var transient float ShownOrbit;
var transient Bio2DA PlanetTable;
var transient Bio2DA SystemTable;
var transient Bio2DA ClusterTable;

// ---- the candidate being built ------------------------------------------------------------------------------------
// Options: the candidates in order, a body index for a flyby, -1 the way with no flyby, -2 the same with the run-out.
var transient array<int> Options;
var transient int CandIndex;
var transient int FlybyBody;
var transient bool bRunOut;
// the run-out point (BuildOptions), the inflections of the no-flyby way's final path (-1 until it is built: the
// run-out's test), and the candidate's slow limit in seconds
var transient Vector RunOutPos;
var transient int PlainInfl;
var transient float SlowLimit;
var transient array<Vector> Pts;
var transient Vector H0;
var transient Vector H1;
var transient array<LTObstacle> Obstacles;
var transient int FixIter;
var transient int StraightIter;
var transient int SpeedRound;
var transient bool bSpeedExtra;
var transient int Fixes;
var transient array<float> Knots;
var transient array<LTSeg> Segs;
// the chunk cursor of the current step (SetStep sets it to 0): the next sample, tick or obstacle of its pass
var transient int Cur;
// the path being built: the step after it, its fine parameter steps and their arc lengths (LastSp the speed at the last
// one), its arc-length samples less one, and the fine cursor of RP_PathSample
var transient ERouteStep PathNext;
var transient array<float> FineT;
var transient array<float> FineS;
var transient int NFine;
var transient float LastSp;
var transient int PathK;
var transient int PathJ;
// the keep-out check's worst so far, over its chunks: the obstacle (-2 none), its sample, how deep
var transient int FixWorstO;
var transient int FixWorstI;
var transient float FixWorst;
var transient array<float> PS;
var transient array<float> PT;
var transient array<float> PX;
var transient array<float> PY;
var transient array<float> PH;
var transient array<float> PK;
var transient float Ds;
var transient float PathLen;
var transient array<float> Lim;
var transient array<float> V;
var transient array<float> Tm;
var transient array<float> Extra;
var transient array<float> Floor;
var transient array<float> Passes;
var transient array<float> Factor;
var transient array<float> Work;
var transient array<float> Work2;
// the current profile on the 30 Hz grid (curves.py sample_time): GridN ticks; GS the arc length, GHd the heading
// (unwrapped, radians), GV the speed, GYr the yaw rate (deg/s), GAcc its smoothed slope (deg/s2) and GridAccPeak its peak;
// Hu the path's unwrapped heading and GridJ, GridK the time and arc cursors while it is sampled; YawIdx the path cursor
// of a yaw-acceleration round
var transient int GridN;
var transient array<float> Hu;
var transient int GridJ;
var transient int GridK;
var transient int YawIdx;
var transient float GridAccPeak;
var transient array<float> GHd;
var transient array<float> GYr;
var transient array<float> GAcc;
var transient array<float> GS;
var transient array<float> GV;
var transient float CandYawPeak;
var transient float CandAccPeak;
var transient float CandAbsTurn;
// the top speed (of V), and the tight-turn rule's numbers: the tightest radius outside the orbit seconds (-1: none)
// and when it comes
var transient float CandTop;
var transient float CandMinRadius;
var transient float CandMinRadiusT;
var transient int CandInfl;
var transient int CandFirst;
var transient int CandFails;
var transient string CandFailText;
var transient string CandText;
var transient string CandViolations;
var transient int EvalSeg;
// The route search's cursors (ResetSearch clears them). CandNo: the candidate's number in the log (every family, the
// screened too: stage1.py's numbering); CandFamily, CandLabel: where it comes from, its name; CandStart, CandHeading: its
// start pose (a fallback or a swing may leave its orbit from another spot); bGeoOut: it leaves on its path alone (off
// when the completion builds it again); bRebuild: the completion's; CandTurn: its path's turning (deg). FallbackRow,
// FallbackBuilt: the next row, the rows built in full. Swings: the shortlist of radius SwingRadii[SwingRadius] (Cur over
// the departures while RP_SwingList), SwingSlot and SwingBow the entry and bow tried next, SwingBuilt the entries built,
// SwingWays the Dubins ways weighed; CurSwing, CurRadius, CurBow, NClear: the swing being tried and its clear test's
// points. GeoOuts: the candidates out on their path alone; CompleteQueue, CompleteCur: the completion's picks of them.
var transient int CandNo;
var transient ERouteFamily CandFamily;
var transient string CandLabel;
var transient Vector CandStart;
var transient Vector CandHeading;
var transient bool bGeoOut;
var transient bool bRebuild;
var transient float CandTurn;
var transient int FallbackRow;
var transient int FallbackBuilt;
var transient array<LTSwing> Swings;
var transient int SwingRadius;
var transient int SwingSlot;
var transient int SwingBow;
var transient int SwingBuilt;
var transient int SwingWays;
var transient LTSwing CurSwing;
var transient float CurRadius;
var transient float CurBow;
var transient int NClear;
var transient array<LTTried> GeoOuts;
var transient array<int> CompleteQueue;
var transient int CompleteCur;
// The turns' cursors (ResetSearch clears them): Turns the merged list, shortest first; TurnSideI, TurnRadiusI the side
// and radius RP_TurnList weighs next; TurnSlot the entry tried next, TurnBuilt the turns built; TurnWays the roots
// weighed; CurTurn the turn being tried.
var transient array<LTTurn> Turns;
var transient int TurnSideI;
var transient int TurnRadiusI;
var transient int TurnSlot;
var transient int TurnBuilt;
var transient int TurnWays;
var transient LTTurn CurTurn;
// the share of every keep-out the running search keeps: 1, SecondShare in the second search (ResetSearch: 1 again)
var transient float KeepShare;

// ---- the best candidate so far, and the result --------------------------------------------------------------------
var transient bool bHaveBest;
var transient int BestFails;
var transient int BestInfl;
var transient float BestTime;
var transient int BestCand;
var transient string BestName;
var transient Vector BestStart;
var transient Vector BestHeading;
var transient float BestTop;
var transient float BestMinRadius;
var transient float BestMinRadiusT;
var transient float BestSlowLimit;
var transient Vector BestW;
var transient array<Vector> BestPts;
var transient array<float> BestKnots;
var transient array<LTSeg> BestSegs;
var transient array<float> BestPS;
var transient array<float> BestPT;
var transient array<float> BestPX;
var transient array<float> BestPY;
var transient array<float> BestTm;
var transient array<float> BestV;
// The plan: its spline (Segs, Knots of the winner), its legs, and per leg 256 arc lengths by time (LegArcs) and 256 spline
// parameters by arc length (LegParams), as PoseAt reads them each tick.
var transient array<LTSeg> PlanSegs;
var transient array<float> PlanKnots;
var transient array<LTLeg> Legs;
var transient array<float> LegArcs;
var transient array<float> LegParams;
var transient float PlanTime;
var transient float PlanLength;
var transient array<string> PlanLines;
// Work done: steps and estimated operations in all, and the ticks Step was called in.
var transient int StepsDone;
var transient int OpsDone;
var transient int TicksUsed;
var transient int PeakTickOps;

// ---- small vector helpers ------------------------------------------------------------------------------------------

public static function Vector Unit2(Vector A)
{
    local float N;

    A.Z = 0.0;
    N = Sqrt(A.X * A.X + A.Y * A.Y);
    if (N > 0.000000001)
    {
        return A / N;
    }
    return vect(1.0, 0.0, 0.0);
}

public static function Vector Rot2(Vector A, float Degrees)
{
    local Vector R;
    local float C;
    local float S;

    C = Cos(Degrees * DegToRad);
    S = Sin(Degrees * DegToRad);
    R.X = C * A.X - S * A.Y;
    R.Y = S * A.X + C * A.Y;
    return R;
}

public static function float Cross2(Vector A, Vector B)
{
    return A.X * B.Y - A.Y * B.X;
}

public static function float Dot2(Vector A, Vector B)
{
    return A.X * B.X + A.Y * B.Y;
}

public static function float Len2(Vector A)
{
    return Sqrt(A.X * A.X + A.Y * A.Y);
}

public static function float Ang(Vector A)
{
    return Atan2(A.Y, A.X);
}

public static function Vector DirOf(float Radians)
{
    local Vector R;

    R.X = Cos(Radians);
    R.Y = Sin(Radians);
    return R;
}

// x wrapped to [-pi, pi), as Python's (x + pi) % (2 pi) - pi.
public static function float WrapPi(float X)
{
    return X - 6.28318531 * float(FFloor((X + 3.14159265) / 6.28318531));
}

public static function float TurnDeg(Vector A, Vector B)
{
    return Abs(WrapPi(Ang(B) - Ang(A)) * RadToDeg);
}

// A heading in map yaw units, 0-65535.
public static function int YawOf(Vector Heading)
{
    return int(Round(Ang(Heading) * 65536.0 / 6.28318531)) & 65535;
}

public static function Vector HeadingOfYaw(int Yaw)
{
    return DirOf(float(Yaw & 65535) * 6.28318531 / 65536.0);
}

// ---- the lifecycle ---------------------------------------------------------------------------------------------------

// The only writer of Planner. Every change logs "Live: planner old -> new (why)". Leaving PN_Building frees the work
// arrays; PN_Idle frees everything, the plan's tables too.
public function SetPlanner(EPlanner NewState, string Why)
{
    local EPlanner OldState;

    if (NewState == Planner)
    {
        return;
    }
    OldState = Planner;
    Planner = NewState;
    LogInternal("Live: planner " $ GetEnum(Enum'EPlanner', OldState) $ " -> " $ GetEnum(Enum'EPlanner', NewState) $ " ("
        $ Why $ ")", 'GalaxyMapNormandy');
    if (NewState == EPlanner.PN_Building)
    {
        StartSearch();
    }
    else
    {
        FreeWork();
    }
    if (NewState == EPlanner.PN_Idle)
    {
        FreeAll();
    }
}

// The search from its start (PN_Building, and SearchAgain's second one): the turns when they come first, else the first
// candidates.
public function StartSearch()
{
    CandIndex = 0;
    PlainInfl = -1;
    GeoOuts.Length = 0;
    bRelayRefused = FALSE;
    bRelayRetry = FALSE;
    if (TurnFirst())
    {
        BeginTurns("the destination lies " $ int(Round(TurnDeg(StartHeading, BodyPos(DestBody) - StartPos)))
            $ " deg off the nose: the turns first");
    }
    else
    {
        SetStep(ERouteStep.RP_Candidate, "");
        SetSearch(ERouteSearch.RQ_Tier, "the first candidates");
    }
}

// The work cursor of PN_Building (silent: SetPlanner logs the lifecycle, AddLine each candidate); a new step starts its
// pass at its first item (Cur 0).
public function SetStep(ERouteStep NewStep, string Why)
{
    RouteStep = NewStep;
    Cur = 0;
}

// The only writer of Search: a change logs "Live: search old -> new (why)" (RQ_Idle quietly: ResetSearch's).
public function SetSearch(ERouteSearch NewSearch, string Why)
{
    local ERouteSearch OldSearch;

    if (NewSearch == Search)
    {
        return;
    }
    OldSearch = Search;
    Search = NewSearch;
    if (NewSearch != ERouteSearch.RQ_Idle)
    {
        AddLine("search " $ GetEnum(Enum'ERouteSearch', OldSearch) $ " -> " $ GetEnum(Enum'ERouteSearch', NewSearch)
            $ " (" $ Why $ ")");
    }
}

// Everything the route search holds let go and its cursors back to 0 (FreeWork: every way out of PN_Building, the
// winner kept, a failure, Clear).
public function ResetSearch()
{
    SetSearch(ERouteSearch.RQ_Idle, "");
    Swings.Length = 0;
    GeoOuts.Length = 0;
    CompleteQueue.Length = 0;
    CompleteCur = 0;
    FallbackRow = 0;
    FallbackBuilt = 0;
    SwingRadius = 0;
    SwingSlot = 0;
    SwingBow = 0;
    SwingBuilt = 0;
    SwingWays = 0;
    NClear = 0;
    Turns.Length = 0;
    TurnSideI = 0;
    TurnRadiusI = 0;
    TurnSlot = 0;
    TurnBuilt = 0;
    TurnWays = 0;
    bRelayRefused = FALSE;
    bRelayRetry = FALSE;
    bGeoOut = FALSE;
    bRebuild = FALSE;
    KeepShare = 1.0;
}

public function bool IsBuilding()
{
    return Planner == EPlanner.PN_Building;
}

public function string PlannerName()
{
    return string(GetEnum(Enum'EPlanner', Planner));
}

public function bool IsReady()
{
    return Planner == EPlanner.PN_Ready;
}

// Every array let go (the plan's tables included): the planner back to PN_Idle. The tables are freed when the trip
// ends.
public function Clear(string Why)
{
    SetPlanner(EPlanner.PN_Idle, Why);
}

public function FreeAll()
{
    KnotsForView.Length = 0;
    Bodies.Length = 0;
    Options.Length = 0;
    Pts.Length = 0;
    Obstacles.Length = 0;
    Knots.Length = 0;
    Segs.Length = 0;
    FreeWork();
    BestPts.Length = 0;
    BestKnots.Length = 0;
    BestSegs.Length = 0;
    BestPS.Length = 0;
    BestPT.Length = 0;
    BestPX.Length = 0;
    BestPY.Length = 0;
    BestTm.Length = 0;
    BestV.Length = 0;
    PlanSegs.Length = 0;
    PlanKnots.Length = 0;
    Legs.Length = 0;
    LegArcs.Length = 0;
    LegParams.Length = 0;
    PlanLines.Length = 0;
    PlanTime = 0.0;
    PlanLength = 0.0;
    bHaveBest = FALSE;
}

// The work arrays of the candidates (kept the plan's tables).
public function FreeWork()
{
    PS.Length = 0;
    PT.Length = 0;
    PX.Length = 0;
    PY.Length = 0;
    PH.Length = 0;
    PK.Length = 0;
    FineT.Length = 0;
    FineS.Length = 0;
    Lim.Length = 0;
    V.Length = 0;
    Tm.Length = 0;
    Extra.Length = 0;
    Floor.Length = 0;
    Passes.Length = 0;
    Factor.Length = 0;
    Work.Length = 0;
    Work2.Length = 0;
    Hu.Length = 0;
    GHd.Length = 0;
    GYr.Length = 0;
    GAcc.Length = 0;
    GS.Length = 0;
    GV.Length = 0;
    ResetSearch();
}

// ---- the system's data -------------------------------------------------------------------------------------------

public function Bio2DA FindTable(string Path)
{
    local Bio2DA T;

    T = Bio2DA(FindObject(Path, Class'Bio2DA'));
    if (T == None)
    {
        T = Bio2DA(DynamicLoadObject(Path, Class'Bio2DA', TRUE));
    }
    return T;
}

public static function string TwoDigits(int N)
{
    return N < 10 ? ("0" $ N) : string(N);
}

// data.py's vis_kind: 0 always (F974), 1 a conditional or a plot bool (column 0), 2 never (F975 or -1).
public static function int VisKind(int Cond, int Func)
{
    if (Cond == 0)
    {
        return 1;
    }
    if (Func == 975 || Func == -1)
    {
        return 2;
    }
    if (Func == 974)
    {
        return 0;
    }
    return 1;
}

// The rows of system Code (cluster x 10000 + system x 100) into Bodies, the star's radius and the widest orbit the map
// shows (data.py System.finish). FALSE with Problem set when the tables or the system cannot be read.
public function bool LoadSystem(int Code)
{
    local LTBody B;
    local name Label;
    local string Wanted;
    local float X;
    local float Y;
    local float Scale;
    local float Orbit;
    local float TrueOrbit;
    local int ClusterId;
    local int SystemIndex;
    local int Row;
    local int Value;
    local int Ring;
    local int SLT;
    local int PLT;
    local int VC;
    local int VF;
    local int UC;
    local int UF;
    local int UseKind;

    Bodies.Length = 0;
    PlanetTable = FindTable(PlanetTablePath);
    SystemTable = FindTable(SystemTablePath);
    ClusterTable = FindTable(ClusterTablePath);
    if (PlanetTable == None || SystemTable == None || ClusterTable == None)
    {
        Problem = "no galaxy map table";
        return FALSE;
    }
    ClusterId = -1;
    Wanted = "Cluster" $ TwoDigits(Code / 10000);
    for (Row = 0; Row < ClusterTable.GetNumRows(); Row++)
    {
        if (ClusterTable.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= Wanted)
        {
            ClusterId = ClusterTable.GetRowNumber(Row);
            break;
        }
    }
    SystemIndex = -1;
    Wanted = "System" $ TwoDigits((Code / 100) % 100);
    for (Row = 0; ClusterId >= 0 && Row < SystemTable.GetNumRows(); Row++)
    {
        if (SystemTable.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= Wanted
            && SystemTable.GetIntEntryIN(Row, 'Cluster', Value) && Value == ClusterId)
        {
            SystemIndex = Row;
            break;
        }
    }
    if (SystemIndex < 0)
    {
        Problem = "no System row for " $ Code;
        return FALSE;
    }
    SysCode = Code / 100 * 100;
    SysRowId = SystemTable.GetRowNumber(SystemIndex);
    Scale = 1.0;
    if (!SystemTable.GetFloatEntryIN(SystemIndex, 'Scale', Scale))
    {
        Scale = 1.0;
    }
    StarR = StarR0 * Scale;
    for (Row = 0; Row < PlanetTable.GetNumRows(); Row++)
    {
        if (!PlanetTable.GetIntEntryIN(Row, 'System', Value) || Value != SysRowId)
        {
            continue;
        }
        if (!PlanetTable.GetFloatEntryIN(Row, 'X', X) || !PlanetTable.GetFloatEntryIN(Row, 'Y', Y))
        {
            continue;
        }
        Scale = 1.0;
        PlanetTable.GetFloatEntryIN(Row, 'Scale', Scale);
        Ring = 0;
        SLT = 0;
        PLT = 0;
        VC = 0;
        VF = 0;
        UC = 0;
        UF = 0;
        PlanetTable.GetIntEntryIN(Row, 'OrbitRing', Ring);
        PlanetTable.GetIntEntryIN(Row, 'SystemLevelType', SLT);
        PlanetTable.GetIntEntryIN(Row, 'PlanetLevelType', PLT);
        PlanetTable.GetIntEntryIN(Row, 'VisibleConditional', VC);
        PlanetTable.GetIntEntryIN(Row, 'VisibleFunction', VF);
        PlanetTable.GetIntEntryIN(Row, 'UsableConditional', UC);
        PlanetTable.GetIntEntryIN(Row, 'UsableFunction', UF);
        B.Index = Row;
        B.RowId = PlanetTable.GetRowNumber(Row);
        B.World = 0;
        PlanetTable.GetIntEntryIN(Row, 'ActiveWorld', B.World);
        B.X = X * MapScale - MapBias;
        B.Y = Y * MapScale - MapBias;
        B.ChartCentre.X = B.X;
        B.ChartCentre.Y = B.Y;
        B.R = (SLT == 1 ? ObjectR : PlanetR) * Scale;
        B.Vis = VisKind(VC, VF);
        UseKind = VisKind(UC, UF);
        B.bRinged = SLT == 2;
        if (Ring == 2)
        {
            B.Kind = 3;
        }
        else if (PLT == 4 && SLT == 1)
        {
            B.Kind = 1;
        }
        else if (PLT == 1 && (SLT == 0 || SLT == 2))
        {
            B.Kind = 0;
        }
        else if (PLT == 0 && SLT == 0)
        {
            // the one placeholder row of the installed tables (data.py's '*Placeholder*' name test)
            B.Kind = 4;
        }
        else
        {
            B.Kind = 2;
        }
        B.bNever = Ring != 2 && B.Vis == 2 && UseKind == 2;
        Bodies[Bodies.Length] = B;
    }
    if (Bodies.Length == 0)
    {
        Problem = "no Planet row in system " $ Code;
        return FALSE;
    }
    ShownOrbit = 0.0;
    TrueOrbit = 0.0;
    for (Row = 0; Row < Bodies.Length; Row++)
    {
        Orbit = Sqrt(Bodies[Row].X * Bodies[Row].X + Bodies[Row].Y * Bodies[Row].Y);
        TrueOrbit = FMax(TrueOrbit, Orbit);
        if (!Bodies[Row].bNever && Orbit >= 1.0)
        {
            ShownOrbit = FMax(ShownOrbit, Orbit);
        }
    }
    if (ShownOrbit <= 0.0)
    {
        ShownOrbit = TrueOrbit;
    }
    if (bCelestial)
    {
        PlaceSystem(Epoch);
    }
    return TRUE;
}

// Co-orbit nearby objects. Only a clear radial gap separates bands.
// A selectable moon inherits its parent's year. Its local motion
// is applied afterwards and cannot change the bands of other planets.
// Periods are 24, 12 and 8 hours of game time, with the faster paths
// nearer the star. The station, belts and placeholders stay in place.
public function PlaceSystem(int Milliseconds)
{
    local array<int> Rows;
    local int I;
    local int J;
    local int Rate;
    local float Radius;
    local float Prior;
    local Vector P;

    Epoch = Milliseconds;
    for (I = 0; I < Bodies.Length; I++)
    {
        if (Bodies[I].bNever || (Bodies[I].Kind != 0 && Bodies[I].Kind != 2)
            || Bodies[I].World % 100 == 0 || Len2(Bodies[I].ChartCentre) < 1.0)
        {
            continue;
        }
        Radius = Len2(Bodies[I].ChartCentre);
        J = Rows.Length;
        Rows.Length = J + 1;
        while (J > 0 && Len2(Bodies[Rows[J - 1]].ChartCentre) < Radius)
        {
            Rows[J] = Rows[J - 1];
            J--;
        }
        Rows[J] = I;
    }
    Rate = 1;
    for (J = 0; J < Rows.Length; J++)
    {
        I = Rows[J];
        Radius = Len2(Bodies[I].ChartCentre);
        if (Prior - Radius >= 25.0)
        {
            Rate = Min(3, Rate + 1);
        }
        Bodies[I].Turns = Rate;
        P = Class'NormandyFlightPlanV2'.static.RotateFlat(Bodies[I].ChartCentre,
            Class'NormandyFlightPlanV2'.static.DegreesAt(Epoch, Rate));
        Bodies[I].X = P.X;
        Bodies[I].Y = P.Y;
        Prior = Radius;
    }
    Moon.ParentTurns = 0;
    if (bLunar && SysCode == 30100)
    {
        I = BodyOfWorld(30103);
        J = BodyOfWorld(30110);
        if (I >= 0 && J >= 0 && Bodies[I].RowId == 6 && Bodies[J].RowId == 13
            && Bodies[I].Kind == 0 && Bodies[J].Kind == 0 && Bodies[I].Turns == Bodies[J].Turns)
        {
            Moon = Class'NormandyFlightPlanV3'.static.LunarPlane(
                Bodies[I].ChartCentre, Bodies[J].ChartCentre, Bodies[I].Turns);
            if (Moon.ParentTurns > 0)
            {
                P = Class'NormandyFlightPlanV3'.static.LunarCentre(Moon, Epoch);
                Bodies[J].X = P.X;
                Bodies[J].Y = P.Y;
            }
        }
    }
}

// The preview and the flight use the same local duration and the
// same elapsed time since dispatch, including any earlier jumps.
public function Vector PreviewShift(int Side, float T, float Span)
{
    local Vector Speed;
    local float W;
    local float Slope;

    W = Class'NormandyFlightPlanV3'.static.LunarWeight(Side, T, PreviewDelay, Span, Slope);
    return Class'NormandyFlightPlanV3'.static.LunarDelta(Moon, Epoch, T, Speed) * W;
}

// Body I's centre; -1, the star's (the destination of a trip to a spot by the star).
public function Vector BodyPos(int I)
{
    local Vector P;

    if (I >= 0)
    {
        P.X = Bodies[I].X;
        P.Y = Bodies[I].Y;
    }
    return P;
}

// The arrival search tests 24 bearings. Rotate the test directions
// with the planet, otherwise a rigid turn of a planet and its moon
// can select a different approach, even a detour around the star.
public function float ArrivalBearing(int Body, int Index)
{
    local float Base;

    if (bCelestial && Body >= 0)
    {
        Base = Class'NormandyFlightPlanV2'.static.DegreesAt(Epoch, Bodies[Body].Turns);
    }
    return (Base + 15.0 * float(Index)) * DegToRad;
}

// The body of this system with ActiveWorld Code, -1 for none.
public function int BodyOfWorld(int Code)
{
    local int I;

    for (I = 0; I < Bodies.Length; I++)
    {
        if (Bodies[I].World == Code)
        {
            return I;
        }
    }
    return -1;
}

// The body with an orbit (a sphere, the Citadel or an object, shown) P is in: inside its sphere, or within 1 unit of its
// centre; the nearest one, -1 for none.
public function int OrbitBodyAt(Vector P)
{
    local float Best;
    local float D;
    local int Found;
    local int I;

    Found = -1;
    for (I = 0; I < Bodies.Length; I++)
    {
        if (Bodies[I].Kind > 2 || Bodies[I].bNever)
        {
            continue;
        }
        D = Len2(P - BodyPos(I));
        if (D <= (Bodies[I].Kind == 0 ? FMax(1.0, Bodies[I].R) : 1.0) && (Found < 0 || D < Best))
        {
            Found = I;
            Best = D;
        }
    }
    return Found;
}

// geometry.py keep_out: the room kept round a body the ship does not fly by (KeepShare of it in the running search).
public function float KeepOut(int I)
{
    if (Bodies[I].Kind == 3 || Bodies[I].Kind == 4 || Bodies[I].bNever)
    {
        return 0.0;
    }
    if (Bodies[I].Kind == 2)
    {
        return KeepShare * 12.0;
    }
    if (Bodies[I].Kind == 1)
    {
        return KeepShare * (Bodies[I].R + 8.0);
    }
    return KeepShare * FMax(4.0 * Bodies[I].R, Bodies[I].R + 8.0);
}

public function float StarKeep()
{
    return KeepShare * FMax(FMax(2.5 * StarR, 0.12 * ShownOrbit), 12.0);
}

// geometry.py start_keep, the start rule: what is left of the keep-out K of a body (centre C, drawn radius R; bStar: the
// star) for a ship that starts at rest from a free spot. Its room is its distance from C, or, with its nose toward C, how
// near C a turn of radius StartTurn away from it passes. A room of K or more changes nothing. Less: the keep-out is
// StartRoom of the room, or more to stay StartGap off the drawn surface as far as the start allows (the star: up to
// StartStar of the room; a planet: up to StartRoom of the distance). At the centre itself the room is 0: no keep-out.
public function float StartKeep(float K, Vector C, float R, bool bStar)
{
    local Vector A;
    local Vector H;
    local float D;
    local float Room;

    if (bOrbitStart)
    {
        return K;
    }
    A = StartPos - C;
    H = Unit2(StartHeading);
    D = Len2(A);
    Room = D;
    if (Dot2(A, H) < 0.0)
    {
        Room = Sqrt(D * D + StartTurn * StartTurn + 2.0 * StartTurn * Abs(Cross2(A, H))) - StartTurn;
    }
    if (Room >= K)
    {
        return K;
    }
    return FMax(StartRoom * Room, FMin((bStar ? StartStar * Room : StartRoom * D), R + StartGap));
}

// geometry.py start_inside: the start rule lowers a keep-out for this start, the star's or a body's.
public function bool StartInside()
{
    local float K;
    local int I;

    K = StarKeep();
    if (StartKeep(K, vect(0.0, 0.0, 0.0), StarR, TRUE) < K)
    {
        return TRUE;
    }
    for (I = 0; I < Bodies.Length; I++)
    {
        K = KeepOut(I);
        if (StartKeep(K, BodyPos(I), Bodies[I].R, FALSE) < K)
        {
            return TRUE;
        }
    }
    return FALSE;
}

// geometry.py pass_distance (not a hero): r / sin(3 deg), held in [max(r + 5, 15), min(45, max(0.45 R, r + 6))].
public function float PassDistance(int I)
{
    local float Hi;
    local float D;

    Hi = FMin(PassMax, FMax(0.45 * ShownOrbit, Bodies[I].R + 6.0));
    D = Bodies[I].R / Sin(PassAlphaDeg * DegToRad);
    return FMin(FMax(D, FMax(Bodies[I].R + 5.0, PassMin)), Hi);
}

// How far from body I's centre a trip to it ends; -1 (the star): StarDestShare star keep-outs, the whole ones.
public function float OrbitDist(int I)
{
    if (I < 0)
    {
        return StarDestShare * StarKeep() / KeepShare;
    }
    return FMax(OrbitEnd, 1.35 * Bodies[I].R);
}

// ---- the request -------------------------------------------------------------------------------------------------

// Starts a plan in system Code at pace PacePct %: from orbit of body code FromWorld (bOrbit), else from the free spot
// At facing Yaw; to the body with world code ToWorld, or to a spot by the star when ToWorld is the system code. FALSE with
// Problem set when it cannot start.
public function bool Begin(int Code, int PacePct, bool bOrbit, int FromWorld, Vector At, int Yaw, int ToWorld)
{
    local float Gamma;
    local Vector Q;
    local Vector Hq;
    local Vector C;
    local Vector Goal;
    local float Ro;
    local float Room;
    local float BestRoom;
    local float Phi;
    local float D;
    local float K;
    local bool bHave;
    local string RunOutText;
    local int Turns[9];
    local int I;
    local int J;

    Clear("a new plan");
    // A planner's first plan too: Clear does nothing while it is idle.
    KeepShare = 1.0;
    Problem = "";
    SysCode = Code / 100 * 100;
    Pace = FClamp(float(PacePct) / 100.0, 0.5, 3.0);
    OriginCode = FromWorld;
    DestCode = ToWorld;
    if (!LoadSystem(SysCode))
    {
        SetPlanner(EPlanner.PN_Failed, Problem);
        return FALSE;
    }
    bStarDest = ToWorld == SysCode;
    DestBody = bStarDest ? -1 : BodyOfWorld(ToWorld);
    if (!bStarDest && DestBody < 0)
    {
        Problem = ToWorld $ " is not a body of system " $ SysCode;
        SetPlanner(EPlanner.PN_Failed, Problem);
        return FALSE;
    }
    if (DestBody >= 0 && (Bodies[DestBody].Kind > 2 || Bodies[DestBody].bNever))
    {
        Problem = ToWorld $ " is a row the ship cannot orbit (kind " $ Bodies[DestBody].Kind $ ")";
        SetPlanner(EPlanner.PN_Failed, Problem);
        return FALSE;
    }
    OriginBody = bOrbit ? BodyOfWorld(FromWorld) : -1;
    if (bOrbit && OriginBody < 0)
    {
        Problem = "the origin " $ FromWorld $ " is not a body of system " $ SysCode;
        SetPlanner(EPlanner.PN_Failed, Problem);
        return FALSE;
    }
    if (OriginBody >= 0 && OriginBody == DestBody)
    {
        Problem = "the ship is already at " $ ToWorld;
        SetPlanner(EPlanner.PN_Failed, Problem);
        return FALSE;
    }
    bOrbitStart = OriginBody >= 0;
    // The goal the departure turns toward: the destination's centre (route.py passes bd.pos).
    Goal = BodyPos(DestBody);
    if (bOrbitStart)
    {
        // openleg.py orbit_departure: on the orbit circle, along its tangent with the planet to port, the goal
        // DepartTurnDeg to starboard (DEPART_TURN_STOP: every leg planned here ends at rest); turned in 20 deg steps when
        // that spot is inside another body's keep-out.
        C = BodyPos(OriginBody);
        Ro = OrbitDist(OriginBody);
        Gamma = Atan2(Goal.Y - C.Y, Goal.X - C.X) * RadToDeg;
        Turns[0] = 0;
        Turns[1] = 20;
        Turns[2] = -20;
        Turns[3] = 40;
        Turns[4] = -40;
        Turns[5] = 60;
        Turns[6] = -60;
        Turns[7] = 80;
        Turns[8] = -80;
        for (I = 0; I < 9; I++)
        {
            Phi = Gamma - DepartTurnDeg + 90.0 + float(Turns[I]);
            Q = C + Ro * DirOf(Phi * DegToRad);
            Hq = Rot2(DirOf(Phi * DegToRad), -90.0);
            Room = 1000000000.0;
            for (J = 0; J < Bodies.Length; J++)
            {
                K = KeepOut(J);
                if (J == OriginBody || K <= 0.0)
                {
                    continue;
                }
                D = Len2(BodyPos(J) - Q) - K;
                Room = FMin(Room, D);
            }
            if (!bHave || (Room > 0.0 && BestRoom <= 0.0))
            {
                bHave = TRUE;
                BestRoom = Room;
                StartPos = Q;
                StartHeading = Hq;
            }
            if (Room > 0.0)
            {
                break;
            }
        }
    }
    else
    {
        StartPos = At;
        StartPos.Z = 0.0;
        StartHeading = HeadingOfYaw(Yaw);
    }
    PlanLines.Length = 0;
    AddLine("plan in system " $ SysCode $ " at pace " $ int(Round(Pace * 100.0)) $ " %, " $ Bodies.Length
        $ " rows, star radius " $ StarR $ ", widest orbit shown " $ ShownOrbit $ ": from "
        $ (bOrbitStart ? ("orbit of " $ FromWorld) : "a free spot") $ " at " $ PointText(StartPos) $ " heading "
        $ HeadingText(StartHeading) $ " to " $ (bStarDest ? "a spot by the star" : string(ToWorld)) $ ", yaw cap "
        $ YawCapDeg $ " deg/s");
    BuildOptions();
    if (Options.Length > 1 && Options[1] == -2)
    {
        RunOutText = "its point at " $ PointText(RunOutPos);
    }
    else if (RunOut > 0.0)
    {
        RunOutText = "none (its point " $ PointText(RunOutPos) $ " is inside a keep-out)";
    }
    else
    {
        RunOutText = "none (RunOut 0)";
    }
    AddLine("  " $ Options.Length $ " candidates; the run-out variant: " $ RunOutText);
    CandNo = 0;
    StepsDone = 0;
    OpsDone = 0;
    TicksUsed = 0;
    PeakTickOps = 0;
    SetPlanner(EPlanner.PN_Building, "plan to " $ ToWorld $ ", " $ Options.Length $ " candidates");
    return TRUE;
}

public function AddLine(string Line)
{
    PlanLines[PlanLines.Length] = Line;
    LogInternal("Live: " $ Line, 'GalaxyMapNormandy');
}

public static function string PointText(Vector P)
{
    return "(" $ (float(Round(P.X * 100.0)) / 100.0) $ ", " $ (float(Round(P.Y * 100.0)) / 100.0) $ ")";
}

public static function string HeadingText(Vector H)
{
    return (float(Round(Ang(H) * RadToDeg * 10.0)) / 10.0) $ " deg";
}

// geometry.py candidates, then openleg.py corridor_bodies: always-shown spheres and the Citadel, biggest first (ties by
// table order), at most 6, not the origin or the destination; of them, those near the way, at most MaxCandidates - 1.
// Options: -1 (no flyby) first, then -2 (no flyby, with the run-out) when its point is clear (openleg.py: every leg
// planned here starts and ends at rest), then those bodies.
public function BuildOptions()
{
    local array<int> Cand;
    local Vector Seg;
    local Vector W;
    local float L0;
    local float Along;
    local float Off;
    local int I;
    local int J;
    local int Tmp;

    Options.Length = 0;
    Options[0] = -1;
    for (I = 0; I < Bodies.Length; I++)
    {
        if ((Bodies[I].Kind == 0 || Bodies[I].Kind == 1) && Bodies[I].Vis == 0 && I != OriginBody && I != DestBody)
        {
            Cand[Cand.Length] = I;
        }
    }
    // biggest first, then table order (insertion sort: a handful of rows)
    for (I = 1; I < Cand.Length; I++)
    {
        for (J = I; J > 0 && (Bodies[Cand[J]].R > Bodies[Cand[J - 1]].R
            || (Bodies[Cand[J]].R == Bodies[Cand[J - 1]].R && Bodies[Cand[J]].Index < Bodies[Cand[J - 1]].Index)); J--)
        {
            Tmp = Cand[J];
            Cand[J] = Cand[J - 1];
            Cand[J - 1] = Tmp;
        }
    }
    if (Cand.Length > 6)
    {
        Cand.Length = 6;
    }
    Seg = BodyPos(DestBody) - StartPos;
    L0 = Len2(Seg);
    for (I = 0; I < Cand.Length && Options.Length < MaxCandidates; I++)
    {
        W = BodyPos(Cand[I]) - StartPos;
        Along = Dot2(W, Seg) / FMax(L0, 0.000001);
        Off = Abs(Cross2(Unit2(Seg), W));
        if (Along >= -0.15 * L0 && Along <= 1.15 * L0 && Off <= FMax(0.55 * L0, 40.0))
        {
            Options[Options.Length] = Cand[I];
        }
    }
    RunOutPos = StartPos + RunOut * Rot2(Unit2(StartHeading), RunOutBendDeg);
    RunOutPos.Z = 0.0;
    if (RunOut > 0.0 && RunOutClear(RunOutPos))
    {
        Options.Insert(1, 1);
        Options[1] = -2;
    }
}

// ---- slices ------------------------------------------------------------------------------------------------------

// Planning steps until this tick's budget is spent (at least one step). TRUE when the plan is finished (Done or Failed).
public function bool Step()
{
    local int Used;
    local int Cost;
    local int Steps;

    if (!IsBuilding())
    {
        return TRUE;
    }
    TicksUsed++;
    while (IsBuilding() && Steps < MaxSteps)
    {
        Cost = StepCost();
        if (Steps > 0 && Used + Cost > StepBudget)
        {
            break;
        }
        RunStep();
        Used += Cost;
        Steps++;
    }
    StepsDone += Steps;
    OpsDone += Used;
    PeakTickOps = Max(PeakTickOps, Used);
    return !IsBuilding();
}

// The items the next chunk of a pass does: about ChunkOps estimated operations of ItemCost each, at least one, at most
// the Total - Cur left. The pass and StepCost both ask it, so the cost StepCost gives is the work the chunk does.
public function int ChunkCount(int Total, int ItemCost)
{
    return Clamp(ChunkOps / Max(ItemCost, 1), 1, Max(Total - Cur, 1));
}

// Half the speed profile's erosion window, in samples (curves.py speed_profile's half).
public function int SmoothHalf()
{
    return int(SmoothUnits / FMax(Ds, 0.001));
}

// The reach in samples of a Gaussian of Sigma samples over N (curves.py gauss_smooth; 0: a copy).
public static function int GaussReach(float Sigma, int N)
{
    if (Sigma < 0.5 || N == 0)
    {
        return 0;
    }
    return Min(int(3.0 * Sigma + 0.0001), N - 1);
}

// The estimated float operations of the next step: for a pass cut into chunks, of its next chunk.
public function int StepCost()
{
    local int N;
    local int Item;

    N = Max(PS.Length, 8);
    switch (RouteStep)
    {
        case ERouteStep.RP_Candidate:
            // the approach spiral's 24 starts, each way in measured on WideSamples + 1 points
            return 2000 + 24 * (WideSamples + 1) * CostWaySample;
        case ERouteStep.RP_FixPath:
        case ERouteStep.RP_StraightPath:
        case ERouteStep.RP_FinalPath:
            return 1000 + 200 * Pts.Length;
        case ERouteStep.RP_PathFine:
            return CostPathFine * ChunkCount(NFine, CostPathFine);
        case ERouteStep.RP_PathSample:
            return CostPathSample * ChunkCount(PathK + 1, CostPathSample);
        case ERouteStep.RP_FixCheck:
            if (Cur < Obstacles.Length)
            {
                Item = CostObstacle * PS.Length;
                return Item * ChunkCount(Obstacles.Length, Item);
            }
            return 40 * N;
        case ERouteStep.RP_GeoChecks:
            if (Cur < Obstacles.Length)
            {
                Item = CostObstacle * PS.Length;
                return Item * ChunkCount(Obstacles.Length, Item);
            }
            return 10 * N;
        case ERouteStep.RP_Checks:
            return 40 * N;
        case ERouteStep.RP_Fallback:
            if (FallbackRow >= FallbackDep.Length || FallbackBuilt >= FallbackFull)
            {
                return 100;
            }
            // OrbitDepartureClear, the approach spiral's 24 starts each with its way in
            return 2000 + 24 * (WideSamples + 1) * CostWaySample + DepartSteps.Length * (Bodies.Length + 1) * 10;
        case ERouteStep.RP_Complete:
            return 2000 + 24 * (WideSamples + 1) * CostWaySample + DepartSteps.Length * (Bodies.Length + 1) * 10;
        case ERouteStep.RP_Screen:
            // the spline's solve, then its samples
            return 60 * Pts.Length + ((Pts.Length - 1) * ScreenSamples + 1) * CostScreenSample;
        case ERouteStep.RP_SwingList:
            // one departure: OrbitDepartureClear, the 24 spiral starts, 3 Dubins ways each (4 from a free spot)
            return 500 + 24 * (CostSpiralStart + (bOrbitStart ? 3 : 4) * CostCsc)
                + DepartSteps.Length * (Bodies.Length + 1) * 10;
        case ERouteStep.RP_SwingNext:
        case ERouteStep.RP_TurnNext:
            return 2000 + 20 * Bodies.Length;
        case ERouteStep.RP_TurnList:
            // one side and radius: the 24 spiral starts, each with its scan and two roots' halvings, and a walk over the
            // merged list
            return 500 + 24 * (CostSpiralStart + (TurnScanCount() + 2 * TurnBisect) * CostTurnEval) + 20 * Turns.Length;
        case ERouteStep.RP_SwingClear:
            return 200 + NClear * (10 + CostClearPoint * Obstacles.Length);
        case ERouteStep.RP_StraightCheck:
        case ERouteStep.RP_FinalDone:
            return 10 * N;
        case ERouteStep.RP_SpeedLimit:
            Item = CostLimit + CostSpeedBody * (Bodies.Length + 1);
            return Item * ChunkCount(PS.Length, Item);
        case ERouteStep.RP_SpeedErode:
            Item = CostTap * (2 * SmoothHalf() + 1);
            return Item * ChunkCount(PS.Length, Item);
        case ERouteStep.RP_SpeedGauss:
            Item = CostTap * (2 * GaussReach(float(SmoothHalf()) / 3.0, PS.Length) + 1);
            return Item * ChunkCount(PS.Length, Item);
        case ERouteStep.RP_SpeedPasses:
            return CostSort * N;
        case ERouteStep.RP_SpeedSmooth:
            Item = CostTap * (2 * GaussReach(FMax(1.0, float(SmoothHalf()) / 2.0), PS.Length) + 1) + 5;
            return Item * ChunkCount(PS.Length, Item);
        case ERouteStep.RP_SpeedDone:
            // the tight-turn rule on the first profile of a candidate that can leave on its path alone (TurnNumbers)
            return 20 * N + ((bGeoOut && SpeedRound == 0) ? 10 * N : 0);
        case ERouteStep.RP_Grid:
            return CostGridSample * ChunkCount(GridN, CostGridSample);
        case ERouteStep.RP_GridRate:
        case ERouteStep.RP_GridAcc:
            return CostGridStep * ChunkCount(GridN, CostGridStep);
        case ERouteStep.RP_GridSmooth:
            Item = CostTap * 37;
            return Item * ChunkCount(GridN, Item);
        case ERouteStep.RP_GridDone:
            return 100;
        case ERouteStep.RP_YawAcc:
            if (Cur < GridN)
            {
                return CostGridFactor * ChunkCount(GridN, CostGridFactor) + (Cur == 0 ? 2 * N : 0);
            }
            return 10 * N;
        case ERouteStep.RP_Finish:
            return FinishCost();
        default:
            return 1000;
    }
}

public function RunStep()
{
    switch (RouteStep)
    {
        case ERouteStep.RP_Candidate:
            StartCandidate();
            break;
        case ERouteStep.RP_FixPath:
            BeginPath(ERouteStep.RP_FixCheck);
            break;
        case ERouteStep.RP_FixCheck:
            FixCheck();
            break;
        case ERouteStep.RP_StraightPath:
            BeginPath(ERouteStep.RP_StraightCheck);
            break;
        case ERouteStep.RP_StraightCheck:
            StraightCheck();
            break;
        case ERouteStep.RP_FinalPath:
            BeginPath(ERouteStep.RP_FinalDone);
            break;
        case ERouteStep.RP_PathFine:
            PathFine();
            break;
        case ERouteStep.RP_PathSample:
            PathSample();
            break;
        case ERouteStep.RP_FinalDone:
            FinalDone();
            break;
        case ERouteStep.RP_SpeedLimit:
            SpeedLimit();
            break;
        case ERouteStep.RP_SpeedErode:
            SpeedErode();
            break;
        case ERouteStep.RP_SpeedGauss:
            SpeedGauss();
            break;
        case ERouteStep.RP_SpeedPasses:
            SpeedPasses();
            break;
        case ERouteStep.RP_SpeedSmooth:
            SpeedSmooth();
            break;
        case ERouteStep.RP_SpeedDone:
            SpeedDone();
            break;
        case ERouteStep.RP_Grid:
            GridSample();
            break;
        case ERouteStep.RP_GridRate:
            GridRate();
            break;
        case ERouteStep.RP_GridSmooth:
            GridSmooth();
            break;
        case ERouteStep.RP_GridAcc:
            GridAcc();
            break;
        case ERouteStep.RP_GridDone:
            GridDone();
            break;
        case ERouteStep.RP_YawAcc:
            YawAccRound();
            break;
        case ERouteStep.RP_Checks:
            CandidateChecks();
            break;
        case ERouteStep.RP_Finish:
            Finish();
            break;
        case ERouteStep.RP_GeoChecks:
            GeoChecks();
            break;
        case ERouteStep.RP_Fallback:
            FallbackStep();
            break;
        case ERouteStep.RP_Screen:
            ScreenStep();
            break;
        case ERouteStep.RP_SwingList:
            SwingListStep();
            break;
        case ERouteStep.RP_SwingNext:
            SwingNextStep();
            break;
        case ERouteStep.RP_SwingClear:
            SwingClearTest();
            break;
        case ERouteStep.RP_Complete:
            CompleteStep();
            break;
        case ERouteStep.RP_TurnList:
            TurnListStep();
            break;
        case ERouteStep.RP_TurnNext:
            TurnNextStep();
            break;
        default:
            SetPlanner(EPlanner.PN_Failed, "unknown step");
    }
}

public static function CopyScaled(const out array<float> From, out array<float> To, float Scale)
{
    local int I;

    To.Length = From.Length;
    for (I = 0; I < From.Length; I++)
    {
        To[I] = From[I] * Scale;
    }
}

// The candidate done (passed its checks, or out of the race): on to the next one of the search (openleg.py open_leg's
// order). A fallback, a swing or a turn that passes in FailLong s or less ends the search: the first one wins.
public function NextCandidate()
{
    CandNo++;
    bRebuild = FALSE;
    switch (Search)
    {
        case ERouteSearch.RQ_Tier:
            CandIndex++;
            SetStep(ERouteStep.RP_Candidate, "");
            return;
        case ERouteSearch.RQ_Fallback:
            if (PassInTime())
            {
                EndSearch("a fallback row passes");
                return;
            }
            FallbackRow++;
            SetStep(ERouteStep.RP_Fallback, "");
            return;
        case ERouteSearch.RQ_Swing:
            if (PassInTime())
            {
                EndSearch("a swing passes");
                return;
            }
            SwingSlot++;
            SwingBow = 0;
            SetStep(ERouteStep.RP_SwingNext, "");
            return;
        case ERouteSearch.RQ_Turn:
            if (PassInTime())
            {
                EndSearch("a turn passes");
                return;
            }
            TurnSlot++;
            SetStep(ERouteStep.RP_TurnNext, "");
            return;
        default:
            CompleteCur++;
            SetStep(ERouteStep.RP_Complete, "");
    }
}

// A candidate that passes is in hand (KeepBest keeps a pass over any fail).
public function bool HavePass()
{
    return bHaveBest && BestFails == 0;
}

// openleg.py pass_in_time: the one in hand flies in FailLong s or less, so the search is over.
public function bool PassInTime()
{
    return HavePass() && BestTime <= FailLong;
}

// The search is over: the winner cut into legs (RP_Finish), or the plan failed when no candidate reached its checks.
public function EndSearch(string Why)
{
    if (!bHaveBest)
    {
        SetPlanner(EPlanner.PN_Failed, "no candidate (" $ Why $ ")");
        return;
    }
    SetSearch(ERouteSearch.RQ_Done, Why);
    SetStep(ERouteStep.RP_Finish, Why);
}

// ---- a candidate: its waypoints and obstacles (openleg.py open_leg, geometry.py Leg) --------------------------------

// RP_Candidate (RQ_Tier): the next first candidate, or, after the last, the fallbacks (no candidate passes a leg into an
// orbit in FailLong s) or the completion.
public function StartCandidate()
{
    if (CandIndex < Options.Length)
    {
        SetupTier(CandIndex);
        BeginCandidate();
        return;
    }
    if (PassInTime())
    {
        EndSearch("a first candidate passes");
        return;
    }
    if (FallbackDep.Length > 0)
    {
        SetSearch(ERouteSearch.RQ_Fallback, "no first candidate passes");
        FallbackRow = 0;
        FallbackBuilt = 0;
        SetStep(ERouteStep.RP_Fallback, "");
        return;
    }
    NonePasses("no first candidate passes");
}

// Options entry I's start, waypoints and end (openleg.py open_leg's first candidates: no flyby, the run-out, a flyby).
public function SetupTier(int I)
{
    local Vector Prev;
    local Vector PrevH;
    local Vector Pp;
    local Vector B;
    local Vector HB;
    local Vector W;
    local Vector HW;
    local bool bPrevH;

    CandFamily = ERouteFamily.RF_Tier;
    CandStart = StartPos;
    CandHeading = StartHeading;
    FlybyBody = Options[I];
    bRunOut = FlybyBody == -2;
    if (bRunOut)
    {
        FlybyBody = -1;
    }
    Pts.Length = 0;
    Pts[0] = CandStart;
    H0 = Unit2(CandHeading);
    // openleg.py: the point before the way in and the ship's heading there (none after a flyby)
    Prev = CandStart;
    PrevH = H0;
    bPrevH = TRUE;
    if (bRunOut)
    {
        // the run-out variant: its first waypoint RunOut along the start heading, bent RunOutBendDeg to starboard
        Pts[Pts.Length] = RunOutPos;
        Prev = RunOutPos;
        PrevH = Rot2(H0, RunOutBendDeg);
    }
    if (FlybyBody >= 0)
    {
        Prev = BodyPos(FlybyBody);
        bPrevH = FALSE;
    }
    ApproachSpiral(DestBody, Prev, bPrevH, PrevH, ApproachArcDeg, SpiralShrink, FALSE, B, HB, W, HW);
    WPoint = W;
    if (FlybyBody >= 0)
    {
        // geometry.py Leg.waypoints: the flyby's pass point between the start and the next waypoint
        Pp = PassPoint(Pts[Pts.Length - 1], FlybyBody, W, PassDistance(FlybyBody));
        Pts[Pts.Length] = Pp;
    }
    Pts[Pts.Length] = W;
    Pts[Pts.Length] = B;
    EndPos = B;
    H1 = Unit2(HB);
    CandLabel = CandName();
}

// The candidate set up (Pts, H0, H1, CandStart, EndPos): its obstacles, then its keep-out fixes (RP_FixPath). A
// candidate the completion builds again runs in full (bGeoOut off) and says so in its name.
public function BeginCandidate()
{
    bGeoOut = !bRebuild && (bGeometryOut || CandFamily != ERouteFamily.RF_Tier);
    if (bRebuild)
    {
        CandLabel = CandLabel $ " (run again in full)";
    }
    BuildObstacles();
    Fixes = 0;
    FixIter = 0;
    StraightIter = 0;
    CandText = "candidate " $ CandNo $ " (" $ CandLabel $ ")";
    SetStep(ERouteStep.RP_FixPath, CandText);
}

public function string CandName()
{
    if (FlybyBody >= 0)
    {
        return "flyby of " $ Bodies[FlybyBody].World;
    }
    return bRunOut ? "no flyby, run-out" : "no flyby";
}

// openleg.py run_out_point's test: the run-out point Q is clear of the star's keep-out and of every body's but the
// origin's (the planet the leg leaves), each as the start rule leaves it.
public function bool RunOutClear(Vector Q)
{
    local float K;
    local int I;

    if (Len2(Q) < StartKeep(StarKeep(), vect(0.0, 0.0, 0.0), StarR, TRUE))
    {
        return FALSE;
    }
    for (I = 0; I < Bodies.Length; I++)
    {
        K = KeepOut(I);
        if (I == OriginBody || K <= 0.0)
        {
            continue;
        }
        if (Len2(BodyPos(I) - Q) < StartKeep(K, BodyPos(I), Bodies[I].R, FALSE))
        {
            return FALSE;
        }
    }
    return TRUE;
}

// openleg.py way_in_tightest: the largest |curvature| of the cubic Hermite curve from P0 (heading A0) to P1 (heading
// A1), its tangents the chord's length, at WideSamples + 1 even parameters: how tight that way in is. Written with Q =
// P1 - P0: the same curve, without float32's loss on the absolute coordinates.
public function float WayInTightest(Vector P0, Vector A0, Vector P1, Vector A1)
{
    local Vector Q;
    local Vector M0;
    local Vector M1;
    local Vector D1;
    local Vector D2;
    local float D;
    local float U;
    local float Sp;
    local float KMax;
    local int N;
    local int I;

    Q = P1 - P0;
    Q.Z = 0.0;
    D = FMax(Len2(Q), 0.001);
    M0 = Unit2(A0) * D;
    M1 = Unit2(A1) * D;
    N = Max(WideSamples, 1);
    for (I = 0; I <= N; I++)
    {
        U = float(I) / float(N);
        D1 = (6.0 * (U - U * U)) * Q + (3.0 * U * U - 4.0 * U + 1.0) * M0 + (3.0 * U * U - 2.0 * U) * M1;
        D2 = (6.0 - 12.0 * U) * Q + (6.0 * U - 4.0) * M0 + (6.0 * U - 2.0) * M1;
        Sp = FMax(Len2(D1), 0.000000001);
        KMax = FMax(KMax, Abs(Cross2(D1, D2)) / (Sp * Sp * Sp));
    }
    return KMax;
}

// openleg.py approach_spiral(body, prev, prev_heading, arc, shrink, sy): the end point B in orbit and the spiral's first
// point W. The spiral starts ArcDeg (ApproachArcDeg; a fallback row its own) before the end, or nearer when Prev is
// close: never farther from the planet than Shrink (SpiralShrink; a fallback row its own) of Prev's distance (at least
// 1.05 orbit radii). Of its 24 starts (15 deg steps) the one kept is, with a heading at Prev (bPrevH), the one whose way
// in from Prev and PrevH is wide enough (WayInTightest under 1 / MinTurnRadius), else the least tight, then the one whose
// tangent at W best faces the ship coming from Prev; with no heading (after a flyby or a via point), the one that best
// faces it. bStarKey (fallbacks): before all that, the fewest of B and W inside the star's keep-out by more than 0.5
// units. First of equals.
public function ApproachSpiral(int Body, Vector Prev, bool bPrevH, Vector PrevH, float ArcDeg, float Shrink,
    bool bStarKey, out Vector B, out Vector HB, out Vector W, out Vector HW)
{
    local Vector C;
    local Vector Bk;
    local Vector Wk;
    local Vector HBk;
    local Vector HWk;
    local float Ro;
    local float Rw;
    local float Cot;
    local float Arc;
    local float Near;
    local float ThB;
    local float ThW;
    local float Face;
    local float Km;
    local float BestFace;
    local float BestKm;
    local float Sk;
    local bool bTight;
    local bool bBestTight;
    local bool bBetter;
    local int Inside;
    local int BestInside;
    local int K;

    C = BodyPos(Body);
    Ro = OrbitDist(Body);
    Cot = 1.0 / Tan(ApproachPortDeg * DegToRad);
    Arc = ArcDeg;
    Rw = Ro * Exp(Cot * Arc * DegToRad);
    Near = Shrink * Len2(Prev - C);
    Sk = StarKeep() - 0.5;
    if (Near < Rw)
    {
        Rw = FMax(1.05 * Ro, Near);
        Arc = Loge(Rw / Ro) / Cot * RadToDeg;
    }
    for (K = 0; K < 24; K++)
    {
        ThB = ArrivalBearing(Body, K);
        // the ship circles the planet with it to port: the spiral point Arc before the end sits Arc further on
        ThW = ThB + Arc * DegToRad;
        Wk = C + Rw * DirOf(ThW);
        Bk = C + Ro * DirOf(ThB);
        HWk = Rot2(Unit2(C - Wk), ApproachPortDeg);
        HBk = Rot2(Unit2(C - Bk), ApproachPortDeg);
        Face = TurnDeg(Unit2(Wk - Prev), HWk);
        Inside = 0;
        if (bStarKey)
        {
            Inside = (Len2(Bk) < Sk ? 1 : 0) + (Len2(Wk) < Sk ? 1 : 0);
        }
        bTight = FALSE;
        Km = 0.0;
        if (bPrevH)
        {
            Km = WayInTightest(Prev, PrevH, Wk, HWk);
            bTight = Km * MinTurnRadius > 1.0;
            if (!bTight)
            {
                Km = 0.0;
            }
        }
        // openleg.py's key (inside, tight, how tight, face), the first of equals kept
        if (K == 0)
        {
            bBetter = TRUE;
        }
        else if (Inside != BestInside)
        {
            bBetter = Inside < BestInside;
        }
        else if (bTight != bBestTight)
        {
            bBetter = !bTight;
        }
        else if (Km != BestKm)
        {
            bBetter = Km < BestKm;
        }
        else
        {
            bBetter = Face < BestFace;
        }
        if (bBetter)
        {
            BestInside = Inside;
            bBestTight = bTight;
            BestKm = Km;
            BestFace = Face;
            B = Bk;
            HB = HBk;
            W = Wk;
            HW = HWk;
        }
    }
}

// geometry.py pass_point: the pass of Body at distance D on the side the turn wants (the star's side when nearly
// straight).
public function Vector PassPoint(Vector Prev, int Body, Vector Next, float D)
{
    local Vector C;
    local Vector U;
    local Vector NL;
    local Vector QR;
    local Vector QL;
    local float Turn;
    local float SinTurn;

    C = BodyPos(Body);
    U = Unit2(Next - Prev);
    NL = Rot2(U, 90.0);
    Turn = Cross2(C - Prev, Next - C);
    QR = C - D * NL;
    QL = C + D * NL;
    SinTurn = Turn / FMax(Len2(C - Prev) * Len2(Next - C), 0.000000001);
    if (Abs(SinTurn) < 0.15)
    {
        return Len2(QR) < Len2(QL) ? QR : QL;
    }
    return Turn >= 0.0 ? QR : QL;
}

// geometry.py Leg.obstacles: the star, and every body with a keep-out (a flyby's is 0.8 of its pass; a body within 15
// of the candidate's start (not a flyby) or of its end keeps at most 0.7 of that distance). The start rule (StartKeep)
// comes first: a free start by the star or a planet keeps what room it has.
public function BuildObstacles()
{
    local LTObstacle O;
    local float K;
    local float D;
    local int I;

    Obstacles.Length = 0;
    O.C = vect(0.0, 0.0, 0.0);
    O.K = StartKeep(StarKeep(), vect(0.0, 0.0, 0.0), StarR, TRUE);
    O.Body = -1;
    Obstacles[0] = O;
    for (I = 0; I < Bodies.Length; I++)
    {
        K = KeepOut(I);
        if (K <= 0.0)
        {
            continue;
        }
        if (I == FlybyBody)
        {
            K = 0.8 * PassDistance(I);
        }
        else
        {
            K = StartKeep(K, BodyPos(I), Bodies[I].R, FALSE);
        }
        D = Len2(BodyPos(I) - CandStart);
        if (D < 15.0 && I != FlybyBody)
        {
            K = FMin(K, 0.7 * D);
        }
        D = Len2(BodyPos(I) - EndPos);
        if (D < 15.0)
        {
            K = FMin(K, 0.7 * D);
        }
        O.C = BodyPos(I);
        O.K = K;
        O.Body = I;
        Obstacles[Obstacles.Length] = O;
    }
}

// ---- the route search: fallbacks, the screen, swings, the completion (openleg.py) -----------------------------------

// openleg.py orbit_departure_clear: a start in orbit of Body, orbit_departure's spot and heading for Turn (the goal Turn
// deg to starboard), turned by each of DepartSteps until the spot is clear of every other body's keep-out and of the
// star's (by 0.5 units, the checks' slack); the clearest spot when none is (first of equals).
public function OrbitDepartureClear(int Body, Vector Goal, float Turn, out Vector Q, out Vector H)
{
    local Vector C;
    local Vector Qk;
    local float Ro;
    local float Gamma;
    local float Phi;
    local float Clear;
    local float BestClear;
    local float K;
    local int I;
    local int J;

    C = BodyPos(Body);
    Ro = OrbitDist(Body);
    Gamma = Atan2(Goal.Y - C.Y, Goal.X - C.X) * RadToDeg;
    for (I = 0; I < DepartSteps.Length; I++)
    {
        Phi = Gamma - Turn + 90.0 + float(DepartSteps[I]);
        Qk = C + Ro * DirOf(Phi * DegToRad);
        Clear = Len2(Qk) - StarKeep() + 0.5;
        for (J = 0; J < Bodies.Length; J++)
        {
            K = KeepOut(J);
            if (J != Body && K > 0.0)
            {
                Clear = FMin(Clear, Len2(BodyPos(J) - Qk) - K);
            }
        }
        if (I == 0 || Clear > BestClear)
        {
            BestClear = Clear;
            Q = Qk;
            H = Rot2(DirOf(Phi * DegToRad), -90.0);
        }
        if (Clear > 0.0)
        {
            break;
        }
    }
    Q.Z = 0.0;
    H.Z = 0.0;
}

// A number as the log names a fallback or a swing: whole, or with one or two decimals (openleg.py's {:g}).
public static function string Num(float X)
{
    local int I;
    local int F;

    I = int(Round(Abs(X) * 100.0));
    F = I % 100;
    if (F == 0)
    {
        return (X < 0.0 ? "-" : "") $ (I / 100);
    }
    if (F % 10 == 0)
    {
        return (X < 0.0 ? "-" : "") $ (I / 100) $ "." $ (F / 10);
    }
    return (X < 0.0 ? "-" : "") $ (I / 100) $ "." $ TwoDigits(F);
}

// openleg.py fallback_name.
public function string FallbackName(int Row)
{
    local string S;

    S = "fallback: departure " $ Num(FallbackDep[Row]);
    if (FallbackRoLen[Row] > 0.0)
    {
        S = S $ ", run-out " $ Num(FallbackRoLen[Row]) $ " bent " $ Num(FallbackRoBend[Row]);
    }
    if (FallbackViaDist[Row] > 0.0)
    {
        S = S $ ", via " $ Num(FallbackViaDist[Row]) $ " at " $ Num(FallbackViaAng[Row]);
    }
    return S $ ", spiral " $ Num(FallbackArc[Row]) $ " shrink " $ Num(FallbackShrink[Row]);
}

// openleg.py fallback_waypoints: fallback row Row's start (from an orbit: OrbitDepartureClear at the row's departure
// turn; from a free spot: the spot's own pose), its run-out point (RoLen along the start heading, bent RoBend to
// starboard), its via point (ViaDist from the middle of the way to the destination's centre, ViaAng off it), and the
// approach spiral (the row's arc and shrink, the star's keep-out key on).
public function SetupFallback(int Row)
{
    local Vector A;
    local Vector Hs;
    local Vector Prev;
    local Vector PrevH;
    local Vector C;
    local Vector Q;
    local Vector B;
    local Vector HB;
    local Vector W;
    local Vector HW;
    local bool bPrevH;

    CandFamily = ERouteFamily.RF_Fallback;
    FlybyBody = -1;
    bRunOut = FALSE;
    if (bOrbitStart)
    {
        OrbitDepartureClear(OriginBody, BodyPos(DestBody), FallbackDep[Row], A, Hs);
    }
    else
    {
        A = StartPos;
        Hs = StartHeading;
    }
    Hs = Unit2(Hs);
    CandStart = A;
    CandHeading = Hs;
    Pts.Length = 0;
    Pts[0] = A;
    Prev = A;
    PrevH = Hs;
    bPrevH = TRUE;
    if (FallbackRoLen[Row] > 0.0)
    {
        Q = A + FallbackRoLen[Row] * Rot2(Hs, FallbackRoBend[Row]);
        Q.Z = 0.0;
        Pts[Pts.Length] = Q;
        Prev = Q;
        PrevH = Rot2(Hs, FallbackRoBend[Row]);
    }
    if (FallbackViaDist[Row] > 0.0)
    {
        C = BodyPos(DestBody);
        Q = 0.5 * (Prev + C) + FallbackViaDist[Row] * Rot2(Unit2(C - Prev), FallbackViaAng[Row]);
        Q.Z = 0.0;
        Pts[Pts.Length] = Q;
        Prev = Q;
        bPrevH = FALSE;
    }
    ApproachSpiral(DestBody, Prev, bPrevH, PrevH, FallbackArc[Row], FallbackShrink[Row], TRUE, B, HB, W, HW);
    Pts[Pts.Length] = W;
    Pts[Pts.Length] = B;
    WPoint = W;
    EndPos = B;
    H0 = Hs;
    H1 = Unit2(HB);
    CandLabel = FallbackName(Row);
}

// RP_Fallback (RQ_Fallback): the next fallback row to its screen, or, when the rows are done or FallbackFull were built
// in full, the swings.
public function FallbackStep()
{
    if (FallbackRow >= FallbackDep.Length || FallbackBuilt >= FallbackFull)
    {
        BeginSwings();
        return;
    }
    SetupFallback(FallbackRow);
    SetStep(ERouteStep.RP_Screen, "");
}

// openleg.py screen_candidate: the spline through the candidate's waypoints (BuildSpline, the build's own solve), its
// curvature and arc length at ScreenSamples points a segment (and the last segment's end). "" keeps it (it is built);
// else why it is dropped: more than MaxInflections ("bends"), from an orbit a first turn to port (the first sample 4
// units or more along), a radius under MinTurnRadius more than ScreenEdge units from an orbit end ("tight"). Keep-outs
// are left to the build's fixes (SCREEN_FIXED).
public function string ScreenWhy()
{
    local array<float> Ks;
    local array<float> Ss;
    local Vector P;
    local Vector D1;
    local Vector D2;
    local Vector Last;
    local float U;
    local float Sp;
    local float S;
    local int N;
    local int J;
    local int I;
    local int Hi;
    local int M;

    BuildSpline();
    N = Max(ScreenSamples, 1);
    for (J = 0; J < Segs.Length; J++)
    {
        Hi = (J == Segs.Length - 1) ? N : N - 1;
        for (I = 0; I <= Hi; I++)
        {
            U = Segs[J].H * float(I) / float(N);
            P = Segs[J].A + U * (Segs[J].B + U * (Segs[J].C + U * Segs[J].D));
            D1 = Segs[J].B + U * (2.0 * Segs[J].C + 3.0 * U * Segs[J].D);
            D2 = 2.0 * Segs[J].C + 6.0 * U * Segs[J].D;
            Sp = FMax(Sqrt(D1.X * D1.X + D1.Y * D1.Y), 0.000000001);
            if (Ks.Length > 0)
            {
                S += Len2(P - Last);
            }
            Last = P;
            Ks[Ks.Length] = (D1.X * D2.Y - D1.Y * D2.X) / Cube(Sp);
            Ss[Ss.Length] = S;
        }
    }
    M = Ks.Length;
    if (Inflections(Ks) > MaxInflections)
    {
        return "bends";
    }
    if (bOrbitStart)
    {
        I = 0;
        while (I < M - 1 && Ss[I] < 4.0)
        {
            I++;
        }
        if (Ks[I] < -0.0002)
        {
            return "first turn to port";
        }
    }
    for (I = 0; I < M; I++)
    {
        if (bOrbitStart && Ss[I] < ScreenEdge)
        {
            continue;
        }
        if (Ss[I] > S - ScreenEdge)
        {
            continue;
        }
        if (Abs(Ks[I]) * MinTurnRadius > 1.0)
        {
            return "tight";
        }
    }
    return "";
}

// RP_Screen: a fallback's or a swing's screen; dropped, the next row or bow; kept, it is built in full (and counted).
public function ScreenStep()
{
    local string Why;

    Why = ScreenWhy();
    if (Why != "")
    {
        AddLine("candidate " $ CandNo $ " (" $ CandLabel $ "): out (screened): " $ Why);
        CandNo++;
        if (CandFamily == ERouteFamily.RF_Fallback)
        {
            FallbackRow++;
            SetStep(ERouteStep.RP_Fallback, "");
        }
        else if (CandFamily == ERouteFamily.RF_Turn)
        {
            TurnSlot++;
            SetStep(ERouteStep.RP_TurnNext, "");
        }
        else
        {
            SwingBow++;
            SetStep(ERouteStep.RP_SwingNext, "");
        }
        return;
    }
    if (CandFamily == ERouteFamily.RF_Fallback)
    {
        FallbackBuilt++;
    }
    else if (CandFamily == ERouteFamily.RF_Turn)
    {
        TurnBuilt++;
    }
    else
    {
        SwingBuilt++;
    }
    BeginCandidate();
}

// No fallback row passes: the swings of the first radius (their shortlist first), else what follows the swings.
public function BeginSwings()
{
    if (SwingRadii.Length == 0)
    {
        SwingsDone("no fallback row passes");
        return;
    }
    SetSearch(ERouteSearch.RQ_Swing, "no fallback row passes");
    SwingRadius = 0;
    StartSwingList();
}

public function StartSwingList()
{
    Swings.Length = 0;
    SwingWays = 0;
    CurRadius = SwingRadii[SwingRadius];
    SetStep(ERouteStep.RP_SwingList, "");
}

// openleg.py _csc: the Dubins way from (P0, H0v) to (P1, H1v) of radius R, a turn D1 (+1 starboard, -1 port), the
// straight tangent, a turn D2, into S (its length, centres, angles in [0, 2 pi) and tangent points); FALSE when the
// turns go opposite ways and their circles overlap (or share a centre). asin(x) is written Atan(x / Sqrt(1 - x x)), x
// held under 0.999999.
public function bool Csc(Vector P0, Vector H0v, int D1, Vector P1, Vector H1v, int D2, float R, out LTSwing S)
{
    local Vector C1;
    local Vector C2;
    local Vector Vv;
    local Vector U;
    local float D;
    local float X;

    C1 = P0 + R * Rot2(H0v, 90.0 * float(D1));
    C2 = P1 + R * Rot2(H1v, 90.0 * float(D2));
    D = Len2(C2 - C1);
    if (D < 0.000001)
    {
        return FALSE;
    }
    Vv = (C2 - C1) / D;
    if (D1 == D2)
    {
        U = Vv;
    }
    else
    {
        if (D < 2.0 * R)
        {
            return FALSE;
        }
        X = FMin(2.0 * R / D, 0.999999);
        U = Rot2(Vv, float(D1) * Atan(X / Sqrt(1.0 - X * X)) * RadToDeg);
    }
    S.C1 = C1;
    S.C2 = C2;
    S.D1 = D1;
    S.D2 = D2;
    S.T1 = C1 + R * Rot2(U, -90.0 * float(D1));
    S.T2 = C2 + R * Rot2(U, -90.0 * float(D2));
    S.A1 = Mod2Pi((Ang(U) - Ang(H0v)) * float(D1));
    S.A2 = Mod2Pi((Ang(H1v) - Ang(U)) * float(D2));
    S.C1.Z = 0.0;
    S.C2.Z = 0.0;
    S.T1.Z = 0.0;
    S.T2.Z = 0.0;
    S.Length = R * (S.A1 + S.A2) + Len2(S.T2 - S.T1);
    return TRUE;
}

// x into [0, 2 pi), as Python's x % (2 pi).
public static function float Mod2Pi(float X)
{
    return X - 6.28318531 * float(FFloor(X / 6.28318531));
}

// RP_SwingList, one departure a step (Cur; a free spot has one: its own pose): from that start to each of the approach
// spiral's 24 starts (ApproachArcDeg, shrunk to SpiralShrink of the start's distance; a start whose B or W is inside the
// star's keep-out by more than 0.5 units left out), the Dubins ways a leg may fly (starboard-starboard, also ending
// SwingLead before W, and starboard-port; from a free spot also port-port), the SwingList shortest kept in Swings,
// shortest first (first of equals); then the first entry (RP_SwingNext).
public function SwingListStep()
{
    local LTSwing S;
    local Vector A;
    local Vector HA;
    local Vector C;
    local Vector W;
    local Vector B;
    local Vector HW;
    local Vector HB;
    local float Ro;
    local float Cot;
    local float Rw;
    local float Arc;
    local float Near;
    local float Sk;
    local float ThB;
    local float ThW;
    local float Lead;
    local int NDep;
    local int K;
    local int Wd;
    local int NW;
    local int D1;
    local int D2;
    local int J;

    NDep = bOrbitStart ? SwingDepartures.Length : 1;
    if (NDep == 0)
    {
        NDep = 1;
    }
    if (Cur < NDep)
    {
        if (bOrbitStart)
        {
            OrbitDepartureClear(OriginBody, BodyPos(DestBody), SwingDepartures[Cur], A, HA);
        }
        else
        {
            A = StartPos;
            HA = StartHeading;
        }
        HA = Unit2(HA);
        C = BodyPos(DestBody);
        Ro = OrbitDist(DestBody);
        Cot = 1.0 / Tan(ApproachPortDeg * DegToRad);
        Arc = ApproachArcDeg;
        Rw = Ro * Exp(Cot * Arc * DegToRad);
        Near = SpiralShrink * Len2(A - C);
        if (Near < Rw)
        {
            Rw = FMax(1.05 * Ro, Near);
            Arc = Loge(Rw / Ro) / Cot * RadToDeg;
        }
        Sk = StarKeep() - 0.5;
        NW = bOrbitStart ? 3 : 4;
        for (K = 0; K < 24; K++)
        {
            ThB = ArrivalBearing(DestBody, K);
            ThW = ThB + Arc * DegToRad;
            W = C + Rw * DirOf(ThW);
            B = C + Ro * DirOf(ThB);
            if (Len2(B) < Sk || Len2(W) < Sk)
            {
                continue;
            }
            HW = Rot2(Unit2(C - W), ApproachPortDeg);
            HB = Rot2(Unit2(C - B), ApproachPortDeg);
            // the words in openleg.py's order: (+1, +1) to W, (+1, +1) to SwingLead before W, (+1, -1), (-1, -1)
            for (Wd = 0; Wd < NW; Wd++)
            {
                D1 = (Wd < 3) ? 1 : -1;
                D2 = (Wd < 2) ? 1 : -1;
                Lead = (Wd == 1) ? SwingLead : 0.0;
                SwingWays++;
                if (!Csc(A, HA, D1, W - Lead * HW, HW, D2, CurRadius, S))
                {
                    continue;
                }
                S.Length += Lead;
                if (Swings.Length == SwingList && S.Length >= Swings[Swings.Length - 1].Length)
                {
                    continue;
                }
                S.A = A;
                S.HA = HA;
                S.W = W;
                S.HW = HW;
                S.B = B;
                S.HB = HB;
                S.A.Z = 0.0;
                S.W.Z = 0.0;
                S.B.Z = 0.0;
                S.Lead = Lead;
                J = Swings.Length;
                while (J > 0 && Swings[J - 1].Length > S.Length)
                {
                    J--;
                }
                Swings.Insert(J, 1);
                Swings[J] = S;
                if (Swings.Length > SwingList)
                {
                    Swings.Length = SwingList;
                }
            }
        }
        Cur++;
        if (Cur < NDep)
        {
            return;
        }
    }
    AddLine("swings of radius " $ Num(CurRadius) $ ": " $ SwingWays $ " ways weighed, the " $ Swings.Length
        $ " shortest kept" $ (Swings.Length > 0 ? (" (" $ Tenth(Swings[0].Length) $ " to "
        $ Tenth(Swings[Swings.Length - 1].Length) $ " units)") : ""));
    SwingSlot = 0;
    SwingBow = 0;
    SwingBuilt = 0;
    SetStep(ERouteStep.RP_SwingNext, "");
}

// openleg.py swing_points' turn: the points along a turn round C (way D, A radians from P) every SwingArcStep deg or
// less, none for a turn under 10 deg.
public function TurnPoints(Vector C, int D, Vector P, float A, float R, out array<Vector> Q)
{
    local float Th0;
    local float Th;
    local int N;
    local int I;
    local Vector X;

    if (A * RadToDeg < 10.0)
    {
        return;
    }
    N = FCeil(A * RadToDeg / SwingArcStep);
    Th0 = Ang(P - C);
    for (I = 1; I <= N; I++)
    {
        Th = Th0 + float(D) * A * float(I) / float(N);
        X = C + R * DirOf(Th);
        X.Z = 0.0;
        Q[Q.Length] = X;
    }
}

// openleg.py swing_points then the candidate: Sw's start, the points along its first turn, its straight (the middle
// bowed outward by Bow of its length between two same-way turns, else the middle when longer than 3 R), the second
// tangent point, the second turn's points (its end too when it ends Lead before W), none closer than SwingGap to the one
// before; then W and the orbit point B. Its obstacles and its clear test's point count (NClear) too.
public function SetupSwing(LTSwing Sw, float R, float Bow)
{
    local array<Vector> Q;
    local array<Vector> E;
    local Vector U;
    local Vector Last;
    local Vector X;
    local float Run;
    local int I;

    CandFamily = ERouteFamily.RF_Swing;
    FlybyBody = -1;
    bRunOut = FALSE;
    CurSwing = Sw;
    CurRadius = R;
    CurBow = Bow;
    TurnPoints(Sw.C1, Sw.D1, Sw.A, Sw.A1, R, Q);
    Run = Len2(Sw.T2 - Sw.T1);
    if (Bow > 0.0 && Sw.D1 == Sw.D2 && Run > 2.0 * SwingGap)
    {
        U = (Sw.T2 - Sw.T1) / Run;
        X = 0.5 * (Sw.T1 + Sw.T2) + Bow * Run * Rot2(U, -90.0 * float(Sw.D1));
        X.Z = 0.0;
        Q[Q.Length] = X;
    }
    else if (Run > 3.0 * R)
    {
        Q[Q.Length] = 0.5 * (Sw.T1 + Sw.T2);
    }
    if (Q.Length == 0 || Len2(Q[Q.Length - 1] - Sw.T2) > SwingGap)
    {
        Q[Q.Length] = Sw.T2;
    }
    TurnPoints(Sw.C2, Sw.D2, Sw.T2, Sw.A2, R, E);
    for (I = 0; I < E.Length; I++)
    {
        if (Sw.Lead > 0.0 || I < E.Length - 1)
        {
            Q[Q.Length] = E[I];
        }
    }
    Pts.Length = 0;
    Pts[0] = Sw.A;
    Last = Sw.A;
    for (I = 0; I < Q.Length; I++)
    {
        if (Len2(Q[I] - Last) >= SwingGap)
        {
            Pts[Pts.Length] = Q[I];
            Last = Q[I];
        }
    }
    Pts[Pts.Length] = Sw.W;
    Pts[Pts.Length] = Sw.B;
    CandStart = Sw.A;
    CandHeading = Sw.HA;
    H0 = Unit2(Sw.HA);
    H1 = Unit2(Sw.HB);
    EndPos = Sw.B;
    WPoint = Sw.W;
    CandLabel = "swing: radius " $ Num(R) $ ", " $ int(Round(Sw.Length)) $ " units"
        $ (Sw.Lead > 0.0 ? (", lead " $ Num(Sw.Lead)) : "") $ (Bow > 0.0 ? (", bow " $ Num(Bow)) : "");
    BuildObstacles();
    NClear = 0;
    for (I = 0; I + 1 < Pts.Length; I++)
    {
        NClear += Max(2, int(Len2(Pts[I + 1] - Pts[I]) / SwingClearStep)) + 1;
    }
}

// RP_SwingNext: the next shortlist entry and bow to try (an entry built, or every bow of it dropped, moves to the next);
// after SwingTries built or the last entry, the next radius's shortlist, else what follows the swings.
public function SwingNextStep()
{
    while (TRUE)
    {
        if (SwingBuilt >= SwingTries || SwingSlot >= Swings.Length)
        {
            SwingRadius++;
            if (SwingRadius < SwingRadii.Length)
            {
                StartSwingList();
            }
            else
            {
                SwingsDone("no swing passes");
            }
            return;
        }
        if (SwingBow < SwingBows.Length)
        {
            break;
        }
        SwingSlot++;
        SwingBow = 0;
    }
    SetupSwing(Swings[SwingSlot], CurRadius, SwingBows[SwingBow]);
    SetStep(ERouteStep.RP_SwingClear, "");
}

// No swing passes: the turns, when they come last, else the completion.
public function SwingsDone(string Why)
{
    if (TurnLast())
    {
        BeginTurns(Why $ ", the ship starts inside a keep-out: the turns");
        return;
    }
    NonePasses(Why);
}

// RP_SwingClear (openleg.py swing_clear): the waypoint polyline at SwingClearStep units or less clear of every keep-out
// (0.25 units of slack; points within 1 unit of its two ends do not count); clear, the screen; else the next bow.
public function SwingClearTest()
{
    local bool bNearRelay;
    local float Keep;
    local Vector A;
    local Vector B;
    local Vector Q;
    local int N;
    local int I;
    local int J;
    local int O;

    A = Pts[0];
    B = Pts[Pts.Length - 1];
    for (I = 0; I + 1 < Pts.Length; I++)
    {
        N = Max(2, int(Len2(Pts[I + 1] - Pts[I]) / SwingClearStep));
        for (J = 0; J <= N; J++)
        {
            Q = Pts[I] + (Pts[I + 1] - Pts[I]) * (float(J) / float(N));
            if (Len2(Q - A) < 1.0 || Len2(Q - B) < 1.0)
            {
                continue;
            }
            for (O = 0; O < Obstacles.Length; O++)
            {
                if (Len2(Q - Obstacles[O].C) < Obstacles[O].K - 0.25)
                {
                    NotClear();
                    return;
                }
            }
        }
    }
    if (CandFamily == ERouteFamily.RF_Turn)
    {
        // openleg.py turn_clear: and no point past TurnKeepIn widest orbits farther than 0.35 widest orbits from both ends,
        // nor within TurnRelayShare of the relay's hover radius of the relay; for a ship that starts inside that radius
        // (a berth beside the relay), of its own distance from the relay. The second try (bRelayRetry) takes only the
        // turns that rule refused, at TurnRelayRetry of the distance.
        Keep = bRelayKeep ? TurnRelayShare * FMin(RelayHoverR, Len2(A - RelayPos)) : -1.0;
        for (I = 0; I + 1 < Pts.Length; I++)
        {
            N = Max(2, int(Len2(Pts[I + 1] - Pts[I]) / SwingClearStep));
            for (J = 0; J <= N; J++)
            {
                Q = Pts[I] + (Pts[I + 1] - Pts[I]) * (float(J) / float(N));
                if (Len2(Q) > TurnKeepIn * ShownOrbit && Len2(Q - A) > 0.35 * ShownOrbit && Len2(Q - B) > 0.35 * ShownOrbit)
                {
                    NotClear();
                    return;
                }
                if (Len2(Q - RelayPos) < Keep)
                {
                    bRelayRefused = TRUE;
                    if (!bRelayRetry || Len2(Q - RelayPos) < TurnRelayRetry * Keep)
                    {
                        NotClear();
                        return;
                    }
                    bNearRelay = TRUE;
                }
            }
        }
        if (bRelayRetry && !bNearRelay)
        {
            NotClear();
            return;
        }
    }
    SetStep(ERouteStep.RP_Screen, "");
}

// A swing's or a turn's waypoints are not clear: the next bow (a swing) or the next entry (a turn).
public function NotClear()
{
    if (CandFamily == ERouteFamily.RF_Turn)
    {
        TurnSlot++;
        SetStep(ERouteStep.RP_TurnNext, "");
        return;
    }
    SwingBow++;
    SetStep(ERouteStep.RP_SwingNext, "");
}

// ---- the turns (openleg.py turn_first, turn_list, turn_points, _turn_search) ------------------------------------------

// A free start at rest into an orbit whose destination lies TurnFirstDeg or more off the nose (either side): the turns
// come before the first candidates.
public function bool TurnFirst()
{
    local Vector D;

    if (bOrbitStart || TurnSides.Length == 0 || TurnRadii.Length == 0)
    {
        return FALSE;
    }
    D = BodyPos(DestBody) - StartPos;
    if (Len2(D) < 0.000001)
    {
        return FALSE;
    }
    return TurnDeg(StartHeading, D) >= TurnFirstDeg;
}

// A free start inside a keep-out whose turns did not come first tries them after the swings: the way out of a tight place
// the spline alone kinks on.
public function bool TurnLast()
{
    return !bOrbitStart && TurnSides.Length > 0 && TurnRadii.Length > 0 && !TurnFirst() && StartInside();
}

public function BeginTurns(string Why)
{
    Turns.Length = 0;
    TurnSideI = 0;
    TurnRadiusI = 0;
    TurnSlot = 0;
    TurnBuilt = 0;
    TurnWays = 0;
    SetStep(ERouteStep.RP_TurnList, "");
    SetSearch(ERouteSearch.RQ_Turn, Why);
}

// The relay of the system to plan in (Live.GiveRelay: bOn when the system has one, P where the chart puts it with the
// planets at the route's date), for the turns.
public function SetRelayKeep(bool bOn, Vector P, float Hover)
{
    bRelayKeep = bOn && Hover > 0.0;
    RelayPos = P;
    RelayPos.Z = 0.0;
    RelayHoverR = Hover;
}

// The angles the scan weighs a spiral start (TurnScanFrom to TurnScanTo by TurnScanStep, both ends).
public function int TurnScanCount()
{
    return int(Round((TurnScanTo - TurnScanFrom) / FMax(TurnScanStep, 0.001))) + 1;
}

// The pose A radians round the first turn (centre C, way D) from the start: its point and heading.
public function TurnAt(Vector C, int D, float A, out Vector P, out Vector H)
{
    P = C + Rot2(StartPos - C, float(D) * A * RadToDeg);
    P.Z = 0.0;
    H = Rot2(Unit2(StartHeading), float(D) * A * RadToDeg);
}

// openleg.py _turn_miss: W's heading less the heading the one arc from the pose A radians round the turn reaches W with
// (twice the chord's angle less its start heading), in [-pi, pi).
public function float TurnMiss(Vector C, int D, float A, Vector W, Vector HW)
{
    local Vector P;
    local Vector H;

    TurnAt(C, D, A, P, H);
    return WrapPi(Ang(HW) - (2.0 * Ang(W - P) - Ang(H)));
}

// RP_TurnList: one side and radius (TurnSideI, TurnRadiusI) weighed: for each of the approach spiral's 24 starts, the
// first turn's angle scanned; where W's heading miss changes sign (not by a wrap) TurnBisect halvings pin the angle,
// and the arc from there to W is kept when its radius is within TurnWideMin and TurnWideShare widest orbits and it is
// at least SwingGap long, inserted into Turns by length (first of equals kept). After the last, the entries in turn.
public function TurnListStep()
{
    local LTTurn T;
    local Vector C;
    local Vector C1;
    local Vector W;
    local Vector B;
    local Vector HW;
    local Vector HB;
    local Vector P;
    local Vector H;
    local Vector Ch;
    local float R;
    local float Ro;
    local float Cot;
    local float Rw;
    local float Arc;
    local float Near;
    local float Sk;
    local float ThB;
    local float ThW;
    local float A;
    local float PrevA;
    local float M;
    local float PrevM;
    local float Lo;
    local float Hi;
    local float MLo;
    local float Mid;
    local float MM;
    local float Delta;
    local float R2;
    local int D;
    local int K;
    local int I;
    local int J;
    local int Q;
    local int NScan;

    D = TurnSides[TurnSideI];
    R = TurnRadii[TurnRadiusI];
    C1 = StartPos + R * Rot2(Unit2(StartHeading), 90.0 * float(D));
    C1.Z = 0.0;
    C = BodyPos(DestBody);
    Ro = OrbitDist(DestBody);
    Cot = 1.0 / Tan(ApproachPortDeg * DegToRad);
    Arc = ApproachArcDeg;
    Rw = Ro * Exp(Cot * Arc * DegToRad);
    Near = SpiralShrink * Len2(StartPos - C);
    if (Near < Rw)
    {
        Rw = FMax(1.05 * Ro, Near);
        Arc = Loge(Rw / Ro) / Cot * RadToDeg;
    }
    Sk = StarKeep() - 0.5;
    NScan = TurnScanCount();
    for (K = 0; K < 24; K++)
    {
        ThB = ArrivalBearing(DestBody, K);
        ThW = ThB + Arc * DegToRad;
        W = C + Rw * DirOf(ThW);
        B = C + Ro * DirOf(ThB);
        W.Z = 0.0;
        B.Z = 0.0;
        if (Len2(B) < Sk || Len2(W) < Sk)
        {
            continue;
        }
        HW = Rot2(Unit2(C - W), ApproachPortDeg);
        HB = Rot2(Unit2(C - B), ApproachPortDeg);
        for (I = 0; I < NScan; I++)
        {
            A = (TurnScanFrom + TurnScanStep * float(I)) * DegToRad;
            M = TurnMiss(C1, D, A, W, HW);
            if (I > 0 && (PrevM < 0.0) != (M < 0.0) && Abs(PrevM - M) < 3.14159265)
            {
                Lo = PrevA;
                Hi = A;
                MLo = PrevM;
                for (Q = 0; Q < TurnBisect; Q++)
                {
                    Mid = 0.5 * (Lo + Hi);
                    MM = TurnMiss(C1, D, Mid, W, HW);
                    if ((MM < 0.0) == (MLo < 0.0))
                    {
                        Lo = Mid;
                        MLo = MM;
                    }
                    else
                    {
                        Hi = Mid;
                    }
                }
                TurnWays++;
                T.A1 = 0.5 * (Lo + Hi);
                TurnAt(C1, D, T.A1, P, H);
                Ch = W - P;
                Delta = WrapPi(Ang(Ch) - Ang(H));
                if (Abs(Sin(Delta)) > 0.000001)
                {
                    R2 = Len2(Ch) / (2.0 * Abs(Sin(Delta)));
                    T.A2 = 2.0 * Abs(Delta);
                    if (R2 >= TurnWideMin && R2 <= TurnWideShare * ShownOrbit && R2 * T.A2 >= SwingGap)
                    {
                        T.D2 = Delta > 0.0 ? 1 : -1;
                        T.C1 = C1;
                        T.D1 = D;
                        T.R1 = R;
                        T.P = P;
                        T.HP = H;
                        T.R2 = R2;
                        T.C2 = P + R2 * Rot2(H, 90.0 * float(T.D2));
                        T.C2.Z = 0.0;
                        T.W = W;
                        T.HW = HW;
                        T.B = B;
                        T.HB = HB;
                        T.Length = R * T.A1 + R2 * T.A2;
                        J = Turns.Length;
                        while (J > 0 && Turns[J - 1].Length > T.Length)
                        {
                            J--;
                        }
                        Turns.Insert(J, 1);
                        Turns[J] = T;
                    }
                }
            }
            PrevA = A;
            PrevM = M;
        }
    }
    TurnRadiusI++;
    if (TurnRadiusI >= TurnRadii.Length)
    {
        TurnRadiusI = 0;
        TurnSideI++;
    }
    if (TurnSideI < TurnSides.Length)
    {
        return;
    }
    AddLine("turns: " $ TurnWays $ " roots weighed, " $ Turns.Length $ " kept" $ (Turns.Length > 0 ? (" (" $
        Tenth(Turns[0].Length) $ " to " $ Tenth(Turns[Turns.Length - 1].Length) $ " units)") : ""));
    TurnSlot = 0;
    TurnBuilt = 0;
    SetStep(ERouteStep.RP_TurnNext, "");
}

// openleg.py _arc_points: points along an arc round C (way D, A radians from P, radius R), its end included: every
// TurnArcStep deg or less, and every Seg units or less when Seg > 0.
public function ArcPoints(Vector C, int D, Vector P, float A, float R, float Seg, out array<Vector> Q)
{
    local float Th0;
    local float Th;
    local int N;
    local int N2;
    local int I;
    local Vector X;

    N = FCeil(A * RadToDeg / TurnArcStep);
    if (N < 1)
    {
        N = 1;
    }
    if (Seg > 0.0)
    {
        N2 = FCeil(R * A / Seg);
        if (N2 > N)
        {
            N = N2;
        }
    }
    Th0 = Ang(P - C);
    for (I = 1; I <= N; I++)
    {
        Th = Th0 + float(D) * A * float(I) / float(N);
        X = C + R * DirOf(Th);
        X.Z = 0.0;
        Q[Q.Length] = X;
    }
}

// openleg.py turn_points then the candidate: the start, the first turn's points (the joint last), the second arc's
// points but its end, W and B. Its obstacles and its clear test's point count (NClear) too.
public function SetupTurn(LTTurn Tn)
{
    local array<Vector> Q;
    local array<Vector> E;
    local int I;

    CandFamily = ERouteFamily.RF_Turn;
    FlybyBody = -1;
    bRunOut = FALSE;
    CurTurn = Tn;
    ArcPoints(Tn.C1, Tn.D1, StartPos, Tn.A1, Tn.R1, 0.0, Q);
    ArcPoints(Tn.C2, Tn.D2, Tn.P, Tn.A2, Len2(Tn.P - Tn.C2), TurnSeg, E);
    Pts.Length = 0;
    Pts[0] = StartPos;
    for (I = 0; I < Q.Length; I++)
    {
        Pts[Pts.Length] = Q[I];
    }
    for (I = 0; I + 1 < E.Length; I++)
    {
        Pts[Pts.Length] = E[I];
    }
    Pts[Pts.Length] = Tn.W;
    Pts[Pts.Length] = Tn.B;
    CandStart = StartPos;
    CandHeading = Unit2(StartHeading);
    H0 = Unit2(StartHeading);
    H1 = Unit2(Tn.HB);
    EndPos = Tn.B;
    WPoint = Tn.W;
    CandLabel = "turn: " $ (Tn.D1 > 0 ? "starboard" : "port") $ " radius " $ Num(Tn.R1) $ " for "
        $ int(Round(Tn.A1 * RadToDeg)) $ " deg, then radius " $ int(Round(Len2(Tn.P - Tn.C2))) $ " "
        $ (Tn.D2 > 0 ? "starboard" : "port") $ ", " $ int(Round(Tn.Length)) $ " units";
    BuildObstacles();
    NClear = 0;
    for (I = 0; I + 1 < Pts.Length; I++)
    {
        NClear += Max(2, int(Len2(Pts[I + 1] - Pts[I]) / SwingClearStep)) + 1;
    }
}

// RP_TurnNext: the next entry to its clear test; after TurnTries built or the last entry, the first candidates, or, when
// the turns came last or for the second time, the completion.
public function TurnNextStep()
{
    if (TurnBuilt >= TurnTries || TurnSlot >= Turns.Length)
    {
        if (bRelayRetry || !TurnFirst())
        {
            NonePasses("no turn passes");
            return;
        }
        SetSearch(ERouteSearch.RQ_Tier, "no turn passes");
        SetStep(ERouteStep.RP_Candidate, "");
        return;
    }
    SetupTurn(Turns[TurnSlot]);
    SetStep(ERouteStep.RP_SwingClear, "");
}

// The candidate out of the race on its path alone (CandFailText): logged, kept for the completion, the next one.
public function GeoOut()
{
    local LTTried T;

    AddLine(CandText $ ": out (geometry): " $ Tenth(PathLen) $ " units, " $ CandInfl $ " inflections, "
        $ CandFailText);
    if (CandFamily == ERouteFamily.RF_Turn)
    {
        // the completion leaves the turns out (openleg.py: COMPLETE's fallbacks are the rows and the swings)
        NextCandidate();
        return;
    }
    T.Family = CandFamily;
    T.Index = (CandFamily == ERouteFamily.RF_Tier) ? CandIndex : FallbackRow;
    T.Fails = CandFails;
    T.Infl = CandInfl;
    T.Length = PathLen;
    T.Radius = CurRadius;
    T.Bow = CurBow;
    T.Swing = CurSwing;
    GeoOuts[GeoOuts.Length] = T;
    NextCandidate();
}

// Every family tried and none passes in FailLong s: the turns once more, nearer the relay, when its distance refused some;
// else the completion, or, with one in hand that passes but takes longer, the second search.
public function NonePasses(string Why)
{
    if (HavePass())
    {
        SearchAgain(Why);
        return;
    }
    if (bRelayRefused && !bRelayRetry)
    {
        bRelayRetry = TRUE;
        AddLine("the turns refused for the relay once more, at " $ Hundredth(TurnRelayRetry) $ " of its distance: " $ Why);
        BeginTurns(Why $ ", the turns nearer the relay");
        return;
    }
    BeginComplete(Why);
}

// openleg.py SECOND_SHARE: the first search is over and its winner takes over FailLong s: everything once more with
// SecondShare of every keep-out, the best of both kept (KeepBest); else the search is over.
public function SearchAgain(string Why)
{
    if (KeepShare < 1.0 || (bHaveBest && BestTime <= FailLong))
    {
        EndSearch(Why);
        return;
    }
    KeepShare = SecondShare;
    AddLine("search again with " $ Hundredth(KeepShare) $ " of every keep-out: " $ Why $ ", "
        $ (bHaveBest ? ("the best way takes " $ Tenth(BestTime) $ " s") : "no way in hand"));
    BuildOptions();
    StartSearch();
}

// The completion (openleg.py open_leg's end, when no candidate passes): the CompleteCount first candidates out on their
// path alone with the fewest such fails, then the fewest inflections, then the shortest path (first of equals), built
// again and run in full.
public function BeginComplete(string Why)
{
    SetSearch(ERouteSearch.RQ_Complete, Why);
    QueueComplete(ERouteFamily.RF_Tier);
    SetStep(ERouteStep.RP_Complete, "");
}

// CompleteQueue: the CompleteCount best of GeoOuts of the first candidates (RF_Tier: by fails, inflections, length) or
// of the fallbacks and swings (by fails, length), an insertion sort that keeps the first of equals.
public function QueueComplete(ERouteFamily Which)
{
    local array<int> Order;
    local int I;
    local int J;
    local int Tmp;

    for (I = 0; I < GeoOuts.Length; I++)
    {
        if ((Which == ERouteFamily.RF_Tier) == (GeoOuts[I].Family == ERouteFamily.RF_Tier))
        {
            Order[Order.Length] = I;
        }
    }
    for (I = 1; I < Order.Length; I++)
    {
        for (J = I; J > 0 && TriedBefore(Order[J], Order[J - 1], Which == ERouteFamily.RF_Tier); J--)
        {
            Tmp = Order[J];
            Order[J] = Order[J - 1];
            Order[J - 1] = Tmp;
        }
    }
    if (Order.Length > CompleteCount)
    {
        Order.Length = CompleteCount;
    }
    CompleteQueue = Order;
    CompleteCur = 0;
}

// GeoOuts[A] ranks strictly before GeoOuts[B]: fewer fails, then (bInfl) fewer inflections, then a shorter path.
public function bool TriedBefore(int A, int B, bool bInfl)
{
    if (GeoOuts[A].Fails != GeoOuts[B].Fails)
    {
        return GeoOuts[A].Fails < GeoOuts[B].Fails;
    }
    if (bInfl && GeoOuts[A].Infl != GeoOuts[B].Infl)
    {
        return GeoOuts[A].Infl < GeoOuts[B].Infl;
    }
    return GeoOuts[A].Length < GeoOuts[B].Length;
}

// RP_Complete: the queue's next candidate built again (bRebuild: no early out, the name says so); after the first
// candidates', the fallbacks' and swings' when no candidate in the race flies in FailLong s or less; then the winner.
public function CompleteStep()
{
    local LTTried T;

    while (CompleteCur >= CompleteQueue.Length)
    {
        if (Search != ERouteSearch.RQ_Complete || (bHaveBest && BestTime <= FailLong))
        {
            SearchAgain(bHaveBest ? "the fewest fails win" : "none to run in full");
            return;
        }
        SetSearch(ERouteSearch.RQ_CompleteFallback, "no candidate in the race flies in " $ Num(FailLong) $ " s");
        QueueComplete(ERouteFamily.RF_Fallback);
    }
    T = GeoOuts[CompleteQueue[CompleteCur]];
    bRebuild = TRUE;
    if (T.Family == ERouteFamily.RF_Tier)
    {
        CandIndex = T.Index;
        SetupTier(T.Index);
    }
    else if (T.Family == ERouteFamily.RF_Fallback)
    {
        FallbackRow = T.Index;
        SetupFallback(T.Index);
    }
    else
    {
        SetupSwing(T.Swing, T.Radius, T.Bow);
    }
    BeginCandidate();
}

// ---- the spline and its path (curves.py Spline, Path) ----------------------------------------------------------------

// A clamped cubic spline through Pts, chord-length knots, end first derivatives the unit headings H0 and H1: the
// tridiagonal system for the second derivatives solved by the Thomas algorithm (np.linalg.solve's answer).
public function BuildSpline()
{
    local array<float> H;
    local array<float> CP;
    local array<Vector> RP;
    local array<Vector> M;
    local Vector R;
    local Vector Yp0;
    local Vector Yp1;
    local LTSeg S;
    local float A;
    local float Bd;
    local float Cc;
    local float Den;
    local int N;
    local int I;

    N = Pts.Length - 1;
    H.Length = N;
    Knots.Length = N + 1;
    Knots[0] = 0.0;
    for (I = 0; I < N; I++)
    {
        H[I] = FMax(Len2(Pts[I + 1] - Pts[I]), 0.001);
        Knots[I + 1] = Knots[I] + H[I];
    }
    Yp0 = Unit2(H0);
    Yp1 = Unit2(H1);
    CP.Length = N + 1;
    RP.Length = N + 1;
    M.Length = N + 1;
    // row 0: 2 h0 M0 + h0 M1 = 6 ((P1 - P0) / h0 - yp0)
    Bd = 2.0 * H[0];
    Cc = H[0];
    R = 6.0 * ((Pts[1] - Pts[0]) / H[0] - Yp0);
    CP[0] = Cc / Bd;
    RP[0] = R / Bd;
    for (I = 1; I <= N; I++)
    {
        if (I < N)
        {
            A = H[I - 1];
            Bd = 2.0 * (H[I - 1] + H[I]);
            Cc = H[I];
            R = 6.0 * ((Pts[I + 1] - Pts[I]) / H[I] - (Pts[I] - Pts[I - 1]) / H[I - 1]);
        }
        else
        {
            A = H[N - 1];
            Bd = 2.0 * H[N - 1];
            Cc = 0.0;
            R = 6.0 * (Yp1 - (Pts[N] - Pts[N - 1]) / H[N - 1]);
        }
        Den = Bd - A * CP[I - 1];
        CP[I] = Cc / Den;
        RP[I] = (R - A * RP[I - 1]) / Den;
    }
    M[N] = RP[N];
    for (I = N - 1; I >= 0; I--)
    {
        M[I] = RP[I] - CP[I] * M[I + 1];
    }
    Segs.Length = N;
    for (I = 0; I < N; I++)
    {
        S.A = Pts[I];
        S.B = (Pts[I + 1] - Pts[I]) / H[I] - H[I] * (2.0 * M[I] + M[I + 1]) / 6.0;
        S.C = M[I] / 2.0;
        S.D = (M[I + 1] - M[I]) / (6.0 * H[I]);
        S.A.Z = 0.0;
        S.B.Z = 0.0;
        S.C.Z = 0.0;
        S.D.Z = 0.0;
        S.T0 = Knots[I];
        S.H = H[I];
        Segs[I] = S;
    }
    EvalSeg = 0;
}

// The segment of parameter U (the last with T0 <= U, held to the spline): EvalSeg is a cursor that moves forward and
// back as needed.
public function int SegOf(const out array<LTSeg> S, float U)
{
    if (EvalSeg >= S.Length)
    {
        EvalSeg = S.Length - 1;
    }
    if (EvalSeg < 0)
    {
        EvalSeg = 0;
    }
    while (EvalSeg > 0 && U < S[EvalSeg].T0)
    {
        EvalSeg--;
    }
    while (EvalSeg < S.Length - 1 && S[EvalSeg + 1].T0 <= U)
    {
        EvalSeg++;
    }
    return EvalSeg;
}

public function EvalAt(const out array<LTSeg> S, float U, out Vector P, out Vector D1, out Vector D2)
{
    local int I;
    local float W;

    I = SegOf(S, U);
    W = U - S[I].T0;
    P = S[I].A + W * (S[I].B + W * (S[I].C + W * S[I].D));
    D1 = S[I].B + W * (2.0 * S[I].C + 3.0 * W * S[I].D);
    D2 = 2.0 * S[I].C + 6.0 * W * S[I].D;
}

// curves.py Path, in chunks: the spline sampled on max(400, L / 0.2) parameter steps for its arc length (RP_PathFine),
// then on a uniform arc-length grid of about PathStep (RP_PathSample): arc PS, parameter PT, position PX PY, heading PH
// (radians), curvature PK. Next: the step after the path.
public function BeginPath(ERouteStep Next)
{
    local float L;

    BuildSpline();
    PathNext = Next;
    L = Knots[Knots.Length - 1];
    NFine = Max(400, int(L / 0.2));
    FineT.Length = NFine;
    FineS.Length = NFine;
    EvalSeg = 0;
    SetStep(ERouteStep.RP_PathFine, "");
}

public function PathFine()
{
    local Vector P;
    local Vector D1;
    local Vector D2;
    local float L;
    local float Sp;
    local int Hi;
    local int I;

    L = Knots[Knots.Length - 1];
    Hi = Cur + ChunkCount(NFine, CostPathFine);
    for (I = Cur; I < Hi; I++)
    {
        FineT[I] = L * float(I) / float(NFine - 1);
        EvalAt(Segs, FineT[I], P, D1, D2);
        Sp = Sqrt(D1.X * D1.X + D1.Y * D1.Y);
        if (I == 0)
        {
            FineS[0] = 0.0;
        }
        else
        {
            FineS[I] = FineS[I - 1] + 0.5 * (Sp + LastSp) * (FineT[I] - FineT[I - 1]);
        }
        LastSp = Sp;
    }
    Cur = Hi;
    if (Cur < NFine)
    {
        return;
    }
    PathLen = FineS[NFine - 1];
    PathK = Max(8, FCeil(PathLen / PathStep));
    PS.Length = PathK + 1;
    PT.Length = PathK + 1;
    PX.Length = PathK + 1;
    PY.Length = PathK + 1;
    PH.Length = PathK + 1;
    PK.Length = PathK + 1;
    PathJ = 0;
    EvalSeg = 0;
    SetStep(ERouteStep.RP_PathSample, "");
}

public function PathSample()
{
    local Vector P;
    local Vector D1;
    local Vector D2;
    local float Sp;
    local float Sq;
    local float F;
    local int Hi;
    local int I;

    Hi = Cur + ChunkCount(PathK + 1, CostPathSample);
    for (I = Cur; I < Hi; I++)
    {
        Sq = PathLen * float(I) / float(PathK);
        PS[I] = Sq;
        // np.interp(Sq, FineS, FineT)
        while (PathJ < NFine - 2 && FineS[PathJ + 1] < Sq)
        {
            PathJ++;
        }
        if (Sq <= FineS[0])
        {
            PT[I] = FineT[0];
        }
        else if (Sq >= FineS[NFine - 1])
        {
            PT[I] = FineT[NFine - 1];
        }
        else
        {
            F = (Sq - FineS[PathJ]) / FMax(FineS[PathJ + 1] - FineS[PathJ], 0.000000001);
            PT[I] = FineT[PathJ] + F * (FineT[PathJ + 1] - FineT[PathJ]);
        }
        EvalAt(Segs, PT[I], P, D1, D2);
        PX[I] = P.X;
        PY[I] = P.Y;
        Sp = Sqrt(D1.X * D1.X + D1.Y * D1.Y);
        PH[I] = Atan2(D1.Y, D1.X);
        PK[I] = (D1.X * D2.Y - D1.Y * D2.X) / Cube(FMax(Sp, 0.000000001));
    }
    Cur = Hi;
    if (Cur <= PathK)
    {
        return;
    }
    Ds = PS[1] - PS[0];
    FineT.Length = 0;
    FineS.Length = 0;
    SetStep(PathNext, "");
}

public static function float Cube(float A)
{
    return A * A * A;
}

// ---- the keep-out fixes and the never-straight rule (geometry.py Leg.build) --------------------------------------

// The keep-out check, in chunks: the worst violation of each obstacle (Cur over Obstacles), then the keep-in and the fix.
public function FixCheck()
{
    local Vector X;
    local Vector C;
    local Vector Off;
    local Vector Delta;
    local Vector NewP;
    local Vector P;
    local array<float> Diffs;
    local float D;
    local float BestD;
    local float KeepRadius;
    local float Over;
    local float BestOver;
    local float TPar;
    local float SegMedian;
    local float Gap;
    local float BestGap;
    local int Kind;
    local int I;
    local int O;
    local int Hi;
    local int BestI;
    local int IO;
    local int Near;
    local int J;
    local int N;

    N = PS.Length;
    if (Cur < Obstacles.Length)
    {
        if (Cur == 0)
        {
            FixWorstO = -2;
        }
        Hi = Cur + ChunkCount(Obstacles.Length, CostObstacle * N);
        for (O = Cur; O < Hi; O++)
        {
            C = Obstacles[O].C;
            BestI = 0;
            for (I = 0; I < N; I++)
            {
                D = Sqrt(Square(PX[I] - C.X) + Square(PY[I] - C.Y));
                if (I == 0 || D < BestD)
                {
                    BestD = D;
                    BestI = I;
                }
            }
            if (BestD < Obstacles[O].K - 0.25 && BestI > 0 && BestI < N - 1)
            {
                if (FixWorstO == -2 || Obstacles[O].K - BestD > FixWorst)
                {
                    FixWorst = Obstacles[O].K - BestD;
                    FixWorstI = BestI;
                    FixWorstO = O;
                }
            }
        }
        Cur = Hi;
        return;
    }
    // the keep-in: the path stays within KeepIn widest orbits, except near its ends
    KeepRadius = KeepIn * ShownOrbit;
    IO = 0;
    for (I = 0; I < N; I++)
    {
        P.X = PX[I];
        P.Y = PY[I];
        if (Len2(P - EndPos) < 0.35 * ShownOrbit || Len2(P - CandStart) < 0.35 * ShownOrbit)
        {
            Over = 0.0;
        }
        else
        {
            Over = Len2(P) - KeepRadius;
        }
        if (I == 0 || Over > BestOver)
        {
            BestOver = Over;
            IO = I;
        }
    }
    Kind = 0;
    if (FixWorstO != -2)
    {
        Kind = 1;
    }
    if (BestOver > 0.25 && (FixWorstO == -2 || BestOver > FixWorst))
    {
        Kind = 2;
        FixWorst = BestOver;
        FixWorstI = IO;
    }
    if (Kind == 0)
    {
        SetStep(ERouteStep.RP_StraightPath, "");
        return;
    }
    X.X = PX[FixWorstI];
    X.Y = PY[FixWorstI];
    TPar = PT[FixWorstI];
    Near = -1;
    if (Pts.Length > 2)
    {
        for (J = 1; J < Pts.Length - 1; J++)
        {
            Gap = Abs(Knots[J] - TPar);
            if (Near < 0 || Gap < BestGap)
            {
                Near = J;
                BestGap = Gap;
            }
        }
    }
    Diffs.Length = Knots.Length - 1;
    for (J = 0; J < Knots.Length - 1; J++)
    {
        Diffs[J] = Knots[J + 1] - Knots[J];
    }
    SegMedian = Median(Diffs);
    if (Kind == 2)
    {
        Delta = -Unit2(X) * (Len2(X) - KeepRadius) * 1.3;
        NewP = X + Delta;
    }
    else
    {
        C = Obstacles[FixWorstO].C;
        Off = X - C;
        if (Len2(Off) < 0.000001)
        {
            Off.X = PX[Min(FixWorstI + 1, N - 1)] - PX[FixWorstI];
            Off.Y = PY[Min(FixWorstI + 1, N - 1)] - PY[FixWorstI];
            Off = Rot2(Unit2(Off), 90.0);
        }
        NewP = C + Unit2(Off) * Obstacles[FixWorstO].K * 1.25;
        Delta = NewP - X;
    }
    NewP.Z = 0.0;
    Delta.Z = 0.0;
    if (Near >= 0 && Abs(Knots[Near] - TPar) < 0.35 * SegMedian)
    {
        Pts[Near] = Pts[Near] + Delta;
    }
    else
    {
        J = SearchLeft(Knots, TPar);
        Pts.Insert(J, 1);
        Pts[J] = NewP;
    }
    Fixes++;
    FixIter++;
    if (FixIter >= 8)
    {
        SetStep(ERouteStep.RP_StraightPath, "");
    }
    else
    {
        SetStep(ERouteStep.RP_FixPath, "");
    }
}

// np.searchsorted(A, X) (side left): the first index with A[i] >= X.
public static function int SearchLeft(const out array<float> A, float X)
{
    local int I;

    for (I = 0; I < A.Length; I++)
    {
        if (A[I] >= X)
        {
            return I;
        }
    }
    return A.Length;
}

// The median of A (np.median: the mean of the two middle values for an even count).
public static function float Median(array<float> A)
{
    local float T;
    local int I;
    local int J;
    local int N;

    N = A.Length;
    if (N == 0)
    {
        return 0.0;
    }
    for (I = 1; I < N; I++)
    {
        for (J = I; J > 0 && A[J] < A[J - 1]; J--)
        {
            T = A[J];
            A[J] = A[J - 1];
            A[J - 1] = T;
        }
    }
    if (N % 2 == 1)
    {
        return A[N / 2];
    }
    return 0.5 * (A[N / 2 - 1] + A[N / 2]);
}

// Never straight: the longest run whose curvature radius stays above 2.5 widest orbits, when longer than 0.45 of
// them, gets a waypoint pushed sideways, away from the star.
public function StraightCheck()
{
    local Vector X;
    local Vector Nv;
    local Vector NewP;
    local float Limit;
    local int Run;
    local int Start;
    local int BestRun;
    local int BestStart;
    local int Mid;
    local int I;
    local int J;

    Limit = 2.5 * ShownOrbit;
    for (I = 0; I < PK.Length; I++)
    {
        if (1.0 / FMax(Abs(PK[I]), 0.000000001) > Limit)
        {
            if (Run == 0)
            {
                Start = I;
            }
            Run++;
            if (Run > BestRun)
            {
                BestRun = Run;
                BestStart = Start;
            }
        }
        else
        {
            Run = 0;
        }
    }
    if (float(BestRun) * Ds < 0.45 * ShownOrbit)
    {
        SetStep(ERouteStep.RP_FinalPath, "");
        return;
    }
    Mid = BestStart + BestRun / 2;
    X.X = PX[Mid];
    X.Y = PY[Mid];
    Nv = Rot2(DirOf(PH[Mid]), 90.0);
    if (Dot2(Nv, X) < 0.0)
    {
        Nv = -Nv;
    }
    NewP = X + Nv * (0.06 * float(BestRun) * Ds);
    NewP.Z = 0.0;
    J = SearchLeft(Knots, PT[Mid]);
    Pts.Insert(J, 1);
    Pts[J] = NewP;
    Fixes++;
    StraightIter++;
    if (StraightIter >= 4)
    {
        SetStep(ERouteStep.RP_FinalPath, "");
    }
    else
    {
        SetStep(ERouteStep.RP_StraightPath, "");
    }
}

// ---- the speed profile (curves.py speed_profile, plan_speed, timing) -------------------------------------------------

// curves.py erode on samples From..To - 1: the running minimum over +-Half samples, the window shrinking at both ends.
public static function ErodeRange(const out array<float> X, out array<float> Out, int Half, int From, int To)
{
    local float M;
    local int N;
    local int I;
    local int J;
    local int W;

    N = X.Length;
    for (I = From; I < To; I++)
    {
        W = Min(Half, Min(I, N - 1 - I));
        M = X[I];
        for (J = I - W; J <= I + W; J++)
        {
            M = FMin(M, X[J]);
        }
        Out[I] = M;
    }
}

// curves.py gauss_smooth on samples From..To - 1: a Gaussian of Sigma samples, the ends mirrored oddly (2 x0 - x), as
// np.convolve 'valid'.
public static function GaussRange(const out array<float> X, out array<float> Out, float Sigma, int From, int To)
{
    local array<float> Kern;
    local float Sum;
    local float Acc;
    local float Xe;
    local int N;
    local int R;
    local int I;
    local int J;
    local int M;

    N = X.Length;
    R = GaussReach(Sigma, N);
    if (Sigma < 0.5 || N == 0)
    {
        for (I = From; I < To; I++)
        {
            Out[I] = X[I];
        }
        return;
    }
    Kern.Length = 2 * R + 1;
    for (J = -R; J <= R; J++)
    {
        Kern[J + R] = Exp(-0.5 * Square(float(J) / Sigma));
        Sum += Kern[J + R];
    }
    for (I = From; I < To; I++)
    {
        Acc = 0.0;
        for (J = -R; J <= R; J++)
        {
            M = I + J;
            if (M < 0)
            {
                Xe = 2.0 * X[0] - X[-M];
            }
            else if (M > N - 1)
            {
                Xe = 2.0 * X[N - 1] - X[2 * (N - 1) - M];
            }
            else
            {
                Xe = X[M];
            }
            Acc += Kern[J + R] * Xe;
        }
        Out[I] = Acc / Sum;
    }
}

// curves.py gs on samples From..To - 1: the yaw-rate smoothing (Gaussian of 6 samples, the ends held), as
// np.convolve 'valid'.
public static function GS6Range(const out array<float> X, out array<float> Out, int From, int To)
{
    local float Kern[37];
    local float Sum;
    local float Acc;
    local int N;
    local int I;
    local int J;
    local int M;

    N = X.Length;
    for (J = -18; J <= 18; J++)
    {
        Kern[J + 18] = Exp(-0.5 * Square(float(J) / 6.0));
        Sum += Kern[J + 18];
    }
    for (I = From; I < To; I++)
    {
        Acc = 0.0;
        for (J = -18; J <= 18; J++)
        {
            M = Clamp(I + J, 0, N - 1);
            Acc += Kern[J + 18] * X[M];
        }
        Out[I] = Acc / Sum;
    }
}

// np.percentile(A, P) (linear): a sorted copy (heapsort) and the value between the two nearest ranks.
public static function float Percentile(array<float> A, float P)
{
    local float Pos;
    local float T;
    local int N;
    local int I;
    local int Lo;
    local int Hi;

    N = A.Length;
    if (N == 0)
    {
        return 0.0;
    }
    for (I = N / 2 - 1; I >= 0; I--)
    {
        SiftDown(A, I, N);
    }
    for (I = N - 1; I > 0; I--)
    {
        T = A[0];
        A[0] = A[I];
        A[I] = T;
        SiftDown(A, 0, I);
    }
    Pos = P / 100.0 * float(N - 1);
    Lo = FFloor(Pos);
    Hi = Min(Lo + 1, N - 1);
    return A[Lo] + (Pos - float(Lo)) * (A[Hi] - A[Lo]);
}

public static function SiftDown(out array<float> A, int Root, int N)
{
    local float T;
    local int Child;

    while (2 * Root + 1 < N)
    {
        Child = 2 * Root + 1;
        if (Child + 1 < N && A[Child] < A[Child + 1])
        {
            Child++;
        }
        if (A[Root] >= A[Child])
        {
            return;
        }
        T = A[Root];
        A[Root] = A[Child];
        A[Child] = T;
        Root = Child;
    }
}

// The final path done: its inflections (the no-flyby way's kept for the run-out's test). The run-out variant is out
// ("bends") when it has more than the way without it (openleg.py); else the slow limit and the first speed profile.
public function FinalDone()
{
    CandInfl = Inflections(PK);
    // the run-out's bends test: the first candidates only, not when the completion builds one again
    if (CandFamily == ERouteFamily.RF_Tier && !bRebuild)
    {
        if (FlybyBody < 0 && !bRunOut)
        {
            PlainInfl = CandInfl;
        }
        if (bRunOut && PlainInfl >= 0 && CandInfl > PlainInfl)
        {
            AddLine(CandText $ ": out (bends): " $ Tenth(PathLen) $ " units, " $ CandInfl
                $ " inflections, the way without the run-out " $ PlainInfl);
            NextCandidate();
            return;
        }
    }
    CandViolations = "";
    SetStep(ERouteStep.RP_GeoChecks, "");
}

// RP_GeoChecks, in chunks: the final path's clearances (Cur over Obstacles: a violation under K - 0.5), then its first
// turn and turning; with bGeoOut (openleg.py _evaluate's geometry_out), a keep-out, more than MaxInflections, from an
// orbit a first turn to port, or turning under MinTurnDeg - TurnMarginDeg puts it out of the race before any speed
// profile ("out (geometry)"). Else the speed profiles (curves.py slow_limit: the slow rule's limit first).
public function GeoChecks()
{
    local float D;
    local float MinD;
    local int N;
    local int I;
    local int O;
    local int Hi;
    local int Idx;

    N = PS.Length;
    if (Cur < Obstacles.Length)
    {
        Hi = Cur + ChunkCount(Obstacles.Length, CostObstacle * N);
        for (O = Cur; O < Hi; O++)
        {
            MinD = 1000000000.0;
            for (I = 0; I < N; I++)
            {
                D = Sqrt(Square(PX[I] - Obstacles[O].C.X) + Square(PY[I] - Obstacles[O].C.Y));
                MinD = FMin(MinD, D);
            }
            if (MinD < Obstacles[O].K - 0.5)
            {
                CandViolations = CandViolations $ (CandViolations != "" ? "," : "")
                    $ (Obstacles[O].Body < 0 ? "star" : string(Bodies[Obstacles[O].Body].World));
            }
        }
        Cur = Hi;
        return;
    }
    CandFirst = 0;
    if (PK.Length > 20)
    {
        Idx = int(4.0 / Ds);
        if (PK[Idx] > 0.0)
        {
            CandFirst = 1;
        }
        else if (PK[Idx] < 0.0)
        {
            CandFirst = -1;
        }
    }
    CandTurn = 0.0;
    for (I = 1; I < N; I++)
    {
        CandTurn += Abs(WrapPi(PH[I] - PH[I - 1]));
    }
    CandTurn *= RadToDeg;
    if (bGeoOut)
    {
        CandFails = 0;
        CandFailText = "";
        if (CandViolations != "")
        {
            AddFail("keep-out " $ CandViolations);
        }
        if (CandInfl > MaxInflections)
        {
            AddFail(CandInfl $ " inflections");
        }
        if (bOrbitStart && CandFirst < 0)
        {
            AddFail("first turn to port");
        }
        if (CandTurn < MinTurnDeg - TurnMarginDeg)
        {
            AddFail("turns " $ int(Round(CandTurn)) $ " < " $ int(MinTurnDeg));
        }
        if (CandFails > 0)
        {
            GeoOut();
            return;
        }
    }
    // curves.py slow_limit (the slow rule: open legs, kinds 1, 2 and 6)
    SlowLimit = SlowGrace + PathLen / FMax(SlowAverage * Pace, 0.001);
    SpeedRound = 0;
    bSpeedExtra = FALSE;
    SetStep(ERouteStep.RP_SpeedLimit, "");
}

// curves.py speed_profile, in passes over the current path, with Extra as an added limit once a round of the
// yaw-acceleration cap has made one (bSpeedExtra); every leg planned here starts and ends at rest. First the limit (chunks of
// samples): the turn cap on the curvature, Extra, and the bodies of drawn_bodies (the star, then every sphere, Citadel
// and object whose Visible test is not "never"), weighed in the cockpit frame from MinAlphaDeg across.
public function SpeedLimit()
{
    local float Vm;
    local float YawCap;
    local float BodyCap;
    local float SinMin;
    local float L;
    local float K;
    local float Dx;
    local float Dy;
    local float D;
    local float Br;
    local float SinT;
    local float PerV;
    local float Alpha;
    local float Weight;
    local float RateLim;
    local float Tx;
    local float Ty;
    local float FarSq;
    local int N;
    local int Hi;
    local int I;
    local int B;

    N = PS.Length;
    if (Cur == 0)
    {
        Lim.Length = N;
    }
    Vm = VMax * Pace;
    YawCap = YawCapDeg * DegToRad;
    BodyCap = BodyCapDeg * DegToRad;
    SinMin = Sin(MinAlphaDeg * DegToRad);
    Hi = Cur + ChunkCount(N, CostLimit + CostSpeedBody * (Bodies.Length + 1));
    for (I = Cur; I < Hi; I++)
    {
        K = Abs(PK[I]);
        L = FMin(Vm, YawCap / FMax(K, 0.000000001));
        if (bSpeedExtra)
        {
            L = FMin(L, Extra[I]);
        }
        Tx = Cos(PH[I]);
        Ty = Sin(PH[I]);
        for (B = -1; B < Bodies.Length; B++)
        {
            if (B >= 0 && ((Bodies[B].Kind != 0 && Bodies[B].Kind != 1 && Bodies[B].Kind != 2) || Bodies[B].Vis == 2))
            {
                continue;
            }
            Br = B < 0 ? StarR : Bodies[B].R;
            // weight 0 (alpha under MinAlphaDeg) beyond Br / sin(MinAlphaDeg): no limit there
            FarSq = Square(Br / SinMin);
            Dx = (B < 0 ? 0.0 : Bodies[B].X) - PX[I];
            Dy = (B < 0 ? 0.0 : Bodies[B].Y) - PY[I];
            D = Dx * Dx + Dy * Dy;
            if (D >= FarSq)
            {
                continue;
            }
            D = FMax(Sqrt(D), Br);
            SinT = (Tx * Dy - Ty * Dx) / D;
            // the bearing through the glass moves at v (sin / d - kappa): the ship's own turn counts
            PerV = Abs(SinT - PK[I] * D);
            Alpha = Asin(FClamp(Br / D, 0.0, 1.0)) * RadToDeg;
            Weight = FClamp((Alpha - MinAlphaDeg) / MinAlphaDeg, 0.0, 1.0);
            RateLim = BodyCap * D / FMax(PerV, 0.15);
            L = FMin(L, RateLim / FMax(Weight, 0.001));
        }
        Lim[I] = L;
    }
    Cur = Hi;
    if (Cur >= N)
    {
        SetStep(ERouteStep.RP_SpeedErode, "");
    }
}

// The limit eroded (into Work), in chunks.
public function SpeedErode()
{
    local int N;
    local int Half;
    local int Hi;

    N = PS.Length;
    if (Cur == 0)
    {
        Work.Length = N;
    }
    Half = SmoothHalf();
    Hi = Cur + ChunkCount(N, CostTap * (2 * Half + 1));
    ErodeRange(Lim, Work, Half, Cur, Hi);
    Cur = Hi;
    if (Cur >= N)
    {
        SetStep(ERouteStep.RP_SpeedGauss, "");
    }
}

// The eroded limit smoothed (into Work2), in chunks, and the limit held under it.
public function SpeedGauss()
{
    local float Sigma;
    local int N;
    local int Hi;
    local int I;

    N = PS.Length;
    if (Cur == 0)
    {
        Work2.Length = N;
    }
    Sigma = float(SmoothHalf()) / 3.0;
    Hi = Cur + ChunkCount(N, CostTap * (2 * GaussReach(Sigma, N) + 1));
    GaussRange(Work, Work2, Sigma, Cur, Hi);
    for (I = Cur; I < Hi; I++)
    {
        Lim[I] = FMin(Lim[I], Work2[I]);
    }
    Cur = Hi;
    if (Cur >= N)
    {
        SetStep(ERouteStep.RP_SpeedPasses, "");
    }
}

// The cruise cap (the FlattenPercentile of the limit), then the acceleration passes: v_i^2 <= v_j^2 + 2 sum(a ds)
// between them, a held under the yaw-acceleration cap's ramp term (a <= cap / |kappa|). Into Passes.
public function SpeedPasses()
{
    local array<float> Acc;
    local array<float> Cum;
    local array<float> W;
    local float Am;
    local float Flat;
    local float RunMin;
    local float A0;
    local float Total;
    local float V0;
    local float V1;
    local int N;
    local int I;

    N = PS.Length;
    // every leg planned here starts and ends at rest
    V0 = 0.0;
    V1 = 0.0;
    Am = AMax * Pace;
    if (FlattenPercentile > 0.0)
    {
        Flat = FMax(Percentile(Lim, FlattenPercentile), 1.0);
        for (I = 0; I < N; I++)
        {
            Lim[I] = FMin(Lim[I], Flat);
        }
    }
    Acc.Length = N;
    for (I = 0; I < N; I++)
    {
        Acc[I] = Am;
        if (YawAccCapDeg > 0.0)
        {
            Acc[I] = FMin(Acc[I], YawAccCapDeg * DegToRad / FMax(Abs(PK[I]), 0.000000001));
        }
    }
    Cum.Length = N;
    Cum[0] = 0.0;
    for (I = 1; I < N; I++)
    {
        Cum[I] = Cum[I - 1] + (Acc[I] + Acc[I - 1]) * Ds;
    }
    W.Length = N;
    for (I = 0; I < N; I++)
    {
        W[I] = Lim[I] * Lim[I];
    }
    W[0] = FMin(W[0], V0 * V0);
    RunMin = W[0] - Cum[0];
    for (I = 0; I < N; I++)
    {
        RunMin = FMin(RunMin, W[I] - Cum[I]);
        W[I] = FMin(W[I], RunMin + Cum[I]);
    }
    W[N - 1] = FMin(W[N - 1], V1 * V1);
    Total = Cum[N - 1];
    Passes.Length = N;
    RunMin = W[N - 1] - (Total - Cum[N - 1]);
    for (I = N - 1; I >= 0; I--)
    {
        A0 = Total - Cum[I];
        RunMin = FMin(RunMin, W[I] - A0);
        Passes[I] = Sqrt(FMax(FMin(W[I], RunMin + A0), 0.0));
    }
    SetStep(ERouteStep.RP_SpeedSmooth, "");
}

// The passes smoothed (into Work) and V, in chunks: the smoothing held within 0.5 and 1.03 of the passes.
public function SpeedSmooth()
{
    local float Sigma;
    local int N;
    local int Hi;
    local int I;

    N = PS.Length;
    if (Cur == 0)
    {
        Work.Length = N;
        V.Length = N;
    }
    Sigma = FMax(1.0, float(SmoothHalf()) / 2.0);
    Hi = Cur + ChunkCount(N, CostTap * (2 * GaussReach(Sigma, N) + 1) + 5);
    GaussRange(Passes, Work, Sigma, Cur, Hi);
    for (I = Cur; I < Hi; I++)
    {
        V[I] = FMin(FMax(Work[I], 0.5 * Passes[I]), 1.03 * Passes[I]);
        V[I] = FMax(V[I], 0.0);
    }
    Cur = Hi;
    if (Cur >= N)
    {
        SetStep(ERouteStep.RP_SpeedDone, "");
    }
}

// The profile done: its end speeds (at rest), its timing, the floor of the rounds (0.3 of the first profile). Then
// openleg.py's tests of each profile: a candidate no quicker than the quickest that passes so far is skipped, one over its
// slow limit is out of the race (it counts as OutFails fails and keeps this profile's numbers); else the profile goes on
// the 30 Hz grid.
public function SpeedDone()
{
    local float TJ;
    local float V0;
    local float V1;
    local int N;
    local int I;

    N = PS.Length;
    V0 = 0.0;
    V1 = 0.0;
    V[0] = FMax(FMin(Passes[0], V0), 0.0);
    V[N - 1] = FMax(FMin(Passes[N - 1], V1), 0.0);
    Timing();
    if (!bSpeedExtra)
    {
        Floor.Length = V.Length;
        CopyScaled(V, Floor, 0.3);
    }
    TJ = Tm[N - 1];
    if (bHaveBest && BestFails == 0 && TJ >= BestTime)
    {
        AddLine(CandText $ ": out (skipped): " $ Tenth(TJ) $ " s at profile " $ SpeedRound $ ", no quicker than "
            $ Tenth(BestTime) $ " s");
        NextCandidate();
        return;
    }
    if (TJ > SlowLimit)
    {
        TurnNumbers();
        CandFails = OutFails;
        CandFailText = "slow " $ Tenth(TJ) $ " s at profile " $ SpeedRound $ " (limit " $ Tenth(SlowLimit) $ " s)";
        AddLine(CandText $ ": out (" $ CandFailText $ "): " $ Tenth(PathLen) $ " units, " $ CandInfl
            $ " inflections, tightest turn " $ (CandMinRadius < 0.0 ? "none" : (Tenth(CandMinRadius) $ " u at "
            $ Tenth(CandMinRadiusT) $ " s")) $ ", top " $ Hundredth(CandTop) $ " u/s");
        KeepBest(TJ);
        NextCandidate();
        return;
    }
    // openleg.py _evaluate's geometry_out: the tight-turn rule on the first profile (a tight point outside the orbit
    // seconds there stays outside them when later rounds slow the ship)
    if (bGeoOut && SpeedRound == 0)
    {
        TurnNumbers();
        if (CandMinRadius >= 0.0 && CandMinRadius < MinTurnRadius)
        {
            CandFails = 0;
            CandFailText = "";
            AddFail("tight turn " $ Tenth(CandMinRadius) $ " u at " $ Tenth(CandMinRadiusT) $ " s (profile 0)");
            GeoOut();
            return;
        }
    }
    // the grid's set-up (curves.py sample_time): the path's heading unwrapped, the ticks, the cursors
    Hu.Length = N;
    Hu[0] = PH[0];
    for (I = 1; I < N; I++)
    {
        Hu[I] = Hu[I - 1] + WrapPi(PH[I] - PH[I - 1]);
    }
    GridN = FCeil(TJ * 30.0);
    GS.Length = GridN;
    GHd.Length = GridN;
    GV.Length = GridN;
    GridJ = 0;
    GridK = 0;
    CandYawPeak = 0.0;
    CandAbsTurn = 0.0;
    GridAccPeak = 0.0;
    SetStep(ERouteStep.RP_Grid, "");
}

// curves.py timing: the time at each sample, from the mean speed of each step.
public function Timing()
{
    local int I;

    Tm.Length = V.Length;
    Tm[0] = 0.0;
    for (I = 1; I < V.Length; I++)
    {
        Tm[I] = Tm[I - 1] + Ds / FMax(0.5 * (V[I] + V[I - 1]), 0.001);
    }
}

// ---- the profile on the 30 Hz grid (curves.py sample_time, motion_numbers, plan_speed's rounds) ----------------------

// The path on the grid, in chunks of ticks: GS the arc length, GHd the heading (unwrapped again on the grid, as
// curves.py does, radians), GV the speed.
public function GridSample()
{
    local float Tq;
    local float F;
    local float Sq;
    local float Raw;
    local int N;
    local int Hi;
    local int I;

    N = PS.Length;
    Hi = Cur + ChunkCount(GridN, CostGridSample);
    for (I = Cur; I < Hi; I++)
    {
        Tq = float(I) / 30.0;
        while (GridJ < N - 2 && Tm[GridJ + 1] < Tq)
        {
            GridJ++;
        }
        F = FClamp((Tq - Tm[GridJ]) / FMax(Tm[GridJ + 1] - Tm[GridJ], 0.000000001), 0.0, 1.0);
        Sq = PS[GridJ] + F * (PS[GridJ + 1] - PS[GridJ]);
        GS[I] = Sq;
        while (GridK < N - 2 && PS[GridK + 1] < Sq)
        {
            GridK++;
        }
        F = FClamp((Sq - PS[GridK]) / FMax(PS[GridK + 1] - PS[GridK], 0.000000001), 0.0, 1.0);
        Raw = Hu[GridK] + F * (Hu[GridK + 1] - Hu[GridK]);
        GV[I] = V[GridK] + F * (V[GridK + 1] - V[GridK]);
        if (I == 0)
        {
            GHd[0] = Raw;
        }
        else
        {
            GHd[I] = GHd[I - 1] + WrapPi(Raw - GHd[I - 1]);
        }
    }
    Cur = Hi;
    if (Cur >= GridN)
    {
        Hu.Length = 0;
        SetStep(ERouteStep.RP_GridRate, "");
    }
}

// np.gradient on the uniform 30 Hz grid at I: central differences, one-sided at the ends.
public static function float Grad30At(const out array<float> X, int I)
{
    local int N;

    N = X.Length;
    if (N < 2)
    {
        return 0.0;
    }
    if (I == 0)
    {
        return (X[1] - X[0]) * 30.0;
    }
    if (I == N - 1)
    {
        return (X[N - 1] - X[N - 2]) * 30.0;
    }
    return (X[I + 1] - X[I - 1]) * 15.0;
}

// The yaw rate (GYr, deg/s), in chunks, with motion_numbers' yaw peak (NT > 2) and the turning in all.
public function GridRate()
{
    local int Hi;
    local int I;

    if (Cur == 0)
    {
        GYr.Length = GridN;
    }
    Hi = Cur + ChunkCount(GridN, CostGridStep);
    for (I = Cur; I < Hi; I++)
    {
        GYr[I] = Grad30At(GHd, I) * RadToDeg;
        if (GridN > 2)
        {
            CandYawPeak = FMax(CandYawPeak, Abs(GYr[I]));
        }
        if (I > 0)
        {
            CandAbsTurn += Abs(GHd[I] - GHd[I - 1]) * RadToDeg;
        }
    }
    Cur = Hi;
    if (Cur >= GridN)
    {
        SetStep(ERouteStep.RP_GridSmooth, "");
    }
}

// The yaw rate smoothed (curves.py gs, into Work2), in chunks.
public function GridSmooth()
{
    local int Hi;

    if (Cur == 0)
    {
        Work2.Length = GridN;
    }
    Hi = Cur + ChunkCount(GridN, CostTap * 37);
    GS6Range(GYr, Work2, Cur, Hi);
    Cur = Hi;
    if (Cur >= GridN)
    {
        SetStep(ERouteStep.RP_GridAcc, "");
    }
}

// The smoothed yaw rate's slope (GAcc, deg/s2, its size) and its peak, in chunks.
public function GridAcc()
{
    local int Hi;
    local int I;

    if (Cur == 0)
    {
        GAcc.Length = GridN;
    }
    Hi = Cur + ChunkCount(GridN, CostGridStep);
    for (I = Cur; I < Hi; I++)
    {
        GAcc[I] = Abs(Grad30At(Work2, I));
        GridAccPeak = FMax(GridAccPeak, GAcc[I]);
    }
    Cur = Hi;
    if (Cur >= GridN)
    {
        SetStep(ERouteStep.RP_GridDone, "");
    }
}

// curves.py plan_speed's loop: another round of the yaw-acceleration cap while rounds are left, the grid is long
// enough (40 ticks) and the peak passes the cap; else the checks, on this grid.
public function GridDone()
{
    if (YawAccCapDeg > 0.0 && SpeedRound < YawAccRounds && GridN >= 40 && GridAccPeak > YawAccCapDeg + 0.02)
    {
        SetStep(ERouteStep.RP_YawAcc, "");
        return;
    }
    SetStep(ERouteStep.RP_Checks, "");
}

// A round of curves.py plan_speed's yaw-acceleration cap, in chunks of ticks: where the smoothed yaw rate's slope passes
// the cap, the limit round those samples is lowered by sqrt(cap / acc) x 0.97; then (Cur = GridN) the added limit,
// only where the ship goes at SlowSpeed or more, never under the floor, and the profile made again (RP_SpeedLimit), or
// the checks when the added limit did not change.
public function YawAccRound()
{
    local float Cap;
    local float Fv;
    local float Want;
    local int N;
    local int I;
    local int J;
    local int Idx;
    local int Lo;
    local int Hi;
    local int Top;
    local int Win;
    local int Changed;

    N = PS.Length;
    Cap = YawAccCapDeg;
    if (Cur < GridN)
    {
        if (Cur == 0)
        {
            Factor.Length = N;
            for (I = 0; I < N; I++)
            {
                Factor[I] = 1.0;
            }
            YawIdx = 0;
        }
        Win = int(6.0 / Ds);
        Top = Cur + ChunkCount(GridN, CostGridFactor);
        for (I = Cur; I < Top; I++)
        {
            if (GAcc[I] <= Cap)
            {
                continue;
            }
            // np.searchsorted(PS, GS[I]): GS grows with the tick, so a cursor, stepped back past a float32 tie
            while (YawIdx < N && PS[YawIdx] < GS[I])
            {
                YawIdx++;
            }
            while (YawIdx > 0 && PS[YawIdx - 1] >= GS[I])
            {
                YawIdx--;
            }
            Idx = Clamp(YawIdx, 0, N - 1);
            Fv = Sqrt(Cap / GAcc[I]) * 0.97;
            Lo = Max(0, Idx - Win);
            Hi = Min(N, Idx + Win + 1);
            for (J = Lo; J < Hi; J++)
            {
                Factor[J] = FMin(Factor[J], Fv);
            }
        }
        Cur = Top;
        return;
    }
    if (!bSpeedExtra)
    {
        Extra.Length = N;
        for (I = 0; I < N; I++)
        {
            Extra[I] = 1000000000.0;
        }
    }
    Changed = 0;
    for (I = 0; I < N; I++)
    {
        if (Factor[I] < 1.0 && V[I] >= SlowSpeed)
        {
            Want = FMax(FMax(V[I] * Factor[I], Floor[I]), SlowSpeed);
            if (Want < Extra[I])
            {
                Extra[I] = Want;
                Changed++;
            }
        }
    }
    Factor.Length = 0;
    bSpeedExtra = TRUE;
    if (Changed == 0)
    {
        // the added limit is the one this profile was made with (the ship is under SlowSpeed wherever the slope passes
        // the cap): every round left would make this same profile again, as curves.py does, so they are counted and
        // the checks run on this grid
        SpeedRound = YawAccRounds;
        SetStep(ERouteStep.RP_Checks, "");
        return;
    }
    SpeedRound++;
    SetStep(ERouteStep.RP_SpeedLimit, "");
}

// ---- a candidate's checks (openleg.py open_leg) -------------------------------------------------------------------

public static function int Inflections(const out array<float> K)
{
    local int Last;
    local int S;
    local int Count;
    local int I;

    for (I = 0; I < K.Length; I++)
    {
        S = 0;
        if (Abs(K[I]) >= 0.0002)
        {
            S = K[I] > 0.0 ? 1 : -1;
        }
        if (S == 0)
        {
            continue;
        }
        if (Last != 0 && S != Last)
        {
            Count++;
        }
        Last = S;
    }
    return Count;
}

// The candidate's checks: the final path's clearances and first turn (taken at RP_GeoChecks), curves.py motion_numbers
// (hide_start 0) from the profile's grid, the tight-turn rule, openleg.py's checks in its order, and the best kept.
public function CandidateChecks()
{
    local float Time;
    local int N;

    N = PS.Length;
    Time = Tm[N - 1];
    CandAccPeak = GridN > 40 ? GridAccPeak : 0.0;
    TurnNumbers();
    CandFails = 0;
    CandFailText = "";
    if (CandViolations != "")
    {
        AddFail("keep-out " $ CandViolations);
    }
    if (CandInfl > MaxInflections)
    {
        AddFail(CandInfl $ " inflections");
    }
    if (CandYawPeak > YawCapDeg + YawSlack)
    {
        AddFail("yaw " $ Tenth(CandYawPeak));
    }
    if (YawAccCapDeg > 0.0 && CandAccPeak > YawAccCapDeg + 0.05)
    {
        AddFail("yaw acc " $ Hundredth(CandAccPeak));
    }
    if (CandAbsTurn < MinTurnDeg)
    {
        AddFail("turns " $ int(Round(CandAbsTurn)) $ " < " $ int(MinTurnDeg));
    }
    // openleg.py: a departure from an orbit turns to starboard first (a free spot has no planet to port)
    if (bOrbitStart && CandFirst < 0)
    {
        AddFail("first turn to port");
    }
    // the tight-turn rule (open legs, kinds 1, 2 and 6)
    if (CandMinRadius >= 0.0 && CandMinRadius < MinTurnRadius)
    {
        AddFail("tight turn " $ Tenth(CandMinRadius) $ " u at " $ Tenth(CandMinRadiusT) $ " s");
    }
    AddLine(CandText $ ": " $ Tenth(Time) $ " s, " $ Tenth(PathLen) $ " units, " $ Pts.Length $ " waypoints, " $ Fixes
        $ " fixes, " $ CandInfl $ " inflections, yaw peak " $ Hundredth(CandYawPeak) $ " deg/s, yaw acc peak "
        $ Hundredth(CandAccPeak) $ " deg/s2, turning " $ Tenth(CandAbsTurn) $ " deg, first turn "
        $ (CandFirst > 0 ? "starboard" : (CandFirst < 0 ? "port" : "straight")) $ ", tightest turn "
        $ (CandMinRadius < 0.0 ? "none" : (Tenth(CandMinRadius) $ " u at " $ Tenth(CandMinRadiusT) $ " s")) $ ", top "
        $ Hundredth(CandTop) $ " u/s, speed rounds " $ SpeedRound
        $ (CandFails > 0 ? (", FAILS: " $ CandFailText) : ", passes"));
    KeepBest(Time);
    NextCandidate();
}

// curves.py turn_radius_numbers on the path's own samples (PK, Tm): the tightest turn radius 1 / |kappa| (-1: a
// straight path) and its time, the first NoPivotEdge s out of an orbit and the last ones into an orbit not counted (the
// first of equals); and the top speed of V.
public function TurnNumbers()
{
    local float KMax;
    local float TLast;
    local int KI;
    local int N;
    local int I;

    N = PS.Length;
    CandTop = 0.0;
    for (I = 0; I < V.Length; I++)
    {
        CandTop = FMax(CandTop, V[I]);
    }
    TLast = Tm[N - 1];
    KMax = 0.0;
    KI = -1;
    for (I = 0; I < N; I++)
    {
        if ((bOrbitStart && Tm[I] < NoPivotEdge) || Tm[I] > TLast - NoPivotEdge)
        {
            continue;
        }
        if (Abs(PK[I]) > KMax)
        {
            KMax = Abs(PK[I]);
            KI = I;
        }
    }
    CandMinRadius = -1.0;
    CandMinRadiusT = 0.0;
    if (KI >= 0 && KMax > 0.000000001)
    {
        CandMinRadius = 1.0 / KMax;
        CandMinRadiusT = Tm[KI];
    }
}

// openleg.py's winner, one candidate at a time: the quickest that passes; else one of FailLong s or under before one
// over it, then the fewest fails (a slow candidate counts OutFails), then inflections, then time (first of equals).
public function KeepBest(float Time)
{
    local bool bBetter;

    if (!bHaveBest)
    {
        bBetter = TRUE;
    }
    else if ((CandFails == 0) != (BestFails == 0))
    {
        bBetter = CandFails == 0;
    }
    else if (CandFails == 0)
    {
        bBetter = Time < BestTime;
    }
    else if ((Time > FailLong) != (BestTime > FailLong))
    {
        bBetter = Time <= FailLong;
    }
    else if (CandFails != BestFails)
    {
        bBetter = CandFails < BestFails;
    }
    else if (CandInfl != BestInfl)
    {
        bBetter = CandInfl < BestInfl;
    }
    else
    {
        bBetter = Time < BestTime;
    }
    if (!bBetter)
    {
        return;
    }
    bHaveBest = TRUE;
    BestFails = CandFails;
    BestInfl = CandInfl;
    BestTime = Time;
    BestCand = CandNo;
    BestName = CandLabel;
    BestStart = CandStart;
    BestHeading = CandHeading;
    BestTop = CandTop;
    BestMinRadius = CandMinRadius;
    BestMinRadiusT = CandMinRadiusT;
    BestSlowLimit = SlowLimit;
    BestW = WPoint;
    BestPts = Pts;
    BestKnots = Knots;
    BestSegs = Segs;
    BestPS = PS;
    BestPT = PT;
    BestPX = PX;
    BestPY = PY;
    BestTm = Tm;
    BestV = V;
}

public function AddFail(string Why)
{
    CandFails++;
    CandFailText = CandFailText $ (CandFailText != "" ? "; " : "") $ Why;
}

public static function string Tenth(float X)
{
    return string(float(Round(X * 10.0)) / 10.0);
}

public static function string Hundredth(float X)
{
    return string(float(Round(X * 100.0)) / 100.0);
}

// ---- the winner into legs --------------------------------------------------------------------------------------------

// When adjacent parking circles overlap, a normal approach can send
// the ship all the way around the system to catch a tangent. Try a
// single cubic on the outside of both circles instead. Keep a working
// short plan (including its original arrival side) unchanged.
public function bool CloseArc()
{
    if (!bCloseTransfer || !bOrbitStart || OriginBody < 0 || DestBody < 0 || Bodies[OriginBody].Kind != 0
        || Bodies[DestBody].Kind != 0 || (BestPS[BestPS.Length - 1] <= 4.0 * OrbitEnd
            && (Moon.ParentTurns <= 0 || BestTime + FMax(JerkSeconds, 0.0) <= 34.0)))
    {
        return FALSE;
    }
    if (TryCloseArc(1.0))
    {
        return TRUE;
    }
    // Mercury can block the usual bend. Retain the longer plan when
    // neither side gives the clearance and turn rates the map needs.
    return Moon.ParentTurns > 0 && TryCloseArc(-1.0);
}

public function bool TryCloseArc(float Side)
{
    local Vector From;
    local Vector To;
    local Vector Dir;
    local Vector A;
    local Vector B;
    local Vector C;
    local Vector D;
    local Vector P;
    local Vector H;
    local Vector Prev;
    local Vector D2;
    local LTSeg Seg;
    local int I;
    local int J;
    local float Ro;
    local float Rd;
    local float Bound;
    local float X;
    local float U;
    local float K;
    local float V;
    local float Speed;
    local float YawRate;
    local float LastRate;
    local float Curvature;
    local float Peak;
    local float MinRadius;
    local float PeakTime;
    local float Length;
    local float Seconds;
    local array<Vector> Points;
    local array<float> Params;
    local array<float> Speeds;
    local array<float> Arcs;

    // Include four seconds to level out after the tighter turn.
    Seconds = 34.0;
    From = BodyPos(OriginBody);
    To = BodyPos(DestBody);
    if (Len2(To - From) < 1.0 || Len2(To - From) >= 2.0 * OrbitEnd)
    {
        return FALSE;
    }
    Dir = Unit2(To - From);
    Ro = OrbitDist(OriginBody);
    Rd = OrbitDist(DestBody);
    A = From + Rot2(Dir, Side * (90.0 + DepartTurnDeg)) * Ro;
    B = A + Rot2(Dir, Side * DepartTurnDeg) * (0.5 * Ro);
    D = To + Rot2(Dir, Side * 90.0) * Rd;
    C = D - Rot2(Dir, Side * (ApproachPortDeg - 90.0)) * (0.5 * Rd);
    if (Len2(A - To) < KeepOut(DestBody) || Len2(D - From) < KeepOut(OriginBody))
    {
        return FALSE;
    }
    Seg.A = A;
    Seg.B = 3.0 * (B - A);
    Seg.C = 3.0 * (C - 2.0 * B + A);
    Seg.D = D - A + 3.0 * (B - C);
    Seg.H = 1.0;
    // Max derivative of a cubic Bezier is at most three times the
    // longest control edge. Smoothstep contributes a further 1.5.
    // Include half a sample of travel in every clearance check.
    Bound = (2.25 / 256.0) * FMax(Len2(B - A), FMax(Len2(C - B), Len2(D - C)));
    MinRadius = 1000000.0;
    for (I = 0; I <= 256; I++)
    {
        X = float(I) / 256.0;
        U = X * X * (3.0 - 2.0 * X);
        P = Seg.A + U * (Seg.B + U * (Seg.C + U * Seg.D));
        H = Seg.B + U * (2.0 * Seg.C + 3.0 * U * Seg.D);
        D2 = 2.0 * Seg.C + 6.0 * U * Seg.D;
        V = 6.0 * X * (1.0 - X) / Seconds;
        Speed = V * Len2(H);
        if (Len2(H) < 0.1 || Len2(P - From) < 0.98 * Ro + Bound || Len2(P - To) < 0.98 * Rd + Bound
            || Len2(P) < StarKeep() + Bound || (bRelayKeep && Len2(P - RelayPos) < RelayHoverR + Bound))
        {
            return FALSE;
        }
        for (J = 0; J < Bodies.Length; J++)
        {
            if (J != OriginBody && J != DestBody)
            {
                K = KeepOut(J);
                if (K > 0.0 && Len2(P - BodyPos(J)) < K + Bound)
                {
                    return FALSE;
                }
            }
        }
        Curvature = Cross2(H, D2) / Dot2(H, H);
        YawRate = V * Curvature * RadToDeg;
        if (Abs(YawRate) > YawCapDeg || Abs(YawRate - LastRate) * (256.0 / Seconds) > YawAccCapDeg
            || Speed > VMax * Pace)
        {
            return FALSE;
        }
        LastRate = YawRate;
        if (Abs(Curvature) > 0.00001 && Len2(H) / Abs(Curvature) < MinRadius)
        {
            MinRadius = Len2(H) / Abs(Curvature);
            PeakTime = X * Seconds;
        }
        if (I > 0)
        {
            Length += Len2(P - Prev);
        }
        Prev = P;
        Peak = FMax(Peak, Speed);
        Points.AddItem(P);
        Params.AddItem(U);
        Speeds.AddItem(Speed);
        Arcs.AddItem(Length);
    }
    if (Length >= 2.0 * OrbitEnd)
    {
        return FALSE;
    }
    // Adopt only after the entire curve passed. Both views, preview
    // dots, map camera, markers and the saved leg use the usual tables.
    BestSegs.Length = 1;
    BestSegs[0] = Seg;
    BestStart = A;
    BestHeading = Unit2(B - A);
    BestW = Points[128];
    BestPts.Length = 3;
    BestPts[0] = A;
    BestPts[1] = BestW;
    BestPts[2] = D;
    BestKnots.Length = 3;
    BestKnots[0] = 0.0;
    BestKnots[1] = 0.5;
    BestKnots[2] = 1.0;
    BestPS = Arcs;
    BestPT = Params;
    BestV = Speeds;
    BestPX.Length = 257;
    BestPY.Length = 257;
    BestTm.Length = 257;
    for (I = 0; I <= 256; I++)
    {
        BestPX[I] = Points[I].X;
        BestPY[I] = Points[I].Y;
        BestTm[I] = float(I) * (Seconds / 256.0);
    }
    BestName = Side > 0.0 ? "close orbit transfer" : "opposite orbit transfer";
    BestFails = 0;
    BestMinRadius = MinRadius;
    BestMinRadiusT = PeakTime;
    BestTop = Peak;
    BestTime = Seconds;
    return TRUE;
}

// The winning curve cut at the approach spiral's first point (the interior knot nearest it) into a depart or cruise leg
// and an arrive leg, or kept whole for a spot by the star; each leg's tables.
public function Finish()
{
    local int Split;
    local int KSplit;
    local int I;
    local float Best;
    local float D;
    local float TW;
    local float Tau;
    local bool bDirect;

    // the winner flown as its profile averaged over the last Tau s (EaseAt; 0: the profile as it is)
    bDirect = CloseArc();
    Tau = bDirect ? 0.0 : FMax(JerkSeconds, 0.0);
    // the trip leaves from the winner's start (a fallback or a swing may leave its orbit from another spot)
    StartPos = BestStart;
    StartHeading = BestHeading;
    PlanSegs = BestSegs;
    PlanKnots = BestKnots;
    Legs.Length = 0;
    LegArcs.Length = 0;
    LegParams.Length = 0;
    KSplit = -1;
    if (!bStarDest && BestPts.Length > 2)
    {
        Split = -1;
        for (I = 1; I < BestPts.Length - 1; I++)
        {
            D = Len2(BestPts[I] - BestW);
            if (Split < 0 || D < Best)
            {
                Split = I;
                Best = D;
            }
        }
        TW = BestKnots[Split];
        for (I = 0; I < BestPT.Length; I++)
        {
            if (BestPT[I] >= TW)
            {
                KSplit = I;
                break;
            }
        }
        if (KSplit <= 0 || KSplit >= BestPT.Length - 1)
        {
            KSplit = -1;
        }
    }
    if (KSplit > 0)
    {
        AddLeg(bOrbitStart ? 1 : 2, 0, KSplit, Tau);
        AddLeg(6, KSplit, BestPT.Length - 1, Tau);
    }
    else
    {
        AddLeg(bOrbitStart ? 1 : 2, 0, BestPT.Length - 1, Tau);
    }
    PlanTime = BestTm[BestTm.Length - 1] + Tau;
    PlanLength = BestPS[BestPS.Length - 1];
    if (!bDirect)
    {
        AllowCloseTransfer();
    }
    PrepareMarkerTurns();
    AddLine("plan ready: candidate " $ BestCand $ " (" $ BestName $ ")" $ (BestFails >= OutFails
        ? " (out of the race as slow, as every other candidate was)" : (BestFails > 0 ? (" (fails " $ BestFails
        $ ", the fewest)") : " (passes)")) $ ", " $ Legs.Length $ " legs, " $ Tenth(PlanTime) $ " s, "
        $ Tenth(PlanLength) $ " units; " $ StepsDone $ " steps in " $ TicksUsed $ " ticks, about " $ OpsDone
        $ " float ops (peak " $ PeakTickOps $ " a tick)");
    AddLine("  start " $ PointText(StartPos) $ " heading " $ HeadingText(StartHeading) $ ", " $ BestPts.Length
        $ " waypoints, spiral point " $ PointText(BestW));
    AddLine("  turn radius: tightest " $ (BestMinRadius < 0.0 ? "none" : (Tenth(BestMinRadius) $ " u at "
        $ Tenth(BestMinRadiusT) $ " s")) $ " (at least " $ Tenth(MinTurnRadius) $ "), top " $ Hundredth(BestTop)
        $ " u/s, slow limit " $ Tenth(BestSlowLimit) $ " s");
    AddLine("  speed: " $ (Tau > 0.0 ? ("the profile's " $ Hundredth(BestTm[BestTm.Length - 1]) $ " s flown eased over "
        $ Hundredth(Tau) $ " s (JerkSeconds), at rest at both ends") : "the profile as it is (JerkSeconds 0)"));
    for (I = 0; I < Legs.Length; I++)
    {
        AddLine("  leg " $ I $ ": kind " $ Legs[I].Kind $ ", " $ Tenth(Legs[I].T) $ " s, " $ Tenth(Legs[I].Length)
            $ " units, from " $ PointText(PosAtSample(Legs[I].K0)) $ " to " $ PointText(PosAtSample(Legs[I].K1))
            $ ", subject " $ (Legs[I].Subject >= 0 ? string(Bodies[Legs[I].Subject].World) : "none") $ " role "
            $ Legs[I].SubjectRole);
    }
    FreeWork();
    BestPS.Length = 0;
    BestPT.Length = 0;
    BestPX.Length = 0;
    BestPY.Length = 0;
    BestTm.Length = 0;
    BestV.Length = 0;
    SetPlanner(EPlanner.PN_Ready, "plan ready, " $ Legs.Length $ " legs, " $ Tenth(PlanTime) $ " s");
}

// At adjacent worlds the map's two large parking circles can overlap.
// The ship can be facing the opposite way when leaving a real orbit.
// Allow up to 19 s for a half turn and 11 s for the close pass and
// braking. Rescale both leg clocks before preview, including their join.
public function AllowCloseTransfer()
{
    local int I;
    local float Factor;
    local float Required;

    if (bCloseTransfer && DestBody >= 0 && PlanTime > 0.0 && Bodies[DestBody].Kind == 0
        && (!bOrbitStart || (OriginBody >= 0 && Bodies[OriginBody].Kind == 0)))
    {
        if (bOrbitStart && VSize2D(BodyPos(OriginBody) - BodyPos(DestBody)) < 2.0 * OrbitEnd)
        {
            Required = 30.0;
        }
        else if (bCelestial)
        {
            // Wider crossings and starts from rest need time to turn, accelerate
            // and brake into the moving destination. Leave longer plans
            // unchanged. The selected pace still sets the cruise budget.
            Required = FMax(36.0, 30.0 + PlanLength / (12.0 * FClamp(Pace, 0.75, 1.30)));
            // An approach from another band can come through either
            // side of a close pair as the planets move. Reserve time
            // for a second turn around the companion before braking.
            if (!bOrbitStart || Bodies[OriginBody].Turns != Bodies[DestBody].Turns
                || (Moon.ParentTurns > 0 && (DestCode == 30103 || DestCode == 30110)))
            {
                for (I = 0; I < Bodies.Length; I++)
                {
                    if (I != DestBody && Bodies[I].Kind == 0 && !Bodies[I].bNever
                        && Bodies[I].World % 100 != 0 && VSize2D(BodyPos(I) - BodyPos(DestBody)) < 2.0 * OrbitEnd)
                    {
                        Required = FMax(Required, PlanTime) + 10.0;
                        break;
                    }
                }
            }
            // Let the ship get clear of the moving Earth-Moon pair
            // before joining the chart for a more distant destination.
            if (Moon.ParentTurns > 0 && OriginCode == 30110)
            {
                Required = FMax(Required, PlanTime) + 8.0;
            }
        }
    }
    bCloseTransfer = Required > PlanTime;
    if (bCloseTransfer)
    {
        Factor = Required / PlanTime;
        for (I = 0; I < Legs.Length; I++)
        {
            Legs[I].T0 *= Factor;
            Legs[I].T *= Factor;
        }
        PlanTime = Required;
        AddLine("transfer: " $ Tenth(Required) $ " s including the turn out of orbit");
    }
}

public function Vector PosAtSample(int K)
{
    local Vector P;

    P.X = BestPX[K];
    P.Y = BestPY[K];
    return P;
}

// One leg over the winner's samples K0..K1: its times, arc, framing point, subject, and its two 256-entry tables:
// LegArcs[i] the arc length at its time i / 255 of T, LegParams[j] the spline parameter at its arc length j / 255 of Length.
// Tau > 0: the flown motion's (EaseTimeOf, EaseAt; stage1.py PlannedLeg with a motion), else the samples' times read
// across in straight lines.
public function AddLeg(int Kind, int K0, int K1, float Tau)
{
    local LTLeg L;
    local float Tq;
    local float Sq;
    local float F;
    local float Arc;
    local float Vel;
    local int J0;
    local int J1;
    local float MinX;
    local float MaxX;
    local float MinY;
    local float MaxY;
    local int Base;
    local int I;
    local int J;

    L.Kind = Kind;
    L.FromCode = SysCode;
    L.ToCode = SysCode;
    L.K0 = K0;
    L.K1 = K1;
    if (Tau > 0.0)
    {
        L.T0 = EaseTimeOf(K0, Tau);
        L.T = EaseTimeOf(K1, Tau) - L.T0;
    }
    else
    {
        L.T0 = BestTm[K0];
        L.T = BestTm[K1] - BestTm[K0];
    }
    L.S0 = BestPS[K0];
    L.Length = BestPS[K1] - BestPS[K0];
    L.Subject = -1;
    L.SubjectRole = 0;
    if (Kind == 1 && OriginBody >= 0)
    {
        L.Subject = OriginBody;
        L.SubjectRole = 1;
    }
    else if (DestBody >= 0)
    {
        L.Subject = DestBody;
        L.SubjectRole = 4;
    }
    MinX = BestPX[K0];
    MaxX = MinX;
    MinY = BestPY[K0];
    MaxY = MinY;
    for (I = K0; I <= K1; I++)
    {
        MinX = FMin(MinX, BestPX[I]);
        MaxX = FMax(MaxX, BestPX[I]);
        MinY = FMin(MinY, BestPY[I]);
        MaxY = FMax(MaxY, BestPY[I]);
    }
    L.Centre.X = 0.5 * (MinX + MaxX);
    L.Centre.Y = 0.5 * (MinY + MaxY);
    Base = LegArcs.Length;
    LegArcs.Length = Base + 256;
    LegParams.Length = Base + 256;
    J = K0;
    J0 = K0;
    J1 = K0;
    for (I = 0; I < 256; I++)
    {
        Tq = L.T0 + L.T * float(I) / 255.0;
        if (Tau > 0.0)
        {
            EaseAt(Tq, Tau, J0, J1, Arc, Vel);
            LegArcs[Base + I] = Arc;
        }
        else
        {
            while (J < K1 - 1 && BestTm[J + 1] < Tq)
            {
                J++;
            }
            F = FClamp((Tq - BestTm[J]) / FMax(BestTm[J + 1] - BestTm[J], 0.000000001), 0.0, 1.0);
            LegArcs[Base + I] = BestPS[J] + F * (BestPS[J + 1] - BestPS[J]);
        }
    }
    J = K0;
    for (I = 0; I < 256; I++)
    {
        Sq = L.S0 + L.Length * float(I) / 255.0;
        while (J < K1 - 1 && BestPS[J + 1] < Sq)
        {
            J++;
        }
        F = FClamp((Sq - BestPS[J]) / FMax(BestPS[J + 1] - BestPS[J], 0.000000001), 0.0, 1.0);
        LegParams[Base + I] = BestPT[J] + F * (BestPT[J + 1] - BestPT[J]);
    }
    LegArcs[Base] = L.S0;
    LegArcs[Base + 255] = L.S0 + L.Length;
    LegParams[Base] = BestPT[K0];
    LegParams[Base + 255] = BestPT[K1];
    Legs[Legs.Length] = L;
}

// ---- the flown motion (the jerk limit; curves.py Motion) -----------------------------------------------------------

// RP_Finish's cost (cost.py finish_steps, winner_finish_steps): the winner's samples and its legs' 512 table entries;
// flown eased, each arc entry (and the split's three Newton steps) sums about EaseSegs segment pieces.
public function int FinishCost()
{
    local int N;

    N = BestPS.Length;
    if (JerkSeconds <= 0.0 || N < 2)
    {
        return 40 * N + 512 * 40;
    }
    return 40 * N + 515 * (40 + CostEaseSeg * EaseSegs());
}

// cost.py ease_segs: the segment pieces a window of the flown motion sums on average (the window's share of the
// winner's samples, plus its two ends).
public function int EaseSegs()
{
    local int N;

    N = BestPS.Length;
    if (JerkSeconds <= 0.0 || N < 2)
    {
        return 0;
    }
    return 2 + int((BestPS[N - 1] - BestPS[0]) * JerkSeconds / (FMax(BestPS[1] - BestPS[0], 0.001)
        * FMax(BestTm[N - 1] + JerkSeconds, 0.001)));
}

// The winner's profile acceleration between samples J and J + 1 (curves.py Motion.a): constant over the step, (V[J + 1]
// - V[J]) / its time, the same as Motion's 2 (dS - V[J] h) / h^2 with Timing's h, better in 32-bit floats.
public function float SegAcc(int J)
{
    return (BestV[J + 1] - BestV[J]) / FMax(BestTm[J + 1] - BestTm[J], 0.000001);
}

// curves.py Motion.pos: the winner's profile flown as its own motion, its arc at time U (at rest at the start before 0
// and at the end after the profile's time). J: the cursor of U's step, moved there from where it was, either way.
public function float ProfileArc(float U, out int J)
{
    local float X;
    local int N;

    N = BestPS.Length;
    J = Clamp(J, 0, N - 2);
    if (U <= 0.0)
    {
        J = 0;
        return BestPS[0];
    }
    if (U >= BestTm[N - 1])
    {
        J = N - 2;
        return BestPS[N - 1];
    }
    while (J > 0 && BestTm[J] > U)
    {
        J--;
    }
    while (J < N - 2 && BestTm[J + 1] <= U)
    {
        J++;
    }
    X = U - BestTm[J];
    return BestPS[J] + BestV[J] * X + 0.5 * SegAcc(J) * X * X;
}

// curves.py Motion.at: the flown arc Arc and speed Vel at time T (held to 0 .. the profile's time + Tau): the mean of
// ProfileArc over [T - Tau, T] and its change over that window / Tau. The mean is summed step by step from the arc at
// T - Tau (B) up, so the sum stays small in 32-bit floats; past the end the profile is at rest. J0, J1: the step
// cursors of T - Tau and T (ProfileArc's).
public function EaseAt(float T, float Tau, out int J0, out int J1, out float Arc, out float Vel)
{
    local float R;
    local float Lo;
    local float B;
    local float Top;
    local float Sum;
    local float X0;
    local float X1;
    local int N;
    local int K;
    local int KEnd;

    N = BestPS.Length;
    R = BestTm[N - 1];
    T = FClamp(T, 0.0, R + Tau);
    Lo = T - Tau;
    B = ProfileArc(Lo, J0);
    Top = ProfileArc(T, J1);
    Vel = (Top - B) / Tau;
    Sum = 0.0;
    if (Lo < R)
    {
        K = Lo <= 0.0 ? 0 : J0;
        KEnd = T >= R ? N - 2 : J1;
        while (K <= KEnd)
        {
            X0 = FMax(Lo, BestTm[K]) - BestTm[K];
            X1 = FMin(T, BestTm[K + 1]) - BestTm[K];
            if (X1 > X0)
            {
                Sum += (BestPS[K] - B) * (X1 - X0) + 0.5 * BestV[K] * (X1 * X1 - X0 * X0)
                    + SegAcc(K) * (X1 * X1 * X1 - X0 * X0 * X0) / 6.0;
            }
            K++;
        }
    }
    if (T > R)
    {
        Sum += (BestPS[N - 1] - B) * (T - FMax(Lo, R));
    }
    Arc = B + Sum / Tau;
}

// curves.py Motion.time_of: the flown motion's time at the winner's sample K (0 and the profile's time + Tau at the two
// ends), three Newton steps from the sample's profile time + Tau / 2.
public function float EaseTimeOf(int K, float Tau)
{
    local float T;
    local float End;
    local float Arc;
    local float Vel;
    local int J0;
    local int J1;
    local int I;

    End = BestTm[BestTm.Length - 1] + Tau;
    if (K <= 0)
    {
        return 0.0;
    }
    if (K >= BestPS.Length - 1)
    {
        return End;
    }
    T = BestTm[K] + 0.5 * Tau;
    J0 = K;
    J1 = K;
    for (I = 0; I < 3; I++)
    {
        EaseAt(T, Tau, J0, J1, Arc, Vel);
        if (Vel > 0.000001)
        {
            T = FClamp(T - (Arc - BestPS[K]) / Vel, 0.0, End);
        }
    }
    return T;
}

// ---- the pose of a plan -------------------------------------------------------------------------------------------

// The pose at time T into leg Leg (held to the leg): position, heading (a unit vector) and path speed (arc a second).
// Two table reads, a Horner evaluation and an Atan2 for the caller's yaw.
public function bool PoseAt(int Leg, float T, out Vector P, out Vector Heading, out float Speed)
{
    local Vector D1;
    local Vector D2;
    local float X;
    local float F;
    local float S;
    local float U;
    local int Base;
    local int I;

    if (Leg < 0 || Leg >= Legs.Length || PlanSegs.Length == 0)
    {
        return FALSE;
    }
    Base = Leg * 256;
    if (Legs[Leg].T <= 0.0)
    {
        X = 0.0;
    }
    else
    {
        X = FClamp(T / Legs[Leg].T, 0.0, 1.0) * 255.0;
    }
    I = Min(int(X), 254);
    F = X - float(I);
    S = LegArcs[Base + I] + F * (LegArcs[Base + I + 1] - LegArcs[Base + I]);
    Speed = Legs[Leg].T > 0.0 ? (LegArcs[Base + I + 1] - LegArcs[Base + I]) * 255.0 / Legs[Leg].T : 0.0;
    if (Legs[Leg].Length <= 0.0)
    {
        X = 0.0;
    }
    else
    {
        X = FClamp((S - Legs[Leg].S0) / Legs[Leg].Length, 0.0, 1.0) * 255.0;
    }
    I = Min(int(X), 254);
    F = X - float(I);
    U = LegParams[Base + I] + F * (LegParams[Base + I + 1] - LegParams[Base + I]);
    EvalAt(PlanSegs, U, P, D1, D2);
    P.Z = 0.0;
    Heading = Unit2(D1);
    return TRUE;
}

// The map limits its turn over each interval, then interpolates the bow
// by distance. At a slow corner that can swing the sky almost in place,
// or spend the entire turn in the faster half of the interval. Work in
// seconds instead. First find the rates reachable from a straight entry,
// respecting the chosen turn radius even at a crawl. Then work backwards
// from the required final heading and rate, allowing room to brake.
public function bool SteerMarker(int First, int Last, float EndRate, float Radius, float TurnAccel,
    optional float MinForward)
{
    local int I;
    local float Dt;
    local float Limit;
    local float Change;
    local float Want;
    local float Ahead;
    local bool bSideways;

    KnotsForView[First].Rate = 0.0;
    for (I = First + 1; I < Last; I++)
    {
        Dt = KnotsForView[I].T - KnotsForView[I - 1].T;
        Limit = FMin(YawCapDeg * DegToRad, VSize(KnotsForView[I].V) / FMax(0.01, Radius));
        KnotsForView[I].Rate = FMin(Limit, KnotsForView[I - 1].Rate + TurnAccel * DegToRad * Dt);
    }
    KnotsForView[Last].Rate = EndRate;
    for (I = Last - 1; I >= First; I--)
    {
        Dt = FMax(0.00001, KnotsForView[I + 1].T - KnotsForView[I].T);
        Ahead = KnotsForView[I + 1].Rate;
        Limit = KnotsForView[I].Rate;
        Change = TurnAccel * DegToRad * Dt;
        Want = WrapPi(KnotsForView[I + 1].Yaw - KnotsForView[I].Yaw) / Dt;
        KnotsForView[I].Rate = FClamp(FClamp(Want, Ahead - Change, Ahead + Change), -Limit, Limit);
        KnotsForView[I].Yaw = KnotsForView[I + 1].Yaw - 0.5 * (KnotsForView[I].Rate + Ahead) * Dt;
        if (MinForward > 0.0 && !bSideways
            && Dot2(KnotsForView[I].V, DirOf(KnotsForView[I].Yaw)) < MinForward * VSize(KnotsForView[I].V))
        {
            bSideways = TRUE;
        }
    }
    return !bSideways;
}

public function Vector MarkerNose(MarkerKnot A, MarkerKnot B, float U)
{
    return DirOf(A.Yaw + (B.T - A.T) * U * (A.Rate + 0.5 * U * (B.Rate - A.Rate)));
}

// Only when no local candidate met the minimum radius. Let the pilot
// lead the tight corner while the ship follows the original spline.
// The extra samples are bounded even for a slow or very long route.
public function PrepareMarkerTurns()
{
    local MarkerKnot K;
    local Vector H;
    local float S;
    local int N;
    local int I;
    local int L;

    KnotsForView.Length = 0;
    if (BestMinRadius < 0.0 || BestMinRadius >= MinTurnRadius || PlanTime <= 0.0)
    {
        return;
    }
    N = Clamp(FCeil(2.0 * PlanTime), 16, 192);
    for (I = 0; I <= N; I++)
    {
        K.T = PlanTime * float(I) / float(N);
        while (L + 1 < Legs.Length && K.T >= Legs[L + 1].T0)
        {
            L++;
        }
        PoseAt(L, K.T - Legs[L].T0, K.P, H, S);
        K.Yaw = Ang(H);
        K.V = H * (I == 0 || I == N ? 0.0 : S);
        KnotsForView.AddItem(K);
    }
    SteerMarker(0, N, 0.0, MinTurnRadius, MarkerTurnAccel);
}

// The cockpit sees the change of speed between frames. The map's straight table reads
// give one speed per cell, even at a stop. Give each knot one slope, shared by both
// cells, including the split between cruise and arrival. A harmonic mean stays within
// twice the slower slope, so the cubic cannot send the ship backwards at a flat spot.
public function float MarkerSlope(const out array<float> Table, int Leg, int I, bool bTime)
{
    local int B;
    local int L;
    local int R;
    local int K;
    local float Left;
    local float Right;

    B = Leg * 256 + I;
    L = I == 0 ? Leg - 1 : Leg;
    R = I == 255 ? Leg + 1 : Leg;
    if (L >= 0)
    {
        // The last sample of one leg is repeated as the next leg's first.
        K = L == Leg ? B : B - 1;
        Left = (Table[K] - Table[K - 1]) * 255.0
            / FMax(0.00001, bTime ? Legs[L].T : Legs[L].Length);
    }
    if (R < Legs.Length)
    {
        K = R == Leg ? B : B + 1;
        Right = (Table[K + 1] - Table[K]) * 255.0
            / FMax(0.00001, bTime ? Legs[R].T : Legs[R].Length);
    }
    if (L < 0 || R >= Legs.Length)
    {
        return bTime ? 0.0 : FMax(Left, Right);
    }
    return Left > 0.0 && Right > 0.0 ? 2.0 * Left * Right / (Left + Right) : 0.0;
}

// Cubic Hermite interpolation and its derivative in the table's input units.
// On exit from a tunnel the local planner starts from rest. Carry some speed
// through that point and meet the original curve and speed about 1.5 seconds later.
public function float MarkerTable(const out array<float> Table, int Leg, float X, bool bTime,
    bool bEntering, out float Slope)
{
    local int I;
    local int J;
    local int B;
    local int JoinKnot;
    local float Step;
    local float Dt;
    local float U;
    local float D;
    local float A;
    local float C;
    local float Ramp;

    Step = (bTime ? Legs[Leg].T : Legs[Leg].Length) / 255.0;
    X = FClamp(X / FMax(0.00001, Step), 0.0, 255.0);
    I = Min(int(X), 254);
    J = I + 1;
    if (bEntering && bTime && Leg == 0)
    {
        JoinKnot = Clamp(Round(1.5 / FMax(0.00001, Step)), 1, 85);
        if (I < JoinKnot)
        {
            I = 0;
            J = JoinKnot;
        }
    }
    B = Leg * 256;
    Dt = FMax(0.00001, Step * float(J - I));
    U = (X - float(I)) / float(J - I);
    D = (Table[B + J] - Table[B + I]) / Dt;
    A = MarkerSlope(Table, Leg, I, bTime);
    C = MarkerSlope(Table, Leg, J, bTime);
    if (bEntering && bTime && Leg == 0 && I == 0)
    {
        A = 0.5 * D;
        if (C > 2.0 * D && D > 0.0)
        {
            // A steep acceleration at the join can force a single cubic
            // to brake or reverse. Coast at half the mean speed first.
            // The final ramp covers the other half of the distance.
            Ramp = FMax(0.0, 1.0 - (1.0 - U) * (C - A) / (3.0 * A));
            Slope = A + (C - A) * Ramp * Ramp;
            return Table[B] + Dt * A * (U + Ramp * Ramp * Ramp);
        }
    }
    Slope = A + U * (2.0 * (3.0 * D - 2.0 * A - C) + 3.0 * U * (A + C - 2.0 * D));
    return Table[B + I] + Dt * U * (A + U * (3.0 * D - 2.0 * A - C + U * (A + C - 2.0 * D)));
}

// Only the two live markers use this sample. The ship, preview, clock and save
// continue to use PoseAt. Both reads follow the same spline, in the same time.
public function bool MarkerAt(int Leg, float T, out Vector P, out Vector Heading, out float Speed,
    optional bool bEntering)
{
    local int I;
    local float X;
    local Vector D1;
    local Vector D2;
    local float S;
    local float U;
    local float Ds;
    local float Du;

    if (Leg < 0 || Leg >= Legs.Length || PlanSegs.Length == 0)
    {
        return FALSE;
    }
    S = MarkerTable(LegArcs, Leg, T, TRUE, bEntering, Ds);
    U = MarkerTable(LegParams, Leg, S - Legs[Leg].S0, FALSE, FALSE, Du);
    EvalAt(PlanSegs, U, P, D1, D2);
    P.Z = 0.0;
    Heading = Unit2(D1);
    Speed = FMax(0.0, Ds * Du * Len2(D1));
    if (KnotsForView.Length > 1)
    {
        X = (Legs[Leg].T0 + FClamp(T, 0.0, Legs[Leg].T)) / PlanTime * float(KnotsForView.Length - 1);
        I = Clamp(int(X), 0, KnotsForView.Length - 2);
        Heading = MarkerNose(KnotsForView[I], KnotsForView[I + 1], FClamp(X - float(I), 0.0, 1.0));
    }
    return TRUE;
}

// The point at arc length S along the whole plan (0 to PlanLength), for plan mode's route preview: the leg
// that holds S, its arc table, and the spline. FALSE with no plan.
// Invert the monotone time-to-distance table for a preview dot.
// The same drift as the confirmed flight then carries that dot to
// the point the ship will reach, including any previous jumps.
public function float DotTime(int L, float S)
{
    local int Base;
    local int A;
    local int B;
    local int M;
    local float F;

    Base = L * 256;
    A = Base;
    B = Base + 255;
    while (A + 1 < B)
    {
        M = (A + B) / 2;
        if (LegArcs[M] > S)
        {
            B = M;
        }
        else
        {
            A = M;
        }
    }
    F = FClamp((S - LegArcs[A]) / FMax(0.000001, LegArcs[B] - LegArcs[A]), 0.0, 1.0);
    return PreviewDelay + Legs[L].T0 + Legs[L].T * ((float(A - Base) + F) / 255.0);
}

public function bool ArcPoint(float S, out Vector P)
{
    local Vector D1;
    local Vector D2;
    local float X;
    local float F;
    local float U;
    local int L;
    local int Base;
    local int I;

    if (Legs.Length == 0 || PlanSegs.Length == 0)
    {
        return FALSE;
    }
    L = 0;
    while (L < Legs.Length - 1 && S > Legs[L].S0 + Legs[L].Length)
    {
        L++;
    }
    Base = L * 256;
    X = 0.0;
    if (Legs[L].Length > 0.0)
    {
        X = FClamp((S - Legs[L].S0) / Legs[L].Length, 0.0, 1.0) * 255.0;
    }
    I = Min(int(X), 254);
    F = X - float(I);
    U = LegParams[Base + I] + F * (LegParams[Base + I + 1] - LegParams[Base + I]);
    EvalAt(PlanSegs, U, P, D1, D2);
    if (bCelestial)
    {
        PreviewTime = DotTime(L, S);
        P = Class'NormandyFlightPlanV2'.static.RotateFlat(P, Class'NormandyFlightPlanV2'.static.CourseTurn(
            PreviewTime, PreviewDelay, PreviewDelay + PlanTime, OriginBody >= 0 ? Bodies[OriginBody].Turns : 0,
            DestBody >= 0 ? Bodies[DestBody].Turns : 0));
        if (Moon.ParentTurns > 0 && (OriginCode == 30110 || DestCode == 30110))
        {
            P += PreviewShift(DestCode == 30110 ? 1 : -1, PreviewTime, PlanTime);
        }
    }
    P.Z = 0.0;
    return TRUE;
}

// Whether P (map frame) is inside the star's disc or a shown body's, grown by Gap: the route preview draws no dot there.
public function bool InsideBody(Vector P, float Gap)
{
    local int I;
    local Vector At;
    local Vector Speed;

    if (Len2(P) <= StarR + Gap)
    {
        return TRUE;
    }
    for (I = 0; I < Bodies.Length; I++)
    {
        if (Bodies[I].Kind == 3 || Bodies[I].bNever)
        {
            continue;
        }
        At = Class'NormandyFlightPlanV2'.static.RotateFlat(BodyPos(I), PreviewTime * float(Bodies[I].Turns) / 240.0);
        if (Moon.ParentTurns > 0 && Bodies[I].World == 30110)
        {
            At += Class'NormandyFlightPlanV3'.static.LunarDelta(Moon, Epoch, PreviewTime, Speed);
        }
        if (Len2(P - At) <= Bodies[I].R + Gap)
        {
            return TRUE;
        }
    }
    return FALSE;
}

// The trip's total time and length (the plan's), and a leg's start in trip time.
public function float LegStart(int Leg)
{
    if (Leg < 0 || Leg >= Legs.Length)
    {
        return 0.0;
    }
    return Legs[Leg].T0;
}

defaultproperties
{
    YawCapDeg = 12.0
    // Stay close to the cockpit's 3 degrees/s² response so it can line up
    // for the launch without a sudden catch-up just before capture.
    MarkerTurnAccel = 3.1
    YawAccCapDeg = 2.0
    BodyCapDeg = 12.0
    MinAlphaDeg = 1.5
    VMax = 45.0
    AMax = 8.0
    SmoothUnits = 8.0
    FlattenPercentile = 50.0
    PathStep = 0.5
    OrbitEnd = 9.0
    PassMin = 15.0
    PassMax = 45.0
    KeepIn = 1.4
    PassAlphaDeg = 3.0
    DepartTurnDeg = 30.0
    RunOut = 15.0
    RunOutBendDeg = 5.0
    NoPivotEdge = 5.0
    MinTurnRadius = 15.0
    SlowAverage = 0.8
    SlowGrace = 20.0
    OutFails = 99
    SpiralShrink = 0.5
    WideSamples = 32
    ApproachPortDeg = 35.0
    ApproachArcDeg = 60.0
    YawSlack = 0.5
    MaxInflections = 1
    MaxCandidates = 6
    MinTurnDeg = 40.0
    SlowSpeed = 2.0
    YawAccRounds = 4
    StarDestShare = 1.6
    StartTurn = 20.0
    StartRoom = 0.7
    StartStar = 0.85
    StartGap = 0.5
    PlanetR = 0.746697634
    ObjectR = 10.782368
    StarR0 = 6.0
    MapScale = 320.0
    MapBias = 165.0
    PlanetTablePath = "BIOG_2DA_GalaxyMap_X.GalaxyMap_Planet"
    SystemTablePath = "BIOG_2DA_GalaxyMap_X.GalaxyMap_System"
    ClusterTablePath = "BIOG_2DA_GalaxyMap_X.GalaxyMap_Cluster"
    JerkSeconds = 0.5
    StepBudget = 150000
    ChunkOps = 40000
    CostPathFine = 45
    CostPathSample = 60
    CostObstacle = 12
    CostWaySample = 40
    CostLimit = 20
    CostSpeedBody = 12
    CostTap = 3
    CostSort = 40
    CostGridSample = 80
    CostGridStep = 15
    CostGridFactor = 60
    CostEaseSeg = 12
    MaxSteps = 64
    bGeometryOut = TRUE
    TurnMarginDeg = 2.0
    FallbackDep = (10.0, 30.0, 70.0, 30.0, 70.0, 10.0, 30.0, 30.0, 70.0, 70.0, 10.0, 10.0, 70.0, 30.0, 110.0, 110.0, 70.0, 30.0)
    FallbackRoLen = (0.0, 25.0, 25.0, 0.0, 15.0, 0.0, 15.0, 40.0, 0.0, 40.0, 15.0, 0.0, 25.0, 25.0, 0.0, 40.0, 40.0, 25.0)
    FallbackRoBend = (0.0, 10.0, 10.0, 0.0, 5.0, 0.0, 5.0, 15.0, 0.0, 15.0, 5.0, 0.0, 10.0, 10.0, 0.0, 15.0, 15.0, 10.0)
    FallbackViaDist = (0.0, 0.0, 0.0, 0.0, 50.0, 0.0, 20.0, 35.0, 0.0, 0.0, 0.0, 0.0, 50.0, 50.0, 0.0, 0.0, 0.0, 0.0)
    FallbackViaAng = (0.0, 0.0, 0.0, 0.0, 270.0, 0.0, 45.0, 90.0, 0.0, 0.0, 0.0, 0.0, 270.0, 90.0, 0.0, 0.0, 0.0, 0.0)
    FallbackArc = (100.0, 100.0, 60.0, 90.0, 60.0, 90.0, 100.0, 60.0, 60.0, 60.0, 90.0, 60.0, 60.0, 60.0, 60.0, 100.0, 100.0, 60.0)
    FallbackShrink = (0.5, 0.5, 0.5, 100.0, 0.5, 100.0, 0.5, 1.0, 1.0, 1.0, 100.0, 1.0, 0.5, 1.0, 1.0, 0.5, 0.5, 1.0)
    FallbackFull = 6
    SwingRadii = (20.0, 28.0)
    SwingDepartures = (10.0, 30.0, 50.0, 70.0, 90.0, 110.0)
    SwingTries = 3
    SwingList = 16
    SwingLead = 12.0
    SwingBows = (0.0, 0.06)
    SwingArcStep = 45.0
    SwingGap = 4.0
    SwingClearStep = 2.0
    ScreenSamples = 8
    ScreenEdge = 6.0
    CompleteCount = 2
    FailLong = 120.0
    SecondShare = 0.6
    KeepShare = 1.0
    DepartSteps = (0, 20, -20, 40, -40, 60, -60, 80, -80, 100, -100, 120, -120, 140, -140, 160, -160, 180)
    CostSpiralStart = 60
    CostCsc = 90
    CostClearPoint = 4
    CostScreenSample = 40
    TurnFirstDeg = 90.0
    TurnSides = (1, -1)
    TurnRadii = (20.0, 30.0)
    TurnScanFrom = 20.0
    TurnScanTo = 340.0
    TurnScanStep = 5.0
    TurnBisect = 12
    TurnWideMin = 20.0
    TurnWideShare = 2.5
    TurnTries = 4
    TurnArcStep = 30.0
    TurnSeg = 40.0
    CostTurnEval = 40
    TurnRelayShare = 0.55
    TurnRelayRetry = 0.5
    TurnKeepIn = 1.6
}
