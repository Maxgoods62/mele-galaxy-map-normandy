Class GalaxyMapNormandyChart extends Object;

// The map tables in memory, including DLC. A cluster number comes from its Label, never its row number.
// Re-read availability for every plan. A plot change can reveal or hide a route without replacing a table.
struct ChartStop
{
    var int Number;
    var int Row;
    var int Index;
    var int Host;
    var int HostIndex;
    var Vector Point;
};

struct ChartLink
{
    var int A;
    var int B;
};

var transient GalaxyMapNormandyLiveBase Live;
var transient Bio2DA Clusters;
var transient Bio2DA Systems;
var transient Bio2DA Links;
var transient array<ChartStop> Stops;
var transient array<ChartLink> Paths;
var transient int AWord;
var transient int BWord;

public function bool Ready()
{
    local int I;
    local int J;
    local int K;
    local int N;
    local int Id;
    local int H;
    local int Num;
    local name Label;
    local ChartStop Node;
    local ChartLink Edge;
    local GalaxyMapNormandyRoute Reader;

    if (Stops.Length > 0 && Clusters != None && Systems != None && Links != None)
    {
        return TRUE;
    }
    Reader = new (self) Class'GalaxyMapNormandyRoute';
    Clusters = Reader.FindTable(Reader.ClusterTablePath);
    Systems = Reader.FindTable(Reader.SystemTablePath);
    Links = Live.MapCam != None ? Live.MapCam.m_pRelayTable : None;
    if (Links == None)
    {
        Links = Reader.FindTable("BIOG_2DA_GalaxyMap_X.GalaxyMap_Relay");
    }
    if (Clusters == None || Systems == None)
    {
        return FALSE;
    }
    Stops.Length = 0;
    for (I = 0; I < Clusters.GetNumRows(); I++)
    {
        if (!Clusters.GetNameEntryIN(I, 'Label', Label) || !(Left(string(Label), 7) ~= "Cluster"))
        {
            continue;
        }
        N = int(Mid(string(Label), 7));
        if (N <= 0 || FindStop(N) >= 0)
        {
            continue;
        }
        Node.Number = N;
        Node.Index = I;
        Node.Row = Clusters.GetRowNumber(I);
        Node.Point = Layout(Clusters, I);
        Node.Host = 0;
        Node.HostIndex = -1;
        H = N < Live.HostNumbers.Length ? Live.HostNumbers[N] : 0;
        for (J = 0; H >= 0 && J < Systems.GetNumRows(); J++)
        {
            if (!Systems.GetIntEntryIN(J, 'Cluster', Id) || Id != Node.Row
                || !Systems.GetNameEntryIN(J, 'Label', Label) || !(Left(string(Label), 6) ~= "System"))
            {
                continue;
            }
            Num = int(Mid(string(Label), 6));
            if (Num > 0 && ((H == 0 && (Node.Host == 0 || Num < Node.Host)) || Num == H))
            {
                Node.Host = Num;
                Node.HostIndex = J;
            }
        }
        if (Node.Host != 0)
        {
            Node.Host = N * 10000 + Node.Host * 100;
        }
        // Sorted neighbours give a stable tie break in maps that have alternative paths.
        K = Stops.Length;
        while (K > 0 && Stops[K - 1].Number > N)
        {
            K--;
        }
        Stops.Insert(K, 1);
        Stops[K] = Node;
    }
    Paths.Length = 0;
    for (I = 0; Links != None && I < Links.GetNumRows(); I++)
    {
        Edge.A = FindStop(LinkEnd(I, 'StartCluster'));
        Edge.B = FindStop(LinkEnd(I, 'EndCluster'));
        if (Edge.A >= 0 && Edge.B >= 0 && Edge.A != Edge.B)
        {
            Paths[Paths.Length] = Edge;
        }
    }
    return Stops.Length > 0;
}

public function int LinkEnd(int I, name Column)
{
    local int Value;
    local float F;

    if (!Links.GetIntEntryIN(I, Column, Value))
    {
        if (!Links.GetFloatEntryIN(I, Column, F))
        {
            return 0;
        }
        Value = int(F);
    }
    return Value / 10000;
}

public function int FindStop(int N)
{
    local int I;
    for (I = 0; I < Stops.Length; I++)
    {
        if (Stops[I].Number == N)
        {
            return I;
        }
    }
    return -1;
}

public function int Host(int Code)
{
    local int I;
    I = FindStop(Code / 10000);
    return I >= 0 && Live.bChartRelays ? Stops[I].Host : 0;
}

