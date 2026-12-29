Class GalaxyMapNormandyCourse extends GalaxyMapNormandyRoute;

// An itinerary uses the same leg clock, pose interface, save fields and markers as a local route.
// Each call of Step builds one system, or gives the final orbit search its normal work budget.
// The two ends of a transit meet in the dark part of the tunnel. There is no common coordinate
// system for two star systems, so we never interpolate coordinates through that change of frame.
struct FlightSpan
{
    var GalaxyMapNormandyRoute LocalRoute;
    var int LocalLeg;
    var Vector Start;
    var Vector Finish;
    var Vector StartDir;
    var Vector FinishDir;
    var Vector Relay;
    var float Grab;
    var float Curve;
    var Vector MapA;
    var Vector MapB;
    var int FirstPoint;
    var int LastPoint;
    var float TurnAt;
    var int FirstKnot;
    var int LastKnot;
};

struct RunPoint
{
    var Vector P;
    var Vector H;
    var float Limit;
    var float S;
    var float T;
};

var float CrossingTurnAccel;
var array<float> MarkerRadiusShares;
var transient array<RunPoint> Run;
var transient Vector RunAxis;
var transient float RunSize;
var transient float RunSpeed;
var int RunYaw;
var float GateAlong;
var float GateAcross;
var float GateAngle;
var float AimAlong;
var float AimStart;
var float AimFull;
var float MaxLeadDeg;
var float GateHandle;
var float GateReach;
var float Along;
var float Across;
var float RunHandle;
var float RunReach;
var float TurnSeconds;
var float StraightSeconds;
var float LaunchSeconds;
var float TipAlong;
var array<float> Bends;
var array<Vector> LoopHandles;

var transient GalaxyMapNormandyChart Chart;
var transient array<int> SystemsToFly;
var transient array<FlightSpan> Spans;
var transient array<Vector> Points;
var transient array<float> Distances;
var transient array<float> Times;
var transient GalaxyMapNormandyRoute Approach;
var transient GalaxyMapNormandyRoute BestApproach;
var transient Vector EntryPoint;
var transient Vector EntryChord;
var transient float EntrySide;
var transient int EntryTrial;
var array<float> EntryAngles;
var float LongApproach;
var transient int BuildIndex;
var transient int JumpCount;
var transient bool bOriginalLinks;
var transient int DestinationSystem;
var transient bool bRelayGoal;
var transient int OriginRow;
var transient Vector OriginAt;
var array<float> DepartureAngles;
var float JumpSeconds;
var float DriveSeconds;

public function bool FailCourse(string Why)
{
    Problem = Why;
    SetPlanner(EPlanner.PN_Failed, Why);
    return FALSE;
}

public function bool Begin(int Code, int PacePct, bool bOrbit, int FromWorld, Vector At, int Yaw, int ToWorld)
{
    local int I;
    local array<int> Hosts;

    Clear("new course");
    Problem = "";
    SysCode = Code / 100 * 100;
    OriginCode = FromWorld;
    DestCode = ToWorld;
    DestinationSystem = DestCode / 100 * 100;
    bStarDest = ToWorld == DestinationSystem;
    Pace = FClamp(float(PacePct) * 0.01, 0.5, 3.0);
    if (Chart == None || !Chart.Ready() || !Chart.Reachable(DestinationSystem))
    {
        return FailCourse("the destination system is unavailable");
    }
    RunSize = Chart.Live.RelaySize > 0.0 ? Chart.Live.RelaySize : 1.0;
    RunAxis = HeadingOfYaw(RunYaw) * RunSize;
    RunSpeed = 5.0 * RunHandle / TurnSeconds;
    SystemsToFly.AddItem(SysCode);
    if (SysCode / 10000 != DestinationSystem / 10000)
    {
        bOriginalLinks = !Chart.Path(SysCode, DestinationSystem, Hosts, FALSE);
        if (bOriginalLinks && !Chart.Path(SysCode, DestinationSystem, Hosts, TRUE))
        {
            return FailCourse("no open relay path between " $ Code $ " and " $ ToWorld);
        }
        for (I = 0; I < Hosts.Length; I++)
        {
            if (Hosts[I] != SysCode)
            {
                SystemsToFly.AddItem(Hosts[I]);
            }
        }
        JumpCount = Hosts.Length - 1;
    }
    if (SystemsToFly[SystemsToFly.Length - 1] != DestinationSystem)
    {
        SystemsToFly.AddItem(DestinationSystem);
    }
    if (bRelayGoal && Chart.Host(DestinationSystem) != DestinationSystem)
    {
        return FailCourse("the system no longer hosts a relay");
    }
    if ((!bRelayGoal && SystemsToFly.Length < 2) || SystemsToFly.Length > 126)
    {
        return FailCourse("invalid number of systems");
    }
    bOrbitStart = bOrbit;
    bCloseTransfer = bCloseTransfer && bOrbitStart;
    StartPos = At;
    StartHeading = HeadingOfYaw(Yaw);
    BuildIndex = 0;
    AddLine("through " $ SystemsToFly.Length $ " systems, " $ JumpCount $ " jumps"
        $ (bOriginalLinks ? " (original Citadel links)" : ""));
    SetPlanner(EPlanner.PN_Building, "route from " $ FromWorld $ " to " $ ToWorld);
    return TRUE;
}

// This subclass schedules per-system work. The base planner still flies the destination spiral.
public function StartSearch()
{
}

public function FreeAll()
{
    Super.FreeAll();
    Spans.Length = 0;
    SystemsToFly.Length = 0;
    Points.Length = 0;
    Run.Length = 0;
    Distances.Length = 0;
    Times.Length = 0;
    Approach = None;
    BestApproach = None;
    EntryTrial = 0;
    JumpCount = 0;
    bOriginalLinks = FALSE;
}

public function bool Step()
{
    local int Code;
    local int Previous;
    local int Next;
    local bool bFromRelay;
    local bool bToRelay;
    local int I;
    local int Bearing;
    local float Share;
    local Vector P;
    local Vector A;
    local Vector B;
    local GalaxyMapNormandyRoute R;

    if (!IsBuilding())
    {
        return TRUE;
    }
    TicksUsed++;
    if (Approach != None)
    {
        return StepApproach();
    }
    Code = SystemsToFly[BuildIndex];
    Previous = BuildIndex == 0 ? 0 : SystemsToFly[BuildIndex - 1];
    Next = BuildIndex + 1 < SystemsToFly.Length ? SystemsToFly[BuildIndex + 1] : 0;
    bFromRelay = Previous > 0 && Previous / 10000 != Code / 10000;
    bToRelay = Next > 0 && Next / 10000 != Code / 10000;
    R = new (self) Class'GalaxyMapNormandyRoute';
    R.bCelestial = bCelestial;
    R.bLunar = bLunar;
    R.Epoch = Epoch;
    if (!R.LoadSystem(Code))
    {
        FailCourse(R.Problem);
        return TRUE;
    }
    if ((bToRelay || bFromRelay || (Next == 0 && bRelayGoal)) && !Chart.RelayAt(R, P, Bearing, Share))
    {
        FailCourse("no mass relay in " $ Code);
        return TRUE;
    }
    if (bFromRelay && bToRelay)
    {
        AddRun(R, P, P, 5);
    }
    else
    {
        if (Next == 0)
        {
            I = R.BodyOfWorld(DestCode);
            if (!bStarDest && !Chart.CanOrbit(R, I))
            {
                FailCourse("the destination is not shown");
                return TRUE;
            }
            B = bRelayGoal ? P : R.BodyPos(I);
        }
        else
        {
            B = bToRelay ? P : EdgePoint(R, Next, FALSE, P);
        }
        if (Previous == 0)
        {
            A = StartPos;
            if (bOrbitStart)
            {
                I = R.BodyOfWorld(OriginCode);
                if (I < 0)
                {
                    FailCourse("the origin is no longer in the map");
                    return TRUE;
                }
                OriginAt = R.BodyPos(I);
                OriginRow = R.Bodies[I].RowId;
                bCloseTransfer = bCloseTransfer && R.Bodies[I].Kind == 0;
                A = ClearStart(R, I, B, bToRelay);
            }
        }
        else
        {
            A = bFromRelay ? P : EdgePoint(R, Previous, TRUE, P, bToRelay);
        }
        if (Next == 0)
        {
            if (bRelayGoal)
            {
                FinishAtRelay(R, A, P, bFromRelay);
                return TRUE;
            }
            // The tunnel hides the change of heading. The exit and the
            // arrival spiral both take the direction of the winning approach.
            EntryPoint = A;
            EntryChord = Unit2(B - A);
            EntrySide = Cross2(A, B) > 0.0 ? -1.0 : 1.0;
            if (!TryApproach(R))
            {
                FailCourse("cannot start the final approach");
                return TRUE;
            }
            return FALSE;
        }
        if (bToRelay)
        {
            AddRun(R, A, P, Previous == 0 ? 1 : 8);
        }
        else
        {
            AddOpen(R, A, B, Previous == 0 ? 1 : 7);
        }
    }
    if (Previous > 0)
    {
        JoinTransit(Legs.Length - 2);
    }
    AddTransit(Code, Next, bToRelay);
    BuildIndex++;
    return FALSE;
}

