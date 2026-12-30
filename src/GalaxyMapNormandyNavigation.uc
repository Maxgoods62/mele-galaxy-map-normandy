Class GalaxyMapNormandyNavigation extends Object;

// The camera may look at a system the ship is not in. Only the flight clock can move the ship.
// A preview holds native events across a single synchronous camera step, never between ticks.
var transient GalaxyMapNormandyLive Live;
var transient int Origin;
var transient int OriginViewing;
var transient bool bCloseRequested;
var transient Vector OriginPoint;
var transient int OriginYaw;
// The cluster map has its own scale. Never feed its cursor coordinates to the flight planner.
var transient int LastWorld;
var transient Vector LastPoint;
var transient int LastYaw;
var transient int Viewed;
var transient float LastDelta;
var transient int FailedMoves;
var string MapPath;

public function BioSeqEvt_GalaxyMap MapEvent(int I, string EventName)
{
    local BioSeqEvt_GalaxyMap E;

    E = BioSeqEvt_GalaxyMap(FindObject(MapPath $ "BioSeqEvt_GalaxyMap_" $ I, Class'BioSeqEvt_GalaxyMap'));
    return E != None && E.sEvent == EventName ? E : None;
}

public function OpenPlan()
{
    local int SystemCode;
    local int Body;

    Origin = Live.GetI(13);
    OriginViewing = Live.GetI(105);
    OriginPoint = Live.ShipSpotOffset;
    OriginYaw = Live.ShipSpotYaw;
    Live.PlanOriginLevel = Live.MapLevel;
    if (Live.MapLevel == 2)
    {
        if (Live.ParkedSpot(OriginPoint, OriginYaw, SystemCode) && SystemCode == Origin / 100 * 100)
        {
            Live.LiveLog("planning from the parked ship in cluster view");
        }
        else if (LastWorld == Origin)
        {
            OriginPoint = LastPoint;
            OriginYaw = LastYaw;
        }
        else if (Live.PlanView.LoadProbe(Origin / 100 * 100))
        {
            // A save made in cluster view has no system cursor. Use the actual orbit,
            // or the flight resumption point outside the planets for a free start.
            Body = Origin % 100 != 0 ? Live.PlanView.Probe.BodyOfWorld(Origin) : -1;
            if (Body >= 0)
            {
                OriginPoint = Live.PlanView.Probe.BodyPos(Body);
                OriginYaw = Live.PlanView.Probe.YawOf(-OriginPoint);
            }
            else
            {
                Live.ResumeSpotAt(Live.PlanView.Probe, 0, OriginPoint, OriginYaw);
            }
        }
    }
    Live.PlanOriginPoint = OriginPoint;
    Live.PlanOriginYaw = OriginYaw;
    Viewed = Origin / 100 * 100;
    FailedMoves = 0;
    Live.Chart.Ready();
}

public function bool AtOrigin()
{
    return Live.PlanOriginLevel == 2 ? Live.bMapSettled && Live.MapLevel == 2 && ClusterNumber() == Origin / 10000
        : AtSystem(Origin);
}

public function bool Returning()
{
    return Live.PlanView.Plan == EPlan.PL_Returning || (Live.PlanView.Plan == EPlan.PL_Committing
        && Live.bMapPanel && !AtSystem(Live.TripSys));
}

public function int ClusterNumber()
{
    local Actor A;

    A = Live.MapCam != None ? Live.MapCam.m_pSelectedCluster : None;
    if (A != None && Left(string(A.Tag), 7) ~= "Cluster")
    {
        return int(Mid(string(A.Tag), 7));
    }
    return Live.GetI(105) / 10000;
}

public function int ViewedSystem()
{
    local Actor A;
    local int N;

    if (Live.MapLevel != 3 || Live.MapCam == None)
    {
        return 0;
    }
    A = Live.MapCam.m_pSelectedSystem;
    if (A != None && Left(string(A.Tag), 6) ~= "System")
    {
        N = int(Mid(string(A.Tag), 6));
        if (N > 0 && ClusterNumber() > 0)
        {
            return ClusterNumber() * 10000 + N * 100;
        }
    }
    if (Viewed > 0)
    {
        return Viewed;
    }
    return Live.GetI(105) / 100 * 100;
}