public function int SystemIndex(int Code)
{
    local name Label;
    local int I;
    local int N;
    local int Id;
    N = FindStop(Code / 10000);
    if (N < 0)
    {
        return -1;
    }
    for (I = 0; I < Systems.GetNumRows(); I++)
    {
        if (Systems.GetIntEntryIN(I, 'Cluster', Id) && Id == Stops[N].Row && Systems.GetNameEntryIN(I, 'Label', Label)
            && Left(string(Label), 6) ~= "System" && int(Mid(string(Label), 6)) == (Code / 100) % 100)
        {
            return I;
        }
    }
    return -1;
}

public function Vector Layout(Bio2DA T, int I)
{
    local Vector P;
    local float X;
    local float Y;

    if (T != None && I >= 0 && T.GetFloatEntryIN(I, 'X', X) && T.GetFloatEntryIN(I, 'Y', Y))
    {
        P.X = X * 630.0 - 315.0;
        P.Y = Y * 630.0 - 315.0;
    }
    return P;
}

public function Vector MapAt(int Code, bool bGalaxy)
{
    local int N;
    N = FindStop(Code / 10000);
    if (bGalaxy && N >= 0)
    {
        return Stops[N].Point;
    }
    return Layout(Systems, SystemIndex(Code));
}

public function bool Test(Bio2DA T, int I, bool bUse)
{
    local int Cond;
    local int Func;
    local int Param;
    local BioWorldInfo W;

    if (I < 0 || T == None || Live.Director == None)
    {
        return FALSE;
    }
    W = BioWorldInfo(Live.Director.WorldInfo);
    if (W == None || !T.GetIntEntryIN(I, bUse ? 'UsableConditional' : 'VisibleConditional', Cond)
        || !T.GetIntEntryIN(I, bUse ? 'UsableFunction' : 'VisibleFunction', Func)
        || !T.GetIntEntryIN(I, bUse ? 'UsableParameter' : 'VisibleParameter', Param) || Func < 0)
    {
        return FALSE;
    }
    if (Cond == 0)
    {
        return W.GetGlobalVariables() != None && W.GetGlobalVariables().GetBool(Func);
    }
    return W.CheckConditional(Func, Param);
}

public function bool Reachable(int Code)
{
    local int N;
    local int I;

    N = FindStop(Code / 10000);
    if (N < 0 || !Test(Clusters, Stops[N].Index, FALSE) || !Test(Clusters, Stops[N].Index, TRUE))
    {
        return FALSE;
    }
    if ((Code / 100) % 100 == 0)
    {
        return TRUE;
    }
    I = SystemIndex(Code);
    return Test(Systems, I, FALSE) && Test(Systems, I, TRUE);
}

// The map keeps hidden but scannable rows in its list. A course can only go to a revealed object.
public function bool CanOrbit(GalaxyMapNormandyRoute R, int I)
{
    local BioWorldInfo W;

    if (I < 0 || R.Bodies[I].bNever || R.Bodies[I].Kind >= 3)
    {
        return FALSE;
    }
    if (Test(R.PlanetTable, R.Bodies[I].Index, FALSE))
    {
        return TRUE;
    }
    W = BioWorldInfo(Live.Director.WorldInfo);
    return Test(R.PlanetTable, R.Bodies[I].Index, TRUE) && W.m_pScannedPlanets.Find(R.Bodies[I].RowId) >= 0;
}

// The original map's two Citadel connections are a second pass only. Some expansions replace both
// routes out of Serpent with links whose charts are still locked. Never open a locked intermediate host.
public function bool Linked(int A, int B, bool bOriginal)
{
    local int I;
    local int C;
    local int D;

    for (I = 0; I < Paths.Length; I++)
    {
        if ((Paths[I].A == A && Paths[I].B == B) || (Paths[I].A == B && Paths[I].B == A))
        {
            return TRUE;
        }
    }
    C = Stops[A].Number;
    D = Stops[B].Number;
    return bOriginal && ((C == 1 && (D == 7 || D == 8)) || (D == 1 && (C == 7 || C == 8)));
}