// Leave the ship facing the hub, a little to starboard of it. The final curve approaches
// the core from inside the system when a relay is itself the destination of a jump.
public function FinishAtRelay(GalaxyMapNormandyRoute R, Vector A, Vector Relay, bool bFromRelay)
{
    local int N;
    local Vector Head;
    local Vector B;
    local float D;

    if (bFromRelay)
    {
        A = Relay - Unit2(Relay) * FMin(54.0, VSize(Relay) * 0.60);
    }
    D = VSize(Relay - A);
    if (D < 8.0)
    {
        FailCourse("already beside this relay");
        return;
    }
    Head = Unit2(Relay - A);
    B = Relay - Head * FMin(19.0, D * 0.58);
    N = Legs.Length;
    AddOpen(R, A, B, 6);
    Spans[N].Relay = Relay;
    Spans[N].FinishDir = Rot2(Head, 18.5);
    if (N > 0)
    {
        JoinTransit(N - 1);
    }
    EndPos = B;
    Bodies = R.Bodies;
    Moon = R.Moon;
    StarR = R.StarR;
    ShownOrbit = R.ShownOrbit;
    SetPlanner(EPlanner.PN_Ready, "berth beside the mass relay in " $ R.SysCode);
}

// Keep the normal entry on short, gentle approaches. A crowded orbit can
// force an unnecessarily sharp or long turn. Try a wider angle on the far
// side, then on the near side only if there is still a tight turn. Each
// candidate gets its normal work budget, never two planners in one tick.
public function bool TryApproach(GalaxyMapNormandyRoute R)
{
    local int Yaw;

    if (EntryTrial >= EntryAngles.Length)
    {
        return FALSE;
    }
    Yaw = YawOf(Rot2(EntryChord, EntryAngles[EntryTrial] * EntrySide));
    EntryTrial++;
    R.bCelestial = bCelestial;
    R.bLunar = bLunar;
    R.Epoch = Epoch;
    if (!R.Begin(DestinationSystem, Round(Pace * 100.0), FALSE, DestinationSystem, EntryPoint, Yaw, DestCode))
    {
        return FALSE;
    }
    Approach = R;
    return TRUE;
}

public function bool TightEntry(GalaxyMapNormandyRoute R)
{
    return R.BestMinRadius >= 0.0 && R.BestMinRadius < R.MinTurnRadius;
}

public function bool BetterEntry()
{
    if (BestApproach == None)
    {
        return TRUE;
    }
    if (TightEntry(Approach) != TightEntry(BestApproach))
    {
        return !TightEntry(Approach);
    }
    if (Approach.BestFails != BestApproach.BestFails)
    {
        return Approach.BestFails < BestApproach.BestFails;
    }
    return Approach.PlanTime < BestApproach.PlanTime;
}

public function bool StepApproach()
{
    if (!Approach.Step())
    {
        return FALSE;
    }
    if (Approach.IsReady() && BetterEntry())
    {
        BestApproach = Approach;
    }
    if (EntryTrial < EntryAngles.Length && (BestApproach == None || TightEntry(BestApproach)
        || (EntryTrial == 1 && BestApproach.PlanTime * FMin(Pace, 1.0) > LongApproach)))
    {
        if (TryApproach(new (self) Class'GalaxyMapNormandyRoute'))
        {
            return FALSE;
        }
    }
    if (BestApproach == None)
    {
        FailCourse("final approach: " $ Approach.Problem);
        return TRUE;
    }
    Approach = BestApproach;
    BestApproach = None;
    if (EntryTrial > 1)
    {
        AddLine("  compared " $ EntryTrial $ " arrival headings, chose " $ Tenth(Approach.PlanTime)
            $ " s with turn radius " $ Tenth(Approach.BestMinRadius));
    }
    FinishApproach();
    return TRUE;
}

public function FinishApproach()
{
    local int I;
    local int Link;
    local float V0;
    local LTLeg L;
    local FlightSpan F;

    Link = Legs.Length - 1;
    Approach.PreviewDelay = PlanTime;
    F.LocalRoute = Approach;
    for (I = 0; I < Approach.Legs.Length; I++)
    {
        L = Approach.Legs[I];
        F.LocalLeg = I;
        Approach.PoseAt(I, 0.0, F.Start, F.StartDir, V0);
        Approach.PoseAt(I, L.T, F.Finish, F.FinishDir, V0);
        if (I == Approach.Legs.Length - 1 && !bStarDest)
        {
            L.Kind = 6;
        }
        AppendLeg(L, F);
    }
    JoinTransit(Link);
    // Subject indices of the local arrival legs now refer to this table.
    Bodies = Approach.Bodies;
    Moon = Approach.Moon;
    StarR = Approach.StarR;
    ShownOrbit = Approach.ShownOrbit;
    EndPos = Spans[Spans.Length - 1].Finish;
    SetPlanner(EPlanner.PN_Ready, "route ready: " $ Legs.Length $ " legs, " $ Tenth(PlanTime) $ " seconds");
}

public function AppendLeg(LTLeg L, FlightSpan F)
{
    L.T0 = PlanTime;
    L.S0 = PlanLength;
    PlanTime += L.T;
    PlanLength += L.Length;
    Legs[Legs.Length] = L;
    Spans[Spans.Length] = F;
    AddLine("  " $ L.Kind $ " " $ L.FromCode $ " -> " $ L.ToCode $ ", " $ Tenth(L.T) $ " s");
}

public function bool IsJump(int I)
{
    return I >= 0 && I < Legs.Length && Legs[I].Kind == 4;
}

public function bool IsTransit(int I)
{
    return I >= 0 && I < Legs.Length && Legs[I].FromCode != Legs[I].ToCode;
}

