Class GalaxyMapNormandyRelay extends GalaxyMapNormandyRelayBase;

// Galaxy Map Normandy's mass relay, the part the player sees (docs/how-it-works.md). The director decides what shows and
// where (the trip, the gate, the hover test, the parking); this object draws what it is told, every tick:
// - ShowInSystem: system view of a cluster's relay system. The relay as LE2 draws it: LE1's relay model, its two rings
//   turning (MakeRings) round a soft glowing core in the hub (MakeCore) that blue rings grow out of (MakeGlow), with
//   faint rays and the long horizontal streak the user OK'd on 2026-11-01 (build 0.26), from a copy of the map's own
//   star flare. The user asked on 2026-11-12 for
//   the rings to turn and the flare to be far fainter: the 0.26 halo, soft ring and hot core, drawn over everything,
//   read as pasted on the model, so they are off, and the core glow, which the model hides where it is in front, took
//   their place. The same day they asked for a relay about as big next to the ship and the planets as LE2's, with a
//   size setting from 50% to 200% (the director's RelayScale). Over it, the map's own planet banner reads "Mass Relay":
//   blue at rest, orange while the cursor is on it, as LE1's banners do (user OK 2026-11-12).
// - ShowInCluster: cluster view. The relay system reads, top to bottom, as in LE2: its name, "Mass Relay", then its
//   notable planet's box when it has one (Pax: Noveria). LE1 names a system only while it is selected, and shows the
//   notable planet alone while it is not, so the map's own banners carry some of these words for a while (SyncSwaps)
//   and our banners draw the rest (PlaceClusterBanners).
// - HideAll hides all of it and keeps what is loaded. ReleaseAll lets go of everything.
// - Draw, from the director's HUD draw every frame, puts the banners where the camera shows their points. At the end of
//   each stack of banners it draws for a place (the relay system's at cluster view, each edge arrow's in system view),
//   it notes on the director's mission lines (Lines, NoteStack) where the stack ends, so that the boxes hung under it
//   follow it; a stack that shows nothing in a frame is noted as suppressed, so nothing hangs there either.
// The model, the core glow and two flare sprites are in GalaxyMapNormandy_SFX.pcc, the package that loads with the ship;
// they are loaded here by their paths when the relay first shows, and let go with the ship. No default property points
// at an asset. Nothing here is saved.
// This class is compiled into GalaxyMapNormandy_NOR10.pcc (package tree GalaxyMapNormandyMassRelay), the level LE1CP's
// Sideloader loads with the Normandy, so nothing of it is loaded at boot. The startup director knows only
// GalaxyMapNormandyRelayBase: it finds this class by its path at its first tick (RelayStartup) and never names it, and
// this class never names the director's (the level package carries a copy of the base, which the game resolves to the
// startup package's class, already in memory).

// What the director asked for at its last call. SetView makes each change.
enum ERelayView
{
    RV_Hidden,
    RV_System,
    RV_Cluster
};

// The relay of system view. SetRelay makes each change.
//   Released: nothing loaded, no actors. Hidden: the model, flare and core are made (those that loaded), none drawn.
//   Shown: drawn at the relay.
enum ERelayState
{
    RS_Released,
    RS_Hidden,
    RS_Shown
};

// A private copy of the movie's PlanetName banner. SetClip makes each change.
//   None: no clip in the movie. Hidden: attached and not drawn. Shown: drawn where Draw last put it.
enum EClipState
{
    CS_None,
    CS_Hidden,
    CS_Shown
};

// One banner clip. Name, Depth and bFlip come from defaultproperties; the rest is the clip's state, kept by SetClip,
// AttachClip and ApplyClip. Frame is 0 until a text is in the clip.
struct RelayClip
{
    var string Name;
    var int Depth;
    var bool bFlip;
    var EClipState State;
    var int Attaches;
    var float NextAttachTime;
    var int Frame;
    var string Text;
    var int Banner;
};

// A row of the relay's flare: its sprite (a texture path), tint, intensity and size. A row with a FullDistance draws at
// its Intensity only while the camera is at least that far from the relay (FadeFlareRows); 0 for always.
struct RelayFlareRow
{
    var string Sprite;
    var LinearColor Tint;
    var float Intensity;
    var float Scale;
    var float FullDistance;
};

// One of the two rings of the relay model, each rigidly on its own bone (RingBone01 the outer ring, RingBone02 the inner
// one, which hangs in the outer ring's bone). Control names the bone control that turns it (MakeRings). Axis says which
// of the bone's own axes it turns about, and which way: -1, 0 or 1 in each of Pitch, Yaw and Roll. TurnsPerSecond is how
// fast. The inner ring turns with the outer one and about its own axle too, so the pair tumbles like a gyroscope.
struct RelayRing
{
    var Name Bone;
    var Name Control;
    var Rotator Axis;
    var float TurnsPerSecond;
};

// One of our words in one of the map's own banner clips (SyncSwaps): the clip, the frame it was on, what the map had
// written in its box and the box's background frame, and our word.
struct NativeSwap
{
    var string Path;
    var int Frame;
    var string NativeText;
    var int NativeBanner;
    var string OurText;
};

// The four banners, by their index in Clips: the relay's in system view, the "Mass Relay" box at cluster level, the
// relay system's own banner at cluster level while the map draws none for it, and the box of the system's notable
// planet under the "Mass Relay" line.
const TagClip = 0;
const SubClip = 1;
const HostClip = 2;
const PlanetClip = 3;
// The edge's banners in system view (the director's UpdateEdge): one per arrow, EdgeClip to EdgeClip + EdgeClipCount - 1,
// each with the name of the system its arrow points at, and the "Mass Relay" box under the relay system's one.
const EdgeClip = 4;
const EdgeClipCount = 8;
const EdgeSubClip = 12;

// Director (the director actor), Lines (the director's mission lines, where Draw notes each stack's end), MapHandler,
// MapCam and RelayScale come from GalaxyMapNormandyRelayBase: the director sets them before each call (SyncRelay).
var transient ERelayView View;
var transient ERelayState RelayState;
var transient BioSFPanel ClipPanel;
// The panel the clips' attach tries were counted on (BindPanel).
var transient BioSFPanel AttachPanel;
var transient Vector SystemSpot;
var transient Vector RelaySpot;
var transient Actor HostActor;
var transient int HostRef;
var transient bool bHostRead;
var transient string HostName;
var transient string RelayText;
var transient string CoreNote;
var transient string GlowNote;
var transient BioSunActor Flare;
var transient SkeletalMeshActorSpawnable Body;
// The body's copies of the ring controls, one per row of Rings, found after SetAnimTreeTemplate (MakeRings). Empty when
// the rings stand still: no body, or no control came back.
var transient array<SkelControlSingleBone> RingControls;
// The glowing core in the hub (MakeCore); None when it is off or did not load.
var transient EmitterSpawnable Core;
// The rings that grow out of the core (MakeGlow); None when they are off or did not load.
var transient EmitterSpawnable Glow;
// Our words in the map's banners now, and the panel they are in. SyncSwaps and RestoreNatives are the only writers.
var transient array<NativeSwap> Swaps;
// The edge's banners asked for at the director's last ShowEdge: the arrows' points, their systems' names (string ids,
// read once each into EdgeTexts), and the arrow of the relay system (-1 for none). Empty: no edge banner.
var transient array<Vector> EdgeSpots;
var transient array<int> EdgeRefs;
var transient array<string> EdgeTexts;
var transient int EdgeRelay;
var transient BioSFPanel SwapPanel;
// The places the stacks Draw notes belong to, as Active_World writes them (cc ss 00): the relay system's at the
// director's last ShowInCluster (0 for none), and the system each edge banner names, beside EdgeRefs (0 for none).
var transient int HostWorld;
var transient array<int> EdgeWorlds;

// Tuning; all can be changed live on this object while the map is open.
var array<RelayClip> Clips;
// The relay: where its pieces are, and how they are drawn. The flare stands FrontShare of the way from the relay to the
// camera, on the same screen point: the flare fades out behind anything solid, and the model is.
var string BodyMeshPath;
var string CorePath;
var string SunSpritePath;
var array<RelayFlareRow> FlareRows;
var float FlareScale;
var float SunSpriteScale;
var float FlareBrightPercent;
// The model's size at the 100% Mass relay size: 1.6 times the 0.26 look's 0.02, so that next to the ship the relay is
// about as big as LE2's map draws its own (2026-11-12).
var float BodyScale;
var Rotator BodyRotation;
var LinearColor BodyGlow;
var array<RelayRing> Rings;
// The steady core: its size (0: no core, MakeCore loads nothing; read when the relay is made after a release). The glow
// stands CoreFront from the hub's centre toward the camera, and the core CoreAhead nearer still (CoreSpot says why),
// both in world units at the 100% size. Nearer the camera, they cover the rings; at the centre, the hub hides much of
// them. The parts of the rings nearer the camera than they are pass in front of them.
var float CoreScale;
var float CoreFront;
var float CoreAhead;
// The rings that grow out of the core: their effect, and its size as a share of the model's (LE2's: its relay's glow is
// 0.3386 of its model's scale). 0: no rings, MakeGlow loads nothing.
var string GlowPath;
var float GlowShare;
var float FrontShare;
// A fading row's intensity changes only by this share of its full Intensity (or to it): a new intensity draws only after
// a reattach of the row.
var float FadeStep;
// The flare copy's tag, so that nothing that looks for the map's star by its tag (MapFlareTag) takes the copy for it.
var Name FlareTag;
var Name MapFlareTag;
// The banners. The movie's stage is StageWidth x StageHeight, shown whole and centred (showAll). PlanetName clips are
// drawn at ClipScale percent, as the movie's own (initializePlanetTags). In system view the banner hangs flipped under
// its leader, its text field put back upright at TagFieldY. SubOffsets gives, for each frame of the banner the box
// goes under (1 to 5), where the box's clip goes from that banner's origin, in clip units.
var int TagRestFrame;
var int TagHoverFrame;
var int SubFrame;
var int HostFrame;
// The frame of the edge's banners (4: blue, as the map's banner of an unselected system).
var int EdgeFrame;
var float ClipScale;
var float TagFieldY;
var array<Vector2D> SubOffsets;
var float StageWidth;
var float StageHeight;
// The map puts a banner it does not draw this far off the stage (-666666); one with |_x| at least this is not drawn.
var float OffStage;
// At most ClipAttachTries failed attaches in a row per clip and per map panel, ClipAttachDelay seconds apart; then no
// such banner. An attach that works starts the count over: every pause of the map takes the clips out, and the same
// panel attaches them again after it.
var int ClipAttachTries;
var float ClipAttachDelay;
// English for when the mod's string 74220034 gives nothing; ReadRelayText logs it.
var string RelayLabel;

