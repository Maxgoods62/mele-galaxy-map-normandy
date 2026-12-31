Class GalaxyMapNormandyLive extends GalaxyMapNormandyLiveBase;

// The flight clock, the ship pose and the saved trip. This class
// is compiled into GalaxyMapNormandy_Live.pcc, which nothing loads by itself, never into the
// startup package; the director makes one by its class path at its first tick, with Better Normandy Cockpit installed,
// and calls it only through GalaxyMapNormandyLiveBase. It never names the director's class: the director gives the map's facts in the base's
// fields before each TickLive.
// What it owns: ELiveTrip (SetLiveTrip is its only writer, and the only place that starts or ends anything), the trip
// clock, the pose each tick, the contract ints 768-779 (written on state and leg changes, once a second in
// flight and when the director goes, never per frame; 769-779 first, 768 last), the two markers, the parked
// spot, the reconcile at the first tick and the resume after a load. It plans with
// GalaxyMapNormandyRoute: Plan is the plan being built or ready (RequestPlan), Trip the plan being flown (SetCourse).
// The local route and the multi-system course use the same poses. During a transit, commit the
// next system once while the cockpit has full tunnel cover. Arrival is deferred with the map closed.
// A trip to the Citadel's port parks like any other, then lands (GalaxyMapNormandyLanding).

enum ELiveTrip
{
    LT_None,
    LT_Departing,
    LT_Spooling,
    LT_Underway,
    LT_Held,
    LT_Stopping,
    LT_Parked
};

// The live object's start (SetLiveStart is its only writer): LV_Waiting until int 13 names a place, LV_Started once
// FirstTick ran on that table, LV_TableGone once the table it started on was replaced (int 13 read 0 again: an
// in-session load clears the table while the old director still ticks, and a quit to the main menu clears it too). One
// way: LV_TableGone never ends, and from then on this object writes nothing (TickLive and EndTick return at once,
// DirectorGone leaves no checkpoint and no handoff); the director made after the load has its own object.
enum ELiveStart
{
    LV_Waiting,
    LV_Started,
    LV_TableGone
};

// One uninterrupted recording spans the approach and the jump. It belongs to
// the flight, since closing the map can rebuild the view during either leg.
enum ERelayAudio
{
    RLY_Off,
    RLY_Ready,
    RLY_Playing,
    RLY_Held,
    RLY_Skipped
};

var transient ERelayAudio RelayAudioState;
var transient AudioComponent RelayAudio;
var transient int RelayCueAt;
var float RelayRelease;
var float RelayDelay;

var transient ELiveTrip LiveTrip;
var transient string TripWhy;
// LT_Departing left from LT_Parked (set and cleared by SetLiveTrip only): a departure that does not get under way goes
// back to that park, which the contract still holds, instead of ending at LT_None (EndDeparture).
var transient bool bDepartFromPark;
// The two views (made in Init, ticked at the end of TickLive): plan mode (GalaxyMapNormandyPlanView) and
// a trip on the open map (GalaxyMapNormandyTripView).
var transient GalaxyMapNormandyPlanView PlanView;
var transient GalaxyMapNormandyTripView TripView;
var transient GalaxyMapNormandyTabs Tabs;
var transient GalaxyMapNormandyKeys Keys;
var transient GalaxyMapNormandyChart Chart;
var transient GalaxyMapNormandyNavigation Navigation;
var transient GalaxyMapNormandyArrival Arrival;
var transient GalaxyMapNormandyLanding Landing;
var transient DynamicSMActor_Spawnable RelayMarker;
var transient int RelaySystem;
var transient float LastClearance;
var transient Vector ChartSpot;
var transient bool bChartSpot;
var transient bool bCockpitJumps;
// Arrive Now was asked for and waits for a settled map (TickLive).
var transient bool bArriveDue;
var transient bool bExactSpot;
var transient bool bPublishedRelays;
// The date the planets stood at when the relay's place was worked out (UpdateRelayMarker): the trip's own (bRelayTrip),
// else the calendar's. The place then holds until the system, the trip or the relay's size changes, or the open
// map measures it.
var transient bool bRelayTrip;
var transient bool bRelaySky;
var transient int RelayDate;
// Real seconds in the current trip state.
var transient float StateTime;
// LiveStart: see ELiveStart. BornTime: when FirstTick ran (Init until then), the start of EndTick's LoadGraceSeconds.
var transient ELiveStart LiveStart;
var transient float BornTime;

// ---- the plan (RequestPlan) and the trip (SetCourse) ---------------------------------------------------------------
var transient GalaxyMapNormandyRoute Plan;
var transient bool bAlreadyHere;
var transient int PlanOrigin;
var transient int PlanDest;
var transient int PlanSys;
var transient int PlanPace;
// The free start a plan was asked from (Route.Begin's At and Yaw; bPlanFree FALSE for a departure from an orbit), and the
// trip's once the course is set or a resume re-planned it: DirectorGone hands the trip's to the next director
// (LiveBase's Handoff*), so an elevator ride plans the same trip again from the same spot.
var transient bool bPlanFree;
var transient Vector PlanAt;
var transient int PlanYaw;
var transient bool bTripFree;
var transient Vector TripAt;
var transient int TripYaw;
var transient GalaxyMapNormandyRoute Trip;
// 770 (the planner's origin: a planet code for a departure from its orbit, the system code for a free start), 771, the
// system and the pace in %.
var transient int TripOrigin;
var transient int TripDest;
var transient GalaxyMapNormandyFlightPlan FlightPlan;
var transient GalaxyMapNormandyOrbits MovingChart;
var transient bool bHasCalendar;
var transient bool bHasLunar;
var transient int TripSys;
var transient int TripPace;
var transient int PacePct;
// Resume: Trip is a re-plan of the saved trip, to be started at ResumeLeg and ResumeProgress when it matches.
var transient bool bResume;
var transient int ResumeLeg;
var transient int ResumeKind;
var transient int ResumeFrom;
var transient int ResumeTo;
var transient int ResumeLegs;
var transient int ResumeState;
var transient float ResumeProgress;
var transient float ResumeElapsed;
// ResumeLegT: the saved leg's time in s (777). bResumeHandoff: the adopted trip's free start came from the director that
// went (ResumeAt, ResumeYaw). bResumeEntry: a free start with no handoff (a load) re-planned from the entry spot; it
// goes on at the time the saved trip had to go (ApplyResume), never from leg 0.
var transient float ResumeLegT;
var transient bool bResumeHandoff;
var transient Vector ResumeAt;
var transient int ResumeYaw;
var transient bool bResumeEntry;
// ResumeAfter, the saved trip's seconds after the saved leg (779 bits 24-30, whole seconds; 0 in a save from
// a build before that field). ResumeSpot: the resume spot Trip was planned from (ResumeSpotShare, ResumeSpotTurnDeg).
// ResumeLongest, ResumeLongestSpot: the longest re-plan so far while the spots are tried in turn, flown when none holds
// the saved time to go; dropped (DropResumeLongest) on every way out of LT_Departing and when the director goes.
var transient int ResumeAfter;
var transient int ResumeSpot;
var transient GalaxyMapNormandyRoute ResumeLongest;
var transient int ResumeLongestSpot;

// ---- the clock and the pose ----------------------------------------------------------------------------------------
var transient int Leg;
var transient float LegTime;
var transient float ClockRate;
var transient float RateFrom;
var transient float RateTo;
var transient float RateT;
var transient float RateDur;
var transient bool bEaseIn;
// The fast steps of Trip pace (over 100 %): Hurry, how many seconds of the plan pass in one of the player's now;
// HurryFrom, the plan time the pick-up counts from (the end of a departure wait; 0 for the start of the stretch).
var transient float Hurry;
var transient float HurryFrom;
var transient bool bOpenHold;
var transient float OpenHold;
var transient bool bPose;
var transient Vector PoseOffset;
var transient Vector PoseHeading;
var transient int PoseYaw;
var transient float PoseSpeed;
// The map's display: from the ship's old spot to the pose over BlendSeconds at Underway; the framing point from the
// last one to the leg's centre over FrameSeconds.
var transient bool bBlend;
var transient float BlendT;
var transient Vector BlendFrom;
var transient int BlendYawFrom;
var transient Vector FrameFrom;
var transient Vector FrameTo;
var transient float FrameT;

// ---- the contract and the foreign-write watch --------------------------------------------------------------------
var transient int Serial;
// The foreign 768 ContractMine last logged (bNotMineLogged: one was), so a checkpoint refused every second logs once
// per value; a foreign 0 (a cleared table) is logged too. Cleared whenever the contract is this object's again.
var transient bool bNotMineLogged;
var transient int NotMineLogged;
var transient int ExpectedWorld;
var transient int Watch45;
var transient float CheckpointAge;
var transient float PoseLogAge;

// ---- the markers -------------------------------------------------------------------------------------------------
var transient DynamicSMActor_Spawnable PoseMarker;
var transient DynamicSMActor_Spawnable SubjectMarker;

// ---- parked ------------------------------------------------------------------------------------------------------
var transient int ParkSystem;
var transient int ParkKind;
var transient int ParkYaw;
var transient Vector ParkOffset;

// ---- tuning (live_set on this object) -----------------------------------------------------------------------------
// DepartTimeout: the longest wait in LT_Departing for the camera to settle, from when the route is planned. SpoolSeconds, SpoolLegSeconds,
// SpoolRate: the departure wait. RateEaseSeconds: a full clock change 0 <-> 1 (smoothstep); EaseInSeconds the
// resume's. OpenHoldSeconds: settled seconds held at 0 after the map opens. ViewerMaxY, ViewerDeckZ, ViewerDeckRange: the
// cockpit box of the departure wait (GetPlayerViewPoint). LoadGraceSeconds: EndTick's window for 45 := 13. OrbitStartReach:
// a ship this near the planet of int 13 on the open map departs from its orbit. ResumeSpotShare, ResumeSpotTurnDeg:
// the free-start resume spots after a load, tried in this order (stage1.py RESUME_SPOTS): in widest orbits from the
// star, on the destination's bearing turned this far (the first is geometry.py entry's rule; the second the same ray
// near the system edge, EdgeShare 1.5; then the ray across the star). ResumeSlack: a re-plan this many s shorter than the
// saved time to go (less half the ease-in) still holds it. FastForwardMin: the reconcile's least elapsed time that
// advances the trip. HurrySeconds: a fast trip's time to pick up full speed after a stop, a jump or a tunnel, and to lose
// it again before one. HurryStopSeconds: the least time the clock takes to stop from there.
// DockCodes: the world codes of a dock (DockedWhy): the Citadel, Noveria, the cut Caleston and Feros, the list of the
// game's conditional 1042 (Normandy_is_docked).
var float DepartTimeout;
var float SpoolSeconds;
var float SpoolLegSeconds;
var float SpoolRate;
var float RateEaseSeconds;
var float HurrySeconds;
var float HurryStopSeconds;
var float EaseInSeconds;
var float OpenHoldSeconds;
var float CheckpointSeconds;
var float ViewerMaxY;
var float ViewerDeckZ;
var float ViewerDeckRange;
var float LoadGraceSeconds;
var float OrbitStartReach;
var float BlendSeconds;
var float FrameSeconds;
var float CourseFrameRadius;
var array<float> ResumeSpotShare;
var array<float> ResumeSpotTurnDeg;
var float ResumeSlack;
var float FastForwardMin;
var int ContractVersion;
var array<int> DockCodes;
var bool bPoseLog;
var string BNCProbePath;
var Name PoseTag;
var Name SubjectTag;

// ---- small helpers -------------------------------------------------------------------------------------------------

public function LiveLog(string Line)
{
    LogInternal("Live: " $ Line, 'GalaxyMapNormandy');
}

public function BioGlobalVariableTable Globals()
{
    if (Director == None || BioWorldInfo(Director.WorldInfo) == None)
    {
        return None;
    }
    return BioWorldInfo(Director.WorldInfo).GetGlobalVariables();
}

public function int GetI(int Id)
{
    local BioGlobalVariableTable G;

    G = Globals();
    return G != None ? G.GetInt(Id) : 0;
}

public function float Now()
{
    return Director != None ? Director.WorldInfo.TimeSeconds : 0.0;
}

public static function float Smooth(float X)
{
    X = FClamp(X, 0.0, 1.0);
    return X * X * (3.0 - 2.0 * X);
}

// A yaw difference in map yaw units wrapped to [-32768, 32768).
public static function int WrapYaw(int Delta)
{
    return ((Delta + 32768) & 65535) - 32768;
}

public function bool Flying()
{
    return LiveTrip == ELiveTrip.LT_Spooling || LiveTrip == ELiveTrip.LT_Underway || LiveTrip == ELiveTrip.LT_Held
        || LiveTrip == ELiveTrip.LT_Stopping;
}

public function string TripName(ELiveTrip State)
{
    return string(GetEnum(Enum'ELiveTrip', State));
}

public function string Ints()
{
    return "13 " $ GetI(13) $ ", 45 " $ GetI(45) $ ", 768-779 " $ GetI(768) $ " " $ GetI(769) $ " " $ GetI(770) $ " "
        $ GetI(771) $ " " $ GetI(772) $ " " $ GetI(773) $ " " $ GetI(774) $ " " $ GetI(775) $ " " $ GetI(776) $ " "
        $ GetI(777) $ " " $ GetI(778) $ " " $ GetI(779);
}

// ---- what the director calls -----------------------------------------------------------------------------------------

public function Init(Actor InDirector)
{
    Director = InDirector;
    BornTime = Now();
    // No pace of its own (GalaxyMapNormandySettings.TripPaceDefault is the one home): the director's SetPacePercent
    // follows Init at once; RequestPlan refuses while PacePct is still 0.
    PacePct = 0;
    bHasCalendar = FindObject("BetterNormandyCockpit.BetterNormandyCockpitDirector.FlightPlanV2", Class'Function') != None;
    bHasLunar = FindObject("BetterNormandyCockpit.BetterNormandyCockpitDirector.FlightPlanV3", Class'Function') != None;
    MovingChart = new (self) Class'GalaxyMapNormandyOrbits';
    bCockpitJumps = FindObject("BetterNormandyCockpit.BetterNormandyCockpitLiveBase.Scenery", Class'Function') != None;
    Chart = new (self) Class'GalaxyMapNormandyChart';
    Chart.Live = self;
    Navigation = new (self) Class'GalaxyMapNormandyNavigation';
    Navigation.Live = self;
    Arrival = new (self) Class'GalaxyMapNormandyArrival';
    Arrival.Live = self;
    Landing = new (self) Class'GalaxyMapNormandyLanding';
    Landing.Live = self;
    PlanView = new (self) Class'GalaxyMapNormandyPlanView';
    PlanView.Init(self);
    TripView = new (self) Class'GalaxyMapNormandyTripView';
    TripView.Init(self);
    Tabs = new (self) Class'GalaxyMapNormandyTabs';
    Tabs.Live = self;
    Keys = new (self) Class'GalaxyMapNormandyKeys';
    Keys.Live = self;
    LiveLog("live travel " $ PathName(self) $ " for " $ PathName(Director) $ ", contract version " $ ContractVersion
        $ ", Better Normandy Cockpit " $ (BNCAnswers() ? "answers its probe" : "does not answer") $ "; " $ Ints());
}

public function bool BNCAnswers()
{
    return FindObject(BNCProbePath, Class'Function') != None;
}

public function bool PilotAnswers()
{
    return FindObject("BetterNormandyCockpit.BetterNormandyCockpitDirector.FlightPlanV1", Class'Function') != None;
}

public function bool SolarReady()
{
    return bHasCalendar && LiveStart != ELiveStart.LV_TableGone;
}

// Preserve an old visit to Sol through its departure. The next
// journey into Sol will use the new chart. An older cockpit never
// receives an orbit that it cannot predict.
public function bool LunarReady()
{
    return bHasLunar && SolarReady() && (FlightPlan == None || FlightPlan.bDeleteMe
        || FlightPlan.bLunar || FlightPlan.SystemCode != 30100);
}

public function int Calendar()
{
    if (!SolarReady())
    {
        return 0;
    }
    if (FlightPlan != None && !FlightPlan.bDeleteMe)
    {
        return FlightPlan.Calendar();
    }
    if (Class'GalaxyMapNormandyFlightPlan'.static.IdleDate(Globals()))
    {
        return GetI(763);
    }
    if (Class'GalaxyMapNormandyFlightPlan'.static.SavedSky(Globals()))
    {
        return (GetI(763) + (GetI(769) == 3 ? GetI(761) : 0)) % 86400000;
    }
    return 0;
}

public function Vector CurrentSpot()
{
    return FlightPlan != None && !FlightPlan.bDeleteMe ? FlightPlan.ParkPoint(ParkOffset) : ParkOffset;
}