// Breadth first, over the undirected links in the installed game. The answer is a list of relay systems.
public function bool Path(int FromCode, int ToCode, out array<int> Hosts, bool bOriginal)
{
    local int First;
    local int Last;
    local int I;
    local int N;
    local int J;
    local array<int> Prev;
    local array<int> Queue;

    Hosts.Length = 0;
    First = FindStop(FromCode / 10000);
    Last = FindStop(ToCode / 10000);
    if (!Live.bChartRelays || First < 0 || Last < 0 || First == Last || Paths.Length == 0)
    {
        return FALSE;
    }
    for (I = 0; I < Stops.Length; I++)
    {
        Prev[I] = -1;
        if (Stops[I].Host <= 0 || (Stops[I].Host != FromCode && !Reachable(Stops[I].Host)))
        {
            Prev[I] = -2;
        }
    }
    if (Prev[First] != -1 || Prev[Last] != -1)
    {
        return FALSE;
    }
    Prev[First] = First;
    Queue[0] = First;
    for (I = 0; I < Queue.Length && Prev[Last] == -1; I++)
    {
        N = Queue[I];
        for (J = 0; J < Stops.Length; J++)
        {
            if (Prev[J] == -1 && Linked(N, J, bOriginal))
            {
                Prev[J] = N;
                Queue[Queue.Length] = J;
            }
        }
    }
    if (Prev[Last] < 0)
    {
        return FALSE;
    }
    N = Last;
    while (N != First)
    {
        Hosts.Insert(0, 1);
        Hosts[0] = Stops[N].Host;
        N = Prev[N];
    }
    Hosts.Insert(0, 1);
    Hosts[0] = Stops[First].Host;
    return TRUE;
}

// RelaySpot for an unbuilt system. The clearance, table bearing, orbit share and turn limit
// come from the same director as the map. A measured spot on the open map takes precedence.
public function bool RelayAt(GalaxyMapNormandyRoute R, out Vector P, out int Bearing, out float Share)
{
    local int C;
    local int I;
    local int J;
    local int Base;
    local int Angle;
    local Vector TestPoint;
    local float Radius;
    local bool bClear;

    P = vect(0,0,0);
    if (R.SysCode <= 0 || Host(R.SysCode) != R.SysCode || R.ShownOrbit <= 0.0)
    {
        return FALSE;
    }
    C = R.SysCode / 10000;
    Base = C < Live.Bearings.Length ? Live.Bearings[C] : 0;
    Share = C < Live.Shares.Length && Live.Shares[C] > 0.0 ? Live.Shares[C] : Live.DefaultShare;
    Radius = R.ShownOrbit * Share;
    if (Live.bRelaySpot && Live.RelaySpotWorld / 100 == R.SysCode / 100)
    {
        P = Live.RelaySpotOffset;
        Bearing = (Round(R.Ang(P) * RadToDeg) + 360) % 360;
        return TRUE;
    }
    Bearing = Base;
    for (I = 0; I <= 2 * Live.TurnLimit; I++)
    {
        Angle = Base + ((I + 1) / 2) * (I % 2 == 1 ? 1 : -1);
        TestPoint = R.DirOf(float(Angle) * DegToRad) * Radius;
        bClear = TRUE;
        for (J = 0; J < R.Bodies.Length; J++)
        {
            if (VSize(R.BodyPos(J)) >= 1.0 && VSize(TestPoint - R.BodyPos(J)) < Live.RelayClearance)
            {
                bClear = FALSE;
                break;
            }
        }
        if (bClear)
        {
            Bearing = (Angle + 360) % 360;
            break;
        }
    }
    P = R.DirOf(float(Bearing) * DegToRad) * Radius;
    return TRUE;
}

public function AddValue(int V)
{
    AWord = (AWord + V) % 65521;
    BWord = (BWord + AWord) % 65521;
}

// ltlib/bake.py signature_values. A changed row or relay spot needs a fresh curve.
public function int Crossing(GalaxyMapNormandyRoute R, int Bearing, float Share)
{
    local int I;
    AWord = 1;
    BWord = 0;
    AddValue(R.SysCode / 10000);
    AddValue((R.SysCode / 100) % 100);
    for (I = 0; I < R.Bodies.Length; I++)
    {
        if (!R.Bodies[I].bNever)
        {
            AddValue(R.Bodies[I].RowId);
            AddValue(R.Bodies[I].TableX);
            AddValue(R.Bodies[I].TableY);
            AddValue(R.Bodies[I].TableScale);
            AddValue(R.Bodies[I].SystemType);
            AddValue(R.Bodies[I].PlanetType);
            AddValue(R.Bodies[I].OrbitRing);
        }
    }
    AddValue(Bearing);
    AddValue(Round(Share * 1000.0));
    for (I = 0; I < Class'GalaxyMapNormandyCrossings'.default.Systems.Length; I++)
    {
        if (Class'GalaxyMapNormandyCrossings'.default.Systems[I] == R.SysCode
            && Class'GalaxyMapNormandyCrossings'.default.SigA[I] == AWord
            && Class'GalaxyMapNormandyCrossings'.default.SigB[I] == BWord)
        {
            return I;
        }
    }
    return -1;
}
