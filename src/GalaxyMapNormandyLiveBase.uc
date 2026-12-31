Class GalaxyMapNormandyLiveBase extends Object
    abstract;

// Live travel: what the startup director knows of the live code. The live
// classes (the route, chart, camera, arrival, tabs and views) are compiled into GalaxyMapNormandy_Live.pcc, a package
// that nothing loads by itself. The director loads GalaxyMapNormandyLive from it by name at its first tick, and only when
// Better Normandy Cockpit is installed (GalaxyMapNormandySettings.CockpitThere): without it there is no live object and
// no tab. It calls the object only through this class: neither side compiles against the other's code (the live package
// carries a copy of this class, which the game resolves to this one, already in memory).
// The director gives the facts of the map before each TickLive (the Map* and Ship* fields below), and reads back what it
// asks for (OwnsMap, MapPose, ParkedSpot). Every function here is empty or answers "no": the subclass does the work.

// The director (an Actor of the Normandy's level): the live code spawns its markers and reads WorldInfo through it.
var transient Actor Director;
// The map as the director saw it this tick. MapCam is the open map's camera (None with the map closed). bMapPanel: a
// galaxy map panel is live (the map is open or under a Kismet pause). bMapActive: the galaxy game mode is active (FALSE
// under a Kismet pause). bMapSettled: active, not paused, no zoom running, no message box. MapLevel: 1 galaxy, 2
// cluster, 3 system, 4 planet (0 closed). MapWorld: the camera's m_nActiveWorld. MapReach: how far the cursor may go
// from the star (1.2 times the map's widest orbit).
var transient BioCameraBehaviorGalaxy MapCam;
var transient bool bMapPanel;
var transient bool bMapActive;
var transient bool bMapSettled;
var transient int MapLevel;
var transient int MapWorld;
var transient float MapReach;
// Where the director's ship is, as a start for a free departure: bShipSpot when known; the offset from the star in
// system-view map units, the nose's yaw (map yaw units) and int 13 when it was noted (the live ship at system view of
// the Normandy's system, else the director's kept spot).
var transient bool bShipSpot;
var transient Vector ShipSpotOffset;
var transient int ShipSpotYaw;
var transient int ShipSpotWorld;
// A relay trip of the director's own (ERelayTrip) runs: no live trip may start.
var transient bool bRelayBusy;
// At system view of the Normandy's relay system, the relay's point (bRelaySpot; the offset from the star in
// system-view map units, int 13's system in RelaySpotWorld) and its hover radius at the relay size setting, which the
// planner's turns keep a share of (Route.SetRelayKeep).
var transient bool bRelaySpot;
var transient Vector RelaySpotOffset;
var transient int RelaySpotWorld;
var transient float RelayHover;
var transient float RelaySize;
var transient float RelayVolume;
// Local travel under power with the listener on the command deck. Zero hands
// sound back to the map, the relay recording or the normal ship ambience.
var transient float CabinSpeed;
// The director's placement data, including the player's chosen relay size. Used with the map closed too.
var transient array<int> HostNumbers;
var transient array<int> Bearings;
var transient array<float> Shares;
var transient float DefaultShare;
var transient int TurnLimit;
var transient float RelayClearance;
var transient bool bChartRelays;
var transient bool PlanElsewhere;
var transient int PlanOriginLevel;
var transient Vector PlanOriginPoint;
var transient int PlanOriginYaw;
var transient bool bArrivalBusy;
var transient float MapField;
// Only populated on a frame where the director drew the ship on a link.
var transient Vector TransitAt;
var transient float TransitScale;
var transient bool bPreviewRelay;
var transient Vector PreviewOffset;
var transient bool bPreviewStar;
// The relay of system TripRelaySystem (0: none) stands TripRelayAt from the star, where a live trip flies by it: the map
// draws it there during the trip and until the next opening after it.
var transient int TripRelaySystem;
var transient Vector TripRelayAt;
// The system whose planets stand at their places of the day (0: none). The map measures its relay again when it changes.
var transient int MovedSystem;
// Plan mode's facts, set once a tick with the others, before TickLive (what the director's map code
// changes later in the tick shows from the next one). MapPanel: the map's panel
// while the galaxy mode is active and the panel is live (None under a Kismet pause and with the map closed); MapHandler
// its galaxy handler. bSinkProven: the director's sink passed its self-test in that panel (plan mode's inputs need it).
// bPadInput: the panel is in gamepad mode (the mouse buttons hide, the pad bar shows). PlanBlock: why plan mode cannot
// open now, "" when it can (the ship's own system or cluster, settled, no relay trip, no edge being built or
// crossed, no kept spot being put back, the ship shown, no trip on the map).
// SideHover: which of the live code's own buttons the arrow is on, as DrawPointer finds it each frame (-1 none, 0 the
// bottom row's left one, 1 its right one, 2 the Instant Travel tab, 3 the Live Travel tab).
var transient BioSFPanel MapPanel;
var transient BioSFHandler_GalaxyMap MapHandler;
var transient bool bSinkProven;
var transient bool bPadInput;
var transient string PlanBlock;
var transient int SideHover;
// The mouse controls can show on this panel.
var transient bool bPointerLive;
// An open or arrival save of the director's is still to be made. It waits for a map that nothing holds, so the plan
// opens after it.
var transient bool bSaveDue;
// The Live Travel tab is lit and its plan opens as soon as the map can take it. Until then the plan's gate is up and a
// press on the map does nothing: it must not travel at once.
var transient bool bPlanDue;
// The place under whose name the plan's own line stands (a planet's code, cc ss 00, cc 00 00; 0 none): the mission lines
// leave it their first row. Before each draw the director answers where a stack of the relay's ends there
// (bLineStack, LineX, LineY, LineFrame, LineScale, as GalaxyMapNormandyLinesBase.StackEnd), FALSE for none.
var transient int LineWorld;
var transient bool bLineStack;
var transient float LineX;
var transient float LineY;
var transient int LineFrame;
var transient float LineScale;
// The last command asked for Enter Orbit at the planet the ship is parked at: the game's own Select does it. The
// director clears it.
var transient bool bOrbitWanted;
// TakeCommand's answer to whether the command did what the player asked: another view, a place picked, the course set.
// FALSE for a refusal (the route still being planned, no route, nothing to pick: an unscanned planet, a belt, empty
// space). The director clicks (ButtonClickSound) only when it is TRUE.
var transient bool bCommandActed;
// The director's last tick put the map's ship on the trip's pose (its bLiveWatched).
var transient bool bTripShown;
// A trip that parked while the open map did not show it (SetLiveTrip sets and clears it): the ship the map shows then is
// where the map's own level put it, never a place the player took it to. Until the director has put the ship on the park
// (GoToPark, which clears it) or the map closes, no spot is noted (NoteKeptSpot), so nothing moves the park and the next
// opening goes to it.
var transient bool bParkAway;
// How many times a trip in flight has parked (spooling, under way, held or stopping to parked: SetLiveTrip counts
// them), never a departure that falls back to its park nor a park resumed from the contract. The director compares it
// with the count it saw last (LiveArrivalsSeen) for the map's arrival save: one save for each such park with the map's
// panel up.
var transient int ParkArrivals;
// The Normandy's lockdown (the director's TravelLockWhy, conditional 791), set by the director each tick while the
// map's panel is up, a trip is busy or a plan exists, and int 13 names a place (a load's cleared table reads 791 true),
// else "": plan mode is not offered, Set Course is refused, and a busy trip stops and parks. RefuseSound: the
// director's refusal sound, played when Set Course is refused for it.
var transient string TravelLock;
var transient string RefuseSound;
// The free start of a trip in flight, handed from a director being destroyed to the next one (an elevator ride): only
// in this class's default object (Class'GalaxyMapNormandyLiveBase'.default), which lives in the startup package for the
// whole session, while the live classes go with the Normandy's level. HandoffSerial: int 768 when DirectorGone wrote it
// (0: none), HandoffDest the trip's int 771; HandoffAt and HandoffYaw the spot and nose yaw the trip was planned from.
// The next live object's reconcile reads it with the markers it adopts and clears it. Never in a save: a load re-plans
// a free start from the entry spot.
var transient int HandoffSerial;
var transient int HandoffDest;
var transient Vector HandoffAt;
var transient int HandoffYaw;

