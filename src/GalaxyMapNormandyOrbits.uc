Class GalaxyMapNormandyOrbits extends Object;

// The native map owns these actors and may rebuild the list after
// zooming. Keep the system's star and its orbital circles in place.
// Move only the objects at a verified planet location, including the
// ring and any matching highlight. Never edit the game's data tables.
struct OrbitIcon
{
    var Actor Item;
    var Vector Original;
    var Vector Last;
    var Vector Offset;
    var int Turns;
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
    if (!Reader.LoadSystem(Code))
    {
        return;
    }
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
        Icon.Item = A;
        Icon.Original = A.Location;
        Icon.Last = A.Location;
        Icon.Offset = A.Location - Centre;
        Icon.Turns = Reader.Bodies[B].Turns;
        Icons.AddItem(Icon);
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
        P = Centre + Class'NormandyFlightPlanV2'.static.RotateFlat(Icons[I].Offset,
            Class'NormandyFlightPlanV2'.static.DegreesAt(At, Icons[I].Turns));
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