public function TickLive(float DeltaTime)
{
    CabinSpeed = 0.0;
    if (Director == None || Globals() == None || LiveStart == ELiveStart.LV_TableGone)
    {
        if (MovingChart != None)
        {
            MovingChart.Release();
        }
        Keys.Drop("no plot table");
        SetRelayAudio(ERelayAudio.RLY_Off);
        return;
    }
    // Int 13 reads 0 only in a table that holds no game yet: before FirstTick the object waits for one (the same readiness
    // the director's TakeSavedState waits for); after it, the table it started on is gone (LV_TableGone).
    if (GetI(13) == 0)
    {
        if (LiveStart == ELiveStart.LV_Started)
        {
            SetLiveStart(ELiveStart.LV_TableGone,
                "the plot table was replaced (int 13 reads 0): this live object writes nothing more");
        }
        Keys.Drop("no plot table");
        return;
    }
    if (LiveStart == ELiveStart.LV_Waiting)
    {
        SetLiveStart(ELiveStart.LV_Started, "int 13 reads " $ GetI(13));
        FirstTick();
    }
    TakeKeys();
    MapField = 0.0;
    Navigation.TickView(DeltaTime);
    Landing.TickLanding(DeltaTime);
    if (!Landing.Acting())
    {
        Arrival.TickArrival(DeltaTime);
    }
    StateTime += DeltaTime;
    if (!bMapPanel)
    {
        bOpenHold = FALSE;
    }
    else if (bOpenHold && bMapSettled)
    {
        OpenHold -= DeltaTime;
        if (OpenHold <= 0.0)
        {
            bOpenHold = FALSE;
        }
    }
    StepRate(DeltaTime);
    if (Plan != None && Plan.IsBuilding() && Plan.Step())
    {
        PlanDone(Plan, "plan");
    }
    if (Trip != None && Trip.IsBuilding() && Trip.Step())
    {
        PlanDone(Trip, "resume plan");
    }
    // The Normandy locked down while a trip is busy (only a forced lock reaches this): a trip in flight stops and parks, a
    // departure ends (back to its park, if it left one); a stop already under way goes on.
    if (TravelLock != "" && IsBusy())
    {
        StopTrip(FALSE, "travel locked: " $ TravelLock);
    }
    switch (LiveTrip)
    {
        case ELiveTrip.LT_Departing:
            TickDeparting();
            break;
        case ELiveTrip.LT_Spooling:
        case ELiveTrip.LT_Underway:
        case ELiveTrip.LT_Held:
        case ELiveTrip.LT_Stopping:
            TickFlying(DeltaTime);
            break;
        case ELiveTrip.LT_Parked:
            if (GetI(13) != ExpectedWorld)
            {
                SetLiveTrip(ELiveTrip.LT_None, "int 13 is " $ GetI(13) $ ", parked at " $ ExpectedWorld $ ": parked ends");
            }
            break;
        default:
            break;
    }
    // The views after the trip, so they see this tick's state (the ways out of plan mode, the trip view).
    if (MovingChart != None)
    {
        MovingChart.Update(self);
        MovedSystem = MovingChart.LastTime >= 0 ? MovingChart.Code : 0;
    }
    PlanView.TickPlan(DeltaTime);
    TripView.TickView(DeltaTime);
    Tabs.Tick(DeltaTime);
    UpdateRelayMarker();
    if (Flying() && Trip != None && Leg < Trip.Legs.Length)
    {
        if (Trip.Legs[Leg].Kind == 4 || Trip.Legs[Leg].Kind == 3)
        {
            MapField = 0.90 * (Trip.Legs[Leg].Kind == 4 ? 1.0 : Smooth(LegFraction() * 5.0))
                * Smooth((1.0 - LegFraction()) * 4.0);
        }
        else if (GalaxyMapNormandyCourse(Trip) != None && GalaxyMapNormandyCourse(Trip).Spans[Leg].Grab > 0.0)
        {
            MapField = 0.84 * Smooth(1.0 - (Trip.Legs[Leg].T - LegTime) * 0.35);
        }
    }
}

// The tabs' own keys, then an Arrive Now that waited for the map: both before the camera and the clock move, so the trip
// parks and the view turns to the park in the same tick.
public function TakeKeys()
{
    local int Command;

    Command = Keys.Tick();
    if (Command != 0 && TakeCommand(Command) && bCommandActed && MapHandler != None)
    {
        MapHandler.PlayGuiSoundString(Keys.ClickSound);
    }
    if (!bArriveDue)
    {
        return;
    }
    if (!CanArrive())
    {
        bArriveDue = FALSE;
        LiveLog("Arrive Now dropped: the trip is " $ TripName(LiveTrip));
    }
    else if (bMapSettled && MapCam != None && !Navigation.Returning() && !Arrival.Holding())
    {
        ArriveNow();
    }
}

public function NoteKey(int N)
{
    Keys.Hear(N);
}

public function Refuse()
{
    if (RefuseSound != "" && MapHandler != None)
    {
        MapHandler.PlayGuiSoundString(RefuseSound);
    }
}

// A trip in flight whose end is open to the ship.
public function bool CanArrive()
{
    return bMapPanel && (LiveTrip == ELiveTrip.LT_Underway || LiveTrip == ELiveTrip.LT_Spooling) && bPose && Trip != None
        && Trip.IsReady() && TravelLock == "" && Chart.Reachable(TripDest);
}

public function bool ArriveOffered()
{
    return !bArriveDue && CanArrive();
}

// Arrive Now: the clock goes to the end of the last leg and the trip parks there as it would have. In another system the
// world changes first, with the camera's own selection left alone: it still shows the old system, and Navigation takes it
// up and down to the park from there, as on the way back from a preview.
public function ArriveNow()
{
    local Actor OldCluster;
    local Actor OldSystem;
    local int From;

    bArriveDue = FALSE;
    From = Leg;
    Leg = Trip.Legs.Length - 1;
    LegTime = Trip.Legs[Leg].T;
    if (TripSys != TripDest / 100 * 100)
    {
        OldCluster = MapCam.m_pSelectedCluster;
        OldSystem = MapCam.m_pSelectedSystem;
        if (!CommitWorld(TripDest / 100 * 100, "Arrive Now"))
        {
            return;
        }
        MapCam.m_pSelectedCluster = OldCluster;
        MapCam.m_pSelectedSystem = OldSystem;
    }
    UpdatePose();
    Park(DestinationPark(), "Arrive Now in leg " $ From);
    bParkAway = bMapPanel;
}

public function PlanDone(GalaxyMapNormandyRoute R, string What)
{
    local int I;

    if (R.IsReady())
    {
        LiveLog(What $ " ready: " $ R.Legs.Length $ " legs, " $ R.Tenth(R.PlanTime) $ " s, " $ R.Tenth(R.PlanLength)
            $ " units, at pace " $ int(Round(R.Pace * 100.0)) $ " %");
        for (I = 0; I < R.Legs.Length; I++)
        {
            LiveLog("  leg " $ I $ ": kind " $ R.Legs[I].Kind $ ", " $ R.Tenth(R.Legs[I].T) $ " s, "
                $ R.Tenth(R.Legs[I].Length) $ " units");
        }
    }
    else
    {
        LiveLog(What $ " failed: " $ R.Problem);
    }
}

public function TickDeparting()
{
    if (Trip == None)
    {
        EndDeparture("no plan to fly");
        return;
    }
    if (Trip.Planner == EPlanner.PN_Failed)
    {
        EndDeparture("the plan failed: " $ Trip.Problem);
        return;
    }
    if (Trip.IsReady())
    {
        if (bResume && !ApplyResume())
        {
            return;
        }
        if (!bMapPanel || (bMapSettled && !Navigation.Returning()))
        {
            GoUnderway(!bMapPanel ? "the map is closed" : "the camera is settled");
            return;
        }
    }
    // The planner does a fixed amount of work a tick and always ends, so how long it takes is up to the frame rate: a saved
    // trip's four routes can take longer than DepartTimeout at 60 a second, and must not be dropped for it.
    if (Trip.IsBuilding())
    {
        StateTime = 0.0;
        return;
    }
    if (StateTime > DepartTimeout)
    {
        EndDeparture(Trip.IsReady() ? ("the camera never settled in " $ int(DepartTimeout) $ " s")
            : ("the plan was not ready in " $ int(DepartTimeout) $ " s"));
    }
}

// A departure that did not get under way (no plan, a failed plan, the timeout, Stop Here before it was under way): back
// to the park it left, read again from the contract (Departing wrote nothing, so 769-779 still hold it; ResumeParked
// ends it instead when int 13 has left that system or the ship is docked), else LT_None.
public function EndDeparture(string Why)
{
    if (bDepartFromPark && GetI(769) == 3 && GetI(778) == ContractVersion)
    {
        ResumeParked("departure failed: back to the park (" $ Why $ ")");
        return;
    }
    SetLiveTrip(ELiveTrip.LT_None, Why);
}

// Departing to Underway, or to the departure wait (Spooling) when the map is closed on a departure from orbit that
// Better Normandy Cockpit follows and the viewer is not in the cockpit yet. A resumed trip never waits.
public function GoUnderway(string Why)
{
    local int Resumed;

    Resumed = ResumeState;
    ResumeState = 0;
    if (Resumed == 0 && !bMapPanel && WantsSpool())
    {
        SetLiveTrip(ELiveTrip.LT_Spooling, Why $ "; the viewer is not in the cockpit yet");
    }
    else
    {
        SetLiveTrip(ELiveTrip.LT_Underway, Why);
    }
    if (Resumed == 2 && LiveTrip == ELiveTrip.LT_Underway)
    {
        SetLiveTrip(ELiveTrip.LT_Stopping, "the saved trip was stopping");
    }
}

// SpoolLegSeconds are the player's: a fast trip gives as long to close the map as any other, again after a wait.
public function bool WantsSpool()
{
    return Trip != None && Leg == 0 && Trip.Legs.Length > 0 && Trip.Legs[0].Kind == 1
        && TripSeconds(Trip, TripPace, HurryFrom) - TripSeconds(Trip, TripPace, LegTime) < SpoolLegSeconds
        && BNCAnswers() && !ViewerInCockpit()
        && (LegTime == 0.0 || RelayClipTime() < -RateEaseSeconds * 0.5);
}

// The departure wait's test: the local view point on the CIC deck, toward the cockpit.
public function bool ViewerInCockpit()
{
    local PlayerController PC;
    local Vector L;
    local Rotator R;

    PC = Director != None ? Director.GetALocalPlayerController() : None;
    if (PC == None)
    {
        return FALSE;
    }
    PC.GetPlayerViewPoint(L, R);
    return L.Y < ViewerMaxY && Abs(L.Z - ViewerDeckZ) <= ViewerDeckRange;
}

// Seconds into GLO_01_Relay. Frame 126 at 30 fps is the release. Measure
// backwards from the tunnel boundary so different approach lengths all work.
public function float RelayClipTime()
{
    local GalaxyMapNormandyCourse C;

    C = GalaxyMapNormandyCourse(Trip);
    if (C != None && bCockpitJumps)
    {
        if (C.IsJump(Leg))
        {
            return LegTime + RelayRelease - C.LaunchSeconds;
        }
        if (C.IsJump(Leg + 1) && C.Spans[Leg].Grab > 0.0)
        {
            return LegTime - C.Legs[Leg].T + RelayRelease - C.LaunchSeconds;
        }
    }
    return -100.0;
}

// With the ship accelerating, the remaining area above StepRate's
// smoothstep gives the time the flight will lose relative to the sound.
public function float RelayLag(float At)
{
    local float U;

    U = FClamp(At / RateDur, 0.0, 1.0);
    return 0.5 * (1.0 - RateFrom) * RateDur * (1.0 - U) * (1.0 - U) * (1.0 - U) * (1.0 + U);
}

// Start a few frames ahead for the ISACT mixer. If a hold ended just
// before launch, the ship can reach the tips at less than full speed.
// Find the real time left to the flash, counting only the lag up to it.
public function float RelaySoundTime(float T)
{
    local float Lost;
    local float Left;
    local float Low;
    local float High;
    local float Mid;
    local int I;

    if (ClockRate >= 1.0 || RateDur <= 0.0)
    {
        return T + RelayDelay;
    }
    Lost = RelayLag(RateT);
    Left = RelayRelease - T;
    High = RateDur - RateT;
    if (Left <= 0.0 || Left + Lost >= High)
    {
        return T + RelayDelay - Lost;
    }
    for (I = 0; I < 10; I++)
    {
        Mid = 0.5 * (Low + High);
        if (Mid - Lost + RelayLag(RateT + Mid) < Left)
        {
            Low = Mid;
        }
        else
        {
            High = Mid;
        }
    }
    return RelayRelease - High + RelayDelay;
}

// Only writer of RelayAudioState. Nothing from either sound package loads
// with startup or with a standalone map install. Missing audio is optional.
public function SetRelayAudio(ERelayAudio Next, optional int Offset)
{
    local SoundCue Cue;
    local string Path;

    if (Next == RelayAudioState)
    {
        return;
    }
    if (Next == ERelayAudio.RLY_Ready)
    {
        RelayCueAt = Offset;
        if (Offset == 0)
        {
            Path = "BetterNormandyCockpit_Relay.c_bnc_relay_transit";
        }
        else
        {
            Path = "BetterNormandyCockpit_RelayResume.c_bnc_relay_resume" $ Offset;
        }
        Cue = SoundCue(DynamicLoadObject(Path, Class'SoundCue', TRUE));
        if (Cue != None)
        {
            RelayAudio = Director.CreateAudioComponent(Cue, FALSE, TRUE);
        }
        if (RelayAudio == None)
        {
            Next = ERelayAudio.RLY_Skipped;
        }
    }
    else if (Next == ERelayAudio.RLY_Playing)
    {
        RelayAudio.Play();
        LiveLog("relay audio start " $ TripSys $ ", " $ (RelayRelease - RelayClipTime()) $ " s to warp, "
            $ RelayAudio.SoundCue $ ", volume " $ RelayVolume $ ", offset " $ RelayCueAt);
    }
    else if (RelayAudio != None)
    {
        if (Next == ERelayAudio.RLY_Held)
        {
            LiveLog("relay audio held at " $ RelayClipTime());
        }
        RelayAudio.Stop();
        RelayAudio.SoundCue = None;
        RelayAudio = None;
    }
    RelayAudioState = Next;
}

public function bool RelaySoundActive()
{
    return RelayAudio != None || RelayAudioState == ERelayAudio.RLY_Held;
}

public function TickRelayAudio()
{
    local float T;
    local float SoundTime;
    local int Offset;

    T = RelayClipTime();
    if (T < -0.75 || T > 9.10 || LiveTrip == ELiveTrip.LT_Stopping)
    {
        SetRelayAudio(ERelayAudio.RLY_Off);
        return;
    }
    if (RateTo < 1.0)
    {
        // LE1 restarts an ISACT wave on both Pause and UnPause. Fade out
        // with the ship instead. A brief change of view can leave it running.
        if (ClockRate <= 0.55 || RelayAudioState != ERelayAudio.RLY_Playing)
        {
            SetRelayAudio(ERelayAudio.RLY_Held);
        }
        else
        {
            RelayAudio.VolumeMultiplier = RelayVolume * Smooth((ClockRate - 0.55) / 0.35);
        }
        return;
    }
    if (RelayAudioState != ERelayAudio.RLY_Playing)
    {
        SoundTime = RelaySoundTime(T);
    }
    if (RelayAudioState == ERelayAudio.RLY_Off || RelayAudioState == ERelayAudio.RLY_Held)
    {
        // The regular jump always uses the complete wave. A hold or a load
        // can start inside it. Select the next whole second and start that
        // portion of the same recording as the ship picks up speed.
        Offset = Max(0, int(SoundTime + 0.97));
        // Stay on the same side of the blast, even on a load just after it.
        Offset = T < RelayRelease ? Min(Offset, int(RelayRelease)) : Max(Offset, int(RelayRelease) + 1);
        SetRelayAudio(Offset > 8 ? ERelayAudio.RLY_Skipped : ERelayAudio.RLY_Ready, Offset);
    }
    if (RelayAudio != None)
    {
        // Fade in under the accelerating ship, but let the blast reach
        // full volume even when release comes early in that acceleration.
        RelayAudio.VolumeMultiplier = RelayVolume * FMax(Smooth((ClockRate - 0.46) / 0.41),
            Smooth((T - RelayRelease + 0.4) / 0.3));
        if (RelayCueAt > 0)
        {
            RelayAudio.VolumeMultiplier *= Smooth(RelayAudio.PlaybackTime / 0.075);
        }
        if (RelayAudioState == ERelayAudio.RLY_Ready && SoundTime >= RelayCueAt)
        {
            // The component may start quietly under the fade when resuming.
            RelayAudio.bStopWhenQuiet = FALSE;
            SetRelayAudio(ERelayAudio.RLY_Playing);
        }
    }
}

public function TickFlying(float DeltaTime)
{
    local int OldLeg;
    local float OldTime;

    if (Trip == None || Trip.Legs.Length == 0)
    {
        SetLiveTrip(ELiveTrip.LT_None, "the trip has no legs");
        return;
    }
    if (GetI(13) != ExpectedWorld || !ContractMine("advance"))
    {
        SetLiveTrip(ELiveTrip.LT_None, "another writer moved the ship or changed its course");
        return;
    }
    OldLeg = Leg;
    OldTime = LegTime;
    if (!Arrival.Holding())
    {
        AdvanceClock(DeltaTime);
    }
    if (!Flying())
    {
        return;
    }
    UpdatePose();
    TickRelayAudio();
    // Use the ship's actual speed in map units per second, including Trip pace and holds.
    // Zooming on the map and turning the view in place must not rev the engine.
    if (bCockpitJumps && bPose && !bMapPanel && !RelaySoundActive() && PoseSpeed > 0.0
        && Trip.Legs[Leg].Kind != 3 && Trip.Legs[Leg].Kind != 4 && (Leg != OldLeg || LegTime != OldTime)
        && !Director.WorldInfo.bPlayersOnly && Director.WorldInfo.Pauser == None && ViewerInCockpit())
    {
        CabinSpeed = PoseSpeed;
    }
    BlendT += DeltaTime * Hurry;
    FrameT += DeltaTime * Hurry;
    if (LiveTrip == ELiveTrip.LT_Spooling)
    {
        if (ViewerInCockpit())
        {
            SetLiveTrip(ELiveTrip.LT_Underway, "the viewer is in the cockpit");
        }
        else if (StateTime > SpoolSeconds)
        {
            SetLiveTrip(ELiveTrip.LT_Underway, "the departure waited " $ int(SpoolSeconds) $ " s");
        }
    }
    else if (LiveTrip == ELiveTrip.LT_Stopping && RateTo <= 0.0 && ClockRate <= 0.0001)
    {
        Park(3, "stopped here");
        return;
    }
    CheckpointAge += DeltaTime;
    if (CheckpointAge >= CheckpointSeconds)
    {
        WriteTrip("checkpoint");
    }
    // The map can hold the ship at a tunnel boundary even with its clock
    // at full rate. Do not send movement to a stationary cockpit.
    WriteMarkers(Leg == OldLeg && LegTime == OldTime);
    PoseLogAge += DeltaTime;
    if (bPoseLog && PoseLogAge >= 1.0)
    {
        PoseLogAge = 0.0;
        LiveLog("pose " $ PoseText());
    }
}