// Never start the ship inside a close companion or the star. Among equally clear
// orbit points favour the original tangent. A surface has to be six units away
// before extra room stops improving the choice.
public function Vector ClearStart(GalaxyMapNormandyRoute R, int FromBody, Vector Goal, bool bRun)
{
    local Vector P;
    local Vector Best;
    local Vector Centre;
    local Vector ToGoal;
    local float Radius;
    local float BestScore;
    local float Room;
    local float Score;
    local int I;
    local int J;

    Centre = R.BodyPos(FromBody);
    ToGoal = Unit2(Goal - Centre);
    Radius = R.OrbitDist(FromBody);
    BestScore = -100000.0;
    for (I = 0; I < DepartureAngles.Length; I++)
    {
        P = Centre + Rot2(ToGoal, DepartureAngles[I]) * Radius;
        Room = VSize(P) - R.StarR;
        if (bRun)
        {
            Room = FMin(Room, ArmGap(P, Goal) - 13.0 * RunSize);
        }
        for (J = 0; J < R.Bodies.Length; J++)
        {
            if (J != FromBody && !R.Bodies[J].bNever && R.Bodies[J].Kind == 0)
            {
                Room = FMin(Room, VSize(P - R.BodyPos(J)) - R.Bodies[J].R);
            }
        }
        Score = FMin(6.0, Room) - 0.30 * float(I);
        if (Score > BestScore)
        {
            Best = P;
            BestScore = Score;
        }
        if (Room >= 6.0)
        {
            break;
        }
    }
    return Best;
}

// Position on the exit or entry circle. The cluster bearing is a preference, not permission to
// fly straight through another world. Look for an open lane on either side of that bearing.
public function Vector EdgePoint(GalaxyMapNormandyRoute R, int Other, bool bInward, Vector Avoid, optional bool bRun)
{
    local Vector D;
    local Vector E;
    local Vector Best;
    local Vector P;
    local float Score;
    local float High;
    local float Dist;
    local float Turn;
    local int I;
    local int J;

    D = Unit2(Chart.MapAt(Other, FALSE) - Chart.MapAt(R.SysCode, FALSE));
    High = -100000.0;
    for (I = 0; I <= 12; I++)
    {
        Turn = float((I + 1) / 2) * (I % 2 == 1 ? 12.0 : -12.0);
        E = Rot2(D, Turn + (bInward ? 12.0 : -12.0));
        P = E * FMax(40.0, R.ShownOrbit * (bInward ? 1.24 : 1.46));
        Dist = FMin(42.0, (bRun ? ArmGap(P, Avoid) : VSize(P - Avoid)) - 25.0);
        for (J = 0; J < R.Bodies.Length; J++)
        {
            if (!R.Bodies[J].bNever && R.Bodies[J].Kind < 3)
            {
                Dist = FMin(Dist, VSize(P - R.BodyPos(J)) - R.KeepOut(J));
            }
        }
        Score = Dist - 0.18 * Abs(Turn);
        if (Score > High)
        {
            High = Score;
            Best = P;
        }
    }
    return Best;
}

// Pick a bowed path for a drive leg or a visit to a relay.
// A departure can start with the target directly astern. Reserve turn
// and braking time as well as a distance-dependent cruise. Preserve
// longer plans, including slower travel settings.
public function float FromOrbitSeconds(float Distance)
{
    return FMax(33.0, 27.0 + Distance / (12.0 * FClamp(Pace, 0.75, 1.30)));
}

public function Vector BowPoint(Vector A, Vector B, float Curve, float T)
{
    return A + (B - A) * T + Rot2(Unit2(B - A), 90.0) * (4.0 * Curve * T * (1.0 - T));
}

public function float Margin(GalaxyMapNormandyRoute R, Vector P, Vector A)
{
    local int J;
    local float D;
    local float Room;
    local Vector Q;

    Room = VSize(P) - FMin(R.StarKeep(), 0.95 * VSize(A));
    for (J = 0; J < R.Bodies.Length; J++)
    {
        if (R.Bodies[J].bNever || R.Bodies[J].Kind >= 3)
        {
            continue;
        }
        Q = R.BodyPos(J);
        D = VSize(P - Q) - FMin(R.KeepOut(J), FMax(0.0, VSize(A - Q) - 1.0));
        Room = FMin(Room, D);
    }
    return Room;
}

public function float ChooseBend(GalaxyMapNormandyRoute R, Vector A, Vector B)
{
    local float Best;
    local float Cost;
    local float Bend;
    local float D;
    local float Room;
    local float Result;
    local int I;
    local int J;
    local Vector P;

    Best = 10000000.0;
    for (I = 0; I < 16; I++)
    {
        D = float(I / 2);
        Bend = (I % 2 == 0 ? 1.0 : -1.0) * (0.13 + 0.065 * D) * FMax(22.0, VSize(B - A));
        Room = 1000.0;
        for (J = 1; J < 33; J++)
        {
            P = BowPoint(A, B, Bend, float(J) / 33.0);
            Room = FMin(Room, Margin(R, P, A));
        }
        Cost = FMax(0.0, -Room) * 100.0 + D;
        if (bOrbitStart && BuildIndex == 0 && I % 2 == 0)
        {
            Cost += 1.5;
        }
        if (Cost < Best)
        {
            Best = Cost;
            Result = Bend;
        }
        if (Cost == 0.0)
        {
            break;
        }
    }
    return Result;
}

public function AddOpen(GalaxyMapNormandyRoute R, Vector A, Vector B, int Kind)
{
    local FlightSpan F;
    local LTLeg L;
    local int I;
    local int K;
    local float U;
    local float T;
    local float Total;
    local float V0;
    local float V1;
    local float Limit;
    local float BaseSpeed;
    local float Turn;
    local float Span;
    local Vector P;
    local Vector Lo;
    local Vector Hi;
    local Vector PrevDir;
    local Vector H;
    local Vector Side;
    local MarkerKnot Q;
    local float BerthYaw;

    F.FirstPoint = Points.Length;
    F.FirstKnot = KnotsForView.Length;
    F.Start = A;
    F.Finish = B;
    F.Curve = ChooseBend(R, A, B);
    Side = Rot2(Unit2(B - A), 90.0) * (4.0 * F.Curve);
    L.FromCode = R.SysCode;
    L.ToCode = R.SysCode;
    L.Kind = Kind;
    L.Subject = -1;
    L.SubjectRole = Kind == 1 && OriginRow > 0 ? 1 : 0;
    Lo = A;
    Hi = A;
    BaseSpeed = 22.0 * Pace;
    V0 = Kind == 1 || Kind == 6 || Kind == 7 ? 0.0 : 14.0;
    for (I = 0; I <= 96; I++)
    {
        U = float(I) / 96.0;
        P = BowPoint(A, B, F.Curve, U);
        K = Points.Length;
        Points[K] = P;
        Lo.X = FMin(Lo.X, P.X);
        Lo.Y = FMin(Lo.Y, P.Y);
        Hi.X = FMax(Hi.X, P.X);
        Hi.Y = FMax(Hi.Y, P.Y);
        if (I > 0)
        {
            H = Unit2(P - Points[K - 1]);
            if (I == 1)
            {
                F.StartDir = H;
                PrevDir = H;
            }
            Turn = TurnDeg(PrevDir, H);
            Span = VSize(P - Points[K - 1]);
            Total += Span;
            Limit = FMin(BaseSpeed, YawCapDeg * Span / FMax(0.001, Turn));
            if (Kind == 6)
            {
                Limit = FMin(Limit, Sqrt(2.0 * AMax * VSize(B - P)));
            }
            V1 = FMin(Limit, Sqrt(V0 * V0 + 2.0 * AMax * Span));
            T += 2.0 * Span / FMax(0.1, V0 + V1);
            PrevDir = H;
            V0 = V1;
        }
        Distances[K] = Total;
        Times[K] = T;
        // The chord is used for map timing. The window view can use the
        // exact tangent, even where this curve meets a straight transit.
        Q.P = P;
        Q.T = T;
        Q.V = Unit2(B - A + Side * (1.0 - 2.0 * U));
        Q.Yaw = Ang(Q.V);
        Q.V *= V0;
        KnotsForView.AddItem(Q);
    }
    F.FinishDir = H;
    L.T = FMax(T, 5.5);
    // The cockpit has to leave a moving orbit even when the map draws
    // just a short arc to the berth. Quote the full turn before Travel.
    if (bCloseTransfer && Legs.Length == 0)
    {
        // A berth needs a final brake to rest, unlike a launch.
        L.T = FMax(L.T, FromOrbitSeconds(Total) + (Kind == 6 ? 3.0 : 0.0));
    }
    if (Kind == 6)
    {
        // Preserve the bend that avoided the other worlds. Allow time to face the hub
        // without changing the route under the ship at the very end.
        L.T = FMax(L.T, 2.0 * TurnDeg(H, Rot2(Unit2(B - A), 18.5)) / YawCapDeg);
        BerthYaw = Ang(B - A) + 18.5 * DegToRad;
        KnotsForView[KnotsForView.Length - 1].V = vect(0,0,0);
    }
    F.LastKnot = KnotsForView.Length - 1;
    for (I = F.FirstKnot; I <= F.LastKnot; I++)
    {
        KnotsForView[I].T *= L.T / FMax(0.00001, T);
        KnotsForView[I].V *= T / L.T;
        if (Kind == 6)
        {
            U = FClamp((KnotsForView[I].T / L.T - 0.20) / 0.80, 0.0, 1.0);
            KnotsForView[I].Yaw += WrapPi(BerthYaw - KnotsForView[I].Yaw)
                * (U * U * (3.0 - 2.0 * U));
        }
    }
    // At a receiving relay there is no stop. Start at one quarter of
    // the next knot's speed and meet it at the original place and time.
    if (Legs.Length > 0)
    {
        KnotsForView[F.FirstKnot].V = DirOf(KnotsForView[F.FirstKnot].Yaw)
            * (0.25 * VSize(KnotsForView[F.FirstKnot + 1].V));
    }
    SteerMarker(F.FirstKnot, F.LastKnot, 0.0, MinTurnRadius, MarkerTurnAccel);
    L.Length = Total;
    L.Centre = (Lo + Hi) * 0.5;
    if (Legs.Length == 0)
    {
        StartPos = F.Start;
        StartHeading = F.StartDir;
    }
    AppendLeg(L, F);
}

