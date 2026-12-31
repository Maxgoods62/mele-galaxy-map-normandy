Class GalaxyMapNormandyFlightPlan extends NormandyFlightPlanV3;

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
var transient array<ShipPoint> Guide;
var transient float GuideStep;
var transient int GuideSection;

// 757-767 are the map's optional companion to the original 768-779.
// A zero or unknown stamp means the ordinary parked or in-flight save.
// The low serial bits and both world codes guard against stale data.
public static function int Stamp(int Revision)
{
    return 5242880 + (Revision & 1048575);
}

// 5 and 6 are the lunar equivalents of 2 (orbit or route) and 4
// (free position). An older Sol visit keeps its original ephemeris
// until the player leaves. All other systems retain the V2 encoding.
public static function bool LunarSave(int Mode)
{
    return Mode == 5 || Mode == 6;
}

public static function bool FreeSave(int Mode)
{
    return Mode == 4 || Mode == 6;
}

public static function bool Saved(BioGlobalVariableTable G)
{
    if (G == None || G.GetInt(778) != 1 || G.GetInt(769) < 1 || G.GetInt(769) > 3
        || G.GetInt(760) != Stamp(G.GetInt(768)) || G.GetInt(765) != G.GetInt(770)
        || G.GetInt(766) != G.GetInt(771) || G.GetInt(761) < 0 || G.GetInt(761) >= 86400000
        || G.GetInt(763) < 0 || G.GetInt(763) >= 86400000 || G.GetInt(764) < 0 || G.GetInt(764) >= 86400000)
    {
        return FALSE;
    }
    if (FreeSave(G.GetInt(767)))
    {
        // A free start or stop. High half of 762 is the nose elevation
        // in hundredths of a degree, biased so the integer stays positive.
        if (G.GetInt(762) < 0 || (G.GetInt(762) >> 16) > 18000
            || VSize(SavedPoint(G)) > 1000.0)
        {
            return FALSE;
        }
        if (G.GetInt(769) != 3)
        {
            return G.GetInt(770) % 100 == 0;
        }
        return G.GetInt(775) == 3 && (G.GetInt(762) & 65535) == G.GetInt(772)
            && Abs(float(G.GetInt(757)) * 0.001 - float(G.GetInt(776))) <= 0.501
            && Abs(float(G.GetInt(758)) * 0.001 - float(G.GetInt(777))) <= 0.501;
    }
    // On a reflected approach the parked map tangent and the orbital
    // entry have different headings. Keep both in the existing block.
    if (G.GetInt(767) == 5 && G.GetInt(769) == 3 && G.GetInt(775) == 1 && G.GetInt(774) == 30100)
    {
        return G.GetInt(762) >= 1 && G.GetInt(762) <= 65536;
    }
    return (G.GetInt(767) == 1 || G.GetInt(767) == 2 || G.GetInt(767) == 5)
        && G.GetInt(762) >= 0 && G.GetInt(762) <= 65536
        && (G.GetInt(769) != 3 || G.GetInt(762) == (G.GetInt(772) & 65535) + 1);
}

public static function Vector SavedPoint(BioGlobalVariableTable G)
{
    local Vector P;

    P.X = float(G.GetInt(757)) * 0.0001;
    P.Y = float(G.GetInt(758)) * 0.0001;
    P.Z = float(G.GetInt(759)) * 0.0001;
    return P;
}

public static function bool SavedSky(BioGlobalVariableTable G)
{
    return Saved(G) && G.GetInt(767) != 1;
}

public static function Forget(BioGlobalVariableTable G)
{
    local int I;

    if (G.GetInt(760) == Stamp(G.GetInt(768)))
    {
        for (I = (FreeSave(G.GetInt(767)) ? 757 : 760); I <= 767; I++)
        {
            G.SetInt(I, 0);
        }
    }
}

// Docking ends this visit. Keep only the system date while the player
// is away. No destination, orbit, route or scene survives in this state.
public static function bool IdleDate(BioGlobalVariableTable G)
{
    return G != None && G.GetInt(769) == 0 && G.GetInt(767) == 3 && G.GetInt(760) == Stamp(G.GetInt(768))
        && G.GetInt(763) >= 0 && G.GetInt(763) < 86400000;
}