// The clock: the leg's time moves at ClockRate, eased (smoothstep) toward TargetRate over RateEaseSeconds for a
// full change (EaseInSeconds for the first ease after a resume). WorldInfo.TimeSeconds is never trip time.
public function float TargetRate()
{
    switch (LiveTrip)
    {
        case ELiveTrip.LT_Spooling:
            // Even starting next to the relay, wait for the viewer outside the
            // sound window. Leave room for the clock to reach its normal speed.
            return RelayClipTime() >= -RateEaseSeconds * 0.5 ? 0.0 : SpoolRate;
        case ELiveTrip.LT_Underway:
            if ((bMapPanel && !bMapActive) || bOpenHold || Arrival.Holding())
            {
                return 0.0;
            }
            return 1.0;
        default:
            return 0.0;
    }
}

public function StepRate(float DeltaTime)
{
    local float Target;
    local float F;
    local float ToFlash;

    Target = TargetRate();
    if (Target != RateTo)
    {
        RateFrom = ClockRate;
        RateTo = Target;
        RateT = 0.0;
        RateDur = FMax((bEaseIn ? EaseInSeconds : RateEaseSeconds) * Abs(RateTo - RateFrom), 0.0001);
        if (Target == 0.0 && RateFrom > 0.0 && LiveTrip != ELiveTrip.LT_Stopping)
        {
            // A hold just before release should stop short of the flash.
            // Otherwise it can fire at a standstill with the sound faded out.
            ToFlash = RelayRelease - RelayClipTime();
            if (ToFlash > 0.0 && ToFlash < 1.0)
            {
                RateDur = FMin(RateDur, 1.4 * ToFlash / RateFrom);
            }
        }
        if (Target < RateFrom && Hurry > 1.0)
        {
            // Stop near the place it was asked for. A full ease would carry a fast ship far past it.
            RateDur = FMax(FMin(RateDur, HurryStopSeconds), RateDur / Hurry);
        }
    }
    if (ClockRate == RateTo)
    {
        return;
    }
    RateT += DeltaTime;
    F = RateT / RateDur;
    ClockRate = RateFrom + (RateTo - RateFrom) * Smooth(F);
    if (F >= 1.0)
    {
        ClockRate = RateTo;
        bEaseIn = FALSE;
    }
}

public function AdvanceClock(float DeltaTime)
{
    local LTLeg L;
    local float Middle;
    local float Next;
    local GalaxyMapNormandyCourse C;

    C = GalaxyMapNormandyCourse(Trip);
    if (LiveTrip == ELiveTrip.LT_Spooling && HurryOf(TripPace) > 1.0)
    {
        HurryFrom = Trip.LegStart(Leg) + LegTime;
    }
    Next = LegTime + PlanAhead(DeltaTime * ClockRate);
    while (TRUE)
    {
        L = Trip.Legs[Leg];
        Middle = L.T * 0.5;
        if (L.Kind == 4 && C != None && LegTime < C.LaunchSeconds && Next >= C.LaunchSeconds)
        {
            // Record the last visible local pose together with the map level.
            // A poll of the open map can miss the whole launch on a slow frame.
            LiveLog("relay release " $ TripSys $ " at " $ C.LaunchSeconds $ " s, map level "
                $ (bMapActive ? MapLevel : 0) $ ", heading " $ PoseYaw $ ", speed " $ PoseSpeed);
            if (RelayAudio != None)
            {
                LiveLog("relay audio release " $ TripSys $ ", playing " $ RelayAudio.BioIsPlaying()
                    $ ", time " $ (RelayCueAt + RelayAudio.PlaybackTime) $ ", offset " $ RelayCueAt);
            }
        }
        if (L.FromCode != L.ToCode && TripSys == L.FromCode && Next >= Middle)
        {
            // A rounded checkpoint on the near side must never read 5000 after a load.
            if (!Chart.Reachable(L.ToCode) || LiveTrip == ELiveTrip.LT_Stopping)
            {
                AbortTransit("the destination is no longer available");
                return;
            }
            if (!Navigation.ReadyToCommit(L.Kind))
            {
                LegTime = Middle - 0.002;
                return;
            }
            LegTime = Middle;
            if (!CommitWorld(L.ToCode, "leg " $ Leg $ " at full warp"))
            {
                LegTime = Middle - 0.002;
                return;
            }
        }
        if (Next < L.T)
        {
            LegTime = Next;
            return;
        }
        if (Leg + 1 == Trip.Legs.Length)
        {
            LegTime = L.T;
            UpdatePose();
            Park(DestinationPark(), "the last leg is done");
            return;
        }
        if (L.FromCode != L.ToCode && bMapPanel && !Navigation.AtSystem(TripSys))
        {
            LegTime = L.T;
            return;
        }
        if (L.FromCode == L.ToCode && Trip.Legs[Leg + 1].FromCode != Trip.Legs[Leg + 1].ToCode
            && !Chart.Reachable(Trip.Legs[Leg + 1].ToCode))
        {
            LegTime = L.T;
            UpdatePose();
            Park(3, "the next system is no longer open");
            return;
        }
        Next -= L.T;
        Leg++;
        LegTime = 0.0;
        LegChanged();
    }
}

// ---- fast trips (the steps of Trip pace over 100 %) -----------------------------------------------------------------
// A faster plan would not make a shorter trip: its turns, its least times and the cockpit's own curve need their seconds.
// So a fast trip is the plan of 100 %, flown on a clock that runs up to 1.25 to 12 times as fast. That clock changes only
// over the local flight. Every stretch of it starts and ends at the plan's own speed, HurrySeconds away from full speed:
// a departure and an arrival are met at rest, a tunnel, a relay's capture and its sound at their normal time.

// The most plan seconds in one of the player's at a pace; 1 up to 100 %, where the plan itself holds the pace.
public static function float HurryOf(int Pace)
{
    return Pace > 100 ? float(Pace) / 100.0 : 1.0;
}

// The pace a trip is planned at.
public static function int PlanPercent(int Pace)
{
    return Pace > 100 ? 100 : Pace;
}

// The pace in one byte of int 779: up to 200 as it is, whole hundreds over it as 200 plus the hundreds (203 to 212), and
// the steps of 25 between them as 212 plus the steps over 200 (225 is 213).
public static function int PaceByte(int Pace)
{
    if (Pace <= 200)
    {
        return Max(Pace, 0);
    }
    return Pace / 100 * 100 == Pace ? 200 + Min(Pace / 100, 12) : 212 + Min((Pace - 200) / 25, 43);
}

public static function int PaceOfByte(int Stored)
{
    if (Stored > 212)
    {
        return 200 + (Stored - 212) * 25;
    }
    return Stored > 200 ? (Stored - 200) * 100 : Stored;
}

// The stretch of local flight around leg At of R, in plan seconds: from its first leg to its last, or to where the relay
// takes hold. FALSE in a tunnel and once the relay has the ship.
public function bool FastStretch(GalaxyMapNormandyRoute R, int At, out float From, out float To)
{
    local GalaxyMapNormandyCourse C;
    local int First;
    local int Last;

    if (R == None || At < 0 || At >= R.Legs.Length || R.Legs[At].FromCode != R.Legs[At].ToCode)
    {
        return FALSE;
    }
    First = At;
    while (First > 0 && R.Legs[First - 1].FromCode == R.Legs[First - 1].ToCode)
    {
        First--;
    }
    Last = At;
    while (Last + 1 < R.Legs.Length && R.Legs[Last + 1].FromCode == R.Legs[Last + 1].ToCode)
    {
        Last++;
    }
    From = R.Legs[First].T0;
    To = R.Legs[Last].T0 + R.Legs[Last].T;
    C = GalaxyMapNormandyCourse(R);
    while (C != None && First <= Last)
    {
        if (C.Spans[First].Grab > 0.0)
        {
            To = R.Legs[First].T0 + C.Spans[First].TurnAt;
            break;
        }
        First++;
    }
    if (R == Trip)
    {
        From = FMax(From, HurryFrom);
    }
    return To > From;
}

// The player's seconds from the edge of a stretch to X plan seconds inside it, picking up speed evenly to Most.
public function float PickUpSeconds(float X, float Most)
{
    local float Full;

    X = FMax(X, 0.0);
    Full = 0.5 * HurrySeconds * (Most + 1.0);
    if (X >= Full)
    {
        return HurrySeconds + (X - Full) / Most;
    }
    return HurrySeconds * (Sqrt(1.0 + 2.0 * (Most - 1.0) * X / HurrySeconds) - 1.0) / (Most - 1.0);
}

// The other way: the plan seconds inside the stretch after T of the player's.
public function float PickUpPlan(float T, float Most)
{
    if (T >= HurrySeconds)
    {
        return 0.5 * HurrySeconds * (Most + 1.0) + Most * (T - HurrySeconds);
    }
    return T + 0.5 * (Most - 1.0) * T * T / HurrySeconds;
}

// The player's seconds from the start of the stretch From..To to plan time P, and Whole, to its end.
public function float StretchSeconds(float P, float From, float To, float Most, out float Whole)
{
    P = FClamp(P, From, To);
    Whole = 2.0 * PickUpSeconds(0.5 * (To - From), Most);
    return P - From <= To - P ? PickUpSeconds(P - From, Most) : Whole - PickUpSeconds(To - P, Most);
}

// The plan seconds the trip covers from now in Seconds of the player's at full clock rate. Exact at any frame time.
public function float PlanAhead(float Seconds)
{
    local float Most;
    local float From;
    local float To;
    local float P;
    local float T;
    local float Whole;

    Most = HurryOf(TripPace);
    if (Most <= 1.0 || Seconds <= 0.0 || LiveTrip == ELiveTrip.LT_Spooling || !FastStretch(Trip, Leg, From, To))
    {
        return Seconds;
    }
    P = Trip.LegStart(Leg) + LegTime;
    if (P >= To)
    {
        return Seconds;
    }
    T = StretchSeconds(P, From, To, Most, Whole) + Seconds;
    if (T >= Whole)
    {
        return To - P + T - Whole;
    }
    T = T <= 0.5 * Whole ? From + PickUpPlan(T, Most) : To - PickUpPlan(Whole - T, Most);
    return FMax(T - P, Seconds);
}

// The only reader of the rate itself: UpdatePose keeps it in Hurry for the speeds, the map's frame and the stop.
public function float HurryNow()
{
    local float Most;
    local float From;
    local float To;
    local float P;

    Most = HurryOf(TripPace);
    if (Most <= 1.0 || LiveTrip == ELiveTrip.LT_Spooling || !FastStretch(Trip, Leg, From, To))
    {
        return 1.0;
    }
    P = Trip.LegStart(Leg) + LegTime;
    P = FMax(FMin(P - From, To - P), 0.0);
    return FMin(Most, Sqrt(1.0 + 2.0 * (Most - 1.0) * P / HurrySeconds));
}

// The player's seconds from plan time P of R to its end at a pace. Holds and the clock's own eases are left out.
public function float TripSeconds(GalaxyMapNormandyRoute R, int Pace, float P)
{
    local float Most;
    local float From;
    local float To;
    local float Left;
    local float Whole;
    local int I;

    Left = FMax(R.PlanTime - P, 0.0);
    Most = HurryOf(Pace);
    if (Most <= 1.0)
    {
        return Left;
    }
    while (I < R.Legs.Length)
    {
        if (FastStretch(R, I, From, To) && P < To)
        {
            Left -= To - FMax(P, From);
            Left -= StretchSeconds(P, From, To, Most, Whole);
            Left += Whole;
        }
        // The next tunnel, then the first local leg after it.
        while (I < R.Legs.Length && R.Legs[I].FromCode == R.Legs[I].ToCode)
        {
            I++;
        }
        while (I < R.Legs.Length && R.Legs[I].FromCode != R.Legs[I].ToCode)
        {
            I++;
        }
    }
    return FMax(Left, 0.0);
}

public function AbortTransit(string Why)
{
    LegTime = TripSys == Trip.Legs[Leg].FromCode ? 0.0 : Trip.Legs[Leg].T;
    UpdatePose();
    Park(3, Why);
}

public function LegChanged()
{
    FrameFrom = Trip.Legs[Leg - 1].FromCode != Trip.Legs[Leg - 1].ToCode ? Trip.Legs[Leg].Centre : CurrentFrame();
    FrameTo = Trip.Legs[Leg].Centre;
    FrameT = 0.0;
    LiveLog("leg " $ (Leg - 1) $ " -> " $ Leg $ ": kind " $ Trip.Legs[Leg].Kind $ ", " $ Trip.Tenth(Trip.Legs[Leg].T)
        $ " s, " $ Trip.Tenth(Trip.Legs[Leg].Length) $ " units, subject "
        $ (Trip.Legs[Leg].Subject >= 0 ? string(Trip.Bodies[Trip.Legs[Leg].Subject].World) : "none"));
    WriteTrip("leg change");
}

// Map positions and pose markers are flat projections. ChartAt stays
// in the original course frame for the cockpit's three-dimensional solve.
public function Vector MapPosition(Vector P)
{
    local Vector Speed;

    P = FlightPlan.RotateFlat(P, FlightPlan.FrameAngle) + FlightPlan.Carry(FlightPlan.NowTime, Speed);
    P.Z = 0.0;
    return P;
}

public function UpdatePose()
{
    local Vector P;
    local Vector H;
    local float S;

    if (Trip == None || !Trip.PoseAt(Leg, LegTime, P, H, S))
    {
        bPose = FALSE;
        return;
    }
    bPose = TRUE;
    if (FlightPlan != None && !FlightPlan.bDeleteMe && FlightPlan.Route == Trip)
    {
        FlightPlan.Position(self);
        P = MapPosition(P);
        H = FlightPlan.RotateFlat(H, FlightPlan.FrameAngle);
    }
    PoseOffset = P;
    PoseHeading = H;
    PoseYaw = Trip.YawOf(H);
    Hurry = HurryNow();
    PoseSpeed = S * ClockRate * Hurry;
}

// Look along the same curve as the cockpit, even across a leg boundary.
// The far side of a tunnel is in another coordinate frame. Do not start
// steering for its heading before the actual change of system.
public function int MarkerAhead(float Ahead, int Nose)
{
    local Vector P;
    local Vector H;
    local float S;
    local float T;
    local int L;

    L = Leg;
    T = LegTime + Ahead;
    while (L + 1 < Trip.Legs.Length && T > Trip.Legs[L].T)
    {
        T -= Trip.Legs[L].T;
        L++;
    }
    if ((Trip.Legs[L].FromCode != Trip.Legs[L].ToCode && T >= Trip.Legs[L].T * 0.5
        && TripSys != Trip.Legs[L].ToCode) || !Trip.MarkerAt(L, T, P, H, S))
    {
        return Nose;
    }
    if (FlightPlan != None && !FlightPlan.bDeleteMe && L >= FlightPlan.FirstSection && L <= FlightPlan.LastSection)
    {
        H = FlightPlan.RotateFlat(H, FlightPlan.AngleAt(Trip.Legs[L].T0 + FMin(T, Trip.Legs[L].T)));
    }
    return Nose + WrapYaw(Trip.YawOf(H) - Nose);
}

public function int YawAhead(float Ahead)
{
    return MarkerAhead(Ahead, PoseYaw);
}

public function float LegFraction()
{
    if (Trip == None || Leg >= Trip.Legs.Length || Trip.Legs[Leg].T <= 0.0)
    {
        return 0.0;
    }
    return FClamp(LegTime / Trip.Legs[Leg].T, 0.0, 1.0);
}

public function Vector CurrentFrame()
{
    return FrameFrom + (FrameTo - FrameFrom) * Smooth(FrameT / FrameSeconds);
}

public function string PoseText()
{
    if (!bPose || Trip == None)
    {
        return "none";
    }
    return "leg " $ Leg $ "/" $ Trip.Legs.Length $ " kind " $ Trip.Legs[Leg].Kind $ " " $ Trip.Tenth(LegTime) $ "/"
        $ Trip.Tenth(Trip.Legs[Leg].T) $ " s (" $ Trip.Hundredth(LegFraction()) $ ") at " $ Trip.PointText(PoseOffset)
        $ " yaw " $ (float(Round(float(PoseYaw & 65535) * 3600.0 / 65536.0)) / 10.0) $ " deg, speed "
        $ Trip.Tenth(PoseSpeed) $ " u/s, clock " $ Trip.Hundredth(ClockRate) $ " -> " $ Trip.Hundredth(RateTo)
        $ (Hurry > 1.0 ? (" x" $ Trip.Hundredth(Hurry)) : "");
}

// ---- the lifecycle ---------------------------------------------------------------------------------------------------

// The only writer of LiveStart. Each change logs "Live: start old -> new (why)". LV_TableGone is final: no change
// leaves it.
public function SetLiveStart(ELiveStart NewStart, string Why)
{
    local ELiveStart OldStart;

    if (NewStart == LiveStart || LiveStart == ELiveStart.LV_TableGone)
    {
        return;
    }
    OldStart = LiveStart;
    LiveStart = NewStart;
    if (NewStart == ELiveStart.LV_TableGone)
    {
        if (MovingChart != None)
        {
            MovingChart.Release();
        }
        ReleasePlan(FALSE);
        SetRelayAudio(ERelayAudio.RLY_Off);
        Landing.Drop("the plot table was replaced");
    }
    LiveLog("start " $ GetEnum(Enum'ELiveStart', OldStart) $ " -> " $ GetEnum(Enum'ELiveStart', NewStart) $ " (" $ Why
        $ ")");
}