// System view of the relay system, every tick while the map is settled there. Spot is the relay's point in the world;
// bHovered, that the cursor is on it.
public function ShowInSystem(Vector Spot, bool bHovered)
{
    local int Frame;

    SetView(ERelayView.RV_System);
    SystemSpot = Spot;
    ShowRelay(Spot);
    ReadRelayText();
    Frame = TagRestFrame;
    if (bHovered)
    {
        Frame = TagHoverFrame;
    }
    WantClip(TagClip, Frame, RelayText);
}

// Cluster view, every tick while the map is settled there: the relay system's live actor, the string id of its name
// (the Name of its row in the galaxy map tables) and its Active_World (cc ss 00, which names its stack for the lines).
public function ShowInCluster(Actor HostSystem, int HostNameRef, int World)
{
    SetView(ERelayView.RV_Cluster);
    HostWorld = World;
    if (HostSystem == None || HostSystem.bDeleteMe)
    {
        HostActor = None;
        RestoreNatives();
        HideClip(SubClip);
        HideClip(HostClip);
        HideClip(PlanetClip);
        return;
    }
    HostActor = HostSystem;
    ReadRelayText();
    ReadHostName(HostNameRef);
    WantClip(SubClip, SubFrame, RelayText);
    // A system with no name gets a banner that names the relay alone, and no box.
    if (HostName != "")
    {
        WantClip(HostClip, HostFrame, HostName);
    }
    else
    {
        WantClip(HostClip, HostFrame, RelayText);
    }
    // The planet's box gets its words in Draw, from the map's banner; it is attached here, ready for them.
    if (Clips[PlanetClip].State == EClipState.CS_None)
    {
        SetClip(PlanetClip, EClipState.CS_Hidden);
    }
}

// System view with the edge up, every settled tick (the director's UpdateEdge): a banner at each arrow's point, its tip on
// the point as the map's planet banners are, naming the system the arrow points at (the game's own string, NameRefs);
// under the relay system's one, the "Mass Relay" box. A system with no name gets no banner. Draw places them. Worlds:
// each arrow's system as Active_World writes it (cc ss 00), the name of its stack for the lines.
public function ShowEdge(array<Vector> Spots, array<int> NameRefs, array<int> Worlds, int RelayIndex)
{
    local int I;

    if (EdgeRefs.Length != NameRefs.Length)
    {
        EdgeTexts.Length = 0;
    }
    for (I = 0; I < NameRefs.Length; I++)
    {
        if (I >= EdgeTexts.Length || I >= EdgeRefs.Length || EdgeRefs[I] != NameRefs[I])
        {
            EdgeTexts[I] = NameRefs[I] > 0 ? string(stringref(NameRefs[I])) : "";
            if (EdgeTexts[I] == "")
            {
                LogInternal("Relay look: edge banner " $ I $ ", string " $ NameRefs[I] $ " gave '': no banner",
                    'GalaxyMapNormandy');
            }
        }
    }
    EdgeSpots = Spots;
    EdgeRefs = NameRefs;
    EdgeWorlds = Worlds;
    EdgeRelay = RelayIndex;
    for (I = 0; I < EdgeClipCount; I++)
    {
        if (I < EdgeSpots.Length && EdgeTexts[I] != "")
        {
            WantClip(EdgeClip + I, EdgeFrame, EdgeTexts[I]);
        }
        else
        {
            HideClip(EdgeClip + I);
        }
    }
    if (EdgeRelay >= 0 && EdgeRelay < EdgeClipCount && EdgeRelay < EdgeSpots.Length && EdgeTexts[EdgeRelay] != "")
    {
        ReadRelayText();
        WantClip(EdgeSubClip, SubFrame, RelayText);
    }
    else
    {
        HideClip(EdgeSubClip);
    }
}

// The edge is down: its banners hidden (their clips stay attached for the next system view; ReleaseAll removes them).
public function HideEdge()
{
    local int I;

    EdgeSpots.Length = 0;
    EdgeRefs.Length = 0;
    EdgeTexts.Length = 0;
    EdgeWorlds.Length = 0;
    EdgeRelay = -1;
    for (I = 0; I < EdgeClipCount; I++)
    {
        HideClip(EdgeClip + I);
    }
    HideClip(EdgeSubClip);
}

// Nothing drawn: zooming, galaxy level, planet view, a trip under way, the map paused. What is loaded stays.
public function HideAll()
{
    SetView(ERelayView.RV_Hidden);
}

// The map is paused or closed, or the ship let go of the SFX package: the actors go, the clips leave the movie (only
// while its panel is still the map's: a closed movie gets no call), and nothing points at an asset any more, so the next
// garbage collection can free the package. The next Show call starts over.
public function ReleaseAll()
{
    local int I;

    SetView(ERelayView.RV_Hidden);
    RestoreNatives();
    for (I = 0; I < Clips.Length; I++)
    {
        SetClip(I, EClipState.CS_None);
    }
    ClipPanel = None;
    EdgeSpots.Length = 0;
    EdgeRefs.Length = 0;
    EdgeTexts.Length = 0;
    EdgeWorlds.Length = 0;
    EdgeRelay = -1;
    // The attach tries belong to a panel (BindPanel), not to a release: a pause releases, the panel stays.
    if (!IsLivePanel(AttachPanel))
    {
        AttachPanel = None;
    }
    SetRelay(ERelayState.RS_Released);
    HostActor = None;
    HostWorld = 0;
    bHostRead = FALSE;
    HostRef = 0;
    HostName = "";
    RelayText = "";
}

// Every frame while the map is open, from the director's HUD draw: the banners go where the camera shows their points
// this frame. A panel that is not the map's any more gets no call (LivePanel).
public function Draw(Canvas C)
{
    local BioSFPanel Panel;

    if (C == None)
    {
        return;
    }
    Panel = LivePanel();
    if (Panel == None)
    {
        return;
    }
    if (EdgeSpots.Length > 0)
    {
        PlaceEdgeBanners(C, Panel);
    }
    if (View == ERelayView.RV_System)
    {
        PlaceTag(C, Panel);
    }
    else if (View == ERelayView.RV_Cluster)
    {
        PlaceClusterBanners(C, Panel);
    }
}

// The one place the view changes. What the new view does not draw is hidden at once; Draw shows what it does.
public function SetView(ERelayView NewView)
{
    if (NewView == View)
    {
        return;
    }
    if (NewView != ERelayView.RV_System)
    {
        if (RelayState == ERelayState.RS_Shown)
        {
            SetRelay(ERelayState.RS_Hidden);
        }
        HideClip(TagClip);
    }
    if (NewView != ERelayView.RV_Cluster)
    {
        RestoreNatives();
        HideClip(SubClip);
        HideClip(HostClip);
        HideClip(PlanetClip);
        HostActor = None;
        HostWorld = 0;
    }
    LogInternal("Relay look: view " $ ViewName(View) $ " -> " $ ViewName(NewView), 'GalaxyMapNormandy');
    View = NewView;
}

// The relay at Spot this tick: made on the first call after a release, then kept on the relay's point. The model sits on
// the point, the glow and the core in its hub a little toward the camera (GlowSpot, CoreSpot), the flare on the relay's
// screen point nearer the camera (FrontShare). Every size, distance and radius of the relay is its tuning value times
// the Mass relay size setting (the director's RelayScale, read when the map opens), so the whole relay grows or shrinks
// as one.
public function ShowRelay(Vector Spot)
{
    local Vector Front;
    local float Size;

    RelaySpot = Spot;
    if (RelayState == ERelayState.RS_Released)
    {
        SetRelay(ERelayState.RS_Hidden);
    }
    Front = InFrontOfRelay(Spot);
    Size = RelayScale();
    ShowAt(Body, Spot, BodyScale * Size);
    ShowAt(Flare, Front, FlareScale * Size);
    ShowAt(Core, CoreSpot(Spot, Size), CoreScale * Size);
    ShowAt(Glow, GlowSpot(Spot, Size), BodyScale * GlowShare * Size);
    FadeFlareRows(Spot, Size);
    SpinRings();
    SetRelay(ERelayState.RS_Shown);
}

// The rings' angles this tick, from the world's clock: each ring stands where TurnsPerSecond puts it at this time, so the
// turn goes on smoothly from one tick to the next and after the relay was hidden. Only the fraction of a turn is used,
// and a whole turn (65536) is the same angle as none, so the turn never jumps. The world's clock stops while the game is
// paused, and the rings with it. The skeleton takes the new angles at its next update.
public function SpinRings()
{
    local Rotator Turn;
    local int Units;
    local int I;

    if (Body == None || Body.bDeleteMe)
    {
        return;
    }
    for (I = 0; I < RingControls.Length && I < Rings.Length; I++)
    {
        if (RingControls[I] == None)
        {
            continue;
        }
        Units = int(((Director.WorldInfo.TimeSeconds * Rings[I].TurnsPerSecond) % 1.0) * 65536.0);
        Turn.Pitch = Rings[I].Axis.Pitch * Units;
        Turn.Yaw = Rings[I].Axis.Yaw * Units;
        Turn.Roll = Rings[I].Axis.Roll * Units;
        RingControls[I].BoneRotation = Turn;
    }
}

