Class GalaxyMapNormandyFlightPlan extends NormandyFlightPlanV1;

// A small world-owned clock survives the lift. The route is borrowed only
// during flight. No reference to the director or its level survives a handoff.
enum EFlightRecord
{
    FR_Empty,
    FR_Flying,
    FR_Away,
    FR_Orbit,
    FR_Stopped
};

var transient EFlightRecord Record;
var transient GalaxyMapNormandyRoute Route;
var transient float Remainder;
var transient int MapSlot;
var transient int SpotX;
var transient int SpotY;

public function SetRecord(EFlightRecord Next)
{
    Record = Next;
    if (Next != EFlightRecord.FR_Flying)
    {
        Route = None;
        Marker = None;
    }
    if (Next == EFlightRecord.FR_Empty)
    {
        SessionTable = None;
        Destroy();
    }
}

public function bool InOrbit()
{
    return Record == EFlightRecord.FR_Orbit;
}

public function bool Matches(BioGlobalVariableTable G)
{
    if (G == None || G != SessionTable || G.GetInt(778) != 1 || G.GetInt(768) != Serial || G.GetInt(13) == 0
        || G.GetInt(770) != OriginWorld || G.GetInt(771) != TargetWorld)
    {
        return FALSE;
    }
    if (InOrbit() || Record == EFlightRecord.FR_Stopped)
    {
        return G.GetInt(769) == 3 && G.GetInt(775) == GoalKind && G.GetInt(774) == SystemCode
            && G.GetInt(772) == EntryYaw && G.GetInt(776) == SpotX && G.GetInt(777) == SpotY;
    }
    return G.GetInt(769) == 1 || G.GetInt(769) == 2;
}

public function Depart(GalaxyMapNormandyLive L)
{
    local Vector P;
    local Vector H;
    local float Speed;
    local bool bReturn;

    bReturn = Record == EFlightRecord.FR_Away && Matches(L.Globals());
    if (!bReturn)
    {
        StartYaw = -1;
        StartPhase = 0.0;
        if (InOrbit() && TargetWorld == L.TripOrigin && Matches(L.Globals()))
        {
            StartYaw = EntryYaw;
            StartPhase = OrbitTime;
        }
        else if (Record == EFlightRecord.FR_Stopped && GoalKind == 2 && SystemCode == L.TripOrigin
            && Matches(L.Globals()))
        {
            // Opening the map releases the model of the relay. The
            // same berth heading is still needed for a direct launch.
            StartYaw = EntryYaw;
        }
    }
    PlanId = L.Serial + 1;
    SessionTable = L.Globals();
    OriginWorld = L.TripOrigin;
    TargetWorld = L.TripDest;
    Route = L.Trip;
    GoalKind = L.DestinationPark();
    FinalSection = Route.Legs.Length - 1;
    Section = -1;
    EntryYaw = -1;
    if (Route.PoseAt(FinalSection, Route.Legs[FinalSection].T, P, H, Speed))
    {
        EntryYaw = Route.YawOf(H);
    }
    SetRecord(EFlightRecord.FR_Flying);
}

public function Arrive(GalaxyMapNormandyLive L)
{
    // A repeat park write (e.g. delivery of a pending arrival) or a
    // cancelled departure must not restart an orbit.
    if (!InOrbit() || !Matches(L.Globals()))
    {
        OrbitTime = 0.0;
        Remainder = 0.0;
        Orbits = 0;
    }
    SessionTable = L.Globals();
    OriginWorld = L.TripOrigin;
    TargetWorld = L.TripDest;
    SystemCode = L.ParkSystem;
    GoalKind = L.ParkKind;
    SpotX = Round(L.ParkOffset.X * 10.0);
    SpotY = Round(L.ParkOffset.Y * 10.0);
    EntryYaw = L.ParkYaw & 65535;
    SetRecord(GoalKind == 1 && TargetWorld % 100 != 0 ? EFlightRecord.FR_Orbit : EFlightRecord.FR_Stopped);
}