// The only writer of LiveTrip. Each change logs "Live: trip old -> new (why)" and does all its entry work: the
// contract block, the markers, the parked spot. Every transition to LT_None clears the contract (769 = 0, 770-779 0,
// 768 last), destroys the markers and frees the trip's tables. LT_Departing writes nothing (769 keeps 0 or 3);
// a departure from a park that never gets under way goes back to that park (EndDeparture), never to LT_None.
public function SetLiveTrip(ELiveTrip NewTrip, string Why)
{
    local ELiveTrip OldTrip;

    if (NewTrip == LiveTrip)
    {
        return;
    }
    OldTrip = LiveTrip;
    // Asked before the state changes: OwnsMap is the old state's. The map shows the park when the ship was on the trip's
    // pose last tick and the map is still at that view, or when plan mode held the ship on it (a departure that goes back
    // to its park). A Kismet pause takes the ship away, so neither holds in the first tick after one.
    bParkAway = NewTrip == ELiveTrip.LT_Parked && bMapPanel && !(bTripShown && OwnsMap())
        && !(PlanView.PlanStateInt() != 0 && bShipSpot);
    LiveTrip = NewTrip;
    if (!Flying())
    {
        CabinSpeed = 0.0;
    }
    if (!Flying() || NewTrip == ELiveTrip.LT_Stopping)
    {
        SetRelayAudio(ERelayAudio.RLY_Off);
    }
    StateTime = 0.0;
    TripWhy = Why;
    if (NewTrip == ELiveTrip.LT_Parked && (OldTrip == ELiveTrip.LT_Spooling || OldTrip == ELiveTrip.LT_Underway
        || OldTrip == ELiveTrip.LT_Held || OldTrip == ELiveTrip.LT_Stopping))
    {
        ParkArrivals++;
    }
    bDepartFromPark = NewTrip == ELiveTrip.LT_Departing && OldTrip == ELiveTrip.LT_Parked;
    LiveLog("trip " $ TripName(OldTrip) $ " -> " $ TripName(NewTrip) $ " (" $ Why $ ")");
    if (bParkAway)
    {
        LiveLog("parked while the open map did not show the trip (level " $ MapLevel $ ", world " $ MapWorld $ ", active "
            $ bMapActive $ "): the ship goes to the park at the map's next system view there, or at its next opening");
    }
    if (OldTrip == ELiveTrip.LT_Departing)
    {
        DropResumeLongest("the departure is over");
    }
    switch (NewTrip)
    {
        case ELiveTrip.LT_None:
            Arrival.Cancel(Why);
            Landing.Drop(Why);
            DestroyMarkers(Why);
            ClearContract(Why);
            ReleasePlan(FALSE);
            if (Trip != None)
            {
                Trip.Clear("the trip ended");
            }
            Trip = None;
            bResume = FALSE;
            ResumeState = 0;
            ResetClock();
            ParkKind = 0;
            break;
        case ELiveTrip.LT_Departing:
            ResetClock();
            break;
        case ELiveTrip.LT_Parked:
            DestroyMarkers(Why);
            ParkSystem = TripSys;
            WriteParked(Why);
            if (Trip != None)
            {
                Trip.Clear("parked");
            }
            Trip = None;
            ResetClock();
            break;
        default:
            if (OldTrip == ELiveTrip.LT_Departing)
            {
                StartFlying();
            }
            EnsureMarkers();
            UpdatePose();
            WriteTrip(Why);
            WriteMarkers();
            break;
    }
}

public function ResetClock()
{
    ClockRate = 0.0;
    Hurry = 1.0;
    HurryFrom = 0.0;
    RateFrom = 0.0;
    RateTo = 0.0;
    RateT = 0.0;
    bBlend = FALSE;
    bPose = FALSE;
    if (!bResume)
    {
        Leg = 0;
        LegTime = 0.0;
        bEaseIn = FALSE;
    }
}

// Departing to flying: the 45 watch, the display blend from the ship's spot on the open map, the framing point.
public function StartFlying()
{
    if (ContractMine("the confirmed flight") && EnsurePlan())
    {
        FlightPlan.Depart(self);
    }
    Watch45 = GetI(45);
    CheckpointAge = 0.0;
    PoseLogAge = 1.0;
    UpdatePose();
    bBlend = bMapActive && MapLevel == 3 && bShipSpot && MapWorld / 100 == TripSys / 100;
    BlendT = 0.0;
    BlendFrom = ShipSpotOffset;
    BlendYawFrom = ShipSpotYaw;
    FrameTo = Trip.Legs[Leg].Centre;
    FrameFrom = bBlend ? ShipSpotOffset : FrameTo;
    FrameT = 0.0;
    LiveLog("under way from leg " $ Leg $ " at " $ Trip.Tenth(LegTime) $ " s: " $ PoseText()
        $ (bBlend ? (", the map eases from the ship's spot " $ Trip.PointText(ShipSpotOffset)) : "") $ "; " $ Ints());
}

// A trip that reached the Citadel itself goes on to the dock, unless it was told to stop: then 769 is still 2, also for
// a saved trip that ends here. An undocked ship also parks beside it, but with no trip.
public function Park(int Kind, string Why)
{
    if (Trip != None && TripSys != TripOrigin / 100 * 100 && GetI(45) / 100 != TripSys / 100 && !Arrival.Pending())
    {
        Arrival.Arm(TripSys, TripOrigin);
    }
    if (Trip != None && Kind == 1 && TripDest == Landing.City && GetI(769) != 2)
    {
        Landing.Arm("the trip reached the Citadel");
    }
    ParkKind = Kind;
    ParkOffset = PoseOffset;
    ParkOffset.Z = 0.0;
    ParkYaw = PoseYaw & 65535;
    SetLiveTrip(ELiveTrip.LT_Parked, Why $ ", park kind " $ Kind $ " at "
        $ Class'GalaxyMapNormandyRoute'.static.PointText(ParkOffset));
}

// The contract gone with no trip state to leave (a refused resume): the same clear as LT_None.
public function EndContract(string Why)
{
    if (LiveTrip != ELiveTrip.LT_None)
    {
        SetLiveTrip(ELiveTrip.LT_None, Why);
        return;
    }
    Arrival.Cancel(Why);
    Landing.Drop(Why);
    LiveLog("contract ended (" $ Why $ ")");
    DestroyMarkers(Why);
    ClearContract(Why);
}

// ---- the contract --------------------------------------------------------------------------------------------------

public function bool GoingToRelay()
{
    return GalaxyMapNormandyCourse(Trip) != None && GalaxyMapNormandyCourse(Trip).bRelayGoal;
}

public function int DestinationPark()
{
    return GoingToRelay() ? 2 : (Trip.bStarDest ? 3 : 1);
}

public function bool MoreJumps()
{
    local int I;
    for (I = Leg; Flying() && Trip != None && I < Trip.Legs.Length; I++)
    {
        if (Trip.Legs[I].Kind == 4)
        {
            return TRUE;
        }
    }
    return FALSE;
}

public function int Flags(int Legs)
{
    local int F;

    if (TripDest % 100 != 0)
    {
        F = F | 1;
    }
    if (LiveTrip == ELiveTrip.LT_Spooling)
    {
        F = F | 16;
    }
    if (Landing.Promised())
    {
        F = F | 4;
    }
    if (Arrival.Pending())
    {
        F = F | 8;
    }
    if (Trip != None && GalaxyMapNormandyCourse(Trip) != None && GalaxyMapNormandyCourse(Trip).bOriginalLinks)
    {
        F = F | 2;
    }
    if (Flying() && GoingToRelay())
    {
        F = F | 64;
    }
    if (MoreJumps())
    {
        F = F | 32;
    }
    if (Flying() && Trip != None && Trip.bCloseTransfer)
    {
        F = F | 128;
    }
    return F | (PaceByte(TripPace) << 8) | (Clamp(Legs, 0, 255) << 16);
}

// The seconds of the trip after its current leg, whole, 0 to 127 (779 bits 24-30: a resume that re-plans
// knows the time to go without the re-plan's own last leg).
public function int AfterLeg()
{
    local float S;
    local int I;

    for (I = Leg + 1; I < Trip.Legs.Length; I++)
    {
        S += Trip.Legs[I].T;
    }
    return Clamp(Round(S), 0, 127);
}

public function int Bump(BioGlobalVariableTable G)
{
    Serial = G.GetInt(768) + 1;
    if (FlightPlan != None && !FlightPlan.bDeleteMe && G.GetInt(769) != 0)
    {
        FlightPlan.SaveRecord(G, Serial);
        if (LiveTrip == ELiveTrip.LT_Parked)
        {
            FlightPlan.Serial = Serial;
        }
    }
    else
    {
        Class'GalaxyMapNormandyFlightPlan'.static.Forget(G);
    }
    G.SetInt(768, Serial);
    CheckpointAge = 0.0;
    return Serial;
}

// Whether the contract in the plot is still this object's: 768 is the serial of its own last write (Bump), or the one
// it took at FirstTick or Set Course. Else another writer moved it (an old director's object after an in-session load
// that never saw the cleared table, or a hand edit): What is left as it is, with one line, and nothing else changes
// here. Never after LV_TableGone: the table is another game's (its line was logged once, by SetLiveStart).
public function bool ContractMine(string What)
{
    local int Now768;

    if (LiveStart == ELiveStart.LV_TableGone)
    {
        return FALSE;
    }
    Now768 = GetI(768);
    if (Now768 == Serial)
    {
        bNotMineLogged = FALSE;
        return TRUE;
    }
    if (!bNotMineLogged || Now768 != NotMineLogged)
    {
        bNotMineLogged = TRUE;
        NotMineLogged = Now768;
        LiveLog("contract not mine (768 " $ Now768 $ ", mine " $ Serial $ "): " $ What $ " left as it is");
    }
    return FALSE;
}

// A trip block (769 = 1 underway, Spooling and Held included, or 2 stopping). TRUE when it was written.
public function bool WriteTrip(string Why)
{
    local BioGlobalVariableTable G;
    local LTLeg L;

    G = Globals();
    if (G == None || Trip == None || Leg >= Trip.Legs.Length || !ContractMine("the trip block (" $ Why $ ")"))
    {
        return FALSE;
    }
    L = Trip.Legs[Leg];
    G.SetInt(769, LiveTrip == ELiveTrip.LT_Stopping ? 2 : 1);
    G.SetInt(770, TripOrigin);
    G.SetInt(771, TripDest);
    G.SetInt(772, Leg);
    G.SetInt(773, L.Kind);
    G.SetInt(774, L.FromCode);
    G.SetInt(775, L.ToCode);
    if (L.FromCode != L.ToCode)
    {
        G.SetInt(776, TripSys == L.ToCode ? Clamp(Round(LegFraction() * 10000.0), 5000, 10000)
            : Clamp(Round(LegFraction() * 10000.0), 0, 4999));
    }
    else
    {
        G.SetInt(776, Clamp(Round(LegFraction() * 10000.0), 0, 10000));
    }
    G.SetInt(777, Round(L.T * 10.0));
    G.SetInt(778, ContractVersion);
    G.SetInt(779, Flags(Trip.Legs.Length) | (AfterLeg() << 24));
    Bump(G);
    if (Why != "checkpoint")
    {
        LiveLog("contract " $ Why $ ": " $ Ints());
    }
    return TRUE;
}

// A parked block (769 = 3): 772 the nose yaw, 774 the system, 775 the park kind, 776 and 777 the spot in tenths.
public function WriteParked(string Why)
{
    local BioGlobalVariableTable G;

    G = Globals();
    if (G == None || !ContractMine("the parked block (" $ Why $ ")"))
    {
        return;
    }
    if (EnsurePlan())
    {
        FlightPlan.Arrive(self);
    }
    G.SetInt(769, 3);
    G.SetInt(770, TripOrigin);
    G.SetInt(771, TripDest);
    G.SetInt(772, ParkYaw & 65535);
    G.SetInt(773, 0);
    G.SetInt(774, ParkSystem);
    G.SetInt(775, ParkKind);
    G.SetInt(776, Round(ParkOffset.X * 10.0));
    G.SetInt(777, Round(ParkOffset.Y * 10.0));
    G.SetInt(778, ContractVersion);
    G.SetInt(779, Flags(0));
    Bump(G);
    LiveLog("contract parked (" $ Why $ "): " $ Ints());
}

public function ClearContract(string Why)
{
    local BioGlobalVariableTable G;
    local int Id;
    local int Day;
    local bool bHasDate;

    G = Globals();
    if (G == None || !ContractMine("the clear (" $ Why $ ")"))
    {
        return;
    }
    Day = Calendar();
    // Midnight is a valid departure date too.
    bHasDate = FlightPlan != None && !FlightPlan.bDeleteMe && FlightPlan.bLunar && FlightPlan.SystemCode == 30100;
    ReleasePlan(FALSE);
    Class'GalaxyMapNormandyFlightPlan'.static.Forget(G);
    for (Id = 769; Id <= 779; Id++)
    {
        G.SetInt(Id, 0);
    }
    if (Day > 0 || bHasDate)
    {
        G.SetInt(763, Day);
        G.SetInt(767, 3);
        G.SetInt(760, Class'GalaxyMapNormandyFlightPlan'.static.Stamp(Serial + 1));
    }
    Bump(G);
    LiveLog("contract cleared (" $ Why $ "): " $ Ints());
}

// The optional course and clock live in the current world, like the two
// markers. The old markers and the saved trip stay usable on their own.
public function bool EnsurePlan()
{
    local GalaxyMapNormandyFlightPlan Candidate;

    if (FlightPlan != None && !FlightPlan.bDeleteMe)
    {
        return TRUE;
    }
    if (!PilotAnswers())
    {
        return FALSE;
    }
    foreach Director.DynamicActors(Class'GalaxyMapNormandyFlightPlan', Candidate)
    {
        if (!Candidate.bDeleteMe && Candidate.Matches(Globals()))
        {
            FlightPlan = Candidate;
            return TRUE;
        }
    }
    FlightPlan = Director.Spawn(Class'GalaxyMapNormandyFlightPlan', None, 'GMN_FlightPlan', Director.Location,
        rot(0,0,0), , , TRUE);
    return FlightPlan != None;
}

public function ReleasePlan(bool bHandoff)
{
    if (FlightPlan != None && !FlightPlan.bDeleteMe)
    {
        if (!bHandoff)
        {
            FlightPlan.SetRecord(EFlightRecord.FR_Empty);
        }
        else if (FlightPlan.Route != None)
        {
            FlightPlan.SetRecord(EFlightRecord.FR_Away);
        }
    }
    FlightPlan = None;
}

// ---- the markers ---------------------------------------------------------------------------------------------------

public function DynamicSMActor_Spawnable SpawnMarker(Name MarkerTag)
{
    local DynamicSMActor_Spawnable Marker;
    local Rotator NoTurn;

    // No owner at the spawn (the game puts an actor in its owner's level: the director's own level otherwise), then
    // the director as owner, which the contract's readers check.
    Marker = DynamicSMActor_Spawnable(Director.Spawn(Class'DynamicSMActor_Spawnable', None, MarkerTag, vect(0.0, 0.0, 0.0),
        NoTurn, , , TRUE));
    if (Marker == None)
    {
        LiveLog("marker " $ MarkerTag $ " could not be spawned");
        return None;
    }
    Marker.SetOwner(Director);
    Marker.SetCollision(FALSE, FALSE, FALSE);
    Marker.SetHidden(TRUE);
    Marker.SetPhysics(EPhysics.PHYS_None);
    if (Marker.LightEnvironment != None)
    {
        Marker.LightEnvironment.SetEnabled(FALSE);
    }
    Marker.SetDrawScale3D(vect(1.0, 1.0, 1.0));
    LiveLog("marker " $ MarkerText(Marker) $ " spawned; the director's level is " $ PathName(Director.Outer)
        $ (Marker.Outer == Director.Outer ? " (THE SAME LEVEL: the spawn did not move it)" : ""));
    return Marker;
}

public function string MarkerText(Actor Marker)
{
    if (Marker == None)
    {
        return "None";
    }
    return PathName(Marker) $ " tag " $ Marker.Tag $ " owner " $ (Marker.Owner == None ? "None" : PathName(Marker.Owner))
        $ " level " $ PathName(Marker.Outer);
}

public function EnsureMarkers()
{
    if (PoseMarker == None || PoseMarker.bDeleteMe)
    {
        PoseMarker = SpawnMarker(PoseTag);
    }
    if (SubjectMarker == None || SubjectMarker.bDeleteMe)
    {
        SubjectMarker = SpawnMarker(SubjectTag);
    }
}

public function DestroyMarkers(string Why)
{
    if (PoseMarker == None && SubjectMarker == None)
    {
        return;
    }
    if (PoseMarker != None && !PoseMarker.bDeleteMe)
    {
        PoseMarker.Destroy();
    }
    if (SubjectMarker != None && !SubjectMarker.bDeleteMe)
    {
        SubjectMarker.Destroy();
    }
    PoseMarker = None;
    SubjectMarker = None;
    LiveLog("markers destroyed (" $ Why $ ")");
}