// The flare's rows are sized in the world, so a system whose camera sits nearer the relay draws them larger (Knossos:
// twice Pax's size). The ring's gradient, at its full intensity, then clips into a hard-edged disk. A row with a
// FullDistance dims as the camera comes nearer than that, by the square of the distance: it covers the screen by the
// inverse square, so the light it adds stays the same and its edge stays soft. Farther, it draws as set. Size is the
// relay's size setting: a bigger relay's rows are bigger, so they start to fade farther out.
public function FadeFlareRows(Vector Spot, float Size)
{
    local PlayerController PC;
    local Vector ViewLocation;
    local Rotator ViewRotation;
    local BioSunFlareComponent Row;
    local float Share;
    local float Wanted;
    local int I;

    if (Flare == None || Flare.bDeleteMe)
    {
        return;
    }
    PC = Director.GetALocalPlayerController();
    if (PC == None)
    {
        return;
    }
    PC.GetPlayerViewPoint(ViewLocation, ViewRotation);
    for (I = 0; I < 6 && I < FlareRows.Length; I++)
    {
        Row = FlareRow(I);
        if (FlareRows[I].FullDistance <= 0.0 || Row == None || Row.HiddenGame)
        {
            continue;
        }
        Share = FMin(1.0, VSize(ViewLocation - Spot) / (FlareRows[I].FullDistance * Size));
        Wanted = FlareRows[I].Intensity * Share * Share;
        if (Wanted != Row.Intensity && (Wanted == FlareRows[I].Intensity
            || Abs(Wanted - Row.Intensity) >= FlareRows[I].Intensity * FadeStep))
        {
            Row.Intensity = Wanted;
            Flare.ReattachComponent(Row);
        }
    }
}

// The one place the relay's state changes.
//   To Released: the actors are destroyed. They held the only references to the model, the core's effect and the
//     sprites; the ring controls went with the model, and the references to them are cleared.
//   From Released: the assets load by path and the actors are made at RelaySpot (MakeRelay), hidden. A piece that fails
//     stays missing until the next release; the others, and the banner, work without it.
//   Hidden and Shown: the actors' visibility.
public function SetRelay(ERelayState NewState)
{
    local ERelayState OldState;
    local string Made;

    if (NewState == RelayState)
    {
        return;
    }
    OldState = RelayState;
    if (NewState == ERelayState.RS_Released)
    {
        DestroyActor(Flare);
        DestroyActor(Body);
        DestroyActor(Core);
        DestroyActor(Glow);
        Flare = None;
        Body = None;
        RingControls.Length = 0;
        Core = None;
        Glow = None;
        RelayState = NewState;
        LogInternal("Relay look: relay " $ RelayStateName(OldState)
            $ " -> released, model, core, glow and flare let go", 'GalaxyMapNormandy');
        return;
    }
    if (OldState == ERelayState.RS_Released)
    {
        Made = ": " $ MakeRelay();
    }
    SetActorHidden(Body, NewState != ERelayState.RS_Shown);
    SetActorHidden(Flare, NewState != ERelayState.RS_Shown);
    SetActorHidden(Core, NewState != ERelayState.RS_Shown);
    SetActorHidden(Glow, NewState != ERelayState.RS_Shown);
    RelayState = NewState;
    LogInternal("Relay look: relay " $ RelayStateName(OldState) $ " -> " $ RelayStateName(NewState) $ Made,
        'GalaxyMapNormandy');
}

// Loads and makes the three pieces, hidden, and says what it made, for SetRelay's log line.
public function string MakeRelay()
{
    local Vector Front;
    local string Made;

    Front = InFrontOfRelay(RelaySpot);
    Made = "model " $ MakeBody();
    Made = Made $ ", flare " $ MakeFlare(Front);
    Made = Made $ ", core " $ MakeCore();
    Made = Made $ ", glow " $ MakeGlow();
    SetActorHidden(Body, TRUE);
    SetActorHidden(Flare, TRUE);
    SetActorHidden(Core, TRUE);
    SetActorHidden(Glow, TRUE);
    return Made;
}

// LE1's relay model, the one the Normandy's flyby passes (BIOG_VEH_MassRelay.VEH_MassRelay_MDL). The ship's light
// reaches only the Unnamed_6 lighting channel, and nothing else lights the hub's level out in the map scene, so the model
// takes that channel.
public function string MakeBody()
{
    local SkeletalMesh Mesh;
    local DynamicLightEnvironmentComponent Light;
    local LightingChannelContainer Channels;

    Mesh = SkeletalMesh(DynamicLoadObject(BodyMeshPath, Class'SkeletalMesh'));
    if (Mesh == None)
    {
        return "missing (" $ BodyMeshPath $ " did not load)";
    }
    Body = Director.Spawn(Class'SkeletalMeshActorSpawnable', , , RelaySpot, BodyRotation, , , TRUE);
    if (Body == None)
    {
        return "missing (no spawn)";
    }
    Body.SetCollision(FALSE, FALSE, FALSE);
    Body.SetDrawScale(BodyScale * RelayScale());
    Body.SkeletalMeshComponent.SetSkeletalMesh(Mesh);
    Light = DynamicLightEnvironmentComponent(Body.LightEnvironment);
    if (Light != None)
    {
        Light.AmbientGlow = BodyGlow;
    }
    Channels = Body.SkeletalMeshComponent.LightingChannels;
    Channels.Unnamed_6 = TRUE;
    Body.SkeletalMeshComponent.SetLightingChannels(Channels);
    Body.ReattachComponent(Body.LightEnvironment);
    return string(Mesh.Name) $ ", rings " $ MakeRings();
}

// The model's rings turn, as LE2's map turns its relay's rings: one bone control per ring (Rings), each adding a turn
// about one of its bone's own axes, in a small anim tree made here. The tree has no animation, so the rest of the model
// keeps its reference pose, the look the user OK'd. The body takes a copy of the tree (SetAnimTreeTemplate), and the
// controls that turn are the copies, found by name. They go with the body (SetRelay to Released). No asset is loaded for
// this. Says what it did, for SetRelay's log line.
public function string MakeRings()
{
    local AnimTree Tree;
    local SkelControlSingleBone Control;
    local SkelControlListHead Head;
    local int I;

    RingControls.Length = 0;
    if (Rings.Length == 0)
    {
        return "still (none asked for)";
    }
    Tree = new (Body) Class'AnimTree';
    for (I = 0; I < Rings.Length; I++)
    {
        Control = new (Tree) Class'SkelControlSingleBone';
        Control.ControlName = Rings[I].Control;
        Control.bApplyRotation = TRUE;
        Control.bAddRotation = TRUE;
        Control.BoneRotationSpace = EBoneControlSpace.BCS_BoneSpace;
        Head.BoneName = Rings[I].Bone;
        Head.ControlHead = Control;
        Tree.SkelControlLists.AddItem(Head);
    }
    Body.SkeletalMeshComponent.SetAnimTreeTemplate(Tree);
    for (I = 0; I < Rings.Length; I++)
    {
        Control = SkelControlSingleBone(Body.SkeletalMeshComponent.FindSkelControl(Rings[I].Control));
        if (Control == None)
        {
            RingControls.Length = 0;
            return "still (no control " $ Rings[I].Control $ " on " $ Rings[I].Bone $ " after SetAnimTreeTemplate)";
        }
        RingControls.AddItem(Control);
    }
    SpinRings();
    return "turning";
}

// A copy of the map's star flare (Tag MapFlareTag, BIOA_NOR10_03_GM_LAY's BioSunActor_1), which draws over everything.
// Only a copy renders: a BioSunActor spawned from its class never does (tested 2026-10-31). The map's flare is the
// copy's template and its owner, which also puts the copy in the map's level. The copy gets its own tag; a copy that
// still carries the star's tag after Spawn gets it set, and the log says so. Its rows become the relay's: the star's
// sprites hold no blue, and no tint makes them blue.
public function string MakeFlare(Vector Front)
{
    local BioSunActor Item;
    local BioSunActor MapFlare;
    local Texture2D Art;
    local int I;
    local int Missing;

    foreach Director.AllActors(Class'BioSunActor', Item)
    {
        if (Item.Tag == MapFlareTag && !Item.bDeleteMe)
        {
            MapFlare = Item;
            break;
        }
    }
    if (MapFlare == None)
    {
        return "missing (no BioSunActor tagged " $ MapFlareTag $ " in the map)";
    }
    Flare = Director.Spawn(Class'BioSunActor', MapFlare, FlareTag, Front, , MapFlare, , TRUE);
    if (Flare == None)
    {
        return "missing (no spawn from " $ MapFlare.Name $ ")";
    }
    if (Flare.Tag != FlareTag)
    {
        LogInternal("Relay look: the flare copy came out with Tag " $ Flare.Tag $ ", set to " $ FlareTag,
            'GalaxyMapNormandy');
        Flare.Tag = FlareTag;
    }
    Flare.SetDrawScale(FlareScale * RelayScale());
    Art = Texture2D(DynamicLoadObject(SunSpritePath, Class'Texture2D'));
    if (Art != None)
    {
        Flare.SunSprite.SetSprite(Art);
    }
    Flare.SunSprite.SetScale(SunSpriteScale);
    Flare.SunSprite.SetHidden(FALSE);
    Flare.ReattachComponent(Flare.SunSprite);
    // Halo, ring, hot core, star rays, then two passes of the long horizontal streak: thin and bright, wide and faint.
    // Since 2026-11-12 the halo, the ring and the hot core are off (Intensity 0): the core glow (MakeCore) lights the
    // hub, and the turning rings show through. Close up (Knossos), the rays and streak fade (FullDistance) so the rings
    // are not drowned.
    for (I = 0; I < 6; I++)
    {
        if (I >= FlareRows.Length || !SetFlareRow(FlareRow(I), FlareRows[I]))
        {
            Missing++;
        }
    }
    // The star's own rows that the copy brought and the relay does not use. FlareSprite8 is a white lens ghost the map's
    // star draws (its HiddenGame is off there, Distance 1.1): the relay has no ghosts, as LE2's has only faint ones.
    Flare.FlareSprite6.SetHidden(TRUE);
    Flare.FlareSprite7.SetHidden(TRUE);
    Flare.FlareSprite8.SetHidden(TRUE);
    Flare.StreakSprite0.SetHidden(TRUE);
    Flare.StreakSprite1.SetHidden(TRUE);
    if (Missing > 0)
    {
        return "copy of " $ MapFlare.Name $ ", Tag " $ Flare.Tag $ ", " $ Missing $ " of 6 rows without a sprite";
    }
    return "copy of " $ MapFlare.Name $ ", Tag " $ Flare.Tag;
}