public function bool OpenPose(FlightSpan F, float Fraction, float Seconds, out Vector P, out Vector H, out float Speed)
{
    local int I;
    local int J;
    local int M;
    local int K;
    local float T;
    local float LengthT;
    local float U;
    local float DT;
    local Vector D;

    K = F.FirstPoint;
    I = K;
    J = I + 96;
    LengthT = Times[J];
    T = Fraction * LengthT;
    while (I + 1 < J)
    {
        M = (I + J) / 2;
        if (Times[M] > T)
        {
            J = M;
        }
        else
        {
            I = M;
        }
    }
    DT = FMax(0.00001, Times[J] - Times[I]);
    U = (float(I - K) + (T - Times[I]) / DT) / 96.0;
    Speed = (Distances[J] - Distances[I]) * LengthT / DT / Seconds;
    D = F.Finish - F.Start;
    P = BowPoint(F.Start, F.Finish, F.Curve, U);
    H = Unit2(D + Rot2(Unit2(D), 90.0) * (4.0 * F.Curve * (1.0 - 2.0 * U)));
    return TRUE;
}

// The big ring is the model origin, the long forks point along local -X.
// Express the fly-by in the model's plane, with +X running down the forks
// and +Y across the gap to the ship. RunAxis includes the map size setting.
public function float ArmGap(Vector P, Vector Relay)
{
    local float X;

    X = Dot2(P - Relay, RunAxis) / (RunSize * RunSize);
    return VSize(P - Relay - RunAxis * FClamp(X, -15.0, 34.0));
}

public function Vector GateAt(Vector Relay)
{
    return Relay + GateAlong * RunAxis + GateAcross * Rot2(RunAxis, 90.0);
}

// Aim down the launch lane, beyond the tips. The ship can turn its bow
// while carrying sideways velocity in space. One aim point for the whole
// pass gives the ring and the two arms their own rates of motion in the glass.
public function Vector AimAt(Vector Relay)
{
    return Relay + AimAlong * RunAxis + Across * Rot2(RunAxis, 90.0);
}

// A quintic Bezier with zero curvature at both ends. Its derivative
// gives the speed. The bow is already looking down the launch lane.
public function RunPose(Vector Relay, float T, out Vector P, out Vector H, out float Speed)
{
    local Vector A;
    local Vector B;
    local Vector C;
    local Vector D;
    local Vector E;
    local Vector F;
    local float U;
    local float V;

    F = Relay + Along * RunAxis + Across * Rot2(RunAxis, 90.0);
    if (T >= TurnSeconds)
    {
        Speed = RunSpeed * RunSize;
        H = RunAxis / RunSize;
        P = F + H * (Speed * (T - TurnSeconds));
        return;
    }
    H = Rot2(RunAxis, GateAngle);
    A = GateAt(Relay);
    B = A + H * GateHandle;
    C = A + H * GateReach;
    D = F - RunAxis * RunReach;
    E = F - RunAxis * RunHandle;
    U = FMax(T, 0.0) / TurnSeconds;
    V = 1.0 - U;
    A = V*A + U*B;
    B = V*B + U*C;
    C = V*C + U*D;
    D = V*D + U*E;
    E = V*E + U*F;
    A = V*A + U*B;
    B = V*B + U*C;
    C = V*C + U*D;
    D = V*D + U*E;
    A = V*A + U*B;
    B = V*B + U*C;
    C = V*C + U*D;
    A = V*A + U*B;
    B = V*B + U*C;
    P = V*A + U*B;
    H = Unit2(AimAt(Relay) - P);
    Speed = 5.0 * VSize(B - A) / TurnSeconds;
}

// Keep travelling down the same line during the launch. The tips come
// abeam at the hand-off to warp. Only accelerate hard under full cover.
public function RunLaunch(float T, out float Span, out float Speed)
{
    local float U;
    local float Extra;
    local float Hidden;
    local float Pull;

    U = FMin(1.0, T / LaunchSeconds);
    Extra = TipAlong - Along - RunSpeed * (StraightSeconds + LaunchSeconds);
    // A continuous velocity at capture followed by a hard release.
    // The seventh power puts most of the pull in the final half second.
    Pull = U * U * U;
    Pull *= Pull;
    Span = (RunSpeed * U * LaunchSeconds + Extra * Pull * U) * RunSize;
    Speed = (RunSpeed + 7.0 * Extra * Pull / LaunchSeconds) * RunSize;
    Hidden = FMax(0.0, T - LaunchSeconds);
    Span += Speed * Hidden + 4.0 * Hidden * Hidden + Hidden * Hidden * Hidden * Hidden;
    Speed += 8.0 * Hidden + 4.0 * Hidden * Hidden * Hidden;
}

public function JoinPoint(Vector A, Vector B, Vector C, Vector D, float U, out Vector P, out Vector H)
{
    local float V;

    V = 1.0 - U;
    A = V*A + U*B;
    B = V*B + U*C;
    C = V*C + U*D;
    A = V*A + U*B;
    B = V*B + U*C;
    P = V*A + U*B;
    H = Unit2(B - A);
}