// ---- what the director calls -----------------------------------------------------------------------------------------

// Once, right after new: the director, and the director's TimeSeconds (the live object's age starts there).
public function Init(Actor InDirector)
{
}

// Every director tick, before the map's inactive branch, map open or closed.
public function TickLive(float DeltaTime)
{
}

// Keep the map's thruster sounds clear of the charge. Engine glow continues.
public function bool RelaySoundActive()
{
    return FALSE;
}

// The end of a settled director tick: the foreign-write check.
public function EndTick()
{
}

// A new map opening (a new panel), and the map's panel gone (never a Kismet pause).
public function MapOpened()
{
}

public function MapClosed()
{
}

// The dock's departure has completed and the normal map has resumed.
public function LeftDock(int Planet)
{
}

// The silent events of our own key rows (GalaxyMapNormandyKeys), as the sink hears them: 1 for each ON_ENTER, 10 for
// each ON_EXIT.
public function NoteKey(int N)
{
}

// A sink command the director does not know. 14: Y. 15: A or Enter. 16: zoom out. 18: the centre button. 20 to 23: a
// click on our own button of that index (SideHover). 24: close the map as soon as the camera allows it. TRUE: taken.
// bCommandActed says whether it also did what the player asked (below).
public function bool TakeCommand(int Command)
{
    return FALSE;
}