public function bool AtSystem(int Code)
{
    return Live.bMapSettled && Code > 0 && ViewedSystem() == Code / 100 * 100;
}

public function Actor FindPlace(int Code, bool bCluster, bool bRequireVisible)
{
    local string Wanted;
    local Actor A;
    local int Row;
    local int NameRef;
    local string Text;

    if (Live.MapCam == None || !Live.Chart.Ready())
    {
        return None;
    }
    if (bCluster)
    {
        Wanted = "Cluster" $ Class'GalaxyMapNormandyRoute'.static.TwoDigits(Code / 10000);
    }
    else
    {
        Wanted = "System" $ Class'GalaxyMapNormandyRoute'.static.TwoDigits((Code / 100) % 100);
        Row = Live.Chart.SystemIndex(Code);
        if (Row < 0 || !Live.Chart.Systems.GetIntEntryIN(Row, 'Name', NameRef))
        {
            return None;
        }
    }
    foreach Live.MapCam.m_pDynamicObjects(A)
    {
        if (A == None || A.bDeleteMe || !(string(A.Tag) ~= Wanted) || (bRequireVisible && A.bHidden))
        {
            continue;
        }
        Text = string(A.Name);
        if (bCluster || Text == string(NameRef) || Left(Text, Len(string(NameRef)) + 1) == (string(NameRef) $ "_"))
        {
            return A;
        }
    }
    return None;
}

public function SelectCluster(int Code)
{
    local Actor A;
    A = FindPlace(Code, TRUE, FALSE);
    if (A != None)
    {
        Live.MapCam.m_pSelectedCluster = A;
    }
}

// One call into the game's own zoom, with its normal easing. Camera selection and 105 are the
// view, not a persistent travel. Keep those for Back and the title. Restore the actual location
// and player pause before this call returns. Check all event identities before changing anything.
public function bool CameraStep(bool bDown, int Code, Actor Target)
{
    local BioCameraBehaviorGalaxy Cam;
    local BioSeqEvt_GalaxyMap ClusterEvt;
    local BioSeqEvt_GalaxyMap SystemEvt;
    local BioSeqEvt_GalaxyMap PlanetEvt;
    local bool bCluster;
    local bool bSystem;
    local bool bPlanet;
    local bool bPlayers;
    local int Old;
    local int W;
    local int Previous;
    local bool bOK;

    Cam = Live.MapCam;
    if (Cam == None || !Live.bMapSettled || (bDown && Target == None))
    {
        return FALSE;
    }
    Old = Cam.m_nCurrentState;
    if ((bDown && (Old < 1 || Old >= 3)) || (!bDown && (Old < 2 || Old > 3)))
    {
        return FALSE;
    }
    ClusterEvt = MapEvent(1, "ClusterTransition");
    SystemEvt = MapEvent(2, "SystemTransition");
    PlanetEvt = MapEvent(3, "PlanetTransition");
    if (ClusterEvt == None || SystemEvt == None || PlanetEvt == None)
    {
        Live.LiveLog("view step refused: the map events have changed");
        return FALSE;
    }
    W = Live.GetI(13);
    Previous = Live.GetI(45);
    bPlayers = Live.Director.WorldInfo.bPlayersOnly;
    bCluster = ClusterEvt.bEnabled;
    bSystem = SystemEvt.bEnabled;
    bPlanet = PlanetEvt.bEnabled;
    if (bDown)
    {
        Cam.m_pSelectedObject = Target;
        if (Old == 1)
        {
            Cam.m_pSelectedSystem = None;
        }
        if (Old == 2)
        {
            // The camera is already at the target, so native entry cannot request travel.
            Cam.m_nActiveWorld = Code;
        }
    }
    ClusterEvt.bEnabled = FALSE;
    SystemEvt.bEnabled = FALSE;
    PlanetEvt.bEnabled = FALSE;
    Cam.m_bFirstStage = TRUE;
    Cam.m_bTransitionDown = bDown;
    Cam.m_fZoomTime = 0.0001;
    Cam.Tick(FMax(LastDelta, 0.0001));
    PlanetEvt.bEnabled = bPlanet;
    SystemEvt.bEnabled = bSystem;
    ClusterEvt.bEnabled = bCluster;
    Cam.m_nActiveWorld = W;
    if (Live.GetI(13) != W)
    {
        Live.Globals().SetInt(13, W);
    }
    Live.Director.WorldInfo.bPlayersOnly = bPlayers;
    bOK = Cam.m_nCurrentState == Old + (bDown ? 1 : -1);
    if (!bOK)
    {
        Cam.m_fZoomTime = 0.0;
    }
    if (bOK && Cam.m_nCurrentState == 2)
    {
        Cam.m_nExitMap = -1;
    }
    Viewed = bOK && Cam.m_nCurrentState == 3 ? Code : 0;
    Live.MapLevel = Cam.m_nCurrentState;
    Live.MapWorld = Cam.m_nActiveWorld;
    Live.bMapSettled = Cam.m_fZoomTime == 0.0 && !Cam.m_bPaused;
    // The flight camera also uses these steps. It must leave the parked ship
    // available as the next origin when the trip ends with the map still open.
    Live.PlanElsewhere = Live.PlanState() != 0 && !AtSystem(Origin);
    Live.LiveLog("view " $ Old $ " -> " $ Live.MapLevel $ " target " $ Code $ " viewing " $ Live.GetI(105)
        $ " active " $ W $ " previous " $ Previous $ " ok " $ bOK);
    return bOK;
}