// Both markers each flying tick, after any contract write of the tick (their serial is 768's).
// The position and speed describe travel. Yaw is where the bow points.
// A reader that needs the direction of drift can difference positions
// within one system, resetting after a cut or a lost marker.
public function WriteMarkers(optional bool bStill)
{
    local LTLeg L;
    local Vector V;
    local Rotator R;
    local GalaxyMapNormandyCourse C;
    local Vector H;
    local float Grab;
    local float Speed;
    local int Nose;
    local int Row;
    local int Role;
    local int Index;

    if (Trip == None || !bPose || Leg >= Trip.Legs.Length)
    {
        return;
    }
    L = Trip.Legs[Leg];
    if (!Trip.MarkerAt(Leg, LegTime, V, H, Speed))
    {
        return;
    }
    if (FlightPlan != None && !FlightPlan.bDeleteMe && FlightPlan.Route == Trip)
    {
        V = MapPosition(V);
        H = FlightPlan.RotateFlat(H, FlightPlan.FrameAngle);
    }
    Nose = Trip.YawOf(H);
    if (PoseMarker != None && !PoseMarker.bDeleteMe)
    {
        V.Z = 0.0;
        PoseMarker.SetLocation(V);
        R.Yaw = Nose & 65535;
        PoseMarker.SetRotation(R);
        PoseMarker.Velocity.X = float(TripSys);
        PoseMarker.Velocity.Y = LegFraction();
        PoseMarker.Velocity.Z = bStill || Arrival.Holding() || LegTime >= L.T ? 0.0 : Speed * ClockRate * Hurry;
        PoseMarker.Acceleration.X = float(Leg);
        PoseMarker.Acceleration.Y = float(L.Kind);
        PoseMarker.Acceleration.Z = float(Serial);
    }
    if (SubjectMarker != None && !SubjectMarker.bDeleteMe)
    {
        V = vect(0.0, 0.0, 0.0);
        Role = L.SubjectRole;
        C = GalaxyMapNormandyCourse(Trip);
        if (C != None && C.RelaySubject(Leg, TripSys, LegFraction(), V, H, Grab))
        {
            Row = -1;
            Role = 3;
            R.Yaw = Trip.YawOf(H);
            SubjectMarker.SetRotation(R);
        }
        else if (C != None && Role == 1)
        {
            Row = C.OriginRow;
            V = C.OriginAt;
        }
        else if (L.Subject >= 0)
        {
            Row = Trip.Bodies[L.Subject].RowId;
            V = Trip.BodyPos(L.Subject);
        }
        if (Row > 0 && FlightPlan != None && !FlightPlan.bDeleteMe && FlightPlan.bCelestial)
        {
            Index = FlightPlan.RowIndex(Row);
            if (Index >= 0)
            {
                V = FlightPlan.AtTime(Index, FlightPlan.Calendar());
                V.Z = 0.0;
            }
            else
            {
                V = FlightPlan.RotateFlat(V, FlightPlan.NowTime * float(Role == 1 ? FlightPlan.OriginTurns : FlightPlan.TargetTurns) / 240.0);
            }
        }
        if (SubjectMarker.Location != V)
        {
            SubjectMarker.SetLocation(V);
        }
        SubjectMarker.Velocity.X = float(Row);
        SubjectMarker.Velocity.Y = float(Role);
        SubjectMarker.Velocity.Z = float(L.FromCode == L.ToCode ? 0 : L.ToCode);
        SubjectMarker.Acceleration.X = Now();
        SubjectMarker.Acceleration.Y = Grab;
        SubjectMarker.Acceleration.Z = float(MarkerAhead(1.0, Nose));
    }
    if (FlightPlan != None && !FlightPlan.bDeleteMe)
    {
        FlightPlan.Publish(self);
    }
}

// ---- the first tick: reconcile and resume -------------------------------------------------------------------------

public function FirstTick()
{
    local int State;
    local int LegAt;
    local float Fraction;
    local float Elapsed;
    local bool bAdopted;

    // The grace window for 45 := 13 starts with the table this object starts on, and the contract in it is this object's
    // from now on (the old director's last write, or the save's).
    BornTime = Now();
    Serial = GetI(768);
    bAdopted = Reconcile(LegAt, Fraction, Elapsed);
    TakeHandoff(bAdopted);
    State = GetI(769);
    if (State == 0)
    {
        // A return in the Mako goes straight back to the Normandy.
        // Unlike a port there is no undocking event. Both world fields
        // still point at Luna. Start the new orbit on the saved date
        // before the windows are shown, even if the map stays closed.
        if (GetI(13) == 30110 && GetI(45) == 30110 && LunarReady())
        {
            OrbitAfterLanding(30110, 30110);
        }
        return;
    }
    if (GetI(778) != ContractVersion)
    {
        EndContract("contract version " $ GetI(778) $ " is not " $ ContractVersion);
        return;
    }
    if ((GetI(779) & 8) != 0)
    {
        Arrival.Arm(GetI(13) / 100 * 100, GetI(770));
    }
    if (State == 3)
    {
        if ((GetI(779) & 4) != 0)
        {
            Landing.Arm("the contract's landing");
        }
        ResumeParked("the contract's parked trip");
    }
    else if (State == 1 || State == 2)
    {
        ResumeTrip(bAdopted, LegAt, Fraction, Elapsed);
    }
    else
    {
        EndContract("769 is " $ State $ ", no state of version 1");
    }
}

// 7.7 steps 1-3: the markers of another director (an elevator ride, a stream-out with no load) read and destroyed;
// TRUE with the leg, its fraction and the seconds since that director's last tick when they belong to the trip in the
// contract.
public function bool Reconcile(out int LegAt, out float Fraction, out float Elapsed)
{
    local DynamicSMActor_Spawnable A;
    local array<DynamicSMActor_Spawnable> Foreign;
    local float LastTick;
    local int PoseSerial;
    local int State;
    local int I;
    local bool bP;
    local bool bS;

    foreach Director.DynamicActors(Class'DynamicSMActor_Spawnable', A)
    {
        if ((A.Tag != PoseTag && A.Tag != SubjectTag) || A == PoseMarker || A == SubjectMarker || A.Owner == Director)
        {
            continue;
        }
        Foreign[Foreign.Length] = A;
        LiveLog("reconcile: a marker of another director: " $ MarkerText(A) $ ", Location " $ A.Location $ " Velocity "
            $ A.Velocity $ " Acceleration " $ A.Acceleration);
        if (A.Tag == PoseTag)
        {
            bP = TRUE;
            PoseSerial = Round(A.Acceleration.Z);
            LegAt = Round(A.Acceleration.X);
            Fraction = A.Velocity.Y;
        }
        else
        {
            bS = TRUE;
            LastTick = A.Acceleration.X;
        }
    }
    for (I = 0; I < Foreign.Length; I++)
    {
        if (!Foreign[I].bDeleteMe)
        {
            Foreign[I].Destroy();
        }
    }
    State = GetI(769);
    if (bP && bS && (State == 1 || State == 2) && PoseSerial == GetI(768) && LastTick <= Now())
    {
        Elapsed = Now() - LastTick;
        LiveLog("reconcile: adopted the trip at leg " $ LegAt $ ", fraction " $ Fraction $ ", " $ Elapsed
            $ " s after the old director's last tick");
        return TRUE;
    }
    if (Foreign.Length > 0)
    {
        LiveLog("reconcile: destroyed " $ Foreign.Length $ " markers, none adopted (769 " $ State $ ", serial "
            $ PoseSerial $ " / " $ GetI(768) $ ")");
    }
    return FALSE;
}

// A parked trip, kept while int 13 is still in the parked system and the ship is not docked (a park made while
// docked, by a build before the docked refusal, would show the ship away from the dock it is at). Also a departure from
// that park that did not get under way (EndDeparture).
public function ResumeParked(string Why)
{
    local int W;
    local string Docked;

    W = GetI(13);
    if (W / 100 * 100 != GetI(774))
    {
        EndContract("int 13 is " $ W $ ", the trip parked in " $ GetI(774));
        return;
    }
    Docked = DockedWhy();
    if (Docked != "")
    {
        EndContract(Docked $ ": the park in " $ GetI(774) $ " is not kept");
        return;
    }
    TripOrigin = GetI(770);
    TripDest = GetI(771);
    TripSys = GetI(774);
    TripPace = PaceOfByte((GetI(779) >> 8) & 255);
    ParkKind = GetI(775);
    ParkYaw = GetI(772) & 65535;
    ParkOffset.X = float(GetI(776)) / 10.0;
    ParkOffset.Y = float(GetI(777)) / 10.0;
    ParkOffset.Z = 0.0;
    ExpectedWorld = W;
    SetLiveTrip(ELiveTrip.LT_Parked, Why $ " (park kind " $ ParkKind $ " in " $ TripSys $ ")");
}

// A trip under way, re-planned from its canonical start (770's orbit) and resumed where the contract (or the
// adopted marker) left it. A free-start trip (770 a system code) adopted from a director that went is re-planned from the
// spot it was planned from (the handoff), so it matches the same way. A moving-system save also has that point.
// With neither source available it is re-planned from the first resume spot (ResumeSpotShare widest orbits
// out on the destination's bearing turned ResumeSpotTurnDeg, facing the star), then from the next ones while the plan
// is too short, and goes on at the time the saved trip had to go (ApplyResume).
public function ResumeTrip(bool bAdopted, int LegAt, float Fraction, float Elapsed)
{
    local Vector At;
    local int Yaw;
    local int W;
    local int Expected;
    local bool bOrbit;
    local bool bLoaded;

    W = GetI(13);
    Expected = GetI(774);
    if ((GetI(773) == 3 || GetI(773) == 4) && GetI(776) >= 5000)
    {
        Expected = GetI(775);
    }
    if (W / 100 * 100 != Expected / 100 * 100)
    {
        EndContract("int 13 is " $ W $ ", the trip expected " $ Expected);
        return;
    }
    if (DockedWhy() != "")
    {
        EndContract(DockedWhy() $ ": no trip flies from a dock");
        return;
    }
    ResumeLeg = bAdopted ? LegAt : GetI(772);
    ResumeProgress = bAdopted ? FClamp(Fraction, 0.0, 1.0) : float(GetI(776)) / 10000.0;
    ResumeElapsed = bAdopted ? Elapsed : 0.0;
    ResumeKind = GetI(773);
    ResumeFrom = GetI(774);
    ResumeTo = GetI(775);
    ResumeLegs = (GetI(779) >> 16) & 255;
    ResumeAfter = (GetI(779) >> 24) & 127;
    ResumeLegT = float(GetI(777)) / 10.0;
    TripOrigin = GetI(770);
    TripDest = GetI(771);
    TripSys = Expected / 100 * 100;
    TripPace = PaceOfByte((GetI(779) >> 8) & 255);
    if (TripPace <= 0)
    {
        TripPace = PacePct;
    }
    ExpectedWorld = W;
    Trip = NewRoute(TripOrigin, TripDest, (GetI(779) & 64) != 0);
    // Keep the duration the player confirmed, including an old save
    // loaded with a different version of the cockpit.
    Trip.bCloseTransfer = (GetI(779) & 128) != 0;
    Trip.bCelestial = SolarReady() && Class'GalaxyMapNormandyFlightPlan'.static.SavedSky(Globals());
    Trip.bLunar = Trip.bCelestial && bHasLunar && Class'GalaxyMapNormandyFlightPlan'.static.LunarSave(GetI(767));
    Trip.Epoch = Trip.bCelestial ? GetI(763) : 0;
    bOrbit = TripOrigin % 100 != 0;
    bResumeEntry = FALSE;
    bLoaded = Trip.LoadSystem(TripOrigin / 100 * 100);
    if (!bOrbit && Trip.bCelestial && Class'GalaxyMapNormandyFlightPlan'.static.FreeSave(GetI(767)))
    {
        At = Class'GalaxyMapNormandyFlightPlan'.static.SavedPoint(Globals());
        Yaw = GetI(762) & 65535;
    }
    else if (!bOrbit && bAdopted && bResumeHandoff)
    {
        At = ResumeAt;
        Yaw = ResumeYaw;
    }
    else if (!bOrbit && bLoaded)
    {
        ResumeSpot = 0;
        ResumeSpotAt(Trip, ResumeSpot, At, Yaw);
        // Beyond the first system, each segment is deterministic even for a free start.
        bResumeEntry = GalaxyMapNormandyCourse(Trip) == None;
    }
    At.Z = 0.0;
    GiveRelay(Trip);
    if (!Trip.Begin(TripOrigin / 100 * 100, PlanPercent(TripPace), bOrbit, TripOrigin, At, Yaw, TripDest))
    {
        EndContract("the saved trip cannot be planned again: " $ Trip.Problem);
        Trip = None;
        return;
    }
    bTripFree = !bOrbit;
    TripAt = At;
    TripYaw = Yaw;
    bResume = TRUE;
    ResumeState = GetI(769);
    SetLiveTrip(ELiveTrip.LT_Departing, (bAdopted ? "a trip adopted from another director" : "a trip in the contract")
        $ ": " $ TripOrigin $ " -> " $ TripDest $ ", leg " $ ResumeLeg $ " at " $ ResumeProgress
        $ (bOrbit ? "" : (bResumeEntry ? (", a free start with no start point kept: from the entry spot "
            $ Trip.PointText(At) $ ", on at the saved time to go") : (", a free start: from the spot it was planned from "
            $ Trip.PointText(At)))));
}

// The free start the last director left (DirectorGone, LiveBase's default object), taken only with the trip its markers
// carried (an adoption at that 768, to the same 771), and cleared either way.
public function TakeHandoff(bool bAdopted)
{
    local int S;

    S = Class'GalaxyMapNormandyLiveBase'.default.HandoffSerial;
    bResumeHandoff = bAdopted && S != 0 && S == GetI(768) && Class'GalaxyMapNormandyLiveBase'.default.HandoffDest == GetI(771);
    if (bResumeHandoff)
    {
        ResumeAt = Class'GalaxyMapNormandyLiveBase'.default.HandoffAt;
        ResumeYaw = Class'GalaxyMapNormandyLiveBase'.default.HandoffYaw;
        LiveLog("reconcile: the trip's free start came with it: " $ Class'GalaxyMapNormandyRoute'.static.PointText(ResumeAt)
            $ ", nose " $ (float(Round(float(ResumeYaw & 65535) * 3600.0 / 65536.0)) / 10.0) $ " deg");
    }
    else if (S != 0)
    {
        LiveLog("reconcile: a free start left at serial " $ S $ " is not this trip's (768 " $ GetI(768) $ ", adopted "
            $ bAdopted $ "): dropped");
    }
    Class'GalaxyMapNormandyLiveBase'.default.HandoffSerial = 0;
}

// DirectorGone: a free-start trip in flight leaves its start for the next director, tied to the serial its markers carry
// (WriteMarkers ran just before); anything else leaves none.
public function WriteHandoff()
{
    if (!Flying() || !bTripFree || !bPose || Trip == None)
    {
        Class'GalaxyMapNormandyLiveBase'.default.HandoffSerial = 0;
        return;
    }
    Class'GalaxyMapNormandyLiveBase'.default.HandoffSerial = Serial;
    Class'GalaxyMapNormandyLiveBase'.default.HandoffDest = TripDest;
    Class'GalaxyMapNormandyLiveBase'.default.HandoffAt = TripAt;
    Class'GalaxyMapNormandyLiveBase'.default.HandoffYaw = TripYaw;
    LiveLog("the trip's free start left for the next director at serial " $ Serial $ ": "
        $ Class'GalaxyMapNormandyRoute'.static.PointText(TripAt));
}

// The relay R's turns keep off: where R's own system (loaded) has it with the planets at R's date, as the plan's preview
// and the cockpit place it. Known with the map closed too, so a trip planned again after a load takes the same path.
public function GiveRelay(GalaxyMapNormandyRoute R)
{
    local Vector P;
    local float Share;
    local int Bearing;
    local bool bRelay;

    bRelay = Chart.Ready() && Chart.RelayAt(R, P, Bearing, Share);
    R.SetRelayKeep(bRelay, P, RelayHover);
}

// Resume spot I of a free start after a load (ResumeSpotShare, ResumeSpotTurnDeg), in R's system (loaded): the point and
// the nose yaw (facing the star).
public function ResumeSpotAt(GalaxyMapNormandyRoute R, int I, out Vector At, out int Yaw)
{
    local Vector D;
    local int Body;

    I = Clamp(I, 0, Max(ResumeSpotShare.Length, 1) - 1);
    Body = R.BodyOfWorld(TripDest);
    D = Body >= 0 ? R.BodyPos(Body) : vect(1.0, 0.0, 0.0);
    At = R.Rot2(R.Unit2(D), I < ResumeSpotTurnDeg.Length ? ResumeSpotTurnDeg[I] : -20.0)
        * ((I < ResumeSpotShare.Length ? ResumeSpotShare[I] : 1.25) * R.ShownOrbit);
    At.Z = 0.0;
    Yaw = R.YawOf(-At);
}

// The saved trip's time to go: the rest of the saved leg (777 and 776), plus, for a leg that was not the last, the
// seconds after it (779 bits 24-30). A save from a build before that field has 0 there: the re-plan's last leg stands
// in (the arrival), and the log says so.
public function float ResumeToGo()
{
    local float ToGo;

    ToGo = (1.0 - ResumeProgress) * ResumeLegT;
    if (ResumeLeg < ResumeLegs - 1)
    {
        if (ResumeAfter > 0)
        {
            ToGo += float(ResumeAfter);
        }
        else if (Trip.Legs.Length > 1)
        {
            ToGo += Trip.Legs[Trip.Legs.Length - 1].T;
            LiveLog("resume: the save holds no seconds after leg " $ ResumeLeg $ " (779 bits 24-30 are 0, a save from "
                $ "an older build): the re-plan's last leg " $ Trip.Tenth(Trip.Legs[Trip.Legs.Length - 1].T)
                $ " s stands in");
        }
    }
    return ToGo;
}

public static function float PlanTotal(GalaxyMapNormandyRoute R)
{
    local float Total;
    local int I;

    for (I = 0; I < R.Legs.Length; I++)
    {
        Total += R.Legs[I].T;
    }
    return Total;
}

// The longest re-plan kept while the resume spots are tried, let go (a way out of LT_Departing, the director gone, or
// the resume decided).
public function DropResumeLongest(string Why)
{
    if (ResumeLongest != None)
    {
        if (ResumeLongest != Trip)
        {
            ResumeLongest.Clear(Why);
        }
        ResumeLongest = None;
    }
}

