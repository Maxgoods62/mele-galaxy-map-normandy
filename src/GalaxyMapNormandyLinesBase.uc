Class GalaxyMapNormandyLinesBase extends Object;

// Galaxy Map Normandy's mission lines (docs/how-it-works.md, "Mission lines"): what the startup classes know of them.
// The lines themselves are GalaxyMapNormandyMissionLines, a subclass compiled into GalaxyMapNormandy_NOR10.pcc (package
// tree GalaxyMapNormandyMissions), the level LE1CP's Sideloader loads with the Normandy, so nothing of their code or
// their mission table is loaded at boot. The director finds that class by its path at its first tick and makes one with
// new; with the lines off, or when the class is not found, it makes one of this class, which draws nothing. Either way
// the relay notes here, every frame, where each of its stacks of banners ends (NoteStack), so that what is drawn under a
// stack (the mission lines, live travel's own line) can follow it (StackEnd). Neither side names the other's
// classes: the NOR10 package carries a copy of this class, which the game resolves to this one, already in memory.
// Nothing here is saved.

// Where one of the relay's stacks of banners ends this frame: the stack's place (World: ccss00 for a system, as
// Active_World writes it), the origin of its last box clip in stage units (X, Y), that box's frame of the movie's
// PlanetName symbol and its scale in percent. Shown: the words of the stack's boxes, joined by Chr(10) (AddShown), so
// that a line below never repeats one of them. bSuppressed: the relay shows nothing of this stack in this frame, so
// nothing may hang under it either.
struct LineStack
{
    var int World;
    var float X;
    var float Y;
    var int Frame;
    var float XScale;
    var float YScale;
    var string Shown;
    var bool bSuppressed;
};

// The stacks noted in this frame. The director empties the list at the start of each HUD draw (ClearStacks), before the
// relay draws, and the list then holds until the next draw.
var transient array<LineStack> Stacks;
// The director (an Actor of the Normandy's level): WorldInfo, the local player and the canvas math go through it.
var transient Actor Director;
// The facts of the map, set by the director before each TickLines. MapCam: the open map's camera (None with the map
// closed). MapPanel: the map's panel while the galaxy mode is active (None under a Kismet pause and with the map closed).
// ViewedCluster: the number of the cluster the map shows (the 08 of Cluster08), 0 for none. RelayHostWorld: the
// Active_World of the shown cluster's relay system (cc ss 00) while the relay is drawn there, else -1. bWanted: the
// lines may show now (the map open and active, no trip under way but a relay trip waiting at the galaxy view). The lines
// still hide by themselves in any frame where the camera zooms or the map is paused. bMapSettled: the map is calm (no
// zoom, no pause, no message box), so the missions may be checked again.
var transient BioCameraBehaviorGalaxy MapCam;
var transient BioSFPanel MapPanel;
var transient int ViewedCluster;
var transient int RelayHostWorld;
var transient bool bWanted;
var transient bool bMapSettled;
// The place under whose name live travel draws its own line in this frame (GalaxyMapNormandyLiveBase.LineWorld, 0 none):
// our lines there start one row lower.
var transient int LineWorld;

// Once, right after new.
public function Init(Actor InDirector)
{
    Director = InDirector;
    RelayHostWorld = -1;
}

// Every HUD draw, before the relay draws: no stack is noted yet in this frame.
public function ClearStacks()
{
    Stacks.Length = 0;
}

// The relay, at the end of each stack it drew in this frame: plain values, never a struct of another class (LEC cannot
// compile a struct type named through another class). A second call for the same World replaces the first.
public function NoteStack(int World, float X, float Y, int Frame, float XScale, float YScale, string Shown,
    bool bSuppressed)
{
    local int I;

    I = StackIndex(World);
    if (I < 0)
    {
        I = Stacks.Length;
        Stacks.Length = I + 1;
    }
    Stacks[I].World = World;
    Stacks[I].X = X;
    Stacks[I].Y = Y;
    Stacks[I].Frame = Frame;
    Stacks[I].XScale = XScale;
    Stacks[I].YScale = YScale;
    Stacks[I].Shown = Shown;
    Stacks[I].bSuppressed = bSuppressed;
}

// Where the stack of World ends in this frame. FALSE when the relay drew no stack there, or one that shows nothing
// (bSuppressed): nothing may hang under it.
public function bool StackEnd(int World, out float X, out float Y, out int Frame, out float XScale, out float YScale)
{
    local int I;

    I = StackIndex(World);
    if (I < 0 || Stacks[I].bSuppressed)
    {
        return FALSE;
    }
    X = Stacks[I].X;
    Y = Stacks[I].Y;
    Frame = Stacks[I].Frame;
    XScale = Stacks[I].XScale;
    YScale = Stacks[I].YScale;
    return TRUE;
}

// The index in Stacks of the stack of World, -1 for none.
public function int StackIndex(int World)
{
    local int I;

    for (I = 0; I < Stacks.Length; I++)
    {
        if (Stacks[I].World == World)
        {
            return I;
        }
    }
    return -1;
}

// Shown with one more word, for NoteStack: the words joined by Chr(10). An empty word adds nothing.
public function string AddShown(string Shown, string Text)
{
    if (Text == "")
    {
        return Shown;
    }
    if (Shown == "")
    {
        return Text;
    }
    return Shown $ Chr(10) $ Text;
}

// Every director tick while the map is open, after the director has set the map's facts above. Nothing here.
public function TickLines(float DeltaTime)
{
}

// Every HUD draw while the map is open, after the relay drew (and noted its stacks). Nothing here.
public function DrawLines(Canvas C)
{
}

// The map closed or paused, the director's lines changed class, or the director goes: whatever is drawn leaves the map,
// and no stack stays noted. It may be called on every tick while the map is closed: a second call does nothing.
public function ReleaseLines(string Why)
{
    ClearStacks();
}