public function bool Browse(int Code, optional Actor Pick)
{
    local int Target;
    local Actor Selected;

    if (!Live.bMapSettled || Live.MapCam == None || Live.MapLevel < 1 || Live.MapLevel > 2 || !Live.Chart.Ready())
    {
        return FALSE;
    }
    Selected = Code > 0 ? FindPlace(Code, Live.MapLevel == 1, TRUE) : (Pick != None ? Pick : Live.MapCam.m_pSelectedObject);
    if (Selected == None || Selected.bHidden || Selected.bDeleteMe || Live.MapCam.m_pDynamicObjects.Find(Selected) < 0)
    {
        return FALSE;
    }
    if (Live.MapLevel == 1 && Left(string(Selected.Tag), 7) ~= "Cluster")
    {
        Target = int(Mid(string(Selected.Tag), 7)) * 10000;
    }
    else if (Live.MapLevel == 2 && Left(string(Selected.Tag), 6) ~= "System")
    {
        Target = ClusterNumber() * 10000 + int(Mid(string(Selected.Tag), 6)) * 100;
    }
    if (Target <= 0 || !Live.Chart.Reachable(Target))
    {
        Live.LiveLog("no view into unavailable place " $ Target);
        return FALSE;
    }
    return CameraStep(TRUE, Target, Selected);
}

public function bool Up()
{
    return CameraStep(FALSE, 0, None);
}

// Move one level at a time. This also works when a trip was started with the map closed, then
// the player opens it part way through a jump. Planet view at the start is the director's return.
public function bool Seek(int Level, int Code)
{
    local Actor A;
    if (Live.MapLevel == 3 && (Level < 3 || ViewedSystem() != Code))
    {
        return Up();
    }
    if (Live.MapLevel == 2 && (Level < 2 || ClusterNumber() != Code / 10000))
    {
        return Up();
    }
    if (Live.MapLevel == 1 && Level > 1)
    {
        A = FindPlace(Code, TRUE, TRUE);
        return A != None && CameraStep(TRUE, Code / 10000 * 10000, A);
    }
    if (Live.MapLevel == 2 && Level == 3)
    {
        A = FindPlace(Code, FALSE, TRUE);
        return A != None && CameraStep(TRUE, Code, A);
    }
    return TRUE;
}

public function bool ReadyToCommit(int Kind)
{
    return !Live.bMapPanel || (Live.bMapSettled && Live.MapLevel == (Kind == 4 ? 1 : 2));
}