// A free start after a load whose re-plan from ResumeSpot is too short for the saved time to go: kept when it is the
// longest so far, and the next spot planned (TRUE: Trip is planning it). FALSE when no spot is left (or the next cannot
// be planned): Trip is then the longest re-plan, its spot in ResumeSpot.
public function bool NextResumeSpot(float Want)
{
    local GalaxyMapNormandyRoute R;
    local Vector At;
    local int Yaw;
    local float Total;

    Total = PlanTotal(Trip);
    if (ResumeLongest == None || Total > PlanTotal(ResumeLongest))
    {
        DropResumeLongest("a longer re-plan");
        ResumeLongest = Trip;
        ResumeLongestSpot = ResumeSpot;
    }
    while (ResumeSpot + 1 < ResumeSpotShare.Length)
    {
        ResumeSpot++;
        R = new (self) Class'GalaxyMapNormandyRoute';
        if (R.LoadSystem(TripSys))
        {
            ResumeSpotAt(R, ResumeSpot, At, Yaw);
            GiveRelay(R);
            if (R.Begin(TripSys, PlanPercent(TripPace), FALSE, TripOrigin, At, Yaw, TripDest))
            {
                LiveLog("resume: the re-plan from spot " $ (ResumeSpot - 1) $ " is " $ Trip.Tenth(Total) $ " s, under the "
                    $ Trip.Tenth(Want) $ " s the saved time to go wants: again from spot " $ ResumeSpot $ " "
                    $ R.PointText(At));
                if (Trip != ResumeLongest)
                {
                    Trip.Clear("a shorter re-plan");
                }
                Trip = R;
                TripAt = At;
                TripYaw = Yaw;
                return TRUE;
            }
            LiveLog("resume: spot " $ ResumeSpot $ " " $ R.PointText(At) $ " cannot be planned: " $ R.Problem);
        }
        R.Clear("not planned");
    }
    if (Trip != ResumeLongest)
    {
        Trip.Clear("a shorter re-plan");
    }
    Trip = ResumeLongest;
    ResumeLongest = None;
    ResumeSpot = ResumeLongestSpot;
    ResumeSpotAt(Trip, ResumeSpot, TripAt, TripYaw);
    return FALSE;
}

// The resume plan is ready: start at the saved leg when the plan matches (same kind, from, to and leg count). A re-plan
// that does not match goes on at the time the saved trip had to go (ResumeToGo), so the ship is as far from its
// destination as it was, never back at the start; only with no saved leg time does it start at leg 0. A free start after
// a load (bResumeEntry) is re-planned from the resume spots in turn until a plan holds that time (NextResumeSpot: FALSE
// is returned while one plans); none does: the longest flies from its start, and the log says how short it is. The time
// sought is half the ease-in short of the time to go (the clock's smoothstep over EaseInSeconds moves the plan half that
// far), so the wall clock keeps the saved time. The ship is never slowed to make up time. The reconcile's elapsed time
// fast-forwards it; then the ease-in. FALSE when it parked or ended instead, or while a re-plan is planning.
public function bool ApplyResume()
{
    local float Ahead;
    local float ToGo;
    local float Want;
    local float Total;
    local float T;
    local string Note;

    if (!bResumeEntry && ResumeLegs == Trip.Legs.Length && ResumeLeg >= 0 && ResumeLeg < Trip.Legs.Length
        && Trip.Legs[ResumeLeg].Kind == ResumeKind && Trip.Legs[ResumeLeg].FromCode == ResumeFrom
        && Trip.Legs[ResumeLeg].ToCode == ResumeTo)
    {
        bResume = FALSE;
        Leg = ResumeLeg;
        LegTime = ResumeProgress * Trip.Legs[Leg].T;
        LiveLog("resume: leg " $ Leg $ " at " $ Trip.Tenth(LegTime) $ " s matches the saved trip");
    }
    else if (GalaxyMapNormandyCourse(Trip) != None)
    {
        // A missing chart or changed system cannot move a save to a different side of a jump.
        EndContract("the saved route has changed");
        return FALSE;
    }
    else if (ResumeLegT > 0.0 && ResumeLeg >= 0 && ResumeLeg < ResumeLegs)
    {
        ToGo = ResumeToGo();
        Want = ToGo - 0.5 * EaseInSeconds;
        Total = PlanTotal(Trip);
        if (bResumeEntry && Total < Want - ResumeSlack)
        {
            if (NextResumeSpot(Want))
            {
                return FALSE;
            }
            Total = PlanTotal(Trip);
            Note = "; no spot holds it: the longest re-plan (spot " $ ResumeSpot $ ") is " $ Trip.Tenth(Want - Total)
                $ " s short, flown from its start";
        }
        DropResumeLongest("the resume is decided");
        bResume = FALSE;
        T = FClamp(Total - Want, 0.0, Total);
        SeekTrip(T);
        LiveLog("resume: " $ (bResumeEntry ? ("a free start re-planned from resume spot " $ ResumeSpot $ " "
                $ Trip.PointText(TripAt))
            : ("the plan does not match the saved trip (leg " $ ResumeLeg $ " kind " $ ResumeKind $ " of " $ ResumeLegs
                $ "; " $ Trip.Legs.Length $ " legs now)")) $ ": the saved trip had " $ Trip.Tenth(ToGo) $ " s to go (leg "
            $ ResumeLeg $ " of " $ ResumeLegs $ " at " $ ResumeProgress $ " of " $ Trip.Tenth(ResumeLegT) $ " s, then "
            $ ResumeAfter $ " s), the re-plan " $ Trip.Tenth(Total) $ " s: on at " $ Trip.Tenth(T) $ " s, leg " $ Leg
            $ " at " $ Trip.Tenth(LegTime) $ " s, " $ Trip.Tenth(Total - T + 0.5 * EaseInSeconds) $ " s left with the "
            $ "ease-in" $ Note);
    }
    else
    {
        bResume = FALSE;
        Leg = 0;
        LegTime = 0.0;
        LiveLog("resume: the plan does not match the saved trip (leg " $ ResumeLeg $ " kind " $ ResumeKind $ " of "
            $ ResumeLegs $ "; " $ Trip.Legs.Length $ " legs now) and no leg time was saved (777 " $ GetI(777) $ "): from leg 0");
    }
    if (ResumeElapsed > FastForwardMin && GalaxyMapNormandyCourse(Trip) == None)
    {
        Ahead = PlanAhead(ResumeElapsed);
        LegTime += Ahead;
        while (Leg + 1 < Trip.Legs.Length && LegTime >= Trip.Legs[Leg].T)
        {
            LegTime -= Trip.Legs[Leg].T;
            Leg++;
        }
        LiveLog("resume: fast-forwarded " $ Trip.Tenth(Ahead) $ " s of the plan to leg " $ Leg $ " at " $ Trip.Tenth(LegTime) $ " s");
        if (LegTime >= Trip.Legs[Leg].T)
        {
            LegTime = Trip.Legs[Leg].T;
            UpdatePose();
            ResumeState = 0;
            Park(DestinationPark(), "the trip ended while the director was away");
            return FALSE;
        }
    }
    bEaseIn = TRUE;
    return TRUE;
}

// The trip at time T of its plan: the leg and the time into it.
public function SeekTrip(float T)
{
    Leg = 0;
    while (Leg + 1 < Trip.Legs.Length && T >= Trip.Legs[Leg].T)
    {
        T -= Trip.Legs[Leg].T;
        Leg++;
    }
    LegTime = FClamp(T, 0.0, Trip.Legs[Leg].T);
}

// ---- the map ---------------------------------------------------------------------------------------------------------

// The native zoom out starts the cursor at the planet's original
// coordinates. After an orbital visit, leave a moving dock beside its
// current centre. The usual parked return positions both ship and cursor
// once the game has finished the zoom. No arrival or trip is fired.
public function LeftDock(int Planet)
{
    OrbitAfterLanding(Planet, Planet / 100 * 100);
}

public function OrbitAfterLanding(int Planet, int Active)
{
    local GalaxyMapNormandyRoute Reader;
    local int B;
    local int Sys;
    local Vector P;
    local Vector Away;

    Sys = Planet / 100 * 100;
    if (!SolarReady() || LiveTrip != ELiveTrip.LT_None || Trip != None || GetI(13) != Active
        || GetI(45) != Active || DockedWhy() != "" || !Class'GalaxyMapNormandyFlightPlan'.static.IdleDate(Globals())
        || !ContractMine("the dock departure"))
    {
        return;
    }
    Reader = new (self) Class'GalaxyMapNormandyRoute';
    Reader.bCelestial = TRUE;
    Reader.bLunar = LunarReady();
    Reader.Epoch = Calendar();
    if (!Reader.LoadSystem(Sys))
    {
        return;
    }
    B = Reader.BodyOfWorld(Planet);
    if (B < 0 || Reader.Bodies[B].Kind != 0 || Reader.Bodies[B].Turns <= 0
        || (Active == 30110 && (Reader.Moon.ParentTurns == 0 || !Chart.CanOrbit(Reader, B))))
    {
        return;
    }
    P = Reader.BodyPos(B);
    Away = Normal(P);
    TripOrigin = Sys;
    TripDest = Planet;
    TripSys = Sys;
    TripPace = PacePct;
    ExpectedWorld = Active;
    PoseOffset = P - Away * Reader.OrbitDist(B);
    PoseYaw = (Reader.YawOf(Away) + Round(Reader.ApproachPortDeg * 65536.0 / 360.0)) & 65535;
    Park(1, "undocked beside " $ Planet);
}

public function MapOpened()
{
    // The opening goes to the park itself (the director's NoteParkedSpot, just before).
    bParkAway = FALSE;
    bOpenHold = TRUE;
    OpenHold = OpenHoldSeconds;
    if (LiveTrip == ELiveTrip.LT_Spooling)
    {
        SetLiveTrip(ELiveTrip.LT_Underway, "the map reopened during the departure wait");
    }
    if (LiveTrip != ELiveTrip.LT_None)
    {
        LiveLog("map opened, trip " $ TripName(LiveTrip) $ ": the clock holds for " $ OpenHoldSeconds
            $ " settled s; " $ PoseText());
    }
    bArriveDue = FALSE;
    bOrbitWanted = FALSE;
    if (!IsBusy())
    {
        // The trip is over: the map measures the relay again, with the planets where they are now.
        bRelayTrip = FALSE;
        TripRelaySystem = 0;
    }
    Keys.Drop("a new opening");
    Tabs.MapOpened();
}

public function MapClosed()
{
    if (MovingChart != None)
    {
        MovingChart.Release();
    }
    if (LiveStart == ELiveStart.LV_Started && GetI(13) > 0 && (PlanState() != 0 || InTransit())
        && GetI(105) / 100 != GetI(13) / 100 && ContractMine("map close"))
    {
        Globals().SetInt(105, GetI(13) / 100 * 100);
    }
    Navigation.Gone();
    Keys.Drop("the map closed");
    PlanView.Leave("the map closed");
    TripView.Leave("the map closed");
    Tabs.MapClosed();
    bArriveDue = FALSE;
    bOrbitWanted = FALSE;
    LineWorld = 0;
    bParkAway = FALSE;
    bOpenHold = FALSE;
    bBlend = FALSE;
    if (LiveTrip == ELiveTrip.LT_Underway && WantsSpool())
    {
        SetLiveTrip(ELiveTrip.LT_Spooling, "the map closed " $ Trip.Tenth(LegTime) $ " s into the departure from orbit");
    }
    else if (LiveTrip != ELiveTrip.LT_None)
    {
        LiveLog("map closed, trip " $ TripName(LiveTrip) $ "; " $ PoseText());
    }
}

// At the end of a settled tick (or any tick with the map closed) in flight, int 13 must still be the one
// the trip expects, and int 45 unchanged (but 45 := 13 in the first LoadGraceSeconds after a level load).
public function EndTick()
{
    local int W;
    local int A;

    if (LiveStart == ELiveStart.LV_Started && MovingChart != None)
    {
        MovingChart.SelectNearest(self);
    }
    if (LiveStart != ELiveStart.LV_Started || !Flying() || (bMapPanel && !bMapSettled))
    {
        return;
    }
    W = GetI(13);
    if (W != ExpectedWorld)
    {
        SetLiveTrip(ELiveTrip.LT_None, "Course stopped: int 13 is " $ W $ ", the trip expected " $ ExpectedWorld
            $ " (a foreign write)");
        return;
    }
    A = GetI(45);
    if (A != Watch45)
    {
        if (A == W && (Now() - BornTime <= LoadGraceSeconds || Arrival.Holding()))
        {
            LiveLog("int 45 " $ Watch45 $ " -> " $ A $ " (:= 13) " $ (Now() - BornTime) $ " s after the level load: accepted");
            Watch45 = A;
        }
        else
        {
            SetLiveTrip(ELiveTrip.LT_None, "Course stopped: int 45 " $ Watch45 $ " -> " $ A $ " (a foreign write)");
        }
    }
}

public function bool OwnsMap()
{
    return WatchSystem() != 0 && bMapActive && (WideView()
        || (MapLevel == 3 && MapWorld / 100 == TripSys / 100 && Navigation.ViewedSystem() == TripSys));
}

// A trip that will own the open map once it is under way with a pose (WatchSystem's bSoon: a saved trip whose route is
// still being planned after a load or an elevator ride), with the map at its system view already: the map waits for it
// (TV_Waiting). Never plan mode's own departure, whose gate and held ship last until the trip is under way
// (PL_Committing), nor a held trip, which is plan mode's.
public function bool WillOwnMap()
{
    return PlanView.PlanStateInt() == 0 && LiveTrip != ELiveTrip.LT_Held && WatchSystem(TRUE) != 0 && bMapActive
        && MapLevel == 3 && MapWorld / 100 == TripSys / 100;
}

// Under way, spooling or stopping, with a pose: the last committed system, else 0. bSoon (the
// director's trip return): also a departure (a course just set, a resume plan being built, the camera settling: the
// planner's end, then DepartTimeout, bound it) and a trip in flight held or with no pose yet, which own the map once they fly with a pose.
public function int WatchSystem(optional bool bSoon)
{
    if (TripSys == 0)
    {
        return 0;
    }
    if ((LiveTrip == ELiveTrip.LT_Underway || LiveTrip == ELiveTrip.LT_Spooling || LiveTrip == ELiveTrip.LT_Stopping)
        && bPose)
    {
        return TripSys / 100 * 100;
    }
    if (bSoon && (LiveTrip == ELiveTrip.LT_Departing || Flying()))
    {
        return TripSys / 100 * 100;
    }
    return 0;
}

// The director put the open map at the trip's system view in this tick (its trip return): the trip view follows now,
// so the gate the director sets next is the trip's (G_Trip). No time passes for the view (DeltaTime 0).
public function MapMoved()
{
    TripView.TickView(0.0);
}

// MapLevel is still the last tick's when the map reaches a system in the middle of the director's tick.
public function MovePlanets()
{
    local int Level;

    if (MovingChart == None || MapCam == None || LiveStart != ELiveStart.LV_Started)
    {
        return;
    }
    Level = MapLevel;
    MapLevel = MapCam.m_nCurrentState;
    MovingChart.Update(self);
    MapLevel = Level;
    MovedSystem = MovingChart.LastTime >= 0 ? MovingChart.Code : 0;
}

// A landing that has begun counts too: no save may be made between its start and the change of level.
public function bool IsBusy()
{
    return (LiveTrip != ELiveTrip.LT_None && LiveTrip != ELiveTrip.LT_Parked) || Landing.Acting();
}

public function NoteBusy()
{
    bArrivalBusy = Arrival.Pending() || Landing.Acting();
}

public function bool MapPose(out Vector Offset, out int NoseYaw, out Vector Frame, out float Speed)
{
    local float F;
    local Vector H;
    local Actor A;
    local Actor B;
    local Vector Q;
    local Vector D;
    local GalaxyMapNormandyCourse C;
    local bool bGalaxy;
    local bool bExit;
    local bool bLaunch;

    if (!OwnsMap())
    {
        return FALSE;
    }
    bExit = MapLevel == 3 && ShowingExit() && Navigation.AtSystem(TripSys);
    bLaunch = MapLevel == 3 && ShowingLaunch() && Navigation.AtSystem(TripSys);
    if (InTransit() && !bExit && !bLaunch)
    {
        bGalaxy = Trip.Legs[Leg].Kind == 4;
        if (MapLevel != (bGalaxy ? 1 : 2) || MapCam.m_pCenterObject == None || !bMapSettled)
        {
            return FALSE;
        }
        C = GalaxyMapNormandyCourse(Trip);
        A = Navigation.FindPlace(Trip.Legs[Leg].FromCode, bGalaxy, TRUE);
        B = Navigation.FindPlace(Trip.Legs[Leg].ToCode, bGalaxy, TRUE);
        if (A == None || B == None || C == None)
        {
            return FALSE;
        }
        D = B.Location - A.Location;
        Q = A.Location - MapCam.m_pCenterObject.Location;
        F = Smooth(LegFraction());
        Offset = C.BowPoint(Q, Q + D, 0.081 * VSize(D), F);
        H = D + Trip.Rot2(Trip.Unit2(D), 90.0) * (0.324 * VSize(D) * (1.0 - 2.0 * F));
        NoseYaw = Trip.YawOf(H);
        Frame = Q + D * 0.5;
        Speed = VSize(D) * ClockRate / Trip.Legs[Leg].T;
        return TRUE;
    }
    Offset = PoseOffset;
    NoseYaw = PoseYaw;
    Speed = PoseSpeed;
    if (bBlend)
    {
        F = Smooth(BlendT / BlendSeconds);
        Offset = BlendFrom + (PoseOffset - BlendFrom) * F;
        NoseYaw = BlendYawFrom + Round(float(WrapYaw(PoseYaw - BlendYawFrom)) * F);
        if (F >= 1.0)
        {
            bBlend = FALSE;
        }
    }
    Offset.Z = 0.0;
    if (bLaunch)
    {
        C = GalaxyMapNormandyCourse(Trip);
        // Keep the crossing's frame as the launch starts, then ease
        // toward the ring. The next frame is in galaxy coordinates.
        Frame = Trip.Legs[Leg - 1].Centre;
        Frame += (C.Spans[Leg].Relay - Frame) * Smooth(LegTime / C.LaunchSeconds);
    }
    else
    {
        Frame = bExit && Leg + 1 < Trip.Legs.Length ? Trip.Legs[Leg + 1].Centre : CurrentFrame();
    }
    Frame.Z = 0.0;
    if (GalaxyMapNormandyCourse(Trip) != None && CourseFrameRadius > 0.0)
    {
        // A wide crossing can go behind the camera when it looks only at the
        // centre of the turn. Keep a little freedom for the ship to move in
        // the frame, then follow it smoothly. The native cursor clamp still applies.
        D = Frame - Offset;
        Frame = Offset + D * (CourseFrameRadius / Sqrt(CourseFrameRadius * CourseFrameRadius + (D Dot D)));
    }
    return TRUE;
}