// An orbit or a drive arrival has a known start but a free departure
// heading. A crossing starts at the same relay it will use next. One
// continuous curve through the system returns to the start of the run.
// Score these against the installed planets, including changed layouts.
public function ChooseJoin(GalaxyMapNormandyRoute R, Vector Relay, Vector A, bool bLoop,
    out Vector Handle1, out Vector Handle2)
{
    local int I;
    local int J;
    local Vector Gate;
    local Vector Head;
    local Vector D;
    local Vector B;
    local Vector C;
    local Vector P;
    local Vector H;
    local Vector Prev;
    local Vector LastDir;
    local float Length;
    local float Reach;
    local float Bend;
    local float Room;
    local float Gap;
    local float Far;
    local float Radius;
    local float Angle;
    local float Turn;
    local float Score;
    local float Best;
    local float Depth;
    local float Orbit;
    local float Outer;
    local float EntryRadius;
    local float U;
    local int Samples;

    Gate = GateAt(Relay);
    Head = Unit2(Rot2(RunAxis, GateAngle));
    D = Gate - A;
    Length = VSize(D);
    Bend = 0.22 * TurnDeg(Head, Unit2(D)) / 180.0;
    Best = 100000000.0;
    Samples = bLoop ? 48 : 33;
    Orbit = FMax(1.0, VSize(Relay));
    Outer = FMax(1.34 * R.ShownOrbit, VSize(A));
    EntryRadius = 5.0 * GateHandle * RunSize / (TurnSeconds * 0.98 * YawCapDeg * DegToRad);
    for (I = 0; I < (bLoop ? LoopHandles.Length : Bends.Length); I++)
    {
        if (bLoop)
        {
            B = A + Rot2(RunAxis, LoopHandles[I].X) * (LoopHandles[I].Y * Orbit / RunSize);
            // Keep the far end of the bend about the same distance
            // from the star when the entry moves with the relay size.
            Reach = LoopHandles[I].Z * Orbit - GateAcross * (RunSize - 1.0);
            Reach = FMax(14.0 * RunSize, Reach);
        }
        else
        {
            B = A + D * (I < 9 ? 0.36 : 0.43) + Rot2(D, 90.0) * Bends[I];
            Reach = I < 9 ? 0.35 : 0.70;
            Reach = FClamp(Length * (Reach + Bend), 14.0 * RunSize, FMax(48.0, 56.0 * RunSize));
        }
        // The final radius of a cubic is 1.5 * reach^2 / lateral offset.
        // Leave room to enter the turn at its actual speed, including
        // the last sampled chord and the larger relay settings.
        Reach = FMax(Reach, 1.10 * Sqrt(EntryRadius * Abs(Cross2(B - Gate, Head)) / 1.5));
        C = Gate - Head * Reach;
        Room = 1000.0;
        Gap = 1000.0;
        Radius = 10000.0;
        Far = 0.0;
        Depth = 0.0;
        Turn = 0.0;
        Prev = A;
        LastDir = Unit2(B - A);
        for (J = 1; J <= Samples; J++)
        {
            U = float(J) / float(Samples);
            // Check more closely where the ship leaves a planet. A wide
            // first chord can skip a small companion or the departure orbit.
            if (!bLoop)
            {
                U = U * U * (3.0 - 2.0 * U);
            }
            JoinPoint(A, B, C, Gate, U, P, H);
            Angle = TurnDeg(LastDir, H);
            Radius = FMin(Radius, VSize(P - Prev) * RadToDeg / FMax(0.001, Angle));
            Room = FMin(Room, Margin(R, P, A));
            Far = FMax(Far, VSize(P));
            if (bLoop)
            {
                Depth = FMax(Depth, VSize(P - Relay));
            }
            else
            {
                Turn += Angle;
                Gap = FMin(Gap, FMin(VSize(P - Relay) - 9.0 * RunSize, ArmGap(P, Relay) - 6.0 * RunSize));
            }
            LastDir = H;
            Prev = P;
        }
        if (bLoop)
        {
            // Prefer a broad sweep past a world to a distant loop in
            // empty space. A clear path and a gentle turn come first.
            Depth /= Orbit;
            Score = 100.0 * FMax(0.0, 0.5 - Room)
                + 300.0 * FMax(0.0, Far / FMax(1.0, R.ShownOrbit) - 1.50)
                + 18.0 * FMax(0.0, 16.0 - Radius)
                + 12.0 * FMax(0.0, Depth - 0.93) + 20.0 * FMax(0.0, 0.68 - Depth)
                + 0.3 * FMax(0.0, LoopHandles[I].X - 168.0)
                + 0.15 * FClamp(Room, 0.0, 13.0) + 0.07 * float(I);
        }
        else
        {
            Score = FMax(0.0, -Room) * 100.0 + FMax(0.0, -Gap) * 250.0
                + FMax(0.0, 14.0 - Radius) * 2.0 + FMax(0.0, 8.0 - Radius) * 10.0
                + FMax(0.0, Far - Outer) * 0.15 + Turn * 0.032 + float(I) * 0.15;
        }
        if (Score < Best)
        {
            Best = Score;
            Handle1 = B;
            Handle2 = C;
        }
        if (Best < (bLoop ? 0.07 : 0.15) * float(I + 1))
        {
            break;
        }
    }
}

// Let the pilot look past the relay before it fills the glass. Work back
// from the required entry heading, so a late turn cannot leave a last-frame
// correction. A route arriving from behind the relay can begin the turn early.
// Leave the path itself untouched. Calculate times from the tangents first.
public function SteerRun(out FlightSpan F)
{
    local Vector Aim;
    local float Nose;
    local float Wanted;
    local float Look;
    local float Limit;
    local float W;
    local int I;
    local int J;

    Aim = AimAt(F.Relay);
    J = F.LastPoint;
    Run[J].H = Unit2(Aim - Run[J].P);
    Nose = Ang(Run[J].H);
    for (I = J - 1; I >= F.FirstPoint; I--)
    {
        Look = Ang(Aim - Run[I].P);
        W = FClamp((Run[J].T - Run[I].T - AimFull) / (AimStart - AimFull), 0.0, 1.0);
        W = W * W * (3.0 - 2.0 * W);
        // On a very wide bend the tips can still be behind the ship.
        // Keep a forward component of motion as the bow comes round.
        Wanted = Ang(Run[I].H);
        Wanted += (1.0 - W) * FClamp(WrapPi(Look - Wanted), -MaxLeadDeg * DegToRad, MaxLeadDeg * DegToRad);
        Limit = 0.97 * YawCapDeg * DegToRad * (Run[I+1].T - Run[I].T);
        Nose += FClamp(WrapPi(Wanted - Nose), -Limit, Limit);
        Run[I].H = DirOf(Nose);
    }
    F.StartDir = Run[F.FirstPoint].H;
}