// The flare's rows 0 to 5.
public function BioSunFlareComponent FlareRow(int I)
{
    switch (I)
    {
        case 0:
            return Flare.FlareSprite0;
        case 1:
            return Flare.FlareSprite1;
        case 2:
            return Flare.FlareSprite2;
        case 3:
            return Flare.FlareSprite3;
        case 4:
            return Flare.FlareSprite4;
        case 5:
            return Flare.FlareSprite5;
    }
    return None;
}

// A row on the flare's own point (Distance 0), with its own tint. A row whose sprite did not load is hidden, and so is a
// row with no Intensity, whose sprite is then not loaded.
public function bool SetFlareRow(BioSunFlareComponent Row, RelayFlareRow Look)
{
    local Texture2D Art;

    if (Row == None)
    {
        return FALSE;
    }
    if (Look.Intensity <= 0.0)
    {
        Row.SetHidden(TRUE);
        return TRUE;
    }
    Art = Texture2D(DynamicLoadObject(Look.Sprite, Class'Texture2D'));
    if (Art == None)
    {
        Row.SetHidden(TRUE);
        return FALSE;
    }
    Row.SetSprite(Art);
    Row.FlareTint = Look.Tint;
    Row.Intensity = Look.Intensity;
    Row.BrightPercent = FlareBrightPercent;
    Row.Distance = 0.0;
    Row.UseParentOverrideTint = FALSE;
    Row.SetScale(Look.Scale);
    Row.SetHidden(FALSE);
    Flare.ReattachComponent(Row);
    return TRUE;
}

// The steady core in the hub: a soft cyan-blue disk about as wide as the rings, with a brighter centre, just in front of
// the rings that grow out of it (MakeGlow, CoreSpot). Its effect, CorePath, is a copy of the ship's engine
// glow (a wide faint halo and a small bright ball, its beam turned off and both turned from deep blue to a paler
// cyan-white) that build.sh makes in the package that loads with the ship. Unlike the flare, it is drawn where it is:
// the parts of the model nearer the camera hide it, so the turning rings pass in front of it. FALSE in SetTemplate
// keeps the actor when its system ends. A core that is missing is logged once (LogCore); the relay draws without it.
// Says what it did, for SetRelay's log line.
public function string MakeCore()
{
    local ParticleSystem Template;
    local string Lack;

    if (CoreScale <= 0.0)
    {
        return "off";
    }
    Lack = CoreLack(Template);
    if (Lack == "")
    {
        Core = Director.Spawn(Class'EmitterSpawnable', , , CoreSpot(RelaySpot, RelayScale()), , , , TRUE);
        if (Core == None)
        {
            Lack = "no spawn";
        }
    }
    if (Lack != "")
    {
        LogCore("Relay look: no core: " $ Lack);
        return "missing (" $ Lack $ ")";
    }
    LogCore("");
    Core.SetDrawScale(CoreScale * RelayScale());
    Core.SetTemplate(Template, FALSE);
    Core.ParticleSystemComponent.ActivateSystem();
    return string(Template.Name) $ " made";
}

// What the core lacks, "" when nothing (EffectLack).
public function string CoreLack(out ParticleSystem Template)
{
    return EffectLack(CorePath, Template);
}

// What the effect at Path lacks, "" when nothing: the effect itself, or an emitter's material (an import that found
// nothing). Emitters that are off are not looked at. Template is None unless nothing is missing.
public function string EffectLack(string Path, out ParticleSystem Template)
{
    local int I;
    local ParticleLODLevel Level;

    Template = ParticleSystem(DynamicLoadObject(Path, Class'ParticleSystem'));
    if (Template == None)
    {
        return Path $ " did not load";
    }
    for (I = 0; I < Template.Emitters.Length; I++)
    {
        if (Template.Emitters[I] == None || Template.Emitters[I].LODLevels.Length == 0)
        {
            continue;
        }
        Level = Template.Emitters[I].LODLevels[0];
        if (Level != None && Level.bEnabled && Level.RequiredModule != None && Level.RequiredModule.Material == None)
        {
            Template = None;
            return "emitter " $ I $ " of " $ Path $ " has no material";
        }
    }
    return "";
}

// The rings that grow out of the core, as LE2's galaxy map draws them in its relay's hub: blue rings, five a second,
// that grow out of the centre in one to two seconds while they fade in and out, so the core seems to pulse. Its
// effect, GlowPath, is Ilos's relay glow that build.sh trims to LE2's rings and draws with LE2's own material, which
// build.sh brings with its textures (so nothing here depends on what the game has loaded). LE2 also draws a soft glow
// there; LE1 draws that one's material white, and the user had it removed (2026-11-13). The effect warms up for five
// seconds when it starts, so it is full the moment the relay shows. It stands at GlowSpot, just behind the core, and is
// drawn where it is: the parts of the model nearer the camera cut it, so the turning rings pass in front of it. FALSE in SetTemplate keeps the actor
// when its system ends. A glow that is missing is logged once (LogGlow); the relay draws without it. Says what it did,
// for SetRelay's log line.
public function string MakeGlow()
{
    local ParticleSystem Template;
    local string Lack;

    if (GlowShare <= 0.0)
    {
        return "off";
    }
    Lack = EffectLack(GlowPath, Template);
    if (Lack == "")
    {
        Glow = Director.Spawn(Class'EmitterSpawnable', , , GlowSpot(RelaySpot, RelayScale()), BodyRotation, , ,
            TRUE);
        if (Glow == None)
        {
            Lack = "no spawn";
        }
    }
    if (Lack != "")
    {
        LogGlow("Relay look: no glow: " $ Lack);
        return "missing (" $ Lack $ ")";
    }
    LogGlow("");
    Glow.SetDrawScale(BodyScale * GlowShare * RelayScale());
    Glow.SetTemplate(Template, FALSE);
    Glow.ParticleSystemComponent.ActivateSystem();
    return string(Template.Name) $ " made";
}

// One line for each new failure of the glow, not one per map opening; "" when it was made again.
public function LogGlow(string Note)
{
    if (Note != GlowNote && Note != "")
    {
        LogInternal(Note, 'GalaxyMapNormandy');
    }
    GlowNote = Note;
}

// One line for each new failure of the core, not one per map opening; "" when it was made again.
public function LogCore(string Note)
{
    if (Note != CoreNote && Note != "")
    {
        LogInternal(Note, 'GalaxyMapNormandy');
    }
    CoreNote = Note;
}

// Where the glow goes: the hub's centre moved CoreFront world units toward the camera, times Size. The hub's centre is
// the relay's point: the model's origin, where both ring bones sit, so the rings turn round it.
public function Vector GlowSpot(Vector Spot, float Size)
{
    return TowardCamera(Spot, CoreFront * Size);
}

// Where the core goes: CoreAhead world units (times Size) nearer the camera than the growing rings, on the same point of
// the screen. Both are see-through, and the game draws such things one after the other, the farthest first. At the
// same spot they kept swapping places in that order (the rings' bounds move a little with their sprites, up to about a
// sixth of a unit at the 100% size), and while LE2's soft glow was drawn too the hub flickered from white to blue
// (2026-11-13). CoreAhead in front, the core is always drawn last, and the hub looks the same from frame to frame.
public function Vector CoreSpot(Vector Spot, float Size)
{
    return TowardCamera(Spot, (CoreFront + CoreAhead) * Size);
}

// Spot moved Distance world units toward the camera: the same point on screen, nearer the camera. Spot itself when
// there is no local player to look from.
public function Vector TowardCamera(Vector Spot, float Distance)
{
    local PlayerController PC;
    local Vector ViewLocation;
    local Rotator ViewRotation;

    PC = Director.GetALocalPlayerController();
    if (PC == None)
    {
        return Spot;
    }
    PC.GetPlayerViewPoint(ViewLocation, ViewRotation);
    return Spot + Normal(ViewLocation - Spot) * Distance;
}

// The relay's point moved toward the camera by FrontShare: the same point on screen, in front of the model.
public function Vector InFrontOfRelay(Vector Spot)
{
    local PlayerController PC;
    local Vector ViewLocation;
    local Rotator ViewRotation;

    PC = Director.GetALocalPlayerController();
    if (PC == None)
    {
        return Spot;
    }
    PC.GetPlayerViewPoint(ViewLocation, ViewRotation);
    return Spot + (ViewLocation - Spot) * FrontShare;
}

// Moved and scaled only when it changed: each relay system has its own point, and the scales can be tuned live.
public function ShowAt(Actor Item, Vector Where, float Scale)
{
    if (Item == None || Item.bDeleteMe)
    {
        return;
    }
    if (Item.Location != Where)
    {
        Item.SetLocation(Where);
    }
    if (Item.DrawScale != Scale)
    {
        Item.SetDrawScale(Scale);
    }
}

public function SetActorHidden(Actor Item, bool bNewHidden)
{
    if (Item != None && !Item.bDeleteMe && Item.bHidden != bNewHidden)
    {
        Item.SetHidden(bNewHidden);
    }
}

public function DestroyActor(Actor Item)
{
    if (Item != None && !Item.bDeleteMe)
    {
        Item.Destroy();
    }
}