public function int AgeMillis()
{
    return ((Orbits % 120) * 720000 + Round(OrbitTime * 1000.0)) % 86400000;
}

public function SaveRecord(BioGlobalVariableTable G, int Revision)
{
    local bool bPark;
    local bool bSol;
    local int Yaw;
    local int Pitch;

    bPark = G.GetInt(769) == 3;
    if (SessionTable != G || OriginWorld != G.GetInt(770) || TargetWorld != G.GetInt(771)
        || (bPark && !InOrbit() && Record != EFlightRecord.FR_Stopped) || (!bPark && Record != EFlightRecord.FR_Flying))
    {
        Forget(G);
        return;
    }
    bSol = bLunar && (bPark ? SystemCode == 30100 : (OriginWorld / 100 == 301 || TargetWorld / 100 == 301));
    Yaw = bPark ? (bSol && InOrbit() ? OrbitYaw : EntryYaw) : StartYaw;
    G.SetInt(760, 0);
    if (bFreeSpot || FreeSave(G.GetInt(767)))
    {
        G.SetInt(757, bFreeSpot ? Round(FreePoint.X * 10000.0) : 0);
        G.SetInt(758, bFreeSpot ? Round(FreePoint.Y * 10000.0) : 0);
        G.SetInt(759, bFreeSpot ? Round(FreePoint.Z * 10000.0) : 0);
    }
    G.SetInt(761, bPark ? AgeMillis() : (Round(StartPhase * 1000.0) % 720000));
    Pitch = Clamp(Round(FreePitch * 100.0) + 9000, 0, 18000);
    G.SetInt(762, bFreeSpot ? ((Pitch << 16) | (Yaw & 65535)) : Yaw + 1);
    G.SetInt(763, Epoch);
    G.SetInt(764, SpinStart);
    G.SetInt(765, OriginWorld);
    G.SetInt(766, TargetWorld);
    G.SetInt(767, bSol ? (bFreeSpot ? 6 : 5) : (bFreeSpot ? 4 : (bCelestial ? 2 : 1)));
    G.SetInt(760, Stamp(Revision));
}

// Position on the shared day clock. Travel advances only with the
// confirmed leg. A stationary visit advances only with unpaused play.
public function int Calendar()
{
    if (!bCelestial)
    {
        return 0;
    }
    if (InOrbit() || Record == EFlightRecord.FR_Stopped)
    {
        return (Epoch + AgeMillis()) % 86400000;
    }
    return (Epoch + Round(NowTime * 1000.0)) % 86400000;
}

public function LoadVisit(BioGlobalVariableTable G)
{
    Orbits = G.GetInt(761) / 720000;
    OrbitTime = float(G.GetInt(761) % 720000) / 1000.0;
    Remainder = 0.0;
    Epoch = G.GetInt(763);
    SpinStart = G.GetInt(764);
}

public function ReadFree(BioGlobalVariableTable G)
{
    FreePoint = SavedPoint(G);
    FreePitch = float((G.GetInt(762) >> 16) - 9000) * 0.01;
}

// Accept the numerical path of this confirmed section only. The map
// remains the sole owner of the trip, time, stop and save.
public function OfferCurve(int Id, int Sys, int First, float Step, const out array<ShipPoint> Points)
{
    local float Last;

    Last = CaptureTime > BeginTime ? CaptureTime : EndTime;
    if (Record != EFlightRecord.FR_Flying || !bCelestial || Id != PlanId || Sys != SystemCode
        || First != FirstSection || Step <= 0.0 || Points.Length < 2 || Points.Length > 181
        || Abs(Step * float(Points.Length - 1) - (Last - BeginTime)) > 0.001)
    {
        return;
    }
    Guide = Points;
    GuideStep = Step;
    GuideSection = First;
}