// The live code places the ship and the cursor on the open map this tick (watch mode): the director's flight code,
// kept spot and edge stay off, and MapPose says where.
public function bool OwnsMap()
{
    return FALSE;
}

// A trip or plan holds state the director's own automations must not change (AutomationBlocked).
public function bool IsBusy()
{
    return FALSE;
}

// The system code whose system view the trip owns (OwnsMap's test without the map's own level and world), 0 for none:
// a map the game opened in planet view of that system goes to its system view at once (the director's trip return).
// bSoon: also a trip that will own it once it flies with a pose (departing, held, no pose yet), which the return waits for.
public function int WatchSystem(optional bool bSoon)
{
    return 0;
}

// The director moved the open map to another level in this tick, after TickLive (the trip return), and gave the new
// facts (LiveMailbox): the views follow at once, before the director's gate reads them.
public function MapMoved()
{
}

// The planets of the system the map has just reached go to their places of the day now, not at the next TickLive: the
// director measures the relay's clearance from them.
public function MovePlanets()
{
}

// The ship on the open map while OwnsMap: its offset from the shown star and its nose yaw, and the cursor's offset (the
// framing point the camera follows). FALSE: hide the ship.
public function bool MapPose(out Vector Offset, out int NoseYaw, out Vector Frame, out float Speed)
{
    return FALSE;
}

// A parked trip's spot in system SystemCode (offset from the star, nose yaw): the map reopens there.
public function bool ParkedSpot(out Vector Offset, out int NoseYaw, out int SystemCode)
{
    return FALSE;
}

// Where the ship is at system view (the director's kept spot), when the map closed or went up to cluster view, or plan mode
// opened (Why): a parked trip follows the ship the player moved. bMoved: the player steered it, or took the map out of system view, since the map
// opened or a trip let go of it (bShipMoved); a spot the director's own restore or pull-in gave it leaves the park as it
// was. Viewed: the planet whose view the map closed in, 0 for none.
public function NoteShipSpot(Vector Offset, int NoseYaw, int World, bool bMoved, int Viewed, string Why)
{
}