// The relay's word, from the mod's strings (src/tlk), read once per release: the game's language picks it, and the
// movie's font draws it. An empty string gets the English default, and the log says so.
public function ReadRelayText()
{
    if (RelayText != "")
    {
        return;
    }
    RelayText = string($74220034);
    if (RelayText == "")
    {
        LogInternal("Relay look: string 74220034 gave '': English stands in (" $ RelayLabel $ ")", 'GalaxyMapNormandy');
        RelayText = RelayLabel;
    }
}

// The relay system's name, the game's own string, read again only when the system changes. A system with no name in the
// talk files is logged once; its banner then names the relay alone (ShowInCluster).
public function ReadHostName(int NameRef)
{
    if (bHostRead && NameRef == HostRef)
    {
        return;
    }
    bHostRead = TRUE;
    HostRef = NameRef;
    HostName = "";
    if (NameRef > 0)
    {
        HostName = string(stringref(NameRef));
    }
    if (HostName == "")
    {
        LogInternal("Relay look: the relay system's name, string " $ NameRef $ ", gave '': its banner names the relay alone",
            'GalaxyMapNormandy');
    }
}

// Each tick a banner should be up: its clip in the map's movie, holding Text on Frame. Draw shows it once placed.
public function WantClip(int I, int Frame, string Text)
{
    local BioSFPanel Panel;

    BindPanel();
    Panel = LivePanel();
    if (Panel == None)
    {
        return;
    }
    if (Clips[I].State != EClipState.CS_None && !Panel.IsAvailable(ClipPath(I)))
    {
        LogInternal("Relay look: " $ ClipPath(I) $ " left the map's movie", 'GalaxyMapNormandy');
        SetClip(I, EClipState.CS_None);
    }
    if (Clips[I].State == EClipState.CS_None)
    {
        SetClip(I, EClipState.CS_Hidden);
    }
    if (Clips[I].State != EClipState.CS_None && (Frame != Clips[I].Frame || Text != Clips[I].Text))
    {
        ApplyClip(Panel, I, Frame, Text);
    }
}

// Each opening of the map loads a new movie in a new panel. When the map's panel is not the one the clips are in, they
// went with the old movie: they drop to None with no call, and the new panel gets fresh attach tries.
public function BindPanel()
{
    local BioSFPanel Panel;
    local int I;

    Panel = None;
    if (Director != None && MapHandler != None && IsLivePanel(MapHandler.oPanel))
    {
        Panel = MapHandler.oPanel;
    }
    if (Panel == ClipPanel)
    {
        return;
    }
    // ClipPanel is not the map's panel now: our words leave its banners and its clips drop to None (both only while that
    // movie still runs).
    RestoreNatives();
    for (I = 0; I < Clips.Length; I++)
    {
        SetClip(I, EClipState.CS_None);
    }
    // A new map panel gets fresh attach tries; the same panel after a pause keeps what it used.
    if (Panel != None && Panel != AttachPanel)
    {
        for (I = 0; I < Clips.Length; I++)
        {
            Clips[I].Attaches = 0;
            Clips[I].NextAttachTime = 0.0;
        }
        AttachPanel = Panel;
    }
    ClipPanel = Panel;
}

// The panel the clips are in, while it is still the map's; else None.
public function BioSFPanel LivePanel()
{
    if (ClipPanel == None || Director == None || MapHandler == None || MapHandler.oPanel != ClipPanel
        || !IsLivePanel(ClipPanel))
    {
        return None;
    }
    return ClipPanel;
}

// A panel the game still runs: the Scaleform manager lists it and it is not on its way out. A closed map's panel object
// can outlive its movie, and SetVariable* has no null check of its own (0x1aead0): a call on it would crash the game.
public function bool IsLivePanel(BioSFPanel Panel)
{
    local BioPlayerController PC;
    local BioSFManager Manager;

    if (Panel == None || Panel.bToBeRemoved || Director == None)
    {
        return FALSE;
    }
    PC = BioPlayerController(Director.GetALocalPlayerController());
    if (PC == None)
    {
        return FALSE;
    }
    Manager = PC.GetScaleFormManager();
    return Manager != None && Manager.m_lstPanels.Find(Panel) != -1;
}

// The one place a clip's state changes, with the movie calls each change needs. Every call goes to the panel the clip is
// in, and only while it is still the map's (LivePanel); without one, the clip drops to None with no call.
//   None: no clip. From a live panel the clip leaves the movie.
//   Hidden: from None, attached (AttachClip), after at most ClipAttachTries failures in a row per panel; else _visible off.
//   Shown: _visible on, from Hidden only. Draw places the clip first.
public function SetClip(int I, EClipState NewState)
{
    local BioSFPanel Panel;
    local EClipState OldState;

    OldState = Clips[I].State;
    if (NewState == OldState)
    {
        return;
    }
    Panel = LivePanel();
    // The director let go of the map's handler (Cleanup on a pause) or it names another panel, while the clip's own movie
    // still runs: a hide or a removal still goes to that movie, so no clip is left drawn there. Never a show.
    if (Panel == None && OldState != EClipState.CS_None && NewState != EClipState.CS_Shown && IsLivePanel(ClipPanel))
    {
        Panel = ClipPanel;
    }
    // No clip and no panel to make one in: nothing changes.
    if (OldState == EClipState.CS_None && Panel == None)
    {
        return;
    }
    if (NewState == EClipState.CS_None || Panel == None)
    {
        if (Panel != None && Panel.IsAvailable(ClipPath(I)))
        {
            Panel.InvokeMethod(ClipPath(I) $ ".removeMovieClip");
        }
        Clips[I].State = EClipState.CS_None;
        Clips[I].Frame = 0;
        Clips[I].Text = "";
        Clips[I].Banner = 0;
        if (Panel != None)
        {
            LogInternal("Relay look: " $ ClipPath(I) $ " " $ ClipStateName(OldState) $ " -> none, removed from the movie",
                'GalaxyMapNormandy');
        }
        else
        {
            LogInternal("Relay look: " $ ClipPath(I) $ " " $ ClipStateName(OldState) $ " -> none, gone with its panel",
                'GalaxyMapNormandy');
        }
        return;
    }
    if (OldState == EClipState.CS_None)
    {
        if (NewState == EClipState.CS_Hidden && AttachClip(Panel, I))
        {
            Clips[I].State = EClipState.CS_Hidden;
            LogInternal("Relay look: " $ ClipPath(I) $ " none -> hidden, attached at depth " $ Clips[I].Depth,
                'GalaxyMapNormandy');
        }
        return;
    }
    if (NewState == EClipState.CS_Shown && Clips[I].Frame == 0)
    {
        return;
    }
    Panel.SetClipVisibility(ClipPath(I), NewState == EClipState.CS_Shown);
    Clips[I].State = NewState;
    LogInternal("Relay look: " $ ClipPath(I) $ " " $ ClipStateName(OldState) $ " -> " $ ClipStateName(NewState),
        'GalaxyMapNormandy');
}

public function HideClip(int I)
{
    if (Clips[I].State == EClipState.CS_Shown)
    {
        SetClip(I, EClipState.CS_Hidden);
    }
}

// _root.attachMovie("PlanetName", Name, Depth): the movie's own banner symbol, as the Enter button attaches LE1's Back
// button (it worked on the first try in 0.26). Native code reaches only the banners it made, PlanetName and a number, so
// nothing moves or hides these. A clip already at that path is ours from before (the names are the mod's own), so it
// goes first; a call that made no clip of that name leaves nothing behind either. The clip starts hidden, at ClipScale,
// upside down when bFlip.
public function bool AttachClip(BioSFPanel Panel, int I)
{
    local array<ASParams> Args;
    local string Path;

    if (!Panel.bInitialized || Clips[I].Attaches >= ClipAttachTries
        || Director.WorldInfo.RealTimeSeconds < Clips[I].NextAttachTime)
    {
        return FALSE;
    }
    Clips[I].Attaches = Clips[I].Attaches + 1;
    Clips[I].NextAttachTime = Director.WorldInfo.RealTimeSeconds + ClipAttachDelay;
    Path = ClipPath(I);
    if (Panel.IsAvailable(Path))
    {
        Panel.InvokeMethod(Path $ ".removeMovieClip");
    }
    Args.Length = 3;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = "PlanetName";
    Args[1].Type = ASParamTypes.ASParam_String;
    Args[1].sVar = Clips[I].Name;
    Args[2].Type = ASParamTypes.ASParam_Integer;
    Args[2].nVar = Clips[I].Depth;
    Panel.InvokeMethodArgs("_root.attachMovie", Args);
    if (!Panel.IsAvailable(Path) || Panel.GetVariableString(Path $ "._name") != Clips[I].Name)
    {
        if (Panel.IsAvailable(Path))
        {
            Panel.InvokeMethod(Path $ ".removeMovieClip");
        }
        if (Clips[I].Attaches >= ClipAttachTries)
        {
            LogInternal("Relay look: _root.attachMovie(PlanetName, " $ Clips[I].Name $ ", " $ Clips[I].Depth
                $ ") made no clip in " $ Clips[I].Attaches $ " tries, no such banner in this map", 'GalaxyMapNormandy');
        }
        return FALSE;
    }
    Clips[I].Attaches = 0;
    Clips[I].NextAttachTime = 0.0;
    Panel.SetClipVisibility(Path, FALSE);
    Panel.SetVariableFloat(Path $ "._xscale", ClipScale);
    if (Clips[I].bFlip)
    {
        Panel.SetVariableFloat(Path $ "._yscale", -ClipScale);
    }
    else
    {
        Panel.SetVariableFloat(Path $ "._yscale", ClipScale);
    }
    Clips[I].Frame = 0;
    Clips[I].Text = "";
    Clips[I].Banner = 0;
    return TRUE;
}

