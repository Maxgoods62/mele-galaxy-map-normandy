Class GalaxyMapNormandyCourse extends GalaxyMapNormandyRoute;

// An itinerary uses the same leg clock, pose interface, save fields and markers as a local route.
// Each call of Step builds one system, or gives the final orbit search its normal work budget.
// The two ends of a transit meet in the dark part of the tunnel. There is no common coordinate
// system for two star systems, so we never interpolate coordinates through that change of frame.
struct FlightSpan
{
    var GalaxyMapNormandyRoute LocalRoute;
    var int LocalLeg;
    var int LoopIndex;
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
    var bool bAlignment;
};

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
        AddCrossing(R, P, Chart.Crossing(R, Bearing, Share));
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
                A = ClearStart(R, I, B);
            }
        }
        else
        {
            A = bFromRelay ? P : EdgePoint(R, Previous, TRUE, P);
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
        AddOpen(R, A, B, Previous == 0 ? 1 : (bToRelay ? 8 : 7), bToRelay);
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
    AddOpen(R, A, B, 6, FALSE);
    Spans[N].Relay = Relay;
    Spans[N].FinishDir = Rot2(Head, 18.5);
    if (N > 0)
    {
        JoinTransit(N - 1);
    }
    EndPos = B;
    Bodies = R.Bodies;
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
    F.LocalRoute = Approach;
    for (I = 0; I < Approach.Legs.Length; I++)
    {
        L = Approach.Legs[I];
        F.LocalLeg = I;
        F.LoopIndex = -1;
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
public function Vector ClearStart(GalaxyMapNormandyRoute R, int FromBody, Vector Goal)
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
public function Vector EdgePoint(GalaxyMapNormandyRoute R, int Other, bool bInward, Vector Avoid)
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
        Dist = FMin(42.0, VSize(P - Avoid) - 25.0);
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

// Pick a bowed path in the system. The launch follows the final tangent of the
// curve. Clearances are measured along the path from the departure point.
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

// A modified system with no matching baked crossing gets a broad loop, tested in both
// directions around the star. The ends meet at the map relay, with no turn on the spot.
public function Vector LoopPoint(Vector P, float Axis, float T)
{
    local Vector D;
    local float Radius;
    local float Phase;

    D = Rot2(Unit2(-P), Axis);
    Radius = VSize(P) * 0.57;
    Phase = 6.28318531 * T;
    return P + D * (Radius * (1.0 - Cos(Phase))) + Rot2(D, 90.0) * (Radius * 0.83 * Sin(Phase));
}

public function float ChooseLoop(GalaxyMapNormandyRoute R, Vector P)
{
    local int I;
    local int J;
    local float Axis;
    local float Score;
    local float Best;
    local float Result;
    local Vector Q;

    Best = -100000.0;
    for (I = 0; I <= 12; I++)
    {
        Axis = float((I + 1) / 2) * (I % 2 == 0 ? 12.0 : -12.0);
        Score = 100.0;
        for (J = 1; J < 48; J++)
        {
            Q = LoopPoint(P, Axis, float(J) / 48.0);
            Score = FMin(Score, FMin(Margin(R, Q, P), 1.53 * R.ShownOrbit - VSize(Q)));
        }
        if (Score > Best)
        {
            Best = Score;
            Result = Axis;
        }
    }
    return Result;
}

public function AddOpen(GalaxyMapNormandyRoute R, Vector A, Vector B, int Kind, bool bGrab)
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
    local bool bLoop;

    if (Kind == 1 && bGrab && VSize(B - A) < 24.0)
    {
        // Already at the relay. The same charge plays, with a short drift into the
        // core. A closed loop is only for the stop between two consecutive jumps.
        F.bAlignment = TRUE;
        F.LoopIndex = -1;
        F.Start = A;
        F.Finish = B;
        F.Relay = B;
        F.StartDir = StartHeading;
        F.FinishDir = F.StartDir;
        F.Grab = 0.015;
        L.Kind = Kind;
        L.FromCode = R.SysCode;
        L.ToCode = R.SysCode;
        L.Subject = -1;
        L.T = 5.1;
        L.Length = VSize(B - A);
        L.Centre = B;
        AppendLeg(L, F);
        return;
    }
    bLoop = Kind == 5;
    F.LoopIndex = -1;
    F.FirstPoint = Points.Length;
    F.Start = A;
    F.Finish = B;
    F.Curve = bLoop ? ChooseLoop(R, B) : ChooseBend(R, A, B);
    L.FromCode = R.SysCode;
    L.ToCode = R.SysCode;
    L.Kind = Kind;
    L.Subject = -1;
    L.SubjectRole = Kind == 1 && OriginRow > 0 ? 1 : 0;
    Lo = A;
    Hi = A;
    BaseSpeed = (bLoop ? VSize(B) * 0.11 : 22.0) * Pace;
    V0 = Kind == 1 || Kind == 6 || Kind == 7 ? 0.0 : 14.0;
    for (I = 0; I <= 96; I++)
    {
        U = float(I) / 96.0;
        P = bLoop ? LoopPoint(B, F.Curve, U) : BowPoint(A, B, F.Curve, U);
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
            if (bGrab && !bLoop)
            {
                Limit = FMin(Limit, 12.0 + VSize(B - P) * 0.12);
            }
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
    }
    F.FinishDir = H;
    L.T = FMax(T, 5.5);
    if (Kind == 6)
    {
        // Preserve the bend that avoided the other worlds. Allow time to face the hub
        // without changing the route under the ship at the very end.
        L.T = FMax(L.T, 2.0 * TurnDeg(H, Rot2(Unit2(B - A), 18.5)) / YawCapDeg);
    }
    L.Length = Total;
    L.Centre = (Lo + Hi) * 0.5;
    if (bGrab)
    {
        F.Relay = B;
        F.Grab = FClamp(1.0 - 5.0 / L.T, 0.04, 0.90);
    }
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
    if (F.Finish == F.Start)
    {
        P = LoopPoint(F.Finish, F.Curve, U);
        H = Unit2(LoopPoint(F.Finish, F.Curve, U + 0.0005) - LoopPoint(F.Finish, F.Curve, U - 0.0005));
    }
    else
    {
        D = F.Finish - F.Start;
        P = BowPoint(F.Start, F.Finish, F.Curve, U);
        H = Unit2(D + Rot2(Unit2(D), 90.0) * (4.0 * F.Curve * (1.0 - 2.0 * U)));
    }
    return TRUE;
}

// Evaluate the fitted cubic pieces and final seventh-degree capture from the offline flight study.
// Time and distance have separate lookup tables. A curve is only used for its exact layout signature.
public function AddCrossing(GalaxyMapNormandyRoute R, Vector P, int E)
{
    local LTLeg L;
    local FlightSpan F;
    local Vector Q;
    local float V0;
    local int K;

    if (E < 0)
    {
        AddLine("  new layout in " $ R.SysCode $ ": measured loop");
        AddOpen(R, P, P, 5, TRUE);
        return;
    }
    K = 13 * E;
    F.LoopIndex = E;
    F.Start = P;
    F.Finish = P;
    F.Relay = P;
    F.Grab = Class'GalaxyMapNormandyCrossings'.default.Shape[K + 8]
        / Class'GalaxyMapNormandyCrossings'.default.Shape[K + 6];
    L.Kind = 5;
    L.Subject = -1;
    L.FromCode = R.SysCode;
    L.ToCode = R.SysCode;
    L.T = Class'GalaxyMapNormandyCrossings'.default.Shape[K + 6] / FMin(1.25, Pace);
    L.Length = Class'GalaxyMapNormandyCrossings'.default.Shape[K + 7];
    // The fitted axis is an absolute map bearing measured from positive X.
    L.Centre = P + Rot2(vect(1.0, 0.0, 0.0), Class'GalaxyMapNormandyCrossings'.default.Shape[K])
        * (0.5 * Class'GalaxyMapNormandyCrossings'.default.Shape[K + 1]);
    LoopPose(E, 0.0, L.Length, L.T, Q, F.StartDir, V0);
    if (VSize(Q - P) > 0.15)
    {
        AddLine("  fitted relay moved in " $ R.SysCode $ ": measured loop");
        AddOpen(R, P, P, 5, TRUE);
        return;
    }
    LoopPose(E, 1.0, L.Length, L.T, Q, F.FinishDir, V0);
    AppendLeg(L, F);
}

public function bool LoopPose(int E, float Fraction, float Length, float Seconds, out Vector P, out Vector H, out float Speed)
{
    local int I;
    local int K;
    local int J;
    local int N;
    local int Base;
    local float X;
    local float Arc;
    local float U;
    local float End;
    local float Tau;
    local float Width;
    local Vector D;
    local Vector V0;

    Base = E * 256;
    X = 255.0 * Fraction;
    I = Min(254, int(X));
    Arc = Class'GalaxyMapNormandyCrossings'.default.S[Base + I];
    Speed = Class'GalaxyMapNormandyCrossings'.default.S[Base + I + 1] - Arc;
    Arc += Speed * (X - float(I));
    Speed *= 255.0 / Seconds;
    X = 255.0 * FClamp(Arc / Length, 0.0, 1.0);
    I = Min(254, int(X));
    U = Class'GalaxyMapNormandyCrossings'.default.U[Base + I];
    U += (Class'GalaxyMapNormandyCrossings'.default.U[Base + I + 1] - U) * (X - float(I));
    End = Class'GalaxyMapNormandyCrossings'.default.Shape[E * 13 + 9];
    P = vect(0,0,0);
    if (U >= End)
    {
        Base = E * 17;
        Tau = FClamp((U - End) / Class'GalaxyMapNormandyCrossings'.default.Grab[Base + 16], 0.0, 1.0);
        for (I = 7; I >= 0; I--)
        {
            K = Base + I * 2;
            V0.X = Class'GalaxyMapNormandyCrossings'.default.Grab[K];
            V0.Y = Class'GalaxyMapNormandyCrossings'.default.Grab[K + 1];
            D = D * Tau + P;
            P = P * Tau + V0;
        }
    }
    else
    {
        N = Class'GalaxyMapNormandyCrossings'.default.SegCount[E];
        Base = 9 * Class'GalaxyMapNormandyCrossings'.default.SegFirst[E];
        for (J = 0; J < N; J++)
        {
            Width = Class'GalaxyMapNormandyCrossings'.default.Seg[Base + 8];
            if (U <= Width || J + 1 == N)
            {
                break;
            }
            U -= Width;
            Base += 9;
        }
        Tau = FClamp(U / Width, 0.0, 1.0);
        for (I = 3; I >= 0; I--)
        {
            K = Base + I * 2;
            V0.X = Class'GalaxyMapNormandyCrossings'.default.Seg[K];
            V0.Y = Class'GalaxyMapNormandyCrossings'.default.Seg[K + 1];
            D = D * Tau + P;
            P = P * Tau + V0;
        }
    }
    H = Unit2(D);
    return TRUE;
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
    F.LoopIndex = -1;
    L.Length = VSize(F.MapB - F.MapA) * 1.017;
    L.Centre = (F.MapA + F.MapB) * 0.5;
    AppendLeg(L, F);
}

public function JoinTransit(int I)
{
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
        V0 = bAfter ? (Legs[Leg + 1].Kind == 5 || Legs[Leg + 1].Kind == 8 ? 14.0 : 0.0) : 14.0;
        Span = V0 * U + 4.0 * U * U + U * U * U * U;
        Speed = V0 + 8.0 * U + 4.0 * U * U * U;
        P = bAfter ? F.Finish - Heading * Span : F.Start + Heading * Span;
        return TRUE;
    }
    if (F.bAlignment)
    {
        P = F.Start + (F.Finish - F.Start) * (Fraction * Fraction);
        Heading = F.StartDir;
        Speed = 2.0 * Fraction * Legs[Leg].Length / Legs[Leg].T;
        return TRUE;
    }
    if (F.LocalRoute != None)
    {
        return F.LocalRoute.PoseAt(F.LocalLeg, T, P, Heading, Speed);
    }
    if (F.LoopIndex >= 0)
    {
        return LoopPose(F.LoopIndex, Fraction, Legs[Leg].Length, Legs[Leg].T, P, Heading, Speed);
    }
    OpenPose(F, Fraction, Legs[Leg].T, P, Heading, Speed);
    if (bRelayGoal && Leg == Legs.Length - 1)
    {
        U = FClamp((Fraction - 0.20) / 0.80, 0.0, 1.0);
        Heading = DirOf(Ang(Heading) + WrapPi(Ang(F.FinishDir) - Ang(Heading)) * (U * U * (3.0 - 2.0 * U)));
    }
    return TRUE;
}