// Limit the whole approach in both directions. The backward pass leaves
// room to brake for the next turn, including the start of the final turn.
public function TimeRun(out FlightSpan F, out LTLeg L)
{
    local int I;
    local int J;
    local float Ds;
    local float V;
    local float Direction;
    local float U;
    local float Extra;
    local Vector Lo;
    local Vector Hi;

    I = F.FirstPoint;
    J = Run.Length - 1;
    F.LastPoint = J;
    F.Start = Run[I].P;
    Lo = F.Start;
    Hi = F.Start;
    Run[I].Limit = L.Kind == 1 ? 0.0 : 14.0;
    Run[J].Limit = (5.0 * GateHandle / TurnSeconds) * RunSize;
    for (I = F.FirstPoint + 1; I <= J; I++)
    {
        Ds = VSize(Run[I].P - Run[I-1].P);
        Direction = TurnDeg(Run[I-1].H, Run[I].H);
        V = 0.98 * YawCapDeg * Ds / FMax(0.001, Direction);
        Run[I].Limit = FMin(Run[I].Limit, V);
        Run[I-1].Limit = FMin(Run[I-1].Limit, V);
        Run[I].S = Run[I-1].S + Ds;
        Lo.X = FMin(Lo.X, Run[I].P.X);
        Lo.Y = FMin(Lo.Y, Run[I].P.Y);
        Hi.X = FMax(Hi.X, Run[I].P.X);
        Hi.Y = FMax(Hi.Y, Run[I].P.Y);
    }
    for (I = J - 1; I >= F.FirstPoint; I--)
    {
        Ds = Run[I+1].S - Run[I].S;
        V = Run[I+1].Limit;
        Run[I].Limit = FMin(Run[I].Limit, Sqrt(V*V + 2.0 * AMax * Ds));
    }
    for (I = F.FirstPoint + 1; I <= J; I++)
    {
        Ds = Run[I].S - Run[I-1].S;
        V = Run[I-1].Limit;
        Run[I].Limit = FMin(Run[I].Limit, Sqrt(V*V + 2.0 * AMax * Ds));
        Run[I].T = Run[I-1].T + 2.0 * Ds / FMax(0.001, Run[I].Limit + V);
    }
    L.T = Run[J].T;
    if (bCloseTransfer && L.Kind == 1 && L.T > 0.1 && L.T < FromOrbitSeconds(Run[J].S))
    {
        // Allow a departure from the far side of the planet. Stretch
        // the beginning, keeping dt'/dt = 1 at the gate. The approach
        // still reaches RunPose with the original velocity, and the
        // five-second launch and all subsequent legs keep their times.
        Extra = FromOrbitSeconds(Run[J].S) - L.T;
        for (I = F.FirstPoint + 1; I <= J; I++)
        {
            U = Run[I].T / L.T;
            Run[I].T += Extra * U * (2.0 - U);
            Run[I].Limit /= 1.0 + 2.0 * (1.0 - U) * Extra / L.T;
        }
        L.T = Run[J].T;
    }
    if (L.Kind == 5 && L.T > 0.1)
    {
        // Preserve the minimum crossing time at normal pace. Ease only
        // the broad part of a short loop. The arrival and the final turn
        // keep both their speeds and the same five-second release.
        Extra = FMax(0.0, (30.0 - TurnSeconds - StraightSeconds) / Pace - L.T);
        if (Extra > 0.0)
        {
            for (I = F.FirstPoint + 1; I <= J; I++)
            {
                U = Run[I].T / L.T;
                Run[I].T += Extra * U * U * (3.0 - 2.0 * U);
                Run[I].Limit /= 1.0 + 6.0 * U * (1.0 - U) * Extra / L.T;
            }
            L.T = Run[J].T;
        }
    }
    L.Length = Run[J].S;
    L.Centre = (Lo + Hi) * 0.5;
}

public function AddRun(GalaxyMapNormandyRoute R, Vector A, Vector Relay, int Kind)
{
    local FlightSpan F;
    local LTLeg L;
    local int I;
    local Vector B;
    local Vector C;
    local Vector Gate;
    local int Samples;
    local Vector Prev;
    local RunPoint Q;
    local float EntrySpeed;
    local MarkerKnot K;

    L.FromCode = R.SysCode;
    L.ToCode = R.SysCode;
    L.Kind = Kind;
    L.Subject = -1;
    L.SubjectRole = Kind == 1 && OriginRow > 0 ? 1 : 0;
    F.Relay = Relay;
    Gate = GateAt(Relay);
    F.FirstPoint = Run.Length;
    // A ship parked beside the relay, or flown onto it before Destinations
    // opened, is already close to the ring. Start it at the near end of
    // the approach, with the same map ease as a start in orbit.
    if (Kind == 1 && !bOrbitStart && (VSize(A - Relay) < FMax(24.0, 25.0 * RunSize)
        || VSize(A - Gate) < 14.0 * RunSize))
    {
        F.Start = Gate;
        F.StartDir = Unit2(AimAt(Relay) - Gate);
        L.Centre = Relay;
    }
    else
    {
        ChooseJoin(R, Relay, A, Kind == 5, B, C);
        Samples = Kind == 5 ? 256 : 128;
        EntrySpeed = FMax(6.0, 5.0 * GateHandle * RunSize / TurnSeconds);
        for (I = 0; I <= Samples; I++)
        {
            JoinPoint(A, B, C, Gate, float(I) / float(Samples), Q.P, Q.H);
            Q.Limit = FMin(22.0 * (Kind == 5 ? FMin(1.25, Pace) : Pace),
                EntrySpeed + 0.45 * VSize(Q.P - Gate));
            Run.AddItem(Q);
        }
        TimeRun(F, L);
        // SteerRun replaces the travel tangents with bow headings. Keep
        // the velocities first, after both speed passes and the loop ease.
        F.FirstKnot = KnotsForView.Length;
        for (I = F.FirstPoint; I <= F.LastPoint; I++)
        {
            K.P = Run[I].P;
            K.T = Run[I].T;
            K.V = Run[I].H * Run[I].Limit;
            KnotsForView.AddItem(K);
        }
        F.LastKnot = KnotsForView.Length - 1;
        SteerRun(F);
        AimMarker(F, VSize(A - Gate) < 14.0 * RunSize, Kind == 5 ? CrossingTurnAccel : MarkerTurnAccel);
    }
    F.TurnAt = L.T;
    L.T += TurnSeconds + StraightSeconds;
    F.Grab = FMax(0.0001, F.TurnAt / L.T);
    Prev = Gate;
    for (I = 1; I <= 32; I++)
    {
        RunPose(Relay, TurnSeconds * float(I) / 32.0, Q.P, Q.H, Q.Limit);
        L.Length += VSize(Q.P - Prev);
        Prev = Q.P;
    }
    L.Length += StraightSeconds * RunSpeed * RunSize;
    RunPose(Relay, TurnSeconds + StraightSeconds, F.Finish, F.FinishDir, Q.Limit);
    if (Legs.Length == 0)
    {
        StartPos = F.Start;
        StartHeading = F.StartDir;
    }
    AppendLeg(L, F);
}

public function ApproachPose(FlightSpan F, float T, out Vector P, out Vector H, out float Speed)
{
    local int I;
    local int J;
    local int M;
    local float U;
    local float Dt;
    local float A;
    local float B;

    if (T >= F.TurnAt)
    {
        RunPose(F.Relay, T - F.TurnAt, P, H, Speed);
        return;
    }
    I = F.FirstPoint;
    J = F.LastPoint;
    while (I + 1 < J)
    {
        M = (I + J) / 2;
        if (Run[M].T > T)
        {
            J = M;
        }
        else
        {
            I = M;
        }
    }
    Dt = FMax(0.00001, Run[J].T - Run[I].T);
    U = FClamp((T - Run[I].T) / Dt, 0.0, 1.0);
    A = Run[I].Limit;
    B = Run[J].Limit;
    Speed = A + (B - A) * U;
    // Divide distance travelled under constant acceleration by segment length.
    U = U * (A + Speed) / FMax(0.00001, A + B);
    P = Run[I].P + U * (Run[J].P - Run[I].P);
    H = Unit2(Run[I].H + U * (Run[J].H - Run[I].H));
}

public function AddTransit(int A, int B, bool bJump)
{
    local LTLeg L;
    local FlightSpan F;

    L.Kind = bJump ? 4 : 3;
    L.FromCode = A;
    L.ToCode = B;
    L.T = bJump ? JumpSeconds : DriveSeconds;
    L.Subject = -1;
    F.MapA = Chart.MapAt(A, bJump);
    F.MapB = Chart.MapAt(B, bJump);
    F.Curve = 0.081 * VSize(F.MapB - F.MapA);
    L.Length = VSize(F.MapB - F.MapA) * 1.017;
    L.Centre = (F.MapA + F.MapB) * 0.5;
    AppendLeg(L, F);
}