// Group contiguous local legs. The corner of an approach often starts
// in the previous leg. A tunnel always separates two coordinate systems.
public function SelectSection(int Index)
{
    local GalaxyMapNormandyCourse C;
    local int I;

    Section = Index;
    FirstSection = Index;
    LastSection = Index;
    FinalSection = Route.Legs.Length - 1;
    SectionTime = Route.Legs[Index].T0;
    SectionLength = Route.Legs[Index].T;
    CaptureTime = -1.0;
    if (Route.Legs[Index].FromCode != Route.Legs[Index].ToCode)
    {
        BeginTime = SectionTime;
        EndTime = BeginTime;
        return;
    }
    while (FirstSection > 0 && Route.Legs[FirstSection-1].FromCode == SystemCode
        && Route.Legs[FirstSection-1].ToCode == SystemCode)
    {
        FirstSection--;
    }
    while (LastSection < FinalSection && Route.Legs[LastSection+1].FromCode == SystemCode
        && Route.Legs[LastSection+1].ToCode == SystemCode)
    {
        LastSection++;
    }
    BeginTime = Route.Legs[FirstSection].T0;
    EndTime = Route.Legs[LastSection].T0 + Route.Legs[LastSection].T;
    C = GalaxyMapNormandyCourse(Route);
    if (C != None)
    {
        for (I = FirstSection; I <= LastSection; I++)
        {
            if (C.Spans[I].Grab > 0.0)
            {
                CaptureTime = Route.Legs[I].T0 + C.Spans[I].TurnAt;
                break;
            }
        }
    }
}

public function Publish(GalaxyMapNormandyLive L)
{
    if (Record != EFlightRecord.FR_Flying || Route != L.Trip)
    {
        return;
    }
    SystemCode = L.TripSys;
    if (Section != L.Leg)
    {
        SelectSection(L.Leg);
    }
    NowTime = SectionTime + L.LegTime;
    Marker = L.PoseMarker;
    Serial = L.Serial;
}

public function bool ChartAt(float T, out Vector Point, out Vector Direction, out float Speed)
{
    local int I;

    if (Route == None || BeginTime >= EndTime || T < BeginTime - 0.001 || T > EndTime + 0.001)
    {
        return FALSE;
    }
    I = FirstSection;
    while (I < LastSection && T >= Route.Legs[I+1].T0)
    {
        I++;
    }
    return Route.MarkerAt(I, FClamp(T - Route.Legs[I].T0, 0.0, Route.Legs[I].T), Point, Direction, Speed);
}

// The map level hides the cockpit before the galaxy camera takes over.
public function bool Browsing()
{
    local BioPlayerController PC;
    local SFXGameModeGalaxy Mode;
    local LevelStreaming Panel;

    if (MapSlot >= 0 && MapSlot < WorldInfo.StreamingLevels.Length)
    {
        Panel = WorldInfo.StreamingLevels[MapSlot];
        if (Panel == None || Panel.PackageName != 'BIOA_NOR10_03_GM_LAY')
        {
            for (MapSlot = 0; MapSlot < WorldInfo.StreamingLevels.Length; MapSlot++)
            {
                Panel = WorldInfo.StreamingLevels[MapSlot];
                if (Panel != None && Panel.PackageName == 'BIOA_NOR10_03_GM_LAY')
                {
                    break;
                }
            }
        }
        if (MapSlot < WorldInfo.StreamingLevels.Length && (Panel.bIsVisible || Panel.bShouldBeVisible))
        {
            return TRUE;
        }
    }
    PC = BioPlayerController(GetALocalPlayerController());
    if (PC == None || PC.GameModeManager == None || PC.GameModeManager.GameModes.Length <= 9)
    {
        return FALSE;
    }
    Mode = SFXGameModeGalaxy(PC.GameModeManager.GameModes[9]);
    return Mode != None && Mode.bIsActive && Mode.GalaxyCam != None;
}

public event function Tick(float Dt)
{
    local BioWorldInfo W;
    local float Step;
    local float Next;

    W = BioWorldInfo(WorldInfo);
    if (W == None || !Matches(W.GetGlobalVariables()))
    {
        SetRecord(EFlightRecord.FR_Empty);
        return;
    }
    if (!InOrbit() || Dt <= 0.0 || WorldInfo.bPlayersOnly || WorldInfo.Pauser != None || Browsing())
    {
        return;
    }
    if (SessionTable.GetInt(13) / 100 != SystemCode / 100)
    {
        SetRecord(EFlightRecord.FR_Empty);
        return;
    }
    // Compensated addition preserves the fractions lost late in the lap.
    Step = Dt - Remainder;
    Next = OrbitTime + Step;
    Remainder = (Next - OrbitTime) - Step;
    OrbitTime = Next;
    if (OrbitTime >= 720.0)
    {
        OrbitTime -= 720.0;
        Orbits++;
    }
}