public function bool ParkedSpot(out Vector Offset, out int NoseYaw, out int SystemCode)
{
    if (LiveTrip != ELiveTrip.LT_Parked)
    {
        return FALSE;
    }
    Offset = CurrentSpot();
    NoseYaw = ParkYaw;
    SystemCode = ParkSystem;
    return TRUE;
}

// The ship's spot at system view with the trip parked in that system (the map closed or went up to cluster view, plan mode
// opened: Why): the park follows the ship only when the player moved it (bMoved). A spot of the director's own (the
// restore's pull-in into the cursor's reach, ClampKept; the camera's clamp of the cursor) keeps the park as it was.
// At a planet (PlanetAt) the ship is in its orbit: kind 1, with that planet as the destination (int 771), so the next course
// leaves from its orbit, and the cockpit shows it and not the nearest one (Luna's orbit passes nearer Earth). Back in the
// planet the trip is in orbit of, the spot on the orbit stays. Anywhere else the ship at least 1 unit off the park, or for a
// free spot turned 1 deg, is at a free spot: kind 3. One line at each such call: the park kind before and after, and how far
// from the parked spot the map showed the ship.
public function NoteShipSpot(Vector Offset, int NoseYaw, int World, bool bMoved, int Viewed, string Why)
{
    local Vector D;
    local float Turn;
    local int Planet;
    local int Before;
    local bool bKeep;

    if (LiveTrip != ELiveTrip.LT_Parked || World / 100 * 100 != ParkSystem)
    {
        return;
    }
    D = Offset - CurrentSpot();
    D.Z = 0.0;
    Turn = Abs(float(WrapYaw(NoseYaw - ParkYaw)));
    Planet = bMoved ? PlanetAt(Offset, Viewed) : 0;
    Before = ParkKind;
    if (Planet == 0)
    {
        bKeep = !bMoved || (VSize(D) < 1.0 && (ParkKind == 1 || Turn < 182.0));
    }
    else if (ParkKind == 1)
    {
        // Still on its orbit, even where that passes through another planet's sphere; or back in its own planet.
        bKeep = (VSize(D) < 1.0 && (Viewed == 0 || Planet == TripDest)) || (Viewed == 0 && Planet == TripDest);
    }
    if (bKeep)
    {
        LiveLog(Why $ ", park kind " $ Before $ " -> " $ ParkKind $ " (kept): the map showed the ship "
            $ Class'GalaxyMapNormandyRoute'.static.Tenth(VSize(D)) $ " units and "
            $ Class'GalaxyMapNormandyRoute'.static.Tenth(Turn * 360.0 / 65536.0) $ " deg from the parked spot, "
            $ (bMoved ? "moved by the player" : "not moved by the player (any move was the director's: restore or pull-in)")
            $ (Planet != 0 ? (", at " $ Planet $ ", the planet it is in orbit of") : ""));
        return;
    }
    ParkKind = Planet != 0 ? 1 : 3;
    Landing.Drop("the player moved the ship");
    LiveLog(Why $ ", park kind " $ Before $ " -> " $ ParkKind $ ": the player moved the ship from "
        $ Class'GalaxyMapNormandyRoute'.static.PointText(ParkOffset) $ " to "
        $ Class'GalaxyMapNormandyRoute'.static.PointText(Offset) $ " (" $ Class'GalaxyMapNormandyRoute'.static.Tenth(VSize(D))
        $ " units): " $ (Planet != 0 ? ("in orbit of " $ Planet) : "a free spot"));
    if (Planet != 0)
    {
        TripDest = Planet;
    }
    ParkOffset = Offset;
    ParkOffset.Z = 0.0;
    ParkYaw = NoseYaw & 65535;
    WriteParked("the ship moved");
}

// The planet the ship is at (Offset from the star), 0 for none: the one whose view the map closed in (Viewed), if the ship
// is by it (the map opens a view from at most 11 units; a view the game opened itself, its planet far from the park, is
// none), else the one in whose sphere the ship is, where the way back from a planet's view puts it. Only one the ship can
// orbit.
public function int PlanetAt(Vector Offset, int Viewed)
{
    local Vector D;
    local int Body;

    if (!PlanView.LoadProbe(ParkSystem))
    {
        return 0;
    }
    Body = Viewed != 0 ? PlanView.Probe.BodyOfWorld(Viewed) : PlanView.Probe.OrbitBodyAt(Offset);
    if (Body < 0 || PlanView.Probe.Bodies[Body].Kind > 2 || PlanView.Probe.Bodies[Body].bNever
        || PlanView.Probe.Bodies[Body].World % 100 == 0)
    {
        return 0;
    }
    D = PlanView.Probe.BodyPos(Body) - Offset;
    D.Z = 0.0;
    if (VSize(D) > OrbitStartReach)
    {
        return 0;
    }
    return PlanView.Probe.Bodies[Body].World;
}

// The director goes (Destroyed): a checkpoint of a trip in flight, which goes on at the next director's first tick;
// the markers stay for that reconcile, rewritten with the checkpoint's serial. Every reference let go.
public function DirectorGone()
{
    if (MovingChart != None)
    {
        MovingChart.Release();
        MovingChart = None;
    }
    // The views first, while the director still answers for the map's panel (what a live movie holds goes back).
    SetRelayAudio(ERelayAudio.RLY_Off);
    Navigation.Gone();
    RemoveRelayMarker();
    Keys.Drop("the director is destroyed");
    PlanView.Gone();
    TripView.Gone();
    // A destroy on a table with no place in int 13 (a load or a quit cleared it before this object saw a tick of it)
    // is the same end as TickLive's.
    if (LiveStart == ELiveStart.LV_Started && GetI(13) == 0)
    {
        SetLiveStart(ELiveStart.LV_TableGone, "the plot table was replaced (int 13 reads 0 as the director is "
            $ "destroyed): this live object writes nothing more");
    }
    if (LiveStart == ELiveStart.LV_TableGone)
    {
        // The table is the next game's: no checkpoint, and no free start for a director of that game.
        Class'GalaxyMapNormandyLiveBase'.default.HandoffSerial = 0;
        LiveLog("the director is destroyed after the plot table was replaced: no checkpoint, no handoff");
    }
    else if (Flying())
    {
        if (WriteTrip("the director is destroyed: checkpoint, the trip goes on at the next spawn"))
        {
            // The checkpoint moved 768: the markers take the new serial and this time, so the next director's reconcile
            // adopts the trip and fast-forwards the time away, instead of a resume from the checkpoint.
            WriteMarkers();
            LiveLog("markers left for the next director at serial " $ Serial
                $ (bPose ? "" : " (no pose: not rewritten, the next director resumes from the contract)") $ ": "
                $ MarkerText(PoseMarker) $ "; " $ MarkerText(SubjectMarker));
            WriteHandoff();
        }
        else
        {
            // Nothing of this trip is in the table (ContractMine logged why): the markers keep their old serial, which
            // no reconcile adopts, and no free start is left.
            Class'GalaxyMapNormandyLiveBase'.default.HandoffSerial = 0;
            LiveLog("the director is destroyed: checkpoint not written (768 " $ GetI(768) $ ", mine " $ Serial
                $ "): no markers rewritten, no handoff");
        }
    }
    else
    {
        if (LiveTrip == ELiveTrip.LT_Departing)
        {
            LiveLog("the director is destroyed in LT_Departing: the trip had not started (769 stays " $ GetI(769)
                $ ")");
        }
        WriteHandoff();
    }
    // The last checkpoint must still see an arrival awaiting the next opening.
    ReleasePlan(TRUE);
    Arrival.Gone();
    Landing.Drop("the director is gone");
    DropResumeLongest("the director is destroyed");
    if (Plan != None)
    {
        Plan.Clear("the director is destroyed");
    }
    if (Trip != None)
    {
        Trip.Clear("the director is destroyed");
    }
    Plan = None;
    Trip = None;
    PoseMarker = None;
    SubjectMarker = None;
    MapCam = None;
    Director = None;
}

// ---- the plan and the trip -----------------------------------------------------------------------------------------

// A plan from the ship's spot to DestCode, a reachable world code or a system's code for a spot by
// the star. The start, with a parked trip: its orbit (park kind 1) or its spot, which follow the ship as plan mode opens
// (NoteShipSpot). With none: the orbit of int 13's planet, unless the open map shows the ship more than OrbitStartReach from
// it, else the ship's spot (bShipSpot). A spot in a planet's sphere, where the way back from its view puts the ship, is that
// planet's orbit: a route from the spot would start inside the planet.
public function string RequestPlan(int DestCode)
{
    return PlanTo(DestCode, FALSE);
}

public function string PlanTo(int DestCode, bool bRelayGoal)
{
    local Vector At;
    local Vector Gap;
    local int W;
    local int Sys;
    local int Body;
    local int Inside;
    local int Yaw;
    local int From;
    local bool bAt;
    local bool bInPlanet;
    local bool bOrbit;
    local string How;

    bAlreadyHere = FALSE;
    if (IsBusy())
    {
        return "refused: a trip is " $ TripName(LiveTrip) $ " (a trip already owns the map)";
    }
    How = DockedWhy();
    if (How != "")
    {
        LiveLog("refused: " $ How $ " (a plan to " $ DestCode $ ")");
        return "refused: " $ How;
    }
    if (PacePct <= 0)
    {
        return "refused: no pace yet (the director gives it right after Init)";
    }
    W = GetI(13);
    Sys = LiveTrip == ELiveTrip.LT_Parked ? ParkSystem : W / 100 * 100;
    if (Arrival.Pending())
    {
        return "refused: the previous arrival is still running";
    }
    if (Plan != None)
    {
        Plan.Clear("a new plan");
    }
    Plan = NewRoute(Sys, DestCode, bRelayGoal);
    if (!Plan.LoadSystem(Sys))
    {
        How = Plan.Problem;
        Plan = None;
        return "refused: " $ How;
    }
    if (LiveTrip == ELiveTrip.LT_Parked)
    {
        Body = ParkKind == 1 && TripDest % 100 != 0 ? Plan.BodyOfWorld(TripDest) : -1;
        At = CurrentSpot();
        Yaw = ParkYaw;
        bAt = TRUE;
        bInPlanet = Body < 0 && (FlightPlan == None || FlightPlan.bDeleteMe || !FlightPlan.bFreeSpot);
    }
    else
    {
        Body = W % 100 != 0 ? Plan.BodyOfWorld(W) : -1;
        At = ShipSpotOffset;
        Yaw = ShipSpotYaw;
        bAt = bShipSpot && ShipSpotWorld / 100 == W / 100;
        if (PlanView.PlanStateInt() != 0 && Navigation.Origin / 100 == W / 100)
        {
            bAt = TRUE;
            At = Navigation.OriginPoint;
            Yaw = Navigation.OriginYaw;
        }
        if (Body >= 0 && bAt)
        {
            Gap = Plan.BodyPos(Body) - At;
            Gap.Z = 0.0;
            if (bMapActive && MapLevel == 3 && VSize(Gap) > OrbitStartReach)
            {
                Body = -1;
            }
        }
        // Two planets can share a spot: int 13's is the one.
        bInPlanet = bAt && (Body < 0 || VSize(Gap) > 1.0);
    }
    if (bInPlanet)
    {
        Inside = Plan.OrbitBodyAt(At);
        if (Inside >= 0 && Plan.Bodies[Inside].World % 100 != 0)
        {
            Body = Inside;
        }
    }
    bOrbit = Body >= 0;
    if (bOrbit)
    {
        From = Plan.Bodies[Body].World;
        How = "the orbit of " $ From;
    }
    else if (bAt)
    {
        From = Sys;
        How = (LiveTrip == ELiveTrip.LT_Parked ? "the parked spot " : "the ship's spot ") $ Plan.PointText(At);
    }
    else
    {
        Plan = None;
        return "refused: int 13 is " $ W $ " and the ship's spot is not known (open the map at system view)";
    }
    GiveRelay(Plan);
    bAlreadyHere = bOrbit && From == DestCode;
    // Every jump ends beside the relay: within the cursor's own reach of it the ship is there.
    Gap = PreviewOffset - At;
    if (bRelayGoal && !bOrbit && DestCode == Sys && bPreviewRelay && VSize2D(Gap) <= RelayHover)
    {
        bAlreadyHere = TRUE;
        Plan = None;
        return "refused: the ship is at the relay already";
    }
    if (!Plan.Begin(Sys, PlanPercent(PacePct), bOrbit, From, At, Yaw, DestCode))
    {
        How = Plan.Problem;
        Plan = None;
        return "refused: " $ How;
    }
    PlanOrigin = From;
    PlanDest = DestCode;
    PlanSys = Sys;
    PlanPace = PacePct;
    bPlanFree = !bOrbit;
    PlanAt = At;
    PlanAt.Z = 0.0;
    PlanYaw = Yaw;
    LiveLog("plan requested: " $ How $ " -> " $ DestCode $ " at pace " $ PacePct $ " %");
    return "planning from " $ How $ " to " $ DestCode $ " at pace " $ PacePct $ " %";
}

public function int PlannerState()
{
    return Plan == None ? 0 : int(Plan.Planner);
}

public function float PlanSeconds()
{
    return Plan != None && Plan.IsReady() ? TripSeconds(Plan, PlanPace, 0.0) : 0.0;
}

public function int PlanLegCount()
{
    return Plan != None && Plan.IsReady() ? Plan.Legs.Length : 0;
}

public function int PlanLegKind(int I)
{
    return Plan != None && Plan.IsReady() && I >= 0 && I < Plan.Legs.Length ? Plan.Legs[I].Kind : 0;
}

public function float PlanLegSeconds(int I)
{
    return Plan != None && Plan.IsReady() && I >= 0 && I < Plan.Legs.Length ? Plan.Legs[I].T : 0.0;
}

public function float PlanLegLength(int I)
{
    return Plan != None && Plan.IsReady() && I >= 0 && I < Plan.Legs.Length ? Plan.Legs[I].Length : 0.0;
}

public function string PlanText()
{
    local string S;
    local int I;

    if (Plan == None)
    {
        return "no plan";
    }
    S = Plan.PlannerName() $ (Plan.Problem != "" ? (" (" $ Plan.Problem $ ")") : "");
    for (I = 0; I < Plan.PlanLines.Length; I++)
    {
        S = S $ " | " $ Plan.PlanLines[I];
    }
    return S;
}

public function string SetCourse(string Why)
{
    if (Plan == None || !Plan.IsReady())
    {
        return "refused: no ready plan (" $ PlanText() $ ")";
    }
    if (GalaxyMapNormandyCourse(Plan) != None && !Chart.Reachable(PlanDest))
    {
        return "refused: the destination has closed";
    }
    if (bRelayBusy)
    {
        return "refused: a relay trip runs";
    }
    if (IsBusy())
    {
        return "refused: a trip is " $ TripName(LiveTrip);
    }
    // The backstop of plan mode's own refusal (PlanView.Confirm), for the debug calls: silent.
    if (TravelLock != "")
    {
        return "refused: travel locked: " $ TravelLock;
    }
    if (GetI(13) / 100 * 100 != PlanSys)
    {
        return "refused: int 13 is " $ GetI(13) $ ", the plan is in " $ PlanSys;
    }
    if (DockedWhy() != "")
    {
        LiveLog("refused: " $ DockedWhy() $ " (Set Course, " $ Why $ ")");
        return "refused: " $ DockedWhy();
    }
    // A landing still due goes first, while the parked block can still be written as it was: the player has
    // other plans, even when this departure falls back to the park.
    Landing.Cancel("a new course");
    if (Trip != None)
    {
        Trip.Clear("a new course");
    }
    Trip = Plan;
    Plan = None;
    TripOrigin = PlanOrigin;
    TripDest = PlanDest;
    TripSys = PlanSys;
    TripPace = PlanPace;
    bTripFree = bPlanFree;
    TripAt = PlanAt;
    TripYaw = PlanYaw;
    bResume = FALSE;
    ResumeState = 0;
    ExpectedWorld = GetI(13);
    Leg = 0;
    LegTime = 0.0;
    // Only the current director's open map reaches here: the contract is this object's.
    if (Serial != GetI(768))
    {
        LiveLog("Set Course takes the contract at 768 " $ GetI(768) $ " (this object's last was " $ Serial $ ")");
        Serial = GetI(768);
    }
    SetLiveTrip(ELiveTrip.LT_Departing, "Set Course (" $ Why $ "): " $ TripOrigin $ " -> " $ TripDest
        $ ", " $ Trip.Legs.Length $ " legs, " $ Trip.Tenth(Trip.PlanTime) $ " s");
    return "course set: " $ TripOrigin $ " -> " $ TripDest $ ", " $ Trip.Legs.Length $ " legs, " $ Trip.Tenth(Trip.PlanTime)
        $ " s";
}

public function string StopTrip(bool bNow, string Why)
{
    if (bNow)
    {
        if (LiveTrip == ELiveTrip.LT_None)
        {
            if (Plan != None)
            {
                Plan.Clear(Why);
                Plan = None;
                return "plan dropped";
            }
            return "no trip";
        }
        SetLiveTrip(ELiveTrip.LT_None, Why);
        return "trip ended";
    }
    if (LiveTrip == ELiveTrip.LT_Underway || LiveTrip == ELiveTrip.LT_Spooling || LiveTrip == ELiveTrip.LT_Held)
    {
        if (Trip != None && Trip.Legs[Leg].FromCode != Trip.Legs[Leg].ToCode)
        {
            AbortTransit(Why);
            return "parked";
        }
        SetLiveTrip(ELiveTrip.LT_Stopping, Why);
        return "stopping";
    }
    if (LiveTrip == ELiveTrip.LT_Departing)
    {
        EndDeparture(Why $ " before the trip was under way");
        return LiveTrip == ELiveTrip.LT_Parked ? "back to the park: the trip was not under way yet"
            : "trip ended before it was under way";
    }
    return "no trip under way (" $ TripName(LiveTrip) $ ")";
}