// The local dotted line is the destination's spiral. Other map levels draw their own arcs.
public function bool ArcPoint(float S, out Vector P)
{
    local float U;
    local FlightSpan F;

    U = S / FMax(PlanLength, 0.001);
    if (bRelayGoal && Spans.Length > 0)
    {
        F = Spans[Spans.Length - 1];
        P = BowPoint(F.Start, F.Finish, F.Curve, U);
        return TRUE;
    }
    return Approach != None && Approach.ArcPoint(U * Approach.PlanLength, P);
}

// The side of a jump seen in the cockpit is the system of the last successful commit.
public function bool RelaySubject(int I, int World, float Fraction, out Vector P, out Vector H, out float Grab)
{
    local FlightSpan F;

    F = Spans[I];
    if (IsJump(I))
    {
        P = World == Legs[I].FromCode ? F.Start : F.Finish;
        H = World == Legs[I].FromCode ? F.StartDir : F.FinishDir;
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
    EntryAngles = (22.0, -44.0, 44.0)
    LongApproach = 70.0
    DepartureAngles = (50.0, 30.0, 70.0, 10.0, 90.0, -10.0, -30.0, -50.0, -70.0)
    // 3.25 s launch, 8 s at full warp, 2.25 s to emerge. Pace never shortens a relay.
    JumpSeconds = 13.5
    DriveSeconds = 9.0
}