// The banner in the movie's own order (setSelectorState). Each frame of PlanetName has text fields and backgrounds of
// its own, and going to a frame makes them again with the movie's defaults, so all of it is set after every change:
// - frames 4 and 5 (blue, orange): the text in PlanetTextSub, under a bar; PlanetNameBackGround widens to fit it.
// - frame 3: the main box and its leader (PlanetNameBackGround) hidden, which leaves the blue box under it,
//   PlanetNameBackGround2, with the text in PlanetTextSub: the box LE1 shows under Pax for Noveria.
// PlanetText (the main name) and ActiveQuest (the quest mark, frame 1 only) are never used. The text goes in as plain
// text, as the Enter button's does. A flipped clip turns its field upright again: _yscale -100 turns the field about its
// top, so it moves down by its height to stay in the box.
public function ApplyClip(BioSFPanel Panel, int I, int Frame, string Text)
{
    local string Path;
    local string Field;
    local int Banner;

    Path = ClipPath(I);
    Field = Path $ ".PlanetTextSub";
    Panel.GotoFrameAndStop(Path, Frame);
    if (Panel.IsAvailable(Path $ ".ActiveQuest"))
    {
        Panel.SetClipVisibility(Path $ ".ActiveQuest", FALSE);
    }
    Panel.SetVariableString(Path $ ".PlanetText.text", "");
    Panel.SetClipVisibility(Path $ ".PlanetText", FALSE);
    Panel.SetClipVisibility(Field, TRUE);
    Panel.SetVariableString(Field $ ".text", Text);
    Panel.SetVariableString(Field $ ".autoSize", "left");
    Banner = Max(1, int((Panel.GetVariableFloat(Field $ "._width") - 156.0) / 64.0 + 1.0));
    if (Frame == 3)
    {
        Panel.SetClipVisibility(Path $ ".PlanetNameBackGround", FALSE);
        Panel.GotoFrameAndStop(Path $ ".PlanetNameBackGround2", Banner);
    }
    else
    {
        Panel.GotoFrameAndStop(Path $ ".PlanetNameBackGround", Banner);
    }
    if (Clips[I].bFlip)
    {
        Panel.SetVariableFloat(Field $ "._yscale", -100.0);
        Panel.SetVariableFloat(Field $ "._y", Panel.GetVariableFloat(Field $ "._height") - TagFieldY);
    }
    Clips[I].Frame = Frame;
    Clips[I].Text = Text;
    Clips[I].Banner = Banner;
}

// System view: the relay's banner, its leader's tip always on the relay, as the map places its own planet banners
// (native 0xc40b10): at the point, never moved, flipped or hidden for an edge, so the screen's edge cuts it and it goes
// off the screen with the relay. Held at the edge, it pointed at empty space (user, 2026-11-12). A point behind the
// camera, which Canvas.Project mirrors, hides it. A point far off the screen stops one stage beyond the part the screen
// shows, still off it for a banner smaller than the stage, so that int() never overflows.
// A zoom or pause can start between the director's tick and this draw (the director's own click on a planet), and the
// map hides its own banners at once: in such a frame ours is hidden too, as in PlaceClusterBanners. The next settled
// frame of system view shows it again; the view stays (the director's next tick decides it).
public function PlaceTag(Canvas C, BioSFPanel Panel)
{
    local BioCameraBehaviorGalaxy Cam;
    local float X;
    local float Y;
    local float MinX;
    local float MaxX;
    local float MinY;
    local float MaxY;

    Cam = MapCam;
    if (Cam == None || Cam.m_fZoomTime != 0.0 || Cam.m_bPaused || Cam.m_nCurrentState != 3)
    {
        HideClip(TagClip);
        return;
    }
    if (Clips[TagClip].State == EClipState.CS_None || Clips[TagClip].Frame == 0)
    {
        return;
    }
    if (!StageBounds(C, MinX, MaxX, MinY, MaxY))
    {
        return;
    }
    if (!ToStage(C, SystemSpot, X, Y))
    {
        HideClip(TagClip);
        return;
    }
    X = FClamp(X, MinX - StageWidth, MaxX + StageWidth);
    Y = FClamp(Y, MinY - StageHeight, MaxY + StageHeight);
    Panel.SetClipLocation(ClipPath(TagClip), float(int(X)), float(int(Y)));
    SetClip(TagClip, EClipState.CS_Shown);
}

// System view with the edge up: each arrow's banner with its tip on the arrow's point, as PlaceTag places the relay's,
// and the "Mass Relay" box under the relay system's one. Hidden in a frame where a zoom or pause started, as PlaceTag.
// Each arrow's stack is noted for the lines, every frame, shown or not (so the list of stacks holds still while a banner
// leaves the screen): it ends at the banner, or at the "Mass Relay" box under it.
public function PlaceEdgeBanners(Canvas C, BioSFPanel Panel)
{
    local BioCameraBehaviorGalaxy Cam;
    local float X;
    local float Y;
    local float MinX;
    local float MaxX;
    local float MinY;
    local float MaxY;
    local int I;
    local bool bRelayShown;

    Cam = MapCam;
    if (Cam == None || Cam.m_fZoomTime != 0.0 || Cam.m_bPaused || Cam.m_nCurrentState != 3
        || !StageBounds(C, MinX, MaxX, MinY, MaxY))
    {
        for (I = 0; I < EdgeClipCount; I++)
        {
            HideClip(EdgeClip + I);
            NoteNoStack(EdgeWorldOf(I));
        }
        HideClip(EdgeSubClip);
        return;
    }
    for (I = 0; I < EdgeClipCount; I++)
    {
        if (I >= EdgeSpots.Length || Clips[EdgeClip + I].State == EClipState.CS_None || Clips[EdgeClip + I].Frame == 0)
        {
            NoteNoStack(EdgeWorldOf(I));
            continue;
        }
        if (!ToStage(C, EdgeSpots[I], X, Y))
        {
            HideClip(EdgeClip + I);
            NoteNoStack(EdgeWorldOf(I));
            continue;
        }
        X = float(int(FClamp(X, MinX - StageWidth, MaxX + StageWidth)));
        Y = float(int(FClamp(Y, MinY - StageHeight, MaxY + StageHeight)));
        Panel.SetClipLocation(ClipPath(EdgeClip + I), X, Y);
        SetClip(EdgeClip + I, EClipState.CS_Shown);
        if (I == EdgeRelay)
        {
            bRelayShown = PlaceBox(Panel, EdgeSubClip, "", X, Y, EdgeFrame, ClipScale, ClipScale);
        }
        if (I == EdgeRelay && bRelayShown)
        {
            NoteStackEnd(EdgeWorldOf(I), X, Y, SubFrame, ClipScale, ClipScale, EdgeTexts[I], RelayText, "");
        }
        else
        {
            NoteStackEnd(EdgeWorldOf(I), X, Y, EdgeFrame, ClipScale, ClipScale, EdgeTexts[I], "", "");
        }
    }
    if (!bRelayShown)
    {
        HideClip(EdgeSubClip);
    }
}

// Cluster view, LE2's order under the relay system: its name, "Mass Relay", then its notable planet when it has one.
// The map draws one banner clip per slot of m_pScaleformObjects that holds the system (MainNativeBanner): the
// selected system's name, on frame 3 with the planet in a box under it (Pax: Noveria), else on frame 1 or 5; an
// unselected system's planet alone, on frame 4, in one clip per slot (two at the same point for Pax), and nothing
// for a system with no planet. So:
// - selected, with a planet: the map's box reads "Mass Relay" (SyncSwaps), our planet box goes under it;
// - not selected, with a planet: the map's banners read the system's name, our "Mass Relay" box goes under them and
//   our planet box under that;
// - selected, no planet: our "Mass Relay" box goes under the map's banner, moved by its frame (SubOffsets);
// - the map draws nothing: our blue banner names the system, its tip on the system as the map's are, our box under it.
// This runs every frame, after the map's own writes of the frame, so a selection change shows no frame of the map's
// order; what we wrote and a frame no longer asks for goes back at once.
// A zoom or pause can start between the director's tick and this draw (a press into the selected system hides the map's
// banners at once): in such a frame, and whenever the selected relay system has no banner of the map's (the map always
// draws the selected one), nothing of ours shows (HideClusterBanners), or our own banner would stand alone for a frame.
// The stack is noted for the lines (HostWorld) where it ends: the last of our boxes drawn, else the map's banner; or as
// suppressed in a frame that shows nothing of ours.
public function PlaceClusterBanners(Canvas C, BioSFPanel Panel)
{
    local array<int> Natives;
    local array<NativeSwap> Want;
    local BioCameraBehaviorGalaxy Cam;
    local string Path;
    local string Planet;
    local int Main;
    local int Frame;
    local int I;
    local float X;
    local float Y;
    local float XScale;
    local float YScale;

    Cam = MapCam;
    if (HostActor == None || HostActor.bDeleteMe || Cam == None || Cam.m_fZoomTime != 0.0 || Cam.m_bPaused
        || Cam.m_nCurrentState != 2)
    {
        HideClusterBanners(Panel);
        return;
    }
    Main = MainNativeBanner(Panel, HostActor, Natives);
    if (Main < 0 && Cam.m_pSelectedObject == HostActor)
    {
        HideClusterBanners(Panel);
        return;
    }
    if (Main < 0)
    {
        SyncSwaps(Panel, Want);
        HideClip(PlanetClip);
        PlaceHostBanner(C, Panel);
        return;
    }
    Path = NativePath(Main);
    Frame = Panel.GetVariableInt(Path $ "._currentframe");
    // The planet's name, as the map wrote it: frame 3's box, or frame 4's only line when it is not the system's name.
    if (Frame == 3 || (Frame == 4 && HostName != ""))
    {
        Planet = MapText(Panel, Main);
        if (Planet == HostName)
        {
            Planet = "";
        }
    }
    if (Planet != "" && Frame == 3)
    {
        AddSwap(Want, Path, Frame, RelayText);
    }
    else if (Planet != "")
    {
        for (I = 0; I < Natives.Length; I++)
        {
            if (Panel.GetVariableInt(NativePath(Natives[I]) $ "._currentframe") == 4 && MapText(Panel, Natives[I]) == Planet)
            {
                AddSwap(Want, NativePath(Natives[I]), 4, HostName);
            }
        }
    }
    SyncSwaps(Panel, Want);
    HideClip(HostClip);
    X = Panel.GetVariableFloat(Path $ "._x");
    Y = Panel.GetVariableFloat(Path $ "._y");
    XScale = Panel.GetVariableFloat(Path $ "._xscale");
    YScale = Panel.GetVariableFloat(Path $ "._yscale");
    // Each PlaceBox that draws moves X, Y to its box; one that does not leaves them on what is above it.
    if (Planet != "" && Frame == 3)
    {
        HideClip(SubClip);
        if (PlaceBox(Panel, PlanetClip, Planet, X, Y, Frame, XScale, YScale))
        {
            NoteStackEnd(HostWorld, X, Y, SubFrame, ClipScale, ClipScale, HostName, RelayText, Planet);
        }
        else
        {
            NoteStackEnd(HostWorld, X, Y, Frame, XScale, YScale, HostName, RelayText, Planet);
        }
        return;
    }
    if (!PlaceBox(Panel, SubClip, "", X, Y, Frame, XScale, YScale))
    {
        HideClip(PlanetClip);
        NoteStackEnd(HostWorld, X, Y, Frame, XScale, YScale, HostName, Planet, "");
        return;
    }
    if (Planet == "")
    {
        HideClip(PlanetClip);
        NoteStackEnd(HostWorld, X, Y, SubFrame, ClipScale, ClipScale, HostName, RelayText, "");
        return;
    }
    PlaceBox(Panel, PlanetClip, Planet, X, Y, SubFrame, ClipScale, ClipScale);
    NoteStackEnd(HostWorld, X, Y, SubFrame, ClipScale, ClipScale, HostName, RelayText, Planet);
}

