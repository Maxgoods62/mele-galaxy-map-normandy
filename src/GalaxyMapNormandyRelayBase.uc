Class GalaxyMapNormandyRelayBase extends Object
    abstract;

// Galaxy Map Normandy's mass relay (docs/how-it-works.md, "What loads and when"): what the startup director knows of
// it. The relay itself is GalaxyMapNormandyRelay, a subclass compiled into GalaxyMapNormandy_NOR10.pcc (package tree
// GalaxyMapNormandyMassRelay), the level LE1CP's Sideloader loads with the Normandy, so nothing of its code is loaded
// at boot. The director finds that class by its path at its first tick (RelayStartup, ERelayLink) and makes one with
// new at the first opening; when the class is not found it makes none, and the map keeps the game's own relay travel.
// Neither side names the other's class: the NOR10 package carries a copy of this class, which the game resolves to this
// one, already in memory. Every function below the facts is empty: the subclass does the work. Nothing here is saved.

// The director (an Actor of the Normandy's level): WorldInfo, Spawn, the local player and the actor search use it.
var transient Actor Director;
// The director's mission lines (it sets this after it makes them, a plain GalaxyMapNormandyLinesBase while the lines
// are off): where Draw notes each stack's end. None: nothing is noted.
var transient GalaxyMapNormandyLinesBase Lines;
// The facts of the map, set by the director right before each call (SyncRelay): the galaxy handler (None with the map
// closed or under a Kismet pause), the open map's camera (None with the map closed), and the Mass relay size setting as
// a factor (the director's RelayScale).
var transient BioSFHandler_GalaxyMap MapHandler;
var transient BioCameraBehaviorGalaxy MapCam;
var transient float MapScale;

public function Init(Actor InDirector)
{
    Director = InDirector;
}

public function SetFacts(BioSFHandler_GalaxyMap InHandler, BioCameraBehaviorGalaxy InCam, float InScale)
{
    MapHandler = InHandler;
    MapCam = InCam;
    MapScale = InScale;
}

// The Mass relay size setting as a factor; 1 before the director's first SetFacts, as the director's own RelayScale.
public function float RelayScale()
{
    if (MapScale <= 0.0)
    {
        return 1.0;
    }
    return MapScale;
}

public function ShowInSystem(Vector Spot, bool bHovered)
{
}

public function ShowInCluster(Actor HostSystem, int HostNameRef, int World)
{
}

public function ShowEdge(array<Vector> Spots, array<int> NameRefs, array<int> Worlds, int RelayIndex)
{
}

public function HideEdge()
{
}

public function HideAll()
{
}

public function ReleaseAll()
{
}

public function Draw(Canvas C)
{
}
