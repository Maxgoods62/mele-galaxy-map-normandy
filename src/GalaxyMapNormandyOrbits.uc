Class GalaxyMapNormandyOrbits extends Object;

// The native map owns these actors and may rebuild the list after
// zooming. Keep the system's star and its planetary circles in place.
// Move only the objects at a verified planet location, including the
// ring and any matching highlight. Never edit the game's data tables.
struct OrbitIcon
{
    var Actor Item;
    var Vector Original;
    var Vector Last;
    var Vector Offset;
    var int Turns;
    var int World;
};

var transient BioCameraBehaviorGalaxy Camera;
var transient Actor Star;
var transient Actor LastObject;
var transient int ListSize;
var transient int Code;
var transient int LastTime;
var transient Vector Centre;
var transient array<OrbitIcon> Icons;
var transient int Moves;
var transient LunarPath Moon;
var transient Actor Earth;
var transient Actor Luna;
var transient Actor OldGuide;
var transient bool bHiddenGuide;
var transient Vector Anchor;
var transient Vector Shift;
var transient int SavedRange;
var transient int AppliedRange;

// LE1 tests squared distances in table order. At stock scale Earth
// can win a click on the very centre of Luna. Mercury can also be in
// range after takeoff. While the cursor is near the pair, separate
// the two nearest selectable icons for the camera's own update only.
// The map still handles highlighting, hover, confirmation and landing.
public function SelectNearest(GalaxyMapNormandyLive L)
{
    local Vector P;
    local float D;
    local float First;
    local float Second;
    local int I;
    local int Limit;
    local Actor A;

    if (!PairVisible() || Camera == None || Camera != L.MapCam || L.MapLevel != 3 || !L.bMapSettled
        || !L.bMapPanel || Camera.m_pCrossHairObject == None || Camera.m_pCenterObject != Star)
    {
        return;
    }
    P = Camera.m_pCrossHairObject.Location;
    First = float(Camera.m_nScanRange);
    Second = First;
    if (Square(VSize2D(P - Luna.Location)) >= First && Square(VSize2D(P - Earth.Location)) >= First)
    {
        return;
    }
    for (I = 0; I < Icons.Length; I++)
    {
        A = Icons[I].Item;
        // The extra ring mesh has the same location and a longer tag.
        if (A == None || A.bDeleteMe || A.bHidden || A.bTickIsDisabled || Len(string(A.Tag)) != 8)
        {
            continue;
        }
        D = Square(VSize2D(P - A.Location));
        if (D < First)
        {
            Second = First;
            First = D;
        }
        else if (D < Second)
        {
            Second = D;
        }
    }
    if (Second >= float(Camera.m_nScanRange))
    {
        return;
    }
    Limit = FCeil(0.5 * (First + Second));
    if (Limit > 0 && Limit < Camera.m_nScanRange)
    {
        SavedRange = Camera.m_nScanRange;
        AppliedRange = Limit;
        Camera.m_nScanRange = Limit;
    }
}

public function RestoreSelection()
{
    if (AppliedRange > 0 && Camera != None && Camera.m_nScanRange == AppliedRange)
    {
        Camera.m_nScanRange = SavedRange;
    }
    AppliedRange = 0;
    SavedRange = 0;
}

// Stock Sol has no separate circle actor for Luna. A map which adds a
// conventional one gets it back whenever our own guide is not drawn.
public function RestoreGuide()
{
    if (bHiddenGuide && OldGuide != None && !OldGuide.bDeleteMe)
    {
        OldGuide.SetHidden(FALSE);
    }
    bHiddenGuide = FALSE;
}

public function bool PairVisible()
{
    return Moon.ParentTurns > 0 && Earth != None && !Earth.bDeleteMe && !Earth.bHidden
        && Luna != None && !Luna.bDeleteMe && !Luna.bHidden && LastTime >= 0;
}

public function Release()
{
    local int I;
    local Actor A;

    for (I = 0; I < Icons.Length; I++)
    {
        A = Icons[I].Item;
        if (A != None && !A.bDeleteMe && A.Location == Icons[I].Last && A.Location != Icons[I].Original)
        {
            A.SetLocation(Icons[I].Original);
        }
    }
    Icons.Length = 0;
    RestoreSelection();
    RestoreGuide();
    OldGuide = None;
    Moon.ParentTurns = 0;
    Earth = None;
    Luna = None;
    Shift = vect(0,0,0);
    Camera = None;
    LastObject = None;
    Star = None;
    ListSize = 0;
    LastTime = -1;
    Code = 0;
}