// Release a temporary selection adjustment before the director reads
// the native selection radius for pointer motion or relay clearance.
public function RestoreSelection()
{
}

public function Vector SymbolShift(Vector Place, float Size)
{
    return vect(0,0,0);
}

// While the map draws, show the route, jump count and time in the same camera as the markers.
public function DrawMap(Canvas C)
{
}

// ---- plan mode and the trip view -------------------------------------------------------------------------------------

// EPlan: 0 off, 1 browsing, 2 marked, 3 committing, 4 returning. Anything but 0 holds the director's automations (AutomationBlocked)
// and puts the map in the plan gate (G_Plan).
public function int PlanState()
{
    return 0;
}

// ETripView: 0 off, 1 moving, 2 following, 3 arriving, 4 waiting (the trip is not under way yet). Anything but 0 puts
// the map in the trip gate (G_Trip) and leaves the ship and the cursor to the trip (LiveWatchTick).
public function int TripViewState()
{
    return 0;
}

// The mouse buttons and time update after UpdateGate. The pad follows the camera in DrawMap.
public function PlanTick(float DeltaTime)
{
}

// The primary mouse action. Our own buttons have their own hit boxes.
public function string EnterLabel()
{
    return "";
}

public function bool PlanButtonRect(int I, out float Left, out float Top, out float Width, out float Height)
{
    return FALSE;
}

// A short click on the map in the Live Travel tab. A click on a button is a separate command.
public function bool PointAt(Vector Point)
{
    return FALSE;
}

// The debug calls of plan mode: Command is 14 to switch the tab, 15 mark or confirm, 16 zoom out, 18 the Set
// Course button; World, for 15, marks that world code instead of the cursor's selection (0: the selection).
public function string PlanDebug(int Command, int World)
{
    return "no live code";
}

// The director is being destroyed: the checkpoint, and every reference let go.
public function DirectorGone()
{
}

// ---- the plan and the trip (the director's debug calls) ----------------------------------------------------------
// Only what the director calls is here (each costs boot memory). The live object's other answers (PlanSeconds,
// PlanLegCount, PlanLegKind, PlanLegSeconds, PlanLegLength, PlanText, LivePose, CommitWorld) are its own functions:
// live_call reaches them on the live object.

// A plan from the ship's spot to DestCode (a planet or system code on the map). Answers what it did.
public function string RequestPlan(int DestCode)
{
    return "no live code";
}

// 0 idle, 1 building, 2 ready, 3 failed (EPlanner).
public function int PlannerState()
{
    return 0;
}

// Sets the course of the ready plan. Answers what it did.
public function string SetCourse(string Why)
{
    return "no live code";
}

// Stop Here (bNow FALSE: ease to a stop and park) or end the trip at once (bNow TRUE).
public function string StopTrip(bool bNow, string Why)
{
    return "no live code";
}

// Plan mode opened (bHold) or closed with no new course during a trip: LT_Held and back.
public function string HoldTrip(bool bHold, string Why)
{
    return "no live code";
}

// 0 none, 1 departing, 2 spooling, 3 underway, 4 held, 5 stopping, 6 parked (ELiveTrip).
public function int TripState()
{
    return 0;
}

public function string StatusText()
{
    return "no live code";
}

// The pace of the next plan, in %. The director always gives one: the Trip pace setting, or its default
// (GalaxyMapNormandySettings.TripPaceDefault, its one home) when none is chosen.
public function SetPacePercent(int Percent)
{
}

// Why the Normandy counts as docked now (the game's own test, conditional 1042, reads int 13), "" when it
// does not: the usual Zoom Out at a dock runs the departure before planning is available.
public function string DockedWhy()
{
    return "";
}

public function int PacePercent()
{
    return 0;
}

defaultproperties
{
    SideHover = -1
}