// The spot where a flight was stopped. The guide is the path that the cockpit flies, and close to a planet it leaves the
// map's path by several units. With the map open the ship stays where the map shows her, else the route of the next
// flight starts beside her.
public function TakeStop(GalaxyMapNormandyLive L)
{
    local int I;
    local float T;
    local ShipPoint Q;
    local Vector Speed;

    FreePoint = L.ParkOffset;
    FreePitch = 0.0;
    if (L.bMapPanel || Record != EFlightRecord.FR_Flying || SystemCode != L.ParkSystem || Guide.Length < 2
        || GuideSection != FirstSection || EndTime <= BeginTime || (CaptureTime >= 0.0 && NowTime >= CaptureTime))
    {
        return;
    }
    T = (NowTime - BeginTime) / GuideStep;
    I = Clamp(int(T), 0, Guide.Length - 2);
    Q = Interpolate(Guide[I], Guide[I + 1], GuideStep, FClamp(T - float(I), 0.0, 1.0));
    FreePoint = RotateFlat(Q.P, FrameAngle) + Carry(NowTime, Speed);
    FreePitch = Q.Aim.Y;
    L.ParkYaw = Round((Q.Aim.X + FrameAngle) * 65536.0 / 360.0) & 65535;
}

public function UpdateSurface()
{
    local float U;

    SurfaceSeconds = float(SpinStart) / 1000.0;
    if (InOrbit() || Record == EFlightRecord.FR_Stopped)
    {
        // Integral of the 1.5 s ease into surface rotation.
        U = FClamp((float(Orbits) * 720.0 + OrbitTime) / 1.5, 0.0, 1.0);
        SurfaceSeconds += 1.5 * U * U * U * (1.0 - 0.5 * U)
            + FMax(0.0, float(Orbits) * 720.0 + OrbitTime - 1.5);
    }
}

public function LoadSky(int Code)
{
    local GalaxyMapNormandyRoute Reader;
    local SystemOrbit Body;
    local int I;

    if (Code == SystemCode && Paths.Length > 0)
    {
        return;
    }
    if (SystemCode > 0 && Code != SystemCode)
    {
        SpinStart = 0;
    }
    SystemCode = Code;
    Moon.ParentTurns = 0;
    Paths.Length = 0;
    if (!bCelestial)
    {
        return;
    }
    Reader = new (self) Class'GalaxyMapNormandyRoute';
    Reader.bCelestial = TRUE;
    Reader.bLunar = TRUE;
    if (!Reader.LoadSystem(Code))
    {
        return;
    }
    for (I = 0; I < Reader.Bodies.Length; I++)
    {
        Body.Centre = Reader.Bodies[I].ChartCentre;
        Body.Turns = Reader.Bodies[I].Turns;
        Body.Row = Reader.Bodies[I].RowId;
        Body.World = Reader.Bodies[I].World;
        Paths.AddItem(Body);
    }
    Moon = Reader.Moon;
}

// Carry the berth with its centre. The local orbital plane and entry
// direction stay fixed in space. Never rotate an already rounded spot.
public function Vector ParkPoint(Vector BasePoint)
{
    local int I;

    if (InOrbit() && bCelestial)
    {
        for (I = 0; I < Paths.Length; I++)
        {
            if (Paths[I].World == TargetWorld)
            {
                BasePoint += AtTime(I, Calendar()) - AtTime(I, Epoch);
                BasePoint.Z = 0.0;
                return BasePoint;
            }
        }
    }
    return BasePoint;
}