public function Attach(GalaxyMapNormandyLive L, int Sys)
{
    local GalaxyMapNormandyRoute Reader;
    local OrbitIcon Icon;
    local Actor A;
    local string Label;
    local int I;
    local int Row;
    local int World;
    local int B;

    Release();
    Camera = L.MapCam;
    Code = Sys;
    Star = Camera.m_pCenterObject;
    Centre = Star.Location;
    ListSize = Camera.m_pDynamicObjects.Length;
    LastObject = Camera.m_pDynamicObjects[ListSize - 1];
    Reader = new (self) Class'GalaxyMapNormandyRoute';
    Reader.bCelestial = TRUE;
    Reader.bLunar = L.LunarReady();
    if (!Reader.LoadSystem(Code))
    {
        return;
    }
    Moon = Reader.Moon;
    for (I = 0; I < ListSize; I++)
    {
        A = Camera.m_pDynamicObjects[I];
        if (A == None || A.bDeleteMe || A == Star || A.bStatic || !A.bMovable || A.Base != None)
        {
            continue;
        }
        Label = string(A.Tag);
        if (Len(Label) < 8 || !(Left(Label, 6) ~= "Planet"))
        {
            continue;
        }
        World = Code + int(Mid(Label, 6, 2));
        B = Reader.BodyOfWorld(World);
        if (B < 0 || Reader.Bodies[B].Turns == 0)
        {
            continue;
        }
        Row = Reader.Bodies[B].Index;
        if (!Camera.m_pPlanetTable.GetIntEntryIN(Row, 'ActiveWorld', World) || World != Reader.Bodies[B].World
            || VSize2D(A.Location - Centre - Reader.Bodies[B].ChartCentre) > 0.05)
        {
            continue;
        }
        Icon.World = World;
        if (Moon.ParentTurns > 0 && World == 30103)
        {
            Earth = A;
        }
        else if (Moon.ParentTurns > 0 && World == 30110)
        {
            Luna = A;
        }
        Icon.Item = A;
        Icon.Original = A.Location;
        Icon.Last = A.Location;
        Icon.Offset = A.Location - Centre;
        Icon.Turns = Reader.Bodies[B].Turns;
        Icons.AddItem(Icon);
    }
    if (Luna != None)
    {
        for (I = 0; I < ListSize; I++)
        {
            A = Camera.m_pDynamicObjects[I];
            if (A != None && !A.bDeleteMe && !A.bHidden && A != Star
                && string(A.Name) ~= (string(Luna.Name) $ " Circle") && VSize2D(A.Location - Centre) < 0.05)
            {
                OldGuide = A;
                break;
            }
        }
    }
    L.LiveLog("planet motion " $ Sys $ ": " $ Icons.Length $ " map objects, " $ L.Calendar() $ " ms");
}

public function Update(GalaxyMapNormandyLive L)
{
    local int Sys;
    local int I;
    local int At;
    local Vector P;
    local Actor A;

    if (L.MapLevel != 3 || !L.bMapSettled)
    {
        RestoreGuide();
        Shift = vect(0,0,0);
    }
    if (!L.SolarReady() || !L.bMapPanel || L.MapCam == None)
    {
        if (Camera != None)
        {
            Release();
        }
        return;
    }
    if (L.MapLevel == 4 && Camera == L.MapCam && L.MapWorld / 100 == Code / 100)
    {
        // The native planet view still needs its parent icon.
        return;
    }
    if (L.MapLevel != 3 || L.MapCam.m_pCenterObject == None || L.MapCam.m_pPlanetTable == None
        || L.MapCam.m_pDynamicObjects.Length == 0)
    {
        Release();
        return;
    }
    Sys = L.Navigation.ViewedSystem();
    if (Sys < 100)
    {
        Release();
        return;
    }
    if (Camera != L.MapCam || Sys != Code || Star != Camera.m_pCenterObject || Star.Location != Centre
        || ListSize != Camera.m_pDynamicObjects.Length || LastObject != Camera.m_pDynamicObjects[ListSize - 1])
    {
        Attach(L, Sys);
    }
    At = L.Calendar();
    for (I = 0; I < Icons.Length; I++)
    {
        A = Icons[I].Item;
        if (A == None || A.bDeleteMe || (A.Location != Icons[I].Last && A.Location != Icons[I].Original))
        {
            continue;
        }
        // The native arrival event can restore a whole system's icons
        // in place, even with no clock change or new actor list.
        if (At == LastTime && A.Location == Icons[I].Last)
        {
            continue;
        }
        if (A == Luna)
        {
            P = Centre + Class'NormandyFlightPlanV3'.static.LunarCentre(Moon, At);
            P.Z = Icons[I].Original.Z;
        }
        else
        {
            P = Centre + Class'NormandyFlightPlanV2'.static.RotateFlat(Icons[I].Offset,
                Class'NormandyFlightPlanV2'.static.DegreesAt(At, Icons[I].Turns));
        }
        if (P != A.Location)
        {
            if (!A.SetLocation(P))
            {
                LastTime = -1;
                return;
            }
            Moves++;
        }
        Icons[I].Last = A.Location;
    }
    LastTime = At;
}