public function TickView(float DeltaTime)
{
    local int Level;
    local int Code;
    local bool bAim;

    LastDelta = DeltaTime;
    if (!Live.bMapPanel)
    {
        Gone();
        return;
    }
    if (!Live.bMapActive || Live.MapCam == None)
    {
        return;
    }
    if (bCloseRequested && Live.bMapSettled && CloseView())
    {
        return;
    }
    if (Live.MapLevel == 3 && Live.bMapSettled && Live.PlanState() == 0 && Live.bShipSpot
        && !Live.IsBusy() && !Live.bRelayBusy && Live.PlanBlock == "")
    {
        LastWorld = Live.ShipSpotWorld;
        LastPoint = Live.ShipSpotOffset;
        LastYaw = Live.ShipSpotYaw;
    }
    if (Live.PlanState() != 0)
    {
        Live.PlanElsewhere = !AtSystem(Origin);
        if (Returning())
        {
            Level = Live.PlanView.Plan == EPlan.PL_Returning ? Live.PlanOriginLevel : 3;
            Code = Origin / 100 * 100;
            bAim = TRUE;
        }
    }
    else if (Live.LiveTrip == ELiveTrip.LT_Departing && !Live.bResume && Live.GoingToRelay())
    {
        Level = 3;
        Code = Live.TripSys;
        bAim = TRUE;
    }
    else if (Live.bParkAway && Live.LiveTrip == ELiveTrip.LT_Parked)
    {
        Level = 3;
        Code = Live.ParkSystem;
        bAim = TRUE;
    }
    else if (Live.Flying() && GalaxyMapNormandyCourse(Live.Trip) != None && Live.LiveTrip != ELiveTrip.LT_Held)
    {
        Level = 3;
        Code = Live.TripSys;
        if (Live.InTransit() && !Live.ShowingLaunch() && !Live.ShowingExit())
        {
            Level = Live.Trip.Legs[Live.Leg].Kind == 4 ? 1 : 2;
        }
        bAim = TRUE;
    }
    if (!bAim || Live.MapLevel == 4)
    {
        return;
    }
    if (Live.bMapSettled && Live.MapPanel != None)
    {
        if (Seek(Level, Code))
        {
            FailedMoves = 0;
        }
        else
        {
            FailedMoves++;
            if (Live.bParkAway)
            {
                // Still another system's view: the director must not put the ship on the park here.
                Live.bMapSettled = FALSE;
            }
        }
    }
    if (FailedMoves >= 4)
    {
        // Do not fly the map cursor in the wrong system. The native Close restores its camera
        // from the real active world at the next opening. The trip can continue with the map down.
        FailedMoves = 0;
        Live.LiveLog("unable to follow the route at level " $ Live.MapLevel $ ", closing the map");
        CloseView();
    }
}

// Back just after confirmation may arrive during the camera's return. The movie ignores
// Close while zooming. Take it on the next settled frame and never access a removed panel.
public function bool CloseView()
{
    bCloseRequested = FALSE;
    if (!Live.PlanView.IsLivePanel(Live.MapPanel))
    {
        return FALSE;
    }
    Live.MapPanel.InvokeMethod("_root.exitGalaxyMap");
    Live.MapPanel = None;
    Live.MapHandler = None;
    Live.bMapSettled = FALSE;
    return TRUE;
}

// Esc during the return from a preview can remove the panel before the camera
// reaches home. Release the viewed world with the preview, even on this fast exit.
public function EndPreview()
{
    if (Origin != 0 && Live.LiveStart == ELiveStart.LV_Started && Live.GetI(13) == Origin
        && Live.GetI(105) != OriginViewing && Live.ContractMine("closing a preview"))
    {
        Live.Globals().SetInt(105, OriginViewing);
    }
    Origin = 0;
    OriginViewing = 0;
    Live.PlanElsewhere = FALSE;
}

public function Gone()
{
    EndPreview();
    Viewed = 0;
    bCloseRequested = FALSE;
    FailedMoves = 0;
}

defaultproperties
{
    MapPath = "BIOA_NOR10_03_DSG.TheWorld.PersistentLevel.Main_Sequence.GalaxyMap."
}