// A cluster-view frame that shows nothing of ours: the map's words back in its banners, our boxes hidden. The view stays
// (the director's next tick decides it).
public function HideClusterBanners(BioSFPanel Panel)
{
    local array<NativeSwap> Nothing;

    SyncSwaps(Panel, Nothing);
    HideClip(SubClip);
    HideClip(HostClip);
    HideClip(PlanetClip);
    NoteNoStack(HostWorld);
}

// The map draws no banner for the relay system (not selected, no notable planet): our blue banner with its name, its
// tip on the system's point, and the "Mass Relay" box under it as under a frame-4 banner of the map's. The stack is
// noted for the lines where it ends (that box, or the banner alone), or as suppressed when the banner cannot be drawn.
public function PlaceHostBanner(Canvas C, BioSFPanel Panel)
{
    local float X;
    local float Y;

    if (Clips[HostClip].State == EClipState.CS_None || Clips[HostClip].Frame == 0 || !ToStage(C, HostActor.Location, X, Y))
    {
        HideClip(SubClip);
        HideClip(HostClip);
        NoteNoStack(HostWorld);
        return;
    }
    X = float(int(X));
    Y = float(int(Y));
    Panel.SetClipLocation(ClipPath(HostClip), X, Y);
    SetClip(HostClip, EClipState.CS_Shown);
    if (HostName == "")
    {
        HideClip(SubClip);
        NoteStackEnd(HostWorld, X, Y, HostFrame, ClipScale, ClipScale, RelayText, "", "");
        return;
    }
    if (PlaceBox(Panel, SubClip, "", X, Y, HostFrame, ClipScale, ClipScale))
    {
        NoteStackEnd(HostWorld, X, Y, SubFrame, ClipScale, ClipScale, HostName, RelayText, "");
    }
    else
    {
        NoteStackEnd(HostWorld, X, Y, HostFrame, ClipScale, ClipScale, HostName, "", "");
    }
}

// For the lines: the stack of World ends in this frame at the box or banner whose origin is X, Y (stage units), on Frame
// of PlanetName at XScale, YScale percent, and shows the words A, B and C (an empty one shows nothing). Nothing is noted
// without lines or without a place (World 0).
public function NoteStackEnd(int World, float X, float Y, int Frame, float XScale, float YScale, string A, string B,
    string C)
{
    if (Lines == None || World <= 0)
    {
        return;
    }
    Lines.NoteStack(World, X, Y, Frame, XScale, YScale, Lines.AddShown(Lines.AddShown(A, B), C), FALSE);
}

// For the lines: the stack of World shows nothing in this frame, so nothing may hang under it.
public function NoteNoStack(int World)
{
    if (Lines == None || World <= 0)
    {
        return;
    }
    Lines.NoteStack(World, 0.0, 0.0, 0, 0.0, 0.0, "", TRUE);
}

// The Active_World of edge banner I's system, 0 for none.
public function int EdgeWorldOf(int I)
{
    if (I < 0 || I >= EdgeWorlds.Length)
    {
        return 0;
    }
    return EdgeWorlds[I];
}

// Box I (the "Mass Relay" box or the planet's) under a banner at X, Y (stage units), moved by that banner's frame and
// scale (SubOffsets); X and Y come back as the box's own origin, for a box under it. Text, when not empty, goes into the
// box first. FALSE, with the box hidden, when it cannot be drawn.
public function bool PlaceBox(BioSFPanel Panel, int I, string Text, out float X, out float Y, int Frame, float XScale,
    float YScale)
{
    if (Text != "")
    {
        WantClip(I, SubFrame, Text);
    }
    if (Clips[I].State == EClipState.CS_None || Clips[I].Frame == 0 || Frame < 1 || Frame > SubOffsets.Length)
    {
        HideClip(I);
        return FALSE;
    }
    X = float(int(X + SubOffsets[Frame - 1].X * XScale / 100.0));
    Y = float(int(Y + SubOffsets[Frame - 1].Y * YScale / 100.0));
    Panel.SetClipLocation(ClipPath(I), X, Y);
    SetClip(I, EClipState.CS_Shown);
    return TRUE;
}

// The map's banner clips that show Host now, by slot (Natives), and the one it draws on the stage, the selected one
// first; -1 when it draws none. The map gives its clips PlanetName0 to n-1 to the objects of m_pScaleformObjects in
// order (slot 0 is the selected object); a clip it does not draw is hidden, or stands far off the stage (OffStage).
public function int MainNativeBanner(BioSFPanel Panel, Actor Host, out array<int> Natives)
{
    local BioCameraBehaviorGalaxy Cam;
    local string Path;
    local int Main;
    local int K;

    Natives.Length = 0;
    Main = -1;
    Cam = MapCam;
    if (Cam == None)
    {
        return -1;
    }
    for (K = 0; K < Cam.m_pScaleformObjects.Length; K++)
    {
        Path = NativePath(K);
        if (Cam.m_pScaleformObjects[K] != Host || !Panel.IsAvailable(Path) || !Panel.GetVariableBool(Path $ "._visible"))
        {
            continue;
        }
        Natives.AddItem(K);
        if (Abs(Panel.GetVariableFloat(Path $ "._x")) >= OffStage)
        {
            continue;
        }
        if (Main < 0 || (Panel.GetVariableInt(NativePath(Main) $ "._currentframe") == 4
            && Panel.GetVariableInt(Path $ "._currentframe") != 4))
        {
            Main = K;
        }
    }
    return Main;
}

public function string NativePath(int K)
{
    return "_root.PlanetName" $ K;
}

// The words the map itself put in clip K's box, also while ours stand there in their place.
public function string MapText(BioSFPanel Panel, int K)
{
    local int I;

    I = FindSwap(NativePath(K));
    if (I >= 0 && StillOurs(Panel, Swaps[I]))
    {
        return Swaps[I].NativeText;
    }
    return Panel.GetVariableString(NativePath(K) $ ".PlanetTextSub.text");
}

public function AddSwap(out array<NativeSwap> Want, string Path, int Frame, string Text)
{
    local NativeSwap Item;

    Item.Path = Path;
    Item.Frame = Frame;
    Item.OurText = Text;
    Want.AddItem(Item);
}

public function int FindSwap(string Path)
{
    local int I;

    for (I = 0; I < Swaps.Length; I++)
    {
        if (Swaps[I].Path == Path)
        {
            return I;
        }
    }
    return -1;
}

// The one place our words go into the map's banners, and with RestoreNatives the only place they come out. Want is what
// this frame asks for (clip, frame, word). A word it no longer asks for goes back (RestoreSwap); one the map has since
// written over itself (setSelectorState, on a change of selection) is only forgotten, and written again if still
// wanted, over the map's new words. Every write goes to Panel, the map's live panel (Draw).
public function SyncSwaps(BioSFPanel Panel, array<NativeSwap> Want)
{
    local int I;
    local int J;
    local bool bWanted;

    if (Panel != SwapPanel)
    {
        RestoreNatives();
        SwapPanel = Panel;
    }
    for (I = Swaps.Length - 1; I >= 0; I--)
    {
        bWanted = FALSE;
        for (J = 0; J < Want.Length; J++)
        {
            if (Want[J].Path == Swaps[I].Path && Want[J].Frame == Swaps[I].Frame && Want[J].OurText == Swaps[I].OurText)
            {
                bWanted = TRUE;
            }
        }
        if (!bWanted)
        {
            RestoreSwap(Panel, Swaps[I]);
            Swaps.Remove(I, 1);
        }
        else if (!StillOurs(Panel, Swaps[I]))
        {
            Swaps.Remove(I, 1);
        }
    }
    for (J = 0; J < Want.Length; J++)
    {
        if (FindSwap(Want[J].Path) < 0)
        {
            WriteSwap(Panel, Want[J]);
        }
    }
}