// Move the graphic only. The underlying ship, cursor, selection, route
// and parked point still use their original world coordinates. A leader
// shows that anchor when a parked icon would overlap the other globe.
public function Vector Separate(Vector At, float Size)
{
    local Vector Nearest;
    local Vector Gap;
    local Vector Away;
    local float Radius;
    local float Distance;

    Shift = vect(0,0,0);
    if (!PairVisible() || Size <= 0.0)
    {
        return Shift;
    }
    if (VSize2D(At - Earth.Location) < VSize2D(At - Luna.Location))
    {
        Nearest = Earth.Location;
        Away = Earth.Location - Luna.Location;
        Radius = 3.1;
    }
    else
    {
        Nearest = Luna.Location;
        Away = Luna.Location - Earth.Location;
        Radius = 1.15;
    }
    Gap = At - Nearest;
    Gap.Z = 0.0;
    Away.Z = 0.0;
    Radius += FClamp(3.2 * Size, 2.5, 6.0);
    Distance = VSize(Gap);
    if (Distance < Radius)
    {
        Anchor = At;
        if (Distance < 0.5)
        {
            Shift = Normal(Away) * Radius - Gap;
        }
        else
        {
            Shift = Normal(Gap) * (Radius - Distance);
        }
    }
    return Shift;
}

// Draw the actual tilted circle projected into the flat chart. No new
// selectable actor or table row. Draw underneath the preview and labels.
public function Draw(GalaxyMapNormandyLive L, Canvas C)
{
    local Vector X;
    local Vector Y;
    local Vector P;
    local Vector A;
    local Vector B;
    local Vector CenterPoint;
    local Vector Satellite;
    local float Turn;
    local float Angle;
    local float Scale;
    local int I;
    local Color Ink;
    local bool bDrawn;

    if (!PairVisible() || !L.bMapSettled || L.MapCam != Camera || L.MapLevel != 3
        || Camera.m_pCenterObject != Star || !L.LunarReady())
    {
        RestoreGuide();
        return;
    }
    Turn = Class'NormandyFlightPlanV2'.static.DegreesAt(LastTime, Moon.ParentTurns);
    X = Class'NormandyFlightPlanV2'.static.RotateFlat(Moon.Start, Turn);
    Y = Class'NormandyFlightPlanV2'.static.RotateFlat(Moon.Tangent, Turn);
    X.Z = 0.0;
    Y.Z = 0.0;
    Scale = FMax(0.7, float(C.SizeY) / 1080.0);
    CenterPoint = C.Project(Earth.Location);
    Satellite = C.Project(Luna.Location);
    Ink = MakeColor(92, 178, 215, Camera.m_pSelectedObject == Luna ? 210 : 99);
    for (I = 0; I <= 48; I++)
    {
        Angle = float(I) * (2.0 * Pi / 48.0);
        P = Earth.Location + X * Cos(Angle) + Y * Sin(Angle);
        B = C.Project(P);
        if (I > 0 && L.PlanView.NearScreen(C, A) && L.PlanView.NearScreen(C, B)
            && VSize2D(B - Satellite) > 4.0 * Scale && VSize2D(B - CenterPoint) > 8.0 * Scale)
        {
            C.Draw2DLine(A.X, A.Y, B.X, B.Y, Ink);
            bDrawn = TRUE;
        }
        A = B;
    }
    if (bDrawn && OldGuide != None && !OldGuide.bDeleteMe && !OldGuide.bHidden)
    {
        OldGuide.SetHidden(TRUE);
        bHiddenGuide = TRUE;
    }
    else if (!bDrawn)
    {
        RestoreGuide();
    }
    if (VSize(Shift) > 0.1)
    {
        A = C.Project(Anchor);
        B = C.Project(Anchor + Shift);
        if (L.PlanView.NearScreen(C, A) && L.PlanView.NearScreen(C, B))
        {
            Ink = MakeColor(139, 218, 253, 220);
            C.Draw2DLine(A.X, A.Y, B.X, B.Y, Ink);
            C.Draw2DLine(A.X - Scale, A.Y, A.X + Scale, A.Y, Ink);
        }
    }
}