public function SetRecord(EFlightRecord Next)
{
    Record = Next;
    if (Next != EFlightRecord.FR_Flying)
    {
        Route = None;
        Marker = None;
        Guide.Length = 0;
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
    local int Body;

    bReturn = Record == EFlightRecord.FR_Away && Matches(L.Globals());
    if (!bReturn)
    {
        StartYaw = -1;
        StartPhase = 0.0;
        if (Record == EFlightRecord.FR_Empty && Saved(L.Globals()) && L.GetI(769) != 3)
        {
            StartYaw = FreeSave(L.GetI(767)) ? (L.GetI(762) & 65535) : L.GetI(762) - 1;
            StartPhase = float(L.GetI(761) % 720000) / 1000.0;
            Epoch = L.GetI(763);
            SpinStart = L.GetI(764);
            if (L.Trip.bCelestial && FreeSave(L.GetI(767)))
            {
                ReadFree(L.Globals());
                bFreeSpot = TRUE;
            }
        }
        else if (InOrbit() && TargetWorld == L.TripOrigin && Matches(L.Globals()))
        {
            StartYaw = bLunar ? OrbitYaw : EntryYaw;
            StartPhase = OrbitTime;
        }
        else if (Record == EFlightRecord.FR_Stopped && GoalKind == 2 && SystemCode == L.TripOrigin
            && Matches(L.Globals()))
        {
            // Opening the map releases the model of the relay. The
            // same berth heading is still needed for a direct launch.
            StartYaw = EntryYaw;
        }
        if (L.Trip.bCelestial && L.TripOrigin % 100 == 0)
        {
            if (!bFreeSpot || VSize2D(FreePoint - L.TripAt) > 0.1)
            {
                FreePoint = L.TripAt;
                FreePitch = 0.0;
            }
            StartYaw = L.TripYaw & 65535;
            bFreeSpot = TRUE;
        }
        else
        {
            bFreeSpot = FALSE;
        }
    }
    if (InOrbit() || Record == EFlightRecord.FR_Stopped)
    {
        SpinStart = Round(SurfaceSeconds * 1000.0) % 86400000;
    }
    bCelestial = L.Trip.bCelestial;
    bLunar = bCelestial && L.Trip.bLunar;
    Epoch = L.Trip.Epoch;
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
        OrbitYaw = EntryYaw;
        if (bLunar && TargetWorld / 100 == 301 && GoalKind == 1)
        {
            Body = Route.BodyOfWorld(TargetWorld);
            if (Body >= 0 && VSize2D(Route.BodyPos(Body) - P) > 0.01)
            {
                // Circle reads the standard approach yaw. Encode the
                // actual inward vector in that convention on either bend.
                OrbitYaw = Route.YawOf(Route.Rot2(Route.BodyPos(Body) - P, Route.ApproachPortDeg));
            }
        }
    }
    SetRecord(EFlightRecord.FR_Flying);
    UpdateSurface();
}