public function string HoldTrip(bool bHold, string Why)
{
    if (bHold && (LiveTrip == ELiveTrip.LT_Underway || LiveTrip == ELiveTrip.LT_Spooling))
    {
        SetLiveTrip(ELiveTrip.LT_Held, Why);
        return "held";
    }
    if (!bHold && LiveTrip == ELiveTrip.LT_Held)
    {
        SetLiveTrip(ELiveTrip.LT_Underway, Why);
        return "under way";
    }
    return "nothing to do (" $ TripName(LiveTrip) $ ")";
}

// Int 13 ends the park as the landing asks for the new level. Until that comes the trip still counts as
// parked, so the director keeps a live object loaded on demand for the landing's own time limit.
public function int TripState()
{
    return Landing.Stage == ECitadelLanding.LND_Moving ? int(ELiveTrip.LT_Parked) : int(LiveTrip);
}

public function bool LivePose(out int SystemCode, out Vector Offset, out int NoseYaw, out float Speed, out int LegIndex,
    out float Fraction)
{
    if (Flying() && bPose)
    {
        SystemCode = TripSys;
        Offset = PoseOffset;
        NoseYaw = PoseYaw & 65535;
        Speed = PoseSpeed;
        LegIndex = Leg;
        Fraction = LegFraction();
        return TRUE;
    }
    if (LiveTrip == ELiveTrip.LT_Parked)
    {
        SystemCode = ParkSystem;
        Offset = CurrentSpot();
        NoseYaw = ParkYaw;
        Speed = 0.0;
        LegIndex = -1;
        Fraction = 1.0;
        return TRUE;
    }
    return FALSE;
}

public function string StatusText()
{
    local string S;

    S = "trip " $ TripName(LiveTrip) $ " (" $ TripWhy $ ", " $ int(StateTime) $ " s)";
    if (Trip != None)
    {
        S = S $ ", " $ TripOrigin $ " -> " $ TripDest $ " in " $ TripSys $ " at " $ TripPace $ " %, " $ Trip.Legs.Length
            $ " legs " $ Trip.Tenth(Trip.PlanTime) $ " s, planner " $ Trip.PlannerName();
    }
    if (Flying())
    {
        S = S $ ", pose " $ PoseText();
    }
    if (LiveTrip == ELiveTrip.LT_Parked)
    {
        S = S $ ", parked kind " $ ParkKind $ " in " $ ParkSystem $ " at "
            $ Class'GalaxyMapNormandyRoute'.static.PointText(ParkOffset) $ " yaw " $ ParkYaw;
    }
    S = S $ (bArriveDue ? ", arrives as soon as the map settles" : "") $ "; " $ Landing.StatusText() $ "; plan: "
        $ PlanText() $ "; " $ PlanView.StatusText() $ "; " $ TripView.StatusText() $ "; pace " $ PacePct
        $ " %; map panel " $ bMapPanel $ " active " $ bMapActive
        $ " settled " $ bMapSettled $ " level " $ MapLevel $ " world " $ MapWorld $ (bOpenHold ? " (opening hold)" : "")
        $ "; owns map " $ OwnsMap() $ "; markers " $ MarkerText(PoseMarker) $ ", " $ MarkerText(SubjectMarker)
        $ "; BNC " $ BNCAnswers() $ "; viewer in cockpit " $ ViewerInCockpit() $ "; expected 13 " $ ExpectedWorld
        $ ", 45 " $ Watch45 $ "; " $ Ints();
    return S;
}

// The director always gives a pace (the setting's step or GalaxyMapNormandySettings.TripPaceDefault): 0 or less
// changes nothing. Over 200 % it holds steps of 25, as int 779 does.
public function SetPacePercent(int Percent)
{
    if (Percent <= 0)
    {
        LiveLog("pace " $ Percent $ " ignored: the pace stays " $ PacePct
            $ " % (the director gives the setting or its default)");
        return;
    }
    PacePct = Percent > 200 ? Clamp((Percent + 12) / 25, 9, 48) * 25 : Max(Percent, 50);
    LiveLog("pace " $ PacePct $ " % for the next plan");
}

// As the game's conditional 1042 (Normandy_is_docked, the airlock's only check, which reads int 13), and more: docked
// while int 13 holds a dock code (the Citadel's counts also on the first approach, before Shepard is a Spectre, when
// 1042 is still false), or while int 45 holds one (the game would then play that dock's undock at the next Set Course).
// "" when neither. The normal departure runs before the ship can plan a course.
public function string DockedWhy()
{
    local int W;
    local int A;

    W = GetI(13);
    A = GetI(45);
    if (DockCodes.Find(W) == -1 && DockCodes.Find(A) == -1)
    {
        return "";
    }
    return "docked (int 13 " $ W $ ", int 45 " $ A $ "): zoom out to leave the dock before planning";
}

// The plan being built or ready goes (plan mode's mark left, or plan mode closed); a course set is the Trip, never this.
public function DropPlan(string Why)
{
    if (Plan == None)
    {
        return;
    }
    Plan.Clear(Why);
    Plan = None;
    PlanDest = 0;
    LiveLog("plan dropped (" $ Why $ ")");
}

// The trip's time still to fly, in the player's seconds.
public function float RemainingSeconds()
{
    if (Trip == None || !Flying() || Leg < 0 || Leg >= Trip.Legs.Length)
    {
        return 0.0;
    }
    return TripSeconds(Trip, TripPace, Trip.LegStart(Leg) + LegTime);
}

// ---- Map views: what the director calls (GalaxyMapNormandyLiveBase), passed on --------------------------------

public function bool TakeCommand(int Command)
{
    bCommandActed = FALSE;
    return Tabs.TakeCommand(Command) || TripView.TakeCommand(Command) || PlanView.TakeCommand(Command);
}

public function int PlanState()
{
    return PlanView.PlanStateInt();
}

public function int TripViewState()
{
    return TripView.ViewStateInt();
}

public function PlanTick(float DeltaTime)
{
    PlanView.UiTick(DeltaTime);
    TripView.UiTick(DeltaTime);
}

public function RestoreSelection()
{
    if (MovingChart != None)
    {
        MovingChart.RestoreSelection();
    }
}

public function Vector SymbolShift(Vector Place, float Size)
{
    if (MovingChart == None || MovingChart.Code != 30100)
    {
        return vect(0,0,0);
    }
    if (MapLevel != 3 || !bMapSettled || !bMapPanel || !LunarReady() || MapWorld / 100 != 301)
    {
        Size = 0.0;
    }
    return MovingChart.Separate(Place, Size);
}

public function DrawMap(Canvas C)
{
    PlanView.DrawMap(C);
}

public function string EnterLabel()
{
    return PlanView.EnterLabel();
}

public function bool PlanButtonRect(int I, out float Left, out float Top, out float Width, out float Height)
{
    return PlanView.ButtonRect(I, Left, Top, Width, Height);
}

public function bool PointAt(Vector Point)
{
    return PlanView.PointAt(Point);
}

public function PlanExit(string Why)
{
    PlanView.Exit(Why);
}

public function string PlanDebug(int Command, int World)
{
    return PlanView.Debug(Command, World) $ "; " $ TripView.StatusText() $ "; " $ PlanText();
}

public function int PacePercent()
{
    return PacePct;
}

// The only writer of ints 13 and 105 during a trip. Refuses a dock or hub code or a code that is not a system's
// (the trip then stops); with no live map panel it writes 105 then 13. With the map active and settled it moves the
// camera's world first and leaves 105 to the map. A paused or opening map holds the leg just before halfway.
public function bool CommitWorld(int SystemCode, string Why)
{
    local BioGlobalVariableTable G;

    G = Globals();
    if (G == None)
    {
        return FALSE;
    }
    if (SystemCode <= 0 || SystemCode % 100 != 0 || (SystemCode / 100) % 100 == 0 || SystemCode / 10000 == 0)
    {
        LiveLog("commit of " $ SystemCode $ " refused (" $ Why $ "): not a system code");
        StopTrip(FALSE, "a refused commit of " $ SystemCode);
        return FALSE;
    }
    if (bMapPanel && (!bMapActive || !bMapSettled || MapCam == None))
    {
        LiveLog("commit of " $ SystemCode $ " held (" $ Why $ "): the map is paused or opening");
        return FALSE;
    }
    if (bMapPanel)
    {
        MapCam.m_nActiveWorld = SystemCode;
        Navigation.SelectCluster(SystemCode);
        MapCam.m_pSelectedSystem = None;
    }
    if (!bMapPanel)
    {
        G.SetInt(105, SystemCode);
    }
    G.SetInt(13, SystemCode);
    TripSys = SystemCode;
    if (TripSys == TripDest / 100 * 100)
    {
        Arrival.Arm(TripSys, TripOrigin);
    }
    ExpectedWorld = SystemCode;
    LiveLog("commit of " $ SystemCode $ " (" $ Why $ ")" $ (bMapPanel ? ", the map's world moved first" : "") $ ": " $ Ints());
    if (Flying())
    {
        WriteTrip("commit");
    }
    return TRUE;
}


// The map also publishes the relay when there is no trip. This independent marker does not
// change either of the v1 flight markers or add saved fields. Velocity.X identifies its system.
// Velocity.Y is one if a relay exists, zero if this is a non-host. No mesh, collision or tick.
public function RemoveRelayMarker()
{
    if (RelayMarker != None && !RelayMarker.bDeleteMe)
    {
        RelayMarker.Destroy();
    }
    RelayMarker = None;
    RelaySystem = 0;
    TripRelaySystem = 0;
}

// A trip flies by the relay where the planets of the day it left on put it, so the marker takes the trip's date. The map
// draws the relay there too (TripRelaySystem, TripRelayAt), until its next opening after the trip.
public function UpdateRelayMarker()
{
    local int Code;
    local GalaxyMapNormandyRoute R;
    local int Bearing;
    local float Share;
    local Vector P;
    local bool bRead;
    local bool bTrip;
    local bool bSky;
    local bool bMoon;
    local int Date;
    local GalaxyMapNormandyCourse C;

    Code = GetI(13) / 100 * 100;
    if (Code <= 0 || !bCockpitJumps)
    {
        if (RelayMarker != None)
        {
            RemoveRelayMarker();
        }
        return;
    }
    if (RelayMarker == None || RelayMarker.bDeleteMe)
    {
        RelayMarker = SpawnMarker('GalaxyMapNormandyRelayPoint');
        if (RelayMarker == None)
        {
            return;
        }
        RelaySystem = 0;
    }
    bTrip = Trip != None && LiveTrip != ELiveTrip.LT_None && LiveTrip != ELiveTrip.LT_Parked;
    if (RelaySystem != Code || LastClearance != RelayClearance || bPublishedRelays != bChartRelays
        || (bTrip && (!bRelayTrip || RelayDate != Trip.Epoch || bRelaySky != Trip.bCelestial)))
    {
        if (!Chart.Ready())
        {
            return;
        }
        // In the same system with no trip only the relay's size has changed: the date stays, so the relay does not creep
        // away from a ship parked beside it.
        bSky = bRelaySky;
        bMoon = LunarReady();
        Date = RelayDate;
        if (bTrip)
        {
            bSky = Trip.bCelestial;
            bMoon = Trip.bLunar;
            Date = Trip.Epoch;
        }
        else if (RelaySystem != Code)
        {
            bSky = SolarReady();
            Date = Calendar();
        }
        if (Chart.Host(Code) == Code)
        {
            R = new (self) Class'GalaxyMapNormandyRoute';
            R.bCelestial = bSky;
            R.bLunar = bSky && bMoon;
            R.Epoch = Date;
            if (!R.LoadSystem(Code))
            {
                return;
            }
            bRead = Chart.RelayAt(R, P, Bearing, Share);
        }
        bChartSpot = bRead;
        ChartSpot = P;
        bRelayTrip = bTrip || (bRelayTrip && RelaySystem == Code);
        bRelaySky = bSky;
        RelayDate = Date;
        RelaySystem = Code;
        LastClearance = RelayClearance;
        bPublishedRelays = bChartRelays;
        bExactSpot = FALSE;
        LiveLog("relay chart for " $ Code $ ": " $ bRead $ " at " $ P $ ", planets at " $ (bSky ? Date : 0) $ " ms"
            $ (bTrip ? ", the trip's date" : ""));
    }
    if (bChartRelays && bRelaySpot && RelaySpotWorld / 100 == Code / 100
        && (!bExactSpot || VSize(ChartSpot - RelaySpotOffset) > 0.01))
    {
        if (!bChartSpot || VSize(ChartSpot - RelaySpotOffset) > 0.1)
        {
            LiveLog("relay measured in " $ Code $ " at " $ RelaySpotOffset $ ", chart was " $ ChartSpot);
        }
        ChartSpot = RelaySpotOffset;
        bChartSpot = TRUE;
        bExactSpot = TRUE;
        if (!bRelayTrip)
        {
            bRelaySky = SolarReady();
            RelayDate = Calendar();
        }
    }
    TripRelaySystem = bRelayTrip && bChartSpot ? Code : 0;
    TripRelayAt = ChartSpot;
    if (RelayMarker.Location != ChartSpot)
    {
        RelayMarker.SetLocation(ChartSpot);
    }
    // Publish the next approach's arm direction and scale as soon as the
    // drive crosses into its system. The cockpit sees the last 1.4 seconds
    // of the drive. Waiting for leg 8 would resize the relay in plain sight.
    C = GalaxyMapNormandyCourse(Trip);
    RelayMarker.Acceleration = vect(0,0,0);
    if (C != None && Flying() && Leg >= 0 && Leg < C.Spans.Length
        && (C.Spans[Leg].Grab > 0.0 || (C.IsJump(Leg) && Code == C.Legs[Leg].FromCode)
            || (C.Legs[Leg].Kind == 3 && Code == C.Legs[Leg].ToCode
                && Leg + 1 < C.Legs.Length && C.Legs[Leg + 1].Kind == 8)))
    {
        RelayMarker.Acceleration = C.RunAxis;
    }
    RelayMarker.Velocity.X = float(Code);
    RelayMarker.Velocity.Y = bChartSpot ? 1.0 : 0.0;
    RelayMarker.Velocity.Z = Now();
}

public function GalaxyMapNormandyRoute NewRoute(int FromWorld, int ToWorld, bool bRelayGoal)
{
    local GalaxyMapNormandyCourse C;
    local GalaxyMapNormandyRoute R;

    if (!bRelayGoal && FromWorld / 100 == ToWorld / 100)
    {
        R = new (self) Class'GalaxyMapNormandyRoute';
        R.bCloseTransfer = PilotAnswers();
        R.bCelestial = SolarReady();
        R.bLunar = LunarReady();
        R.Epoch = Calendar();
        return R;
    }
    C = new (self) Class'GalaxyMapNormandyCourse';
    C.Chart = Chart;
    C.bRelayGoal = bRelayGoal;
    C.bCloseTransfer = PilotAnswers();
    C.bCelestial = SolarReady();
    C.bLunar = LunarReady();
    C.Epoch = Calendar();
    return C;
}

public function bool InTransit()
{
    return Flying() && Trip != None && Trip.Legs.Length > Leg && Trip.Legs[Leg].FromCode != Trip.Legs[Leg].ToCode;
}

// Keep the local view through the straight pass. The zoom away starts
// when the cockpit enters the corridor, with the usual midpoint check.
public function bool ShowingLaunch()
{
    local GalaxyMapNormandyCourse C;

    C = GalaxyMapNormandyCourse(Trip);
    return InTransit() && C != None && Leg > 0 && C.IsJump(Leg) && TripSys == Trip.Legs[Leg].FromCode
        && LegTime < C.LaunchSeconds;
}

// Both the camera and the ship switch back to local coordinates on the same
// frame. Before this point the position is far inside the tunnel, outside the chart.
public function bool ShowingExit()
{
    return InTransit() && TripSys == Trip.Legs[Leg].ToCode
        && Trip.Legs[Leg].T - LegTime <= (Trip.Legs[Leg].Kind == 4 ? 2.8 : 1.65);
}

public function bool WideView()
{
    return InTransit() && (MapLevel == 1 || MapLevel == 2);
}

public function SaveArrival(string Why)
{
    if (LiveTrip == ELiveTrip.LT_Parked)
    {
        WriteParked(Why);
    }
    else if (Flying())
    {
        WriteTrip(Why);
    }
}

defaultproperties
{
    DepartTimeout = 10.0
    RelayRelease = 4.20
    RelayDelay = 0.08
    SpoolSeconds = 40.0
    SpoolLegSeconds = 4.0
    SpoolRate = 0.1
    RateEaseSeconds = 2.0
    Hurry = 1.0
    HurrySeconds = 1.0
    HurryStopSeconds = 0.5
    EaseInSeconds = 2.5
    OpenHoldSeconds = 1.0
    CheckpointSeconds = 1.0
    ViewerMaxY = 11400.0
    ViewerDeckZ = -36050.0
    ViewerDeckRange = 400.0
    LoadGraceSeconds = 10.0
    OrbitStartReach = 15.0
    BlendSeconds = 2.0
    FrameSeconds = 2.0
    CourseFrameRadius = 21.0
    ResumeSpotShare = (1.25, 1.45, 1.25, 1.45)
    ResumeSpotTurnDeg = (-20.0, -20.0, 160.0, 160.0)
    ResumeSlack = 2.0
    FastForwardMin = 1.0
    ContractVersion = 1
    DockCodes = (10101, 80101, 90101, 110101)
    bPoseLog = TRUE
    BNCProbePath = "BetterNormandyCockpit.BetterNormandyCockpitDirector.LiveFollowVersion"
    PoseTag = 'GalaxyMapNormandyLivePose'
    SubjectTag = 'GalaxyMapNormandyLiveSubject'
}