public function JoinTransit(int I)
{
    Spans[I].Relay = Spans[I - 1].Relay;
    Spans[I].Start = Spans[I - 1].Finish;
    Spans[I].StartDir = Spans[I - 1].FinishDir;
    Spans[I].Finish = Spans[I + 1].Start;
    Spans[I].FinishDir = Spans[I + 1].StartDir;
}

public function bool PoseAt(int Leg, float T, out Vector P, out Vector Heading, out float Speed)
{
    local FlightSpan F;
    local float Fraction;
    local float U;
    local float V0;
    local float Span;
    local bool bAfter;

    if (Leg < 0 || Leg >= Legs.Length)
    {
        return FALSE;
    }
    F = Spans[Leg];
    Fraction = FClamp(T / Legs[Leg].T, 0.0, 1.0);
    if (IsTransit(Leg))
    {
        bAfter = Fraction >= 0.5;
        Heading = bAfter ? F.FinishDir : F.StartDir;
        U = FMin(Fraction, 1.0 - Fraction) * Legs[Leg].T;
        if (!bAfter && IsJump(Leg))
        {
            RunLaunch(U, Span, Speed);
            P = F.Start + Heading * Span;
            return TRUE;
        }
        V0 = bAfter ? (Legs[Leg + 1].Kind == 5 || Legs[Leg + 1].Kind == 8 ? 14.0 : 0.0) : 14.0;
        Span = V0 * U + 4.0 * U * U + U * U * U * U;
        Speed = V0 + 8.0 * U + 4.0 * U * U * U;
        P = bAfter ? F.Finish - Heading * Span : F.Start + Heading * Span;
        return TRUE;
    }
    if (F.Grab > 0.0)
    {
        ApproachPose(F, FClamp(T, 0.0, Legs[Leg].T), P, Heading, Speed);
        return TRUE;
    }
    if (F.LocalRoute != None)
    {
        return F.LocalRoute.PoseAt(F.LocalLeg, T, P, Heading, Speed);
    }
    OpenPose(F, Fraction, Legs[Leg].T, P, Heading, Speed);
    if (bRelayGoal && Leg == Legs.Length - 1)
    {
        U = FClamp((Fraction - 0.20) / 0.80, 0.0, 1.0);
        Heading = DirOf(Ang(Heading) + WrapPi(Ang(F.FinishDir) - Ang(Heading)) * (U * U * (3.0 - 2.0 * U)));
    }
    return TRUE;
}

// A very short bend can leave too little room for TimeRun to reach the
// speed of RunPose. Ease the missing velocity in over the final half
// second. The position correction and its derivative start at zero,
// and the position correction vanishes again at the gate.
public function bool MatchGate(FlightSpan F)
{
    local Vector V;
    local Vector Extra;
    local float Left;
    local float Window;
    local float U;
    local int I;

    V = Rot2(RunAxis, GateAngle) * (5.0 * GateHandle / TurnSeconds);
    Extra = V - KnotsForView[F.LastKnot].V;
    Window = FMin(0.5, KnotsForView[F.LastKnot].T);
    if (VSize(Extra) > 0.001)
    {
        for (I = F.LastKnot - 1; I > F.FirstKnot; I--)
        {
            Left = KnotsForView[F.LastKnot].T - KnotsForView[I].T;
            if (Left >= Window)
            {
                break;
            }
            U = 1.0 - Left / Window;
            KnotsForView[I].P -= Extra * (Left * U * U);
            KnotsForView[I].V += Extra * (U * (3.0 * U - 2.0));
        }
    }
    KnotsForView[F.LastKnot].V = V;
    return VSize(Extra) > 0.001;
}

// Very close to the gate, the ship needs to back away to line up. Keep
// looking down the lane instead of spinning around with the tight curve.
// Else prefer the normal radius. If that would leave the ship flying
// practically sideways, try a tighter turn, still slowing to zero at rest.
public function AimMarker(FlightSpan F, bool bBackOff, float TurnAccel)
{
    local Vector Target;
    local Vector Aim;
    local MarkerKnot Start;
    local float EndRate;
    local float Radius;
    local int I;
    local int Trial;

    if (MatchGate(F) && VSize(F.Start - GateAt(F.Relay)) < 25.0 * RunSize)
    {
        bBackOff = TRUE;
    }
    Target = AimAt(F.Relay);
    Aim = Target - KnotsForView[F.LastKnot].P;
    // At capture, match the angular velocity of the fixed sightline in RunPose.
    EndRate = Cross2(KnotsForView[F.LastKnot].V, Aim) / FMax(0.00001, Dot2(Aim, Aim));
    for (Trial = 0; Trial < MarkerRadiusShares.Length; Trial++)
    {
        Radius = MinTurnRadius * MarkerRadiusShares[Trial];
        if (Trial == MarkerRadiusShares.Length - 1)
        {
            // A free start can point almost backwards even after the
            // tighter turns. Give it the same turn-in as a crossing.
            Start = KnotsForView[F.FirstKnot + 1];
            if (Dot2(Start.V, DirOf(Start.Yaw)) < 0.02 * VSize(Start.V))
            {
                TurnAccel = CrossingTurnAccel;
            }
        }
        for (I = F.FirstKnot; I <= F.LastKnot; I++)
        {
            KnotsForView[I].Yaw = bBackOff ? Ang(Target - KnotsForView[I].P) : Ang(Run[F.FirstPoint + I - F.FirstKnot].H);
        }
        // Prefer at least a quarter of the speed along the nose. On
        // the tightest bends require only a positive forward component.
        if (SteerMarker(F.FirstKnot, F.LastKnot, EndRate, Radius, TurnAccel, Trial < 2 ? 0.25 : 0.02) || bBackOff)
        {
            return;
        }
    }
}

// Cubic Hermite position with the actual velocity at both ends. Report
// the length of its derivative, not a velocity inferred from bow yaw.
// The bow integrates the bounded turn rates over the same seconds.
public function SampleMarker(FlightSpan F, float T, out Vector P, out Vector H, out float Speed)
{
    local int I;
    local int J;
    local int M;
    local MarkerKnot A;
    local MarkerKnot B;
    local float Dt;
    local float U;
    local Vector D;
    local Vector C;

    I = F.FirstKnot;
    J = F.LastKnot;
    while (I + 1 < J)
    {
        M = (I + J) / 2;
        if (KnotsForView[M].T > T)
        {
            J = M;
        }
        else
        {
            I = M;
        }
    }
    A = KnotsForView[I];
    B = KnotsForView[J];
    Dt = FMax(0.00001, B.T - A.T);
    U = FClamp((T - A.T) / Dt, 0.0, 1.0);
    D = (B.P - A.P) / Dt;
    C = A.V + B.V - 2.0 * D;
    D = 3.0 * D - 2.0 * A.V - B.V;
    P = A.P + (Dt * U) * (A.V + U * (D + U * C));
    Speed = VSize(A.V + U * (2.0 * D + (3.0 * U) * C));
    H = MarkerNose(A, B, U);
}