public function Arrive(GalaxyMapNormandyLive L)
{
    local bool bSame;
    local int VisitDate;
    local BioGlobalVariableTable G;

    G = L.Globals();
    // A repeat park write (e.g. delivery of a pending arrival) or a
    // cancelled departure must not restart an orbit.
    bSame = TargetWorld == L.TripDest && GoalKind == L.ParkKind && SystemCode == L.ParkSystem
        && EntryYaw == (L.ParkYaw & 65535) && SpotX == Round(L.ParkOffset.X * 10.0)
        && SpotY == Round(L.ParkOffset.Y * 10.0) && Matches(G);
    if (Record == EFlightRecord.FR_Empty && Saved(G) && G.GetInt(769) == 3 && G.GetInt(771) == L.TripDest)
    {
        LoadVisit(G);
        bCelestial = L.SolarReady() && SavedSky(G);
        bLunar = bCelestial && L.bHasLunar && LunarSave(G.GetInt(767));
        OrbitYaw = bLunar && L.ParkKind == 1 ? G.GetInt(762) - 1 : L.ParkYaw;
        bFreeSpot = bCelestial && FreeSave(G.GetInt(767));
        if (bFreeSpot)
        {
            ReadFree(G);
        }
    }
    else if (!bSame || Record == EFlightRecord.FR_Flying)
    {
        // TakeStop still needs the old dispatch date when converting
        // the saved curve to a position beside the moving Moon.
        VisitDate = Calendar();
        if (Record == EFlightRecord.FR_Flying && bLunar && L.ParkKind == 1 && L.ParkSystem == 30100)
        {
            OrbitYaw = (OrbitYaw + Round(FrameAngle * 65536.0 / 360.0)) & 65535;
        }
        else
        {
            OrbitYaw = L.ParkYaw & 65535;
        }
        if (Record == EFlightRecord.FR_Empty)
        {
            bCelestial = L.SolarReady();
            bLunar = bCelestial && L.bHasLunar && L.ParkSystem == 30100;
            if (bCelestial && IdleDate(G))
            {
                VisitDate = G.GetInt(763);
            }
        }
        if (InOrbit() || Record == EFlightRecord.FR_Stopped)
        {
            SpinStart = Round(SurfaceSeconds * 1000.0) % 86400000;
        }
        bFreeSpot = bCelestial && L.ParkKind == 3;
        if (bFreeSpot)
        {
            TakeStop(L);
        }
        Epoch = VisitDate;
        OrbitTime = 0.0;
        Remainder = 0.0;
        Orbits = 0;
    }
    if (bFreeSpot)
    {
        L.ParkOffset = FreePoint;
        L.ParkOffset.Z = 0.0;
    }
    SessionTable = G;
    OriginWorld = L.TripOrigin;
    TargetWorld = L.TripDest;
    LoadSky(L.ParkSystem);
    GoalKind = L.ParkKind;
    SpotX = Round(L.ParkOffset.X * 10.0);
    SpotY = Round(L.ParkOffset.Y * 10.0);
    EntryYaw = L.ParkYaw & 65535;
    if (SystemCode != 30100 || !bLunar)
    {
        OrbitYaw = EntryYaw;
    }
    OriginTurns = 0;
    TargetTurns = GoalKind == 1 ? TurnsOf(TargetWorld) : 0;
    FrameAngle = 0.0;
    FrameRate = 0.0;
    SetRecord(GoalKind == 1 && TargetWorld % 100 != 0 ? EFlightRecord.FR_Orbit : EFlightRecord.FR_Stopped);
    UpdateSurface();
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
    OriginTurns = 0;
    TargetTurns = 0;
    if (Route.Legs[Index].FromCode != Route.Legs[Index].ToCode)
    {
        Guide.Length = 0;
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
    OriginTurns = FirstSection == 0 ? TurnsOf(OriginWorld) : 0;
    TargetTurns = LastSection == FinalSection && GoalKind == 1 ? TurnsOf(TargetWorld) : 0;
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

public function Position(GalaxyMapNormandyLive L)
{
    if (Record != EFlightRecord.FR_Flying || Route != L.Trip)
    {
        return;
    }
    if (L.TripSys != SystemCode || (bCelestial && Paths.Length == 0))
    {
        LoadSky(L.TripSys);
        UpdateSurface();
    }
    if (Section != L.Leg)
    {
        SelectSection(L.Leg);
    }
    NowTime = SectionTime + L.LegTime;
    FrameAngle = AngleAt(NowTime);
    FrameRate = RateAt(NowTime);
}

public function Publish(GalaxyMapNormandyLive L)
{
    if (Record != EFlightRecord.FR_Flying || Route != L.Trip)
    {
        return;
    }
    Position(L);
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

// A ship left at rest does not follow a passing moon. Hold the same
// clock in both views before the next inward step can take Luna inside
// the departure reserve. An outward pass or an actual flight can leave.
public function bool HoldForLuna(float Dt)
{
    local Vector Here;
    local Vector Ahead;
    local int Stamp;

    if (!bLunar || !bFreeSpot || Record != EFlightRecord.FR_Stopped || Moon.ParentTurns <= 0)
    {
        return FALSE;
    }
    Stamp = Calendar();
    Here = LunarCentre(Moon, Stamp) - FreePoint;
    if (VSize(Here) > 1.0 + 0.03 * Dt)
    {
        return FALSE;
    }
    Ahead = LunarCentre(Moon, (Stamp + Max(100, Round(Dt * 1000.0))) % 86400000) - FreePoint;
    return VSize(Ahead) < VSize(Here);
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
    if ((!InOrbit() && Record != EFlightRecord.FR_Stopped) || Dt <= 0.0 || WorldInfo.bPlayersOnly
        || WorldInfo.Pauser != None || Browsing())
    {
        return;
    }
    if (SessionTable.GetInt(13) / 100 != SystemCode / 100)
    {
        SetRecord(EFlightRecord.FR_Empty);
        return;
    }
    if (HoldForLuna(Dt))
    {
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
        if (Orbits == 120)
        {
            // Keep the visit bounded on both sides of a save after a
            // full day without leaving. Account for the 0.75 seconds
            // consumed by the ease on the very first lap.
            Orbits = 0;
            SpinStart = (SpinStart + 86399250) % 86400000;
            if (SessionTable.GetInt(760) == Stamp(Serial))
            {
                SessionTable.SetInt(764, SpinStart);
            }
        }
    }
    UpdateSurface();
    // Keep a single scalar current for a save made at any time. This
    // is not a new trip checkpoint and must not restart the cockpit.
    if (SessionTable.GetInt(760) == Stamp(Serial))
    {
        SessionTable.SetInt(761, AgeMillis());
    }
}