// Our word into the box of the map's clip, which is still on the frame the swap was asked for; the box's background
// takes the frame its new width needs, as the movie's setSelectorState picks it. What the map had there is kept.
public function WriteSwap(BioSFPanel Panel, NativeSwap Item)
{
    if (!Panel.IsAvailable(Item.Path) || Panel.GetVariableInt(Item.Path $ "._currentframe") != Item.Frame)
    {
        return;
    }
    Item.NativeText = Panel.GetVariableString(Item.Path $ ".PlanetTextSub.text");
    Item.NativeBanner = Panel.GetVariableInt(Item.Path $ SwapBox(Item.Frame) $ "._currentframe");
    SetSwapText(Panel, Item.Path, Item.Frame, Item.OurText, -1);
    Swaps.AddItem(Item);
    LogInternal("Relay look: " $ Item.Path $ " reads " $ Item.OurText $ " (the map's " $ Item.NativeText $ " under ours)",
        'GalaxyMapNormandy');
}

// The map's own words back into a clip that still shows ours; a clip the map has written over since is left as it is.
public function RestoreSwap(BioSFPanel Panel, NativeSwap Item)
{
    if (Panel == None || !StillOurs(Panel, Item))
    {
        return;
    }
    SetSwapText(Panel, Item.Path, Item.Frame, Item.NativeText, Item.NativeBanner);
    LogInternal("Relay look: " $ Item.Path $ " reads " $ Item.NativeText $ " again", 'GalaxyMapNormandy');
}

// Every one of our words leaves the map's banners, while their movie still runs (SwapPanel live; a closed movie gets no
// call), and is forgotten: view change, release, a new panel, no relay system.
public function RestoreNatives()
{
    local BioSFPanel Panel;
    local int I;

    if (IsLivePanel(SwapPanel))
    {
        Panel = SwapPanel;
    }
    for (I = 0; I < Swaps.Length; I++)
    {
        RestoreSwap(Panel, Swaps[I]);
    }
    Swaps.Length = 0;
    SwapPanel = None;
}

// The clip is still on the frame we wrote on, and its box still holds our word.
public function bool StillOurs(BioSFPanel Panel, NativeSwap Item)
{
    return Panel != None && Panel.IsAvailable(Item.Path) && Panel.GetVariableInt(Item.Path $ "._currentframe") == Item.Frame
        && Panel.GetVariableString(Item.Path $ ".PlanetTextSub.text") == Item.OurText;
}

// Text into the box of a clip of the map's, and its background on Banner, or (-1) on the frame its width needs.
public function SetSwapText(BioSFPanel Panel, string Path, int Frame, string Text, int Banner)
{
    local string Field;

    Field = Path $ ".PlanetTextSub";
    Panel.SetVariableString(Field $ ".text", Text);
    Panel.SetVariableString(Field $ ".autoSize", "left");
    if (Banner < 1)
    {
        Banner = Max(1, int((Panel.GetVariableFloat(Field $ "._width") - 156.0) / 64.0 + 1.0));
    }
    Panel.GotoFrameAndStop(Path $ SwapBox(Frame), Banner);
}

// The background of the box the text sits in: frame 3 hangs its own box under the name, frame 4 has one box.
public function string SwapBox(int Frame)
{
    if (Frame == 3)
    {
        return ".PlanetNameBackGround2";
    }
    return ".PlanetNameBackGround";
}

// The movie shows its stage whole, as large as the screen allows and centred (showAll), so a screen pixel goes to stage
// units through one scale and an offset. FALSE for a point behind the camera, which Canvas.Project mirrors.
public function bool ToStage(Canvas C, Vector World, out float X, out float Y)
{
    local PlayerController PC;
    local Vector Screen;
    local Vector ViewLocation;
    local Rotator ViewRotation;
    local float Scale;

    Scale = FMin(float(C.SizeX) / StageWidth, float(C.SizeY) / StageHeight);
    if (Scale <= 0.0)
    {
        return FALSE;
    }
    Screen = C.Project(World);
    X = (Screen.X - (float(C.SizeX) - StageWidth * Scale) / 2.0) / Scale;
    Y = (Screen.Y - (float(C.SizeY) - StageHeight * Scale) / 2.0) / Scale;
    PC = Director.GetALocalPlayerController();
    if (PC == None)
    {
        return TRUE;
    }
    PC.GetPlayerViewPoint(ViewLocation, ViewRotation);
    return ((World - ViewLocation) Dot Vector(ViewRotation)) > 0.0;
}

// The part of the stage the screen shows, in stage units: wider than the stage on a wider screen, taller on a taller one.
public function bool StageBounds(Canvas C, out float MinX, out float MaxX, out float MinY, out float MaxY)
{
    local float Scale;

    Scale = FMin(float(C.SizeX) / StageWidth, float(C.SizeY) / StageHeight);
    if (Scale <= 0.0)
    {
        return FALSE;
    }
    MinX = (StageWidth - float(C.SizeX) / Scale) / 2.0;
    MaxX = StageWidth - MinX;
    MinY = (StageHeight - float(C.SizeY) / Scale) / 2.0;
    MaxY = StageHeight - MinY;
    return TRUE;
}

public function string ClipPath(int I)
{
    return "_root." $ Clips[I].Name;
}

public function string ViewName(ERelayView V)
{
    switch (V)
    {
        case ERelayView.RV_System:
            return "system";
        case ERelayView.RV_Cluster:
            return "cluster";
    }
    return "hidden";
}

public function string RelayStateName(ERelayState S)
{
    switch (S)
    {
        case ERelayState.RS_Hidden:
            return "hidden";
        case ERelayState.RS_Shown:
            return "shown";
    }
    return "released";
}

public function string ClipStateName(EClipState S)
{
    switch (S)
    {
        case EClipState.CS_Hidden:
            return "hidden";
        case EClipState.CS_Shown:
            return "shown";
    }
    return "none";
}

defaultproperties
{
    Clips = ({Name = "gmnRelayTag", Depth = 1040000, bFlip = TRUE}, {Name = "gmnRelaySub", Depth = 1040001, bFlip = FALSE}, {Name = "gmnRelayHost", Depth = 1040002, bFlip = FALSE}, {Name = "gmnRelayPlanet", Depth = 1040003, bFlip = FALSE}, {Name = "gmnEdge0", Depth = 1040004, bFlip = FALSE}, {Name = "gmnEdge1", Depth = 1040005, bFlip = FALSE}, {Name = "gmnEdge2", Depth = 1040006, bFlip = FALSE}, {Name = "gmnEdge3", Depth = 1040007, bFlip = FALSE}, {Name = "gmnEdge4", Depth = 1040008, bFlip = FALSE}, {Name = "gmnEdge5", Depth = 1040009, bFlip = FALSE}, {Name = "gmnEdge6", Depth = 1040010, bFlip = FALSE}, {Name = "gmnEdge7", Depth = 1040011, bFlip = FALSE}, {Name = "gmnEdgeSub", Depth = 1040012, bFlip = FALSE})
    BodyMeshPath = "GalaxyMapNormandy_SFX.MassRelay_VEH"
    CorePath = "GalaxyMapNormandy_SFX.RelayCore"
    SunSpritePath = "EffectsLensFlares.fx_flare04b"
    FlareRows = ({Sprite = "EffectsLensFlares.flare2", Tint = {R = 0.18, G = 0.42, B = 1.0, A = 1.0}, Intensity = 0.0, Scale = 0.5}, {Sprite = "GalaxyMapNormandy_SFX.RelayFlare_Ring", Tint = {R = 0.4, G = 0.65, B = 1.0, A = 1.0}, Intensity = 0.0, Scale = 0.62, FullDistance = 128.0}, {Sprite = "EffectsLensFlares.flare2", Tint = {R = 0.65, G = 0.84, B = 1.0, A = 1.0}, Intensity = 0.0, Scale = 0.08, FullDistance = 176.0}, {Sprite = "GalaxyMapNormandy_SFX.RelayFlare_Rays", Tint = {R = 0.3, G = 0.5, B = 1.0, A = 1.0}, Intensity = 20.0, Scale = 0.75, FullDistance = 176.0}, {Sprite = "EffectsLensFlares.StretchedFlare_06", Tint = {R = 0.12, G = 0.25, B = 1.0, A = 1.0}, Intensity = 12.0, Scale = 3.0, FullDistance = 128.0}, {Sprite = "EffectsLensFlares.StretchedFlare_06", Tint = {R = 0.08, G = 0.16, B = 0.8, A = 1.0}, Intensity = 6.0, Scale = 8.0, FullDistance = 128.0})
    FlareScale = 0.024
    SunSpriteScale = 0.5
    FlareBrightPercent = 4.0
    BodyScale = 0.032
    BodyRotation = {Pitch = 0, Yaw = -12800, Roll = 0}
    BodyGlow = {R = 0.2, G = 0.22, B = 0.38, A = 1.0}
    Rings = ({Bone = 'RingBone01', Control = 'GalaxyRelayOuterRing', Axis = {Pitch = -1, Yaw = 0, Roll = 0}, TurnsPerSecond = 0.5}, {Bone = 'RingBone02', Control = 'GalaxyRelayInnerRing', Axis = {Pitch = 0, Yaw = 1, Roll = 0}, TurnsPerSecond = 0.5})
    CoreScale = 1.6
    CoreFront = 3.0
    CoreAhead = 1.0
    GlowPath = "GalaxyMapNormandy_SFX.RelayGlow_PS"
    GlowShare = 0.3386
    FrontShare = 0.42
    FadeStep = 0.03
    FlareTag = 'GalaxyRelayFlare'
    MapFlareTag = 'SystemLensFlare'
    TagRestFrame = 4
    TagHoverFrame = 5
    SubFrame = 3
    HostFrame = 4
    EdgeFrame = 4
    EdgeRelay = -1
    ClipScale = 60.0
    TagFieldY = 41.3
    SubOffsets = ({X = 0.0, Y = 0.0}, {X = 0.0, Y = 0.0}, {X = 0.0, Y = 35.0}, {X = -33.0, Y = 46.0}, {X = -33.0, Y = 46.0})
    StageWidth = 1280.0
    StageHeight = 720.0
    OffStage = 100000.0
    ClipAttachTries = 3
    ClipAttachDelay = 1.0
    RelayLabel = "Mass Relay"
}