// The outside view stays in the local system even when the map draws
// the ship at galaxy or cluster level. Match the adjacent curve's actual
// speed and tangent at each end. Only a covered midpoint changes systems.
public function bool MarkerAt(int Leg, float T, out Vector P, out Vector Heading, out float Speed,
    optional bool bEntering)
{
    local FlightSpan F;
    local MarkerKnot K;
    local Vector Track;
    local float U;
    local bool bAfter;

    if (Leg < 0 || Leg >= Legs.Length)
    {
        return FALSE;
    }
    F = Spans[Leg];
    T = FClamp(T, 0.0, Legs[Leg].T);
    if (!IsTransit(Leg))
    {
        if (F.LocalRoute != None)
        {
            return F.LocalRoute.MarkerAt(F.LocalLeg, T, P, Heading, Speed, TRUE);
        }
        if (F.Grab > 0.0 && T >= F.TurnAt)
        {
            // From capture to release the existing pass is already analytic.
            RunPose(F.Relay, T - F.TurnAt, P, Heading, Speed);
        }
        else
        {
            SampleMarker(F, T, P, Heading, Speed);
        }
        return TRUE;
    }
    bAfter = T >= Legs[Leg].T * 0.5;
    if (!bAfter && IsJump(Leg))
    {
        return PoseAt(Leg, T, P, Heading, Speed);
    }
    F = Spans[bAfter ? Leg + 1 : Leg - 1];
    if (F.LocalRoute != None)
    {
        if (!F.LocalRoute.MarkerAt(F.LocalLeg, 0.0, P, Heading, Speed, TRUE))
        {
            return FALSE;
        }
        Track = F.StartDir;
    }
    else
    {
        K = KnotsForView[bAfter ? F.FirstKnot : F.LastKnot];
        P = K.P;
        Heading = DirOf(K.Yaw);
        Speed = VSize(K.V);
        Track = Speed > 0.00001 ? K.V / Speed : Heading;
    }
    U = bAfter ? Legs[Leg].T - T : T;
    P += Track * ((bAfter ? -U : U) * (Speed + 4.0 * U + U * U * U));
    Speed += 8.0 * U + 4.0 * U * U * U;
    return TRUE;
}

// The local dotted line is the destination's spiral. Other map levels draw their own arcs.
public function bool ArcPoint(float S, out Vector P)
{
    local float U;
    local float X;
    local float Alpha;
    local int I;
    local int Body;
    local FlightSpan F;

    U = S / FMax(PlanLength, 0.001);
    if (bRelayGoal && Spans.Length > 0)
    {
        F = Spans[Spans.Length - 1];
        P = BowPoint(F.Start, F.Finish, F.Curve, U);
        if (bCelestial && Spans.Length == 1 && bOrbitStart)
        {
            Body = BodyOfWorld(OriginCode);
            X = FClamp(U, 0.0, 1.0) * float(F.LastKnot - F.FirstKnot);
            I = Min(int(X) + F.FirstKnot, F.LastKnot - 1);
            Alpha = X - float(I - F.FirstKnot);
            PreviewTime = Lerp(KnotsForView[I].T, KnotsForView[I + 1].T, Alpha);
            P = Class'NormandyFlightPlanV2'.static.RotateFlat(P, Class'NormandyFlightPlanV2'.static.CourseTurn(
                PreviewTime, 0.0, PlanTime, Body >= 0 ? Bodies[Body].Turns : 0, 0));
            if (Moon.ParentTurns > 0 && OriginCode == 30110)
            {
                P += PreviewShift(-1, PreviewTime, PlanTime);
                P.Z = 0.0;
            }
        }
        return TRUE;
    }
    if (Approach == None || !Approach.ArcPoint(U * Approach.PlanLength, P))
    {
        return FALSE;
    }
    PreviewTime = Approach.PreviewTime;
    return TRUE;
}

// The side of a jump seen in the cockpit is the system of the last successful commit.
public function bool RelaySubject(int I, int World, float Fraction, out Vector P, out Vector H, out float Grab)
{
    local FlightSpan F;

    F = Spans[I];
    if (IsJump(I))
    {
        P = World == Legs[I].FromCode ? F.Relay : F.Finish;
        if (World == Legs[I].ToCode && bRelayGoal && I + 2 == Legs.Length)
        {
            P = Spans[I + 1].Relay;
        }
        H = World == Legs[I].FromCode ? F.StartDir : F.FinishDir;
        return TRUE;
    }
    // A same-cluster drive can also end at a berth. Show its final bearing
    // during the reveal, without moving the start of the actual stop.
    if (bRelayGoal && I + 2 == Legs.Length && Legs[I].Kind == 3 && World == Legs[I].ToCode)
    {
        P = Spans[I + 1].Relay;
        H = Spans[I + 1].FinishDir;
        return TRUE;
    }
    if (bRelayGoal && I == Legs.Length - 1)
    {
        P = F.Relay;
        H = F.FinishDir;
        return TRUE;
    }
    if (F.Grab > 0.0)
    {
        Grab = F.Grab;
        if (Fraction >= Grab || Legs[I].SubjectRole != 1)
        {
            P = F.Relay;
            H = F.FinishDir;
            return TRUE;
        }
    }
    return FALSE;
}

defaultproperties
{
    // A crossing has a short turn-in from the receiving relay. Allow just
    // enough extra acceleration to keep the ship moving forward on entry.
    CrossingTurnAccel = 3.4
    MarkerRadiusShares = (1.0, 0.6, 0.25, 0.166667)
    // Map mesh yaw -12800 plus a half turn. The arm is 1048 mesh
    // units long at 0.032 map units each. Keep the hub at map zero.
    RunYaw = 19968
    GateAlong = -31.0
    GateAcross = 22.0
    GateAngle = -48.0
    AimAlong = 100.0
    AimStart = 10.0
    AimFull = 4.5
    MaxLeadDeg = 60.0
    GateHandle = 3.8
    GateReach = 16.0
    Along = 13.75
    Across = 6.5
    RunHandle = 4.15
    RunReach = 12.0
    TipAlong = 33.53
    TurnSeconds = 3.4
    StraightSeconds = 0.25
    LaunchSeconds = 1.35
    Bends = (0.0, -0.22, 0.22, -0.44, 0.44, -0.70, 0.70, -0.99, 0.99, -0.48, 0.48, -0.82, 0.82, -1.34, 1.34)
    // Crossing candidates. X is the departure angle from the arm.
    // Y and Z are the two control lengths in units of the relay orbit.
    LoopHandles = ({X = 38.0, Y = 1.32, Z = 1.00}, {X = 46.0, Y = 1.14, Z = 1.10},
                   {X = 158.0, Y = 1.35, Z = 1.25}, {X = 32.0, Y = 1.45, Z = 0.90},
                   {X = 50.0, Y = 1.50, Z = 1.10}, {X = 164.0, Y = 1.20, Z = 1.10},
                   {X = 34.0, Y = 1.00, Z = 1.30}, {X = 48.0, Y = 1.00, Z = 1.00},
                   {X = 24.0, Y = 1.66, Z = 1.00}, {X = 56.0, Y = 1.10, Z = 0.90},
                   {X = 160.0, Y = 1.60, Z = 1.00}, {X = 44.0, Y = 1.34, Z = 0.83},
                   {X = 52.0, Y = 1.10, Z = 1.45}, {X = 36.0, Y = 1.13, Z = 1.40},
                   {X = 146.0, Y = 1.44, Z = 0.95}, {X = 173.0, Y = 1.35, Z = 1.10},
                   {X = 44.0, Y = 1.08, Z = 1.69}, {X = 40.0, Y = 1.22, Z = 1.36},
                   {X = 169.0, Y = 1.64, Z = 1.48}, {X = 180.0, Y = 1.50, Z = 1.22},
                   {X = 174.0, Y = 1.35, Z = 1.05}, {X = 44.0, Y = 2.52, Z = 1.56},
                   {X = 74.0, Y = 1.90, Z = 0.70}, {X = 62.0, Y = 1.60, Z = 0.70})
    EntryAngles = (22.0, -44.0, 44.0)
    LongApproach = 70.0
    DepartureAngles = (50.0, 30.0, 70.0, 10.0, 90.0, -10.0, -30.0, -50.0, -70.0)
    // Five seconds from capture to the tips, including the last 3.65 s
    // of the approach. Then 8 s at full warp and 2.25 s to emerge.
    JumpSeconds = 11.6
    DriveSeconds = 9.0
}
