Class GalaxyMapNormandyPlanView extends Object;

// The Live Travel tab on the open galaxy map: the player browses the galaxy, picks a place, sees the route and its flight
// time, and sets the course. This class also draws the two tabs and the buttons of a flight. Compiled with the live
// classes into GalaxyMapNormandy_Live.pcc and made by GalaxyMapNormandyLive (Init), which
// is the only caller, and it never names the director: the map's facts come through the live object's fields
// (GalaxyMapNormandyLiveBase), and the director follows PlanState for its own part (the gate G_Plan,
// the game's cursor speed and orbit clamp, no edge, the ship and the kept spot held).
// What it owns: EPlan (SetPlan is its only writer), the mark and its plan (GalaxyMapNormandyLive.RequestPlan), the
// flight time under the picked place's name and the place and time left at the top (copies of the native PlanetName box),
// the orange ring and the route preview (Canvas), the tabs and the two side buttons (copies of the game's Back button),
// and the controller bar's Y and A labels (X stays the game's Exit). GalaxyMapNormandyTabs opens and closes the plan. Every
// way out goes through
// SetPlan(PL_Off), which puts back what plan mode changed here; Leave and Gone also drop what a closed map took with it.
// A pick is made at every level: a cluster, a system, a planet, a station or a relay. Zooming never sets a course.
// All player-visible words come from the mod's or the game's talk tables.

enum EPlan
{
    PL_Off,
    PL_Browsing,
    PL_Marked,
    PL_Committing,
    PL_Returning
};

// Each side button animates like the Enter button (the director's EEnterButtonState).
enum EPlanButton
{
    PK_None,
    PK_Hidden,
    PK_FadingOut,
    PK_Shown,
    PK_Hover,
    PK_Shrinking
};

// A full copy of the game's Back button: 0 the bottom row's left one, 1 its right one, 2 the Instant Travel tab, 3 the
// Live Travel tab. Each has its own animation and hit box, so Set Course can never take the place of Zoom Out under the
// mouse. bFlip: drawn upside down with its words the right way up, so that it hangs from the top of the screen like a
// tab. Alpha (percent) and Ink (0: the button's own) are what SetTone last wrote; TextY and TextScale the place and
// height scale of its words before the flip.
struct SideButton
{
    var string ClipName;
    var int Depth;
    var float CentreX;
    var float Y;
    var bool bFlip;
    var float Alpha;
    var int Ink;
    var float TextY;
    var float TextScale;
    var EPlanButton State;
    var int Attaches;
    var float RetryAt;
    var string Label;
    var float Widen;
    var float FieldMid;
    var float FieldScale;
    var float ShrinkTime;
};

// A banner clip: none (not in the movie), attached and hidden, or drawn.
enum EViewClip
{
    VC_None,
    VC_Hidden,
    VC_Shown
};

// One banner clip (Name and Depth from defaultproperties; the rest kept by SetClip, AttachClip and ApplyClip).
struct PlanClip
{
    var string Name;
    var int Depth;
    var EViewClip State;
    var int Attaches;
    var float NextAttachTime;
    var int Frame;
    var string Text;
    // The width of its blue box on the stage.
    var float Box;
};

// Record a label while borrowing it. Keep the last text the game tried to put
// there so the normal bar can be restored without touching the button mapping.
struct PlanPad
{
    var string Key;
    var bool bTaken;
    var string SavedText;
    var string Wanted;
    var bool bWantShown;
    var string ReadBack;
    var int Rewrites;
    var int Reshows;
};

var transient GalaxyMapNormandyLive Live;
var transient EPlan Plan;
var transient string PlanWhy;
var transient float PlanAge;
// The map's panel plan mode opened in: a new panel is a new opening, and plan mode closes.
var transient BioSFPanel PlanPanel;
// The focus follows the ring. A short rest requests one preview, never a departure.
// The relay has no actor of its own, so its focus is the centre actor with bFocusRelay. FocusWorld is the place's code
// (a planet, cc ss 00 for a system, cc 00 00 for a cluster), bHere says that the ship is there already.
var transient Actor FocusTarget;
var transient bool bFocusRelay;
var transient float FocusAge;
var transient string FocusNotice;
var transient int FocusWorld;
var transient bool bHere;
var float PreviewDelay;
// The map level the picks were made at (0: none yet in this plan).
var transient int ViewLevel;
// The mark: the map actor, its world code, its name's text and the level it was picked at. bGo: the player asked for the
// course before the route was ready, and it goes as soon as it is. bKept: the mark is the place a stopped flight was
// going to, and stands without the ring until the player moves the ring from KeptAt. BackDest and bBackRelay: that place,
// from the tab's opening to the first settled tick.
var transient bool bGo;
var transient bool bKept;
var transient Vector KeptAt;
var transient int BackDest;
var transient bool bBackRelay;
var transient int MarkLevel;
var transient Actor MarkActor;
var transient int MarkWorld;
var transient bool bMarkRelay;
var transient int PreviewSystem;
var transient float PreviewClearance;
var transient string MarkName;
var transient string EtaText;
var transient bool bEtaLogged;
// The bodies of the Normandy's system (GalaxyMapNormandyRoute.LoadSystem), to find a map actor's world code.
var transient GalaxyMapNormandyRoute Probe;
var transient int ProbeSys;
// The words, read once from the string table (ReadWords).
var transient bool bWordsRead;
var transient string InstantWord;
var transient string LiveWord;
var transient string CourseWord;
var transient string OrbitWord;
var transient string ArriveWord;
var transient string ZoomInWord;
var transient string ZoomOutWord;
var transient string RelayWord;
var transient string KeyPattern;
var transient string AcceptPattern;
var transient string HereWord;
var transient string LockedWord;
var transient string ScanFirstWord;
var transient string TravelPattern;
var transient string LeftPattern;
var transient string ClockPattern;
var transient string SecondsPattern;
var transient string NoRouteWord;
// The line under the picked place's name (0) and the place and time left under the tabs (1) use depths 1042200 and
// 1042201, above the mission lines (1042000 to 1042199).
var transient BioSFPanel ClipPanel;
var transient BioSFPanel AttachPanel;
var array<PlanClip> Clips;
// The trip's box (GalaxyMapNormandyTripView asks for it each tick: WantTimeLeft): LeftName is the place LeftFor.
var transient bool bLeftWanted;
var transient string LeftText;
var transient string LeftName;
var transient int LeftFor;
// The four buttons (SideButton), and the controller's LB and RB pictures beside the tabs. LastHover: the tab the arrow
// was on last tick, for the hover sound.
var transient int LastHover;
var transient EViewClip IconState;
var transient int IconTries;
var transient BioSFPanel ButtonPanel;
var array<SideButton> Buttons;
// The controller's Y and A (pads 0, 1). The director handles B and X.
var transient BioSFPanel PadPanel;
var array<PlanPad> Pads;
// The route preview: points along the plan in the map's frame, every DotSample units, flagged inside a body (1).
var transient GalaxyMapNormandyRoute DotRoute;
var transient array<Vector> DotPoints;
var transient array<int> DotHidden;
var transient int DotsDrawn;
// Enough for nearly four screen diagonals at the default spacing. This bound
// also applies when the projected length or the camera changes mid-frame.
const FrameDotLimit = 1024;

// ---- tuning (live_set on this object; its path is in the "Plan: plan view" line) ---------------------------------
// EtaRound: the flight time is shown to this many seconds.
var float EtaRound;
// The buttons: LE1's Back button (backAnim) again. The art's
// numbers are the Enter button's (the director's ButtonArt*, ButtonField*, measured in 0.26).
// IdleAlpha, HoverAlpha and OffAlpha: the tab that is not lit, under the arrow, and when it cannot be chosen.
var float IdleAlpha;
var float HoverAlpha;
var float OffAlpha;
var int LitInk;
var int PlainInk;
// The controller's LB and RB, the console library's own pictures, which the map's movie links to: their middles on the
// stage and their height there.
var array<string> IconSymbols;
var array<string> IconNames;
var array<float> IconX;
var float IconY;
var float IconSize;
var string ButtonSymbol;
var float ButtonArtLeft;
var float ButtonArtTop;
var float ButtonArtWidth;
var float ButtonArtHeight;
var float ButtonYScale;
var float ButtonFieldMid;
var float ButtonFieldScale;
var float ButtonLabelRoom;
var float ButtonMaxWiden;
var float ButtonShrinkTime;
var int ButtonMouseOffFrame;
var int ButtonAttachTries;
var float ButtonAttachDelay;
var string HoverSound;
// The line under a name and the box under the tabs use the blue box from PlanetName.
var float ClipScale;
var float StageWidth;
var float StageHeight;
var int ClipAttachTries;
var float ClipAttachDelay;
var int BoxFrame;
// The trip's box: its middle on the stage. Frame 3 draws its words TextRight and TextUp from the clip's origin.
var float LeftX;
var float LeftY;
var float TextRight;
var float TextUp;
// Where a box hangs under a banner of the map's on frame F, in the banner's own scale (the relay's SubOffsets). Over
// OffStage the map keeps the banners it does not draw.
var array<Vector2D> UnderFrame;
// The same under our own banner on the mass relay in system view, which hangs below its point (the relay's bFlip).
var Vector2D UnderRelay;
var float OffStage;
// The orange ring around the pick: its radius in stage units at system view, around the relay, and at the two wider views;
// CursorRadius the faint one where the cursor is while nothing is picked.
var float PickRadius;
var float RelayRadius;
var float WideRadius;
var float CursorRadius;
var float KeptReach;
var float KeptSeconds;
var Color PickColor;
// The route preview (design 4.6): a dot every DotSpacing pixels at 1080p, DotSize pixels, drifting along the route at
// DotDrift pixels a second, DotColor (the ring's orange is not captured yet: a guess); none within DotGap map units of a
// body's disc or the star's. DotSample: the map units between the stored points; at most DotMax points.
var float DotSpacing;
var float DotSize;
var float DotDrift;
var float DotGap;
var float DotSample;
var int DotMax;
var Color DotColor;
var Color Bracket;
var Color Rim;
var float BracketRadius;
// The game's Scan for the way back.
var string PadScanId;
// English for an empty string table answer; ReadWords logs it.

// ---- small helpers -------------------------------------------------------------------------------------------------

public function PlanLog(string Line)
{
    LogInternal("Plan: " $ Line, 'GalaxyMapNormandy');
}

public function Init(GalaxyMapNormandyLive InLive)
{
    Live = InLive;
    PlanLog("plan view " $ PathName(self) $ " (live_set its tuning there): system, cluster and galaxy views");
}

public function string PlanName(EPlan State)
{
    return string(GetEnum(Enum'EPlan', State));
}

public function int PlanStateInt()
{
    return int(Plan);
}

// The words, once: each from the string table, else its English (logged).
public function ReadWords()
{
    if (bWordsRead)
    {
        return;
    }
    bWordsRead = TRUE;
    OrbitWord = Word(string($74220026), "Enter Orbit", 74220026, "");
    RelayWord = Word(string($74220034), "Mass Relay", 74220034, "");
    InstantWord = Word(string($74220038), "Instant Travel", 74220038, "");
    LiveWord = Word(string($74220039), "Live Travel", 74220039, "");
    CourseWord = Word(string($74220040), "Set Course", 74220040, "");
    ArriveWord = Word(string($74220043), "Arrive Now", 74220043, "");
    ZoomInWord = Word(string($74220080), "Zoom In", 74220080, "");
    ZoomOutWord = Word(string($74220081), "Zoom Out", 74220081, "");
    HereWord = Word(string($74220085), "You are here", 74220085, "");
    LockedWord = Word(string($74220086), "Travel locked", 74220086, "");
    KeyPattern = Word(string($74220088), "{0} [{1}]", 74220088, "{1}");
    AcceptPattern = Word(string($74220089), "{0} [Enter]", 74220089, "{0}");
    ScanFirstWord = Word(string($74220090), "Not scanned yet", 74220090, "");
    TravelPattern = Word(string($74220045), "Flight time {0}", 74220045, "{0}");
    LeftPattern = Word(string($74220046), "{0} {1}", 74220046, "{1}");
    ClockPattern = Word(string($74220047), "{0}:{1}", 74220047, "{1}");
    SecondsPattern = Word(string($74220048), "{0} s", 74220048, "{0}");
    NoRouteWord = Word(string($74220051), "No route", 74220051, "");
}

public function string Word(string Text, string English, int Id, string Needs)
{
    if (Text == "" || (Needs != "" && InStr(Text, Needs) < 0))
    {
        PlanLog("string " $ Id $ " gave '" $ Text $ "': English stands in ('" $ English $ "')");
        return English;
    }
    return Text;
}

// A time in seconds as the player's language writes it, rounded to EtaRound seconds: "{0} s" under a minute, else
// "{0}:{1}" with the minutes and two digits of seconds. The code builds only the digits.
public function string TimeText(float Seconds, optional bool bRemaining)
{
    local int R;
    local int Step;

    ReadWords();
    Step = bRemaining ? 1 : Max(1, int(EtaRound));
    R = Max(Step, int(Round(Seconds / float(Step))) * Step);
    if (R < 60)
    {
        return Repl(SecondsPattern, "{0}", string(R));
    }
    return Repl(Repl(ClockPattern, "{0}", string(R / 60)), "{1}", Class'GalaxyMapNormandyRoute'.static.TwoDigits(R % 60));
}

// The name the map gives a place: a planet's or a station's, a system's, or for a flight to a relay the far cluster's
// ("Mass Relay" for the one in the cluster the ship is in). Empty when a table has none.
public function string PlaceName(int World, bool bRelay)
{
    local int NameRef;
    local int I;

    ReadWords();
    if (bRelay && World / 10000 == Live.GetI(13) / 10000)
    {
        return RelayWord;
    }
    if (World <= 0 || !Live.Chart.Ready())
    {
        return "";
    }
    if (bRelay)
    {
        I = Live.Chart.FindStop(World / 10000);
        if (I >= 0)
        {
            Live.Chart.Clusters.GetIntEntryIN(Live.Chart.Stops[I].Index, 'Name', NameRef);
        }
    }
    else if (World % 100 == 0)
    {
        I = Live.Chart.SystemIndex(World);
        if (I >= 0)
        {
            Live.Chart.Systems.GetIntEntryIN(I, 'Name', NameRef);
        }
    }
    else if (LoadProbe(World / 100 * 100))
    {
        I = Probe.BodyOfWorld(World);
        if (I >= 0 && Probe.PlanetTable != None)
        {
            Probe.PlanetTable.GetIntEntryIN(Probe.Bodies[I].Index, 'Name', NameRef);
        }
    }
    return NameRef > 0 ? string(stringref(NameRef)) : "";
}

// A word with the key that does the same. The code adds only single letters.
public function string WithKey(string Label, string Key)
{
    return Repl(Repl(KeyPattern, "{0}", Label), "{1}", Key);
}

// A panel the game still runs (the relay's IsLivePanel): a closed map's panel object can outlive its movie, and a call
// on it would crash the game.
public function bool IsLivePanel(BioSFPanel Panel)
{
    local BioPlayerController PC;
    local BioSFManager Manager;

    if (Panel == None || Panel.bToBeRemoved || Live == None || Live.Director == None)
    {
        return FALSE;
    }
    PC = BioPlayerController(Live.Director.GetALocalPlayerController());
    if (PC == None)
    {
        return FALSE;
    }
    Manager = PC.GetScaleFormManager();
    return Manager != None && Manager.m_lstPanels.Find(Panel) != -1;
}

public function bool MapSettled()
{
    return Live.MapCam != None && Live.MapCam.m_fZoomTime == 0.0 && !Live.MapCam.m_bPaused && Live.MapLevel == 3;
}

// ---- the plan's state (design 7.2, 7.6) ----------------------------------------------------------------------------

// The only writer of Plan. Returning to browsing drops the route. Returning
// to the ship or departing hides the summary and eventually releases the bar.
public function SetPlan(EPlan NewPlan, string Why)
{
    local EPlan OldPlan;

    if (NewPlan == Plan)
    {
        return;
    }
    OldPlan = Plan;
    Plan = NewPlan;
    PlanWhy = Why;
    PlanAge = 0.0;
    PlanLog("plan " $ PlanName(OldPlan) $ " -> " $ PlanName(NewPlan) $ " (" $ Why $ ")");
    if (OldPlan == EPlan.PL_Off)
    {
        PlanPanel = Live.MapPanel;
        ViewLevel = Live.MapLevel;
        Live.Navigation.OpenPlan();
    }
    if (NewPlan == EPlan.PL_Off || NewPlan == EPlan.PL_Browsing)
    {
        ClearMark(NewPlan == EPlan.PL_Off ? "plan mode closed" : "no mark");
    }
    if (NewPlan == EPlan.PL_Off || NewPlan == EPlan.PL_Committing || NewPlan == EPlan.PL_Returning)
    {
        ResetFocus();
        HideClip(0);
        BackDest = 0;
        DotRoute = None;
        DotPoints.Length = 0;
        DotHidden.Length = 0;
    }
    if (NewPlan == EPlan.PL_Off)
    {
        Live.Navigation.EndPreview();
        Live.bPreviewRelay = FALSE;
        Live.bPreviewStar = FALSE;
        PreviewSystem = 0;
        PlanPanel = None;
    }
}

// The mark goes, and the plan for it (never a course already set: SetCourse took it from Live.Plan).
public function ClearMark(string Why)
{
    bGo = FALSE;
    bKept = FALSE;
    MarkLevel = 0;
    MarkActor = None;
    MarkWorld = 0;
    bMarkRelay = FALSE;
    MarkName = "";
    EtaText = "";
    bEtaLogged = FALSE;
    DotRoute = None;
    DotPoints.Length = 0;
    DotHidden.Length = 0;
    Live.DropPlan(Why);
}

// Every director tick (GalaxyMapNormandyLive.TickLive), map open or closed: the ways out of design 7.2 that the plan
// sees itself. A Kismet pause keeps plan mode (and hides what it draws).
public function TickPlan(float DeltaTime)
{
    local string Why;

    if (Live == None)
    {
        return;
    }
    if (Live.MapPanel == None)
    {
        HideViews();
    }
    if (Plan == EPlan.PL_Off)
    {
        return;
    }
    PlanAge += DeltaTime;
    ReadPreview();
    Why = WayOut();
    if (Why != "")
    {
        SetPlan(EPlan.PL_Off, Why);
        return;
    }
    if (Plan != EPlan.PL_Marked)
    {
        return;
    }
    if (MarkWorld % 100 != 0 && MarkLevel == 3 && !bKept && Live.Navigation.AtSystem(MarkWorld)
        && (MarkActor == None || MarkActor.bDeleteMe || MarkActor.bHidden))
    {
        MarkActor = ActorOfWorld(MarkWorld);
        if (MarkActor == None)
        {
            SetPlan(EPlan.PL_Browsing, "the marked object is gone or hidden");
            return;
        }
    }
    if (Live.Plan == None || Live.PlanDest != MarkWorld)
    {
        SetPlan(EPlan.PL_Browsing, "the plan for the mark was dropped");
    }
}

// Why plan mode must close now, "" to stay.
public function string WayOut()
{
    if (!Live.bMapPanel)
    {
        return "the map closed";
    }
    if (!Live.bMapActive)
    {
        return "";
    }
    if (Live.MapPanel == None)
    {
        return "no live map panel";
    }
    if (Live.MapPanel != PlanPanel)
    {
        return "a new map panel";
    }
    if (Plan == EPlan.PL_Committing)
    {
        if (Live.TripState() != 1)
        {
            return "the course is set: the trip is " $ Live.TripName(Live.LiveTrip);
        }
        return "";
    }
    if (Plan == EPlan.PL_Returning)
    {
        return Live.Navigation.AtOrigin() ? "returned to the ship" : "";
    }
    if (Live.MapLevel < 1 || Live.MapLevel > 3 || Live.Navigation.Origin != Live.GetI(13))
    {
        return "the ship moved or the map closed during planning";
    }
    if (!Live.bSinkProven)
    {
        return "the sink is gone from this map";
    }
    if (Live.bRelayBusy)
    {
        return "a relay trip runs";
    }
    if (Live.IsBusy())
    {
        return "a trip is " $ Live.TripName(Live.LiveTrip);
    }
    return "";
}

// A way out the director sees (PlanExit).
public function Exit(string Why)
{
    if (Plan != EPlan.PL_Off)
    {
        SetPlan(EPlan.PL_Off, Why);
    }
}

// The map's panel is gone (MapClosed): plan mode off, and what the old movie held is forgotten with no call on it.
public function Leave(string Why)
{
    SetPlan(EPlan.PL_Off, Why);
    DropViews(Why);
}

// The director is being destroyed (DirectorGone): what a still live movie holds of ours goes back first.
public function Gone()
{
    ReleasePad(0, "the director is destroyed");
    ReleasePad(1, "the director is destroyed");
    Leave("the director is destroyed");
    Probe = None;
}

// Every clip and the button out of a live movie, and every panel let go.
public function DropViews(string Why)
{
    local int I;

    for (I = 0; I < Clips.Length; I++)
    {
        SetClip(I, EViewClip.VC_None);
    }
    for (I = 0; I < Buttons.Length; I++)
    {
        SetButton(I, EPlanButton.PK_None);
    }
    SetIcons(EViewClip.VC_None);
    bLeftWanted = FALSE;
    LeftFor = 0;
    ClipPanel = None;
    AttachPanel = None;
    ButtonPanel = None;
    PadPanel = None;
    for (I = 0; I < Pads.Length; I++)
    {
        Pads[I].bTaken = FALSE;
    }
}

// Under a Kismet pause (no map panel this tick): the banners and the button hidden in the paused movie.
public function HideViews()
{
    local int I;

    for (I = 0; I < Clips.Length; I++)
    {
        HideClip(I);
    }
    for (I = 0; I < Buttons.Length; I++)
    {
        HideButton(I, TRUE);
    }
    SetIcons(EViewClip.VC_Hidden);
}

// ---- the commands (GalaxyMapNormandyLiveBase.TakeCommand lists them) ----------------------------------------------
// The controller's X stays the game's Close (its
// InGameGuiExit sound with it), so it closes the map and the plan with it. A command that does what the player asked
// (a zoom, the course set) sets Live.bCommandActed, which the click sound waits for; a refusal plays the map's own
// refusal sound, or nothing where there was nothing to refuse.

public function bool Browsing()
{
    return Plan == EPlan.PL_Browsing || Plan == EPlan.PL_Marked;
}

public function bool TakeCommand(int Command)
{
    if (Command < 14 || Command > 26)
    {
        return FALSE;
    }
    if (Command == 24)
    {
        if (Plan == EPlan.PL_Committing || Plan == EPlan.PL_Returning)
        {
            Live.Navigation.bCloseRequested = TRUE;
        }
        return TRUE;
    }
    if (!Browsing() || !Live.bMapSettled || Live.MapCam == None)
    {
        return TRUE;
    }
    switch (Command)
    {
        case 14:
        case 20:
            ZoomIn();
            break;
        case 15:
            Go("A or Enter");
            break;
        case 18:
            Go("the centre button");
            break;
        case 16:
        case 21:
            ZoomOut();
            break;
        default:
            break;
    }
    return TRUE;
}

// The Live Travel tab opens the plan (GalaxyMapNormandyTabs.Tick, once the map can take it). Dest: the place a flight
// stopped by the other tab was going to, 0 for none.
public function Open(string Why, int Dest, bool bRelay)
{
    if (Plan != EPlan.PL_Off || Live.IsBusy() || Live.PlanBlock != "")
    {
        return;
    }
    SetPlan(EPlan.PL_Browsing, Why);
    BackDest = Dest;
    bBackRelay = bRelay;
}

// The Instant Travel tab closes it: at once when the view is at the ship, else on the way back there.
public function Close(string Why)
{
    if (Browsing())
    {
        SetPlan(Live.Navigation.AtOrigin() ? EPlan.PL_Off : EPlan.PL_Returning, Why);
    }
}

public function bool CanZoomIn()
{
    return Live.MapCam != None && Live.MapLevel < 3 && Pickable(Live.MapCam.m_pSelectedObject);
}

public function ZoomIn()
{
    if (Live.MapLevel >= 3)
    {
        return;
    }
    if (CanZoomIn() && Live.Navigation.Browse(0))
    {
        ResetFocus();
        Live.bCommandActed = TRUE;
    }
    else
    {
        Live.Refuse();
    }
}

public function ZoomOut()
{
    if (Live.MapLevel > 1 && Live.Navigation.Up())
    {
        ResetFocus();
        Live.bCommandActed = TRUE;
    }
}

// A, Enter and the centre button: the course to the place under the ring. A press never commits a different
// destination, even if the native selection changed between drawing and this tick. At the planet the ship is parked at it
// is the game's own Enter Orbit: the plan closes, and the director sends the Select.
public function Go(string How)
{
    if (AtShip())
    {
        SetPlan(EPlan.PL_Off, "Enter Orbit (" $ How $ ")");
        Live.Tabs.LetGo();
        Live.bOrbitWanted = TRUE;
        Live.bCommandActed = TRUE;
        return;
    }
    if (Plan == EPlan.PL_Browsing && FocusTarget != None && FocusNotice == "" && Live.TravelLock == "")
    {
        MarkFocus(How);
    }
    if (Plan != EPlan.PL_Marked || !OnMark(Live.MapCam.m_pSelectedObject))
    {
        if (FocusTarget != None)
        {
            Live.Refuse();
        }
        return;
    }
    if (Live.Plan != None && Live.Plan.IsBuilding() && Live.TravelLock == "")
    {
        bGo = TRUE;
        Live.bCommandActed = TRUE;
        return;
    }
    Confirm(How);
}

// The press that came before the route was ready.
public function KeepPress()
{
    if (!bGo)
    {
        return;
    }
    if (CanConfirm())
    {
        bGo = FALSE;
        Confirm("the press kept until the route was ready");
    }
    else if (Plan != EPlan.PL_Marked || Live.Plan == None || !Live.Plan.IsBuilding() || Live.TravelLock != "")
    {
        bGo = FALSE;
        Live.Refuse();
    }
}

// The ring is on the planet the ship is parked at.
public function bool AtShip()
{
    return Browsing() && bHere && Live.MapLevel == 3 && !bFocusRelay && FocusTarget != None && Live.MapCam != None
        && Live.MapCam.m_pSelectedObject == FocusTarget && Left(string(FocusTarget.Tag), 6) ~= "Planet"
        && Live.Navigation.AtSystem(Live.Navigation.Origin);
}

public function ResetFocus()
{
    FocusTarget = None;
    bFocusRelay = FALSE;
    FocusWorld = 0;
    bHere = FALSE;
    FocusAge = 0.0;
    FocusNotice = "";
}

// An object the ring can pick in this view: a cluster, a system, or a planet or station, scanned or not (an unscanned one
// says so and sets no course).
public function bool Pickable(Actor Item)
{
    if (Item == None || Item.bDeleteMe || (Item.bHidden && Live.MapLevel < 3))
    {
        return FALSE;
    }
    if (Live.MapLevel < 3)
    {
        return Live.MapLevel == 1 ? Left(string(Item.Tag), 7) ~= "Cluster" : Left(string(Item.Tag), 6) ~= "System";
    }
    return Item.bHidden ? Left(string(Item.Tag), 6) ~= "Planet" : MarkRefusal(Item) == "";
}

// Only the place under the ring can own a Set Course. A flyover
// doesn't start a route search, and staying on a failed route never retries per tick. A change of view starts over.
public function FollowRing(float DeltaTime)
{
    local BioCameraBehaviorGalaxy Cam;
    local Actor Target;
    local bool bRelay;

    Cam = Live.MapCam;
    if (!Browsing() || !Live.bMapSettled || Cam == None)
    {
        return;
    }
    if (Live.MapLevel != ViewLevel)
    {
        ViewLevel = Live.MapLevel;
        ResetFocus();
        SetPlan(EPlan.PL_Browsing, "another view");
    }
    if (BackDest != 0)
    {
        TakeBack();
        return;
    }
    if (bKept)
    {
        if (Cam.m_pCrossHairObject == None)
        {
            return;
        }
        // The game holds the ring inside the system, so it moves a ring put on a ship beyond that by itself.
        if (PlanAge < KeptSeconds)
        {
            KeptAt = Cam.m_pCrossHairObject.Location;
            return;
        }
        if (VSize2D(Cam.m_pCrossHairObject.Location - KeptAt) <= KeptReach)
        {
            return;
        }
        SetPlan(EPlan.PL_Browsing, "the ring moved on");
    }
    Target = Cam.m_pSelectedObject;
    if (Target == None)
    {
        bRelay = OverRelay();
        if (bRelay)
        {
            Target = Cam.m_pCenterObject;
        }
    }
    else if (!Pickable(Target))
    {
        Target = None;
    }
    if (FocusTarget != Target || bRelay != bFocusRelay)
    {
        ResetFocus();
        FocusTarget = Target;
        bFocusRelay = bRelay;
    }
    if (Plan == EPlan.PL_Marked)
    {
        if (OnMark(Cam.m_pSelectedObject))
        {
            return;
        }
        // A test or a scripted selection can place the ring and request its
        // route together. Let the camera catch up for one update in that case.
        if (PlanAge <= DeltaTime && MarkActor != None && MarkLevel == Live.MapLevel && Cam.m_pCrossHairObject != None
            && VSize2D(Cam.m_pCrossHairObject.Location - MarkActor.Location) < 0.01)
        {
            return;
        }
        SetPlan(EPlan.PL_Browsing, "the ring left the destination");
    }
    if (Target == None || FocusNotice != "" || Live.TravelLock != "")
    {
        return;
    }
    FocusAge += FMin(DeltaTime, 0.05);
    if (FocusAge >= PreviewDelay)
    {
        MarkFocus("ring");
    }
}

// The place under the ring becomes the mark, or FocusNotice says why it cannot.
public function MarkFocus(string How)
{
    local int NameRef;

    if (bFocusRelay)
    {
        FocusWorld = Live.Navigation.ViewedSystem();
        MarkPoint(TRUE, How);
    }
    else if (Live.MapLevel < 3)
    {
        MarkWide(FocusTarget, How);
    }
    else
    {
        FocusWorld = WorldOfActor(FocusTarget, NameRef);
        if (FocusTarget.bHidden)
        {
            FocusNotice = ScanFirstWord;
        }
        else
        {
            Mark(FocusTarget, How);
        }
    }
    if (Plan != EPlan.PL_Marked && FocusNotice == "")
    {
        FocusNotice = NoRouteWord;
    }
}

// A system in cluster view is a course into that system, a cluster in galaxy view one to its relay.
public function MarkWide(Actor Item, string How)
{
    local int Host;

    if (Live.MapLevel == 1)
    {
        FocusWorld = int(Mid(string(Item.Tag), 7)) * 10000;
    }
    else
    {
        FocusWorld = Live.Navigation.ClusterNumber() * 10000 + int(Mid(string(Item.Tag), 6)) * 100;
    }
    if (FocusWorld == (Live.MapLevel == 1 ? Live.Navigation.Origin / 10000 * 10000 : Live.Navigation.Origin / 100 * 100))
    {
        FocusNotice = HereWord;
    }
    else if (Live.Chart.Ready() && Live.Chart.Reachable(FocusWorld))
    {
        Host = Live.MapLevel == 1 ? Live.Chart.Host(FocusWorld) : FocusWorld;
        if (Host > 0)
        {
            MarkPlace(Item, Host, Live.MapLevel == 1, How);
        }
    }
}

// Back in the Live Travel tab after Instant Travel stopped a flight: the ring goes on the place it was going to when the
// map shows it, and FollowRing marks it. A place out of view is marked by itself (bKept).
public function TakeBack()
{
    local BioCameraBehaviorGalaxy Cam;
    local Actor Item;
    local Vector At;
    local int Dest;

    Cam = Live.MapCam;
    Dest = BackDest;
    BackDest = 0;
    if (Cam.m_pCrossHairObject == None || Cam.m_pCenterObject == None)
    {
        return;
    }
    if (Live.MapLevel == 3 && Live.Navigation.AtSystem(Dest))
    {
        ReadPreview();
        if (bBackRelay && Live.bPreviewRelay && MapPoint(Live.PreviewOffset, At))
        {
            Cam.m_pCrossHairObject.SetLocation(At);
            return;
        }
        Item = Dest % 100 != 0 ? ActorOfWorld(Dest) : None;
        if (Item != None && MapPoint(Item.Location - Cam.m_pCenterObject.Location, At))
        {
            Cam.m_pCrossHairObject.SetLocation(At);
            return;
        }
    }
    MarkPlace(None, Dest, bBackRelay, "the flight that stopped");
    if (Plan == EPlan.PL_Marked)
    {
        bKept = TRUE;
        KeptAt = Cam.m_pCrossHairObject.Location;
    }
}

// The click's point comes from the same camera plane as the orange ring. Pick the
// nearest visible place within native selection range. A click on a place moves
// the ring, never the Normandy. In the two wider views a second click on the same place zooms in.
public function bool PointAt(Vector Point)
{
    local BioCameraBehaviorGalaxy Cam;
    local Actor Item;
    local Actor Pick;
    local float D;
    local float Best;

    Cam = Live.MapCam;
    if (!Browsing() || !Live.bMapSettled
        || Cam == None || Cam.m_pCrossHairObject == None || Cam.m_pCenterObject == None)
    {
        return FALSE;
    }
    Best = Sqrt(float(Live.MovingChart != None && Live.MovingChart.AppliedRange > 0
        && Live.MovingChart.Camera == Cam ? Live.MovingChart.SavedRange : Cam.m_nScanRange));
    foreach Cam.m_pDynamicObjects(Item)
    {
        if (!Pickable(Item))
        {
            continue;
        }
        D = VSize2D(Point - Item.Location);
        if (D < Best)
        {
            Best = D;
            Pick = Item;
        }
    }
    if (Pick != None && Live.MapLevel < 3 && Pick == Cam.m_pSelectedObject)
    {
        Live.bCommandActed = FALSE;
        ZoomIn();
        return Live.bCommandActed;
    }
    if (Pick != None)
    {
        MapPoint(Pick.Location - Cam.m_pCenterObject.Location, Point);
    }
    Cam.m_pCrossHairObject.SetLocation(Point);
    return Pick != None;
}

// Debug calls can identify a world directly. Put the ring there too so the
// preview, action label and destination still follow the same selection.
public function DebugMark(int World, string How)
{
    local Actor Selected;

    if (!Browsing() || !Live.bMapSettled)
    {
        PlanLog(How $ " in " $ PlanName(Plan) $ ": nothing done");
        return;
    }
    if (Live.MapLevel < 3)
    {
        Live.bCommandActed = Live.Navigation.Browse(World);
        ResetFocus();
        return;
    }
    if (World == 0 && Live.MapCam != None && Live.MapCam.m_pSelectedObject == None)
    {
        ReadPreview();
        if (OverRelay() || Live.bPreviewStar)
        {
            MarkPoint(OverRelay(), How);
            return;
        }
    }
    if (World != 0)
    {
        Selected = ActorOfWorld(World);
        if (Selected == None)
        {
            PlanLog(How $ ": no map object of world " $ World $ " in this system");
            return;
        }
        if (Live.MapCam.m_pCrossHairObject != None)
        {
            Live.MapCam.m_pCrossHairObject.SetLocation(Selected.Location);
        }
    }
    else if (Live.MapCam != None)
    {
        Selected = Live.MapCam.m_pSelectedObject;
    }
    Mark(Selected, How);
}

// The ready route becomes the course.
public function Confirm(string How)
{
    local string Answer;

    if (Plan != EPlan.PL_Marked)
    {
        PlanLog("Set Course (" $ How $ ") in " $ PlanName(Plan) $ ": nothing done");
        return;
    }
    if (!SameSelection())
    {
        SetPlan(EPlan.PL_Browsing, "the selected world changed before confirmation");
        return;
    }
    if (Live.Plan == None || Live.PlanDest != MarkWorld)
    {
        PlanLog("Set Course (" $ How $ "): no plan for the mark " $ MarkWorld);
        return;
    }
    if (Live.Plan.IsBuilding())
    {
        PlanLog("Set Course (" $ How $ "): the route to " $ MarkWorld $ " is still being planned");
        return;
    }
    if (!Live.Plan.IsReady())
    {
        PlanLog("Set Course (" $ How $ "): no route to " $ MarkWorld $ " (" $ Live.Plan.Problem $ ")");
        Live.Refuse();
        return;
    }
    // The Normandy is locked down: refused as the relay's press is, with the refusal sound and no click. Plan mode, the
    // mark and its route stay; Back or X leave.
    if (Live.TravelLock != "")
    {
        PlanLog("Travel refused (Set Course, " $ How $ "): " $ Live.TravelLock);
        Live.Refuse();
        return;
    }
    Answer = Live.SetCourse("plan mode, " $ How);
    if (Left(Answer, 10) == "course set")
    {
        SetPlan(EPlan.PL_Committing, How $ ": " $ Answer);
        Live.bCommandActed = TRUE;
    }
    else
    {
        SetPlan(EPlan.PL_Off, "Set Course (" $ How $ ") was refused: " $ Answer);
    }
}

// The destination is an identity, regardless of how close the two
// symbols or the delayed hover from the previous frame are.
public function bool SameSelection()
{
    local int NameRef;

    if (bKept || (MarkWorld != 30103 && MarkWorld != 30110) || Live.MapLevel != 3 || !Live.LunarReady())
    {
        return TRUE;
    }
    return Live.MapCam != None && Live.MapCam.m_pSelectedObject == MarkActor
        && MarkRefusal(MarkActor) == "" && WorldOfActor(MarkActor, NameRef) == MarkWorld;
}

public function bool CanConfirm()
{
    return Plan == EPlan.PL_Marked && Live.Plan != None && Live.PlanDest == MarkWorld && Live.Plan.IsReady()
        && Live.TravelLock == "" && SameSelection();
}

// Optional places without a planet actor. The camera's centre is the star. The relay uses
// the same host, radius and bearing as the visible model. Never mark through another object.
public function ReadPreview()
{
    local int Code;
    local int Bearing;
    local float Share;

    Live.bPreviewStar = FALSE;
    if (Live.MapLevel != 3 || Live.MapCam == None || !Live.bMapSettled || Live.MapCam.m_pCenterObject == None)
    {
        PreviewSystem = 0;
        Live.bPreviewRelay = FALSE;
        return;
    }
    Code = Live.Navigation.ViewedSystem();
    if (Code != PreviewSystem || PreviewClearance != Live.RelayClearance)
    {
        Live.bPreviewRelay = Code > 0 && Live.Chart.Host(Code) == Code && LoadProbe(Code)
            && Live.Chart.RelayAt(Probe, Live.PreviewOffset, Bearing, Share);
        PreviewSystem = Code;
        PreviewClearance = Live.RelayClearance;
    }
    Live.bPreviewStar = Live.MapCam.m_pSelectedObject == None && Live.MapCam.m_pCrossHairObject != None
        && VSize2D(Live.MapCam.m_pCrossHairObject.Location - Live.MapCam.m_pCenterObject.Location) < 11.0;
}

public function bool OverRelay()
{
    local Vector P;
    if (!Live.bPreviewRelay || Live.MapCam == None || Live.MapCam.m_pCenterObject == None
        || Live.MapCam.m_pCrossHairObject == None || Live.MapCam.m_pSelectedObject != None)
    {
        return FALSE;
    }
    P = Live.MapCam.m_pCrossHairObject.Location - Live.MapCam.m_pCenterObject.Location;
    return VSize2D(P - Live.PreviewOffset) <= Live.RelayHover;
}

public function bool OnMark(Actor A)
{
    if (Plan != EPlan.PL_Marked)
    {
        return FALSE;
    }
    if (bKept)
    {
        return TRUE;
    }
    if (MarkLevel != Live.MapLevel || (MarkLevel == 3 && !Live.Navigation.AtSystem(MarkWorld)))
    {
        return FALSE;
    }
    if (MarkLevel == 3 && MarkWorld % 100 == 0)
    {
        return bMarkRelay ? OverRelay() : Live.bPreviewStar;
    }
    return A != None && A == MarkActor;
}

// A mark is a particular place in the viewed system. Only the ship's stored pose is the start.
public function Mark(Actor Selected, string How)
{
    local string Why;
    local int World;
    local int NameRef;

    Why = MarkRefusal(Selected);
    if (Why == "")
    {
        World = WorldOfActor(Selected, NameRef);
        if (World == 0)
        {
            Why = "no world code for " $ string(Selected.Name) $ " (" $ string(Selected.Tag) $ ")";
        }
    }
    if (Why != "")
    {
        PlanLog("no mark (" $ How $ "): " $ Why);
        return;
    }
    MarkPlace(Selected, World, FALSE, How);
}

public function MarkPoint(bool bRelay, string How)
{
    MarkPlace(Live.MapCam.m_pCenterObject, Live.Navigation.ViewedSystem(), bRelay, How);
}

public function MarkPlace(Actor Selected, int World, bool bRelay, string How)
{
    local string Answer;

    bGo = FALSE;
    bKept = FALSE;
    Answer = Live.PlanTo(World, bRelay);
    if (Left(Answer, 7) == "refused")
    {
        PlanLog("no mark of " $ World $ " (" $ How $ "): " $ Answer);
        bHere = Live.bAlreadyHere;
        FocusNotice = bHere ? HereWord : NoRouteWord;
        SetPlan(EPlan.PL_Browsing, "the mark was refused");
        return;
    }
    MarkActor = Selected;
    bMarkRelay = bRelay;
    MarkWorld = World;
    MarkLevel = Live.MapLevel;
    MarkName = PlaceName(World, bRelay);
    EtaText = "";
    bEtaLogged = FALSE;
    DotRoute = None;
    DotPoints.Length = 0;
    DotHidden.Length = 0;
    if (Plan == EPlan.PL_Marked)
    {
        PlanLog("the mark moves to " $ World $ " '" $ MarkName $ "' (" $ How $ "): " $ Answer);
    }
    else
    {
        SetPlan(EPlan.PL_Marked, How $ ": " $ World $ " '" $ MarkName $ "', " $ Answer);
    }
    Live.bCommandActed = TRUE;
}

// Why Selected cannot be the mark, "" when it can. Hidden or locked places cannot be marked (design 4.4).
public function string MarkRefusal(Actor Selected)
{
    local Vector Gap;

    if (Selected == None)
    {
        return "nothing is selected";
    }
    if (Selected.bDeleteMe)
    {
        return "the selection is being destroyed";
    }
    if (Selected.bHidden)
    {
        return "the selection is not scanned";
    }
    if (Selected.bStatic || Selected.bTickIsDisabled)
    {
        return "an asteroid belt";
    }
    if (Live.MapCam == None || Live.MapCam.m_pDynamicObjects.Find(Selected) == -1)
    {
        return "not one of the map's objects";
    }
    if (!(Left(string(Selected.Tag), 6) ~= "Planet"))
    {
        return string(Selected.Tag) $ " is not a planet or station (only bodies and stations can be marked here)";
    }
    if (Live.MapCam.m_pCenterObject != None)
    {
        Gap = Selected.Location - Live.MapCam.m_pCenterObject.Location;
        Gap.Z = 0.0;
        if (VSize(Gap) < 1.0)
        {
            return "an orbit line at the star";
        }
    }
    return "";
}

// The bodies of system Sys (cluster x 10000 + system x 100), read once per system.
public function bool LoadProbe(int Sys)
{
    if (Probe != None && ProbeSys == Sys && Probe.bLunar == Live.LunarReady())
    {
        if (Probe.bCelestial && Probe.Epoch != Live.Calendar())
        {
            Probe.PlaceSystem(Live.Calendar());
        }
        return TRUE;
    }
    Probe = new (self) Class'GalaxyMapNormandyRoute';
    Probe.bCelestial = Live.SolarReady();
    Probe.bLunar = Live.LunarReady();
    Probe.Epoch = Live.Calendar();
    if (!Probe.LoadSystem(Sys))
    {
        PlanLog("the bodies of " $ Sys $ " cannot be read: " $ Probe.Problem);
        Probe = None;
        return FALSE;
    }
    ProbeSys = Sys;
    return TRUE;
}

// The world code (ActiveWorld) of a map actor of the Normandy's system: the map names a body's actor by its Name string
// id (with an instance number after "_") and tags it with its row's Label, as it does a system's (the director's
// FindSystemActor). The row with that Label and Name in this system; else the body at the actor's place. 0 for none.
public function int WorldOfActor(Actor Item, out int NameRef)
{
    local Bio2DA Table;
    local Vector Offset;
    local name Label;
    local string ActorName;
    local float Best;
    local float D;
    local int Cut;
    local int Value;
    local int I;
    local int Found;

    NameRef = 0;
    ActorName = string(Item.Name);
    Cut = InStr(ActorName, "_");
    NameRef = int(Cut >= 0 ? Left(ActorName, Cut) : ActorName);
    if (!LoadProbe(Live.Navigation.ViewedSystem()))
    {
        return 0;
    }
    Table = Probe.PlanetTable;
    Found = -1;
    for (I = 0; Table != None && I < Probe.Bodies.Length; I++)
    {
        if (!Table.GetNameEntryIN(Probe.Bodies[I].Index, 'Label', Label) || !(string(Label) ~= string(Item.Tag)))
        {
            continue;
        }
        if (Found < 0)
        {
            Found = I;
        }
        if (NameRef > 0 && Table.GetIntEntryIN(Probe.Bodies[I].Index, 'Name', Value) && Value == NameRef)
        {
            Found = I;
            break;
        }
    }
    if (Found < 0 && Live.MapCam != None && Live.MapCam.m_pCenterObject != None)
    {
        Offset = Item.Location - Live.MapCam.m_pCenterObject.Location;
        Offset.Z = 0.0;
        Best = 2.0;
        for (I = 0; I < Probe.Bodies.Length; I++)
        {
            D = VSize(Offset - Probe.BodyPos(I));
            if (D < Best)
            {
                Best = D;
                Found = I;
            }
        }
        if (Found >= 0)
        {
            PlanLog(string(Item.Name) $ " (" $ string(Item.Tag) $ ") has no row by its label: the body at its place, "
                $ Probe.Bodies[Found].World);
        }
    }
    if (Found < 0)
    {
        return 0;
    }
    return Probe.Bodies[Found].World;
}

// The map object of world code World in this system (the debug mark), None for none.
public function Actor ActorOfWorld(int World)
{
    local Actor Item;
    local int NameRef;

    if (Live.MapCam == None)
    {
        return None;
    }
    foreach Live.MapCam.m_pDynamicObjects(Item)
    {
        if (Item != None && !Item.bDeleteMe && MarkRefusal(Item) == "" && WorldOfActor(Item, NameRef) == World)
        {
            return Item;
        }
    }
    return None;
}

// ---- each active tick of the open map, after the director's gate (PlanTick) ----------------------------------------

public function UiTick(float DeltaTime)
{
    if (!IsLivePanel(Live.MapPanel))
    {
        return;
    }
    ReadWords();
    FollowRing(DeltaTime);
    UpdateEta();
    KeepPress();
    UpdateButtons(DeltaTime);
    if (Plan == EPlan.PL_Marked && Live.Plan != None && Live.Plan.IsReady() && DotRoute != Live.Plan)
    {
        BuildDots(Live.Plan);
    }
}

// The one line under the picked place's name: its flight time, or why there is none. Nothing while the route is built,
// which takes a few frames.
public function UpdateEta()
{
    ReadEta();
    Live.LineWorld = EtaText != "" && !bKept && FocusTarget != None && Browsing() ? FocusWorld : 0;
}

public function ReadEta()
{
    EtaText = "";
    if (!Browsing())
    {
        return;
    }
    if (Live.TravelLock != "")
    {
        EtaText = LockedWord;
        return;
    }
    if (Plan == EPlan.PL_Browsing)
    {
        EtaText = FocusNotice;
        return;
    }
    if (Live.Plan == None || Live.PlanDest != MarkWorld || Live.Plan.IsBuilding())
    {
        return;
    }
    if (Live.Plan.IsReady())
    {
        EtaText = Repl(TravelPattern, "{0}", TimeText(Live.PlanSeconds()));
        if (!bEtaLogged)
        {
            PlanLog("flight time to " $ MarkWorld $ " '" $ MarkName $ "': '" $ EtaText $ "' ("
                $ Live.Plan.Tenth(Live.PlanSeconds()) $ " s, " $ Live.Plan.Legs.Length $ " legs, pace " $ Live.PlanPace
                $ " %)");
        }
    }
    else
    {
        EtaText = NoRouteWord;
        if (!bEtaLogged)
        {
            PlanLog("no route to " $ MarkWorld $ " '" $ MarkName $ "': " $ Live.Plan.Problem);
        }
    }
    bEtaLogged = TRUE;
}

// The trip's box (GalaxyMapNormandyTripView): where the ship is going and the time left.
public function WantTimeLeft(bool bWanted, float Seconds)
{
    bLeftWanted = bWanted;
    if (!bWanted)
    {
        LeftFor = 0;
        return;
    }
    ReadWords();
    if (LeftFor != Live.TripDest)
    {
        LeftFor = Live.TripDest;
        LeftName = PlaceName(LeftFor, Live.GoingToRelay());
    }
    LeftText = BoxText(LeftName, TimeText(Seconds, TRUE));
}

public function string BoxText(string Place, string Time)
{
    return Place == "" ? Time : Repl(Repl(LeftPattern, "{0}", Place), "{1}", Time);
}

// What A, Enter and the centre button do now, "" for nothing. Set Course shows as soon as the pick stands: a press before
// the route is ready is kept (Go).
public function string PrimaryLabel()
{
    if (!Browsing() || !Live.bMapSettled || Live.MapCam == None)
    {
        return "";
    }
    if (AtShip())
    {
        return OrbitWord;
    }
    if (Plan != EPlan.PL_Marked || Live.TravelLock != "" || Live.Plan == None || Live.PlanDest != MarkWorld
        || !(Live.Plan.IsBuilding() || Live.Plan.IsReady()) || !OnMark(Live.MapCam.m_pSelectedObject) || !SameSelection())
    {
        return "";
    }
    return CourseWord;
}

public function string EnterLabel()
{
    local string Label;
    Label = PrimaryLabel();
    return Label != "" ? Repl(AcceptPattern, "{0}", Label) : "";
}

// ---- the controller bar (design 4.2: Y and A, kept as the director's KeepPadB keeps B) -------------------------------

// The camera can rewrite the game's A label and hide Y on every frame, even when the
// selection has not changed. Check the borrowed labels after the camera update
// in DrawMap. Write only differences. In the Instant Travel tab the bar is the game's own.
public function UpdatePads()
{
    local string Action;

    if (Live.MapPanel != PadPanel)
    {
        Pads[0].bTaken = FALSE;
        Pads[1].bTaken = FALSE;
        PadPanel = Live.MapPanel;
    }
    if (!Live.bPadInput || (Plan == EPlan.PL_Off && Live.TripViewState() == 0 && !Live.bPlanDue))
    {
        ReleasePad(0, "normal controls");
        ReleasePad(1, "normal controls");
        return;
    }
    if (!PadPanel.GetVariableBool("_root.bInitializeGalaxy"))
    {
        return;
    }
    if (Browsing())
    {
        Action = PrimaryLabel();
        WantPad(0, ZoomInWord, CanZoomIn());
        WantPad(1, Action, Action != "");
        return;
    }
    WantPad(0, ArriveWord, Plan == EPlan.PL_Off && Live.ArriveOffered());
    WantPad(1, "", FALSE);
}

// The bar's clip for a button, found as the movie's controller finds it (the director's PadClip).
public function string PadClip(BioSFPanel Panel, string Key)
{
    local string Mapped;

    Mapped = Panel.GetVariableString("_root.controller.m_ButtonMap." $ Key);
    if (Mapped != "A" && Mapped != "B" && Mapped != "X" && Mapped != "Y")
    {
        Mapped = Key;
    }
    return "_root.xControllerMC.Control" $ Mapped;
}

public function SetPadText(BioSFPanel Panel, string Key, string Text)
{
    local array<ASParams> Args;

    Args.Length = 2;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = Key;
    Args[1].Type = ASParamTypes.ASParam_String;
    Args[1].sVar = Text;
    Panel.InvokeMethodArgs("_root.controller.setButtonText", Args);
}

public function SetPadActive(BioSFPanel Panel, string Key, bool bShow)
{
    local array<ASParams> Args;

    Args.Length = 2;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = Key;
    Args[1].Type = ASParamTypes.ASParam_Boolean;
    Args[1].bVar = bShow;
    Panel.InvokeMethodArgs("_root.controller.setButtonActive", Args);
}

// The controller accepts localised text as well as a string id. Its own
// setButtonActive hides the text and dims the icon, including on an empty ring.
public function WantPad(int I, string Label, bool bShow)
{
    local string Clip;
    local string Text;
    local bool bVisible;
    local bool bChanged;

    Clip = PadClip(PadPanel, Pads[I].Key) $ ".Text";
    if (!PadPanel.IsAvailable(Clip))
    {
        return;
    }
    Text = PadPanel.GetVariableString(Clip $ ".TextInput.text");
    bVisible = PadPanel.GetVariableBool(Clip $ "._visible");
    bChanged = !Pads[I].bTaken || Pads[I].Wanted != Label || Pads[I].bWantShown != bShow;
    if (!Pads[I].bTaken)
    {
        Pads[I].bTaken = TRUE;
        Pads[I].SavedText = Text;
        Pads[I].Rewrites = 0;
        Pads[I].Reshows = 0;
    }
    else if (Text != Pads[I].ReadBack)
    {
        Pads[I].SavedText = Text;
        Pads[I].Rewrites++;
    }
    if (Label != "" && Label != Text)
    {
        SetPadText(PadPanel, Pads[I].Key, Label);
        Text = Label;
    }
    if (bVisible != bShow)
    {
        SetPadActive(PadPanel, Pads[I].Key, bShow);
        Pads[I].Reshows++;
    }
    Pads[I].Wanted = Label;
    Pads[I].bWantShown = bShow;
    Pads[I].ReadBack = Text;
    if (bChanged)
    {
        PlanLog("pad " $ Pads[I].Key $ ": " $ (bShow ? Label : "hidden"));
    }
}

// Pad I back as the game would have it now, only while it still holds what plan mode wrote: Y the game's Scan over an
// unscanned object, else off (the game's updateControllerButton with no text); A the word the game last wrote on it
// (WantPad). A button the game wrote since our last check is left as it wrote it.
public function ReleasePad(int I, string Why)
{
    local BioSFPanel Panel;
    local Actor Selected;
    local string Clip;
    local string NowText;

    if (!Pads[I].bTaken)
    {
        return;
    }
    Pads[I].bTaken = FALSE;
    Panel = PadPanel;
    if (!IsLivePanel(Panel))
    {
        return;
    }
    Clip = PadClip(Panel, Pads[I].Key) $ ".Text";
    if (!Panel.IsAvailable(Clip))
    {
        return;
    }
    NowText = Panel.GetVariableString(Clip $ ".TextInput.text");
    if (NowText != Pads[I].ReadBack)
    {
        PlanLog("pad " $ Pads[I].Key $ " left as the game wrote it ('" $ NowText $ "', " $ Why $ ")");
        return;
    }
    Selected = Live.MapCam != None ? Live.MapCam.m_pSelectedObject : None;
    if (Pads[I].Key == "Y")
    {
        if (Live.MapLevel == 3 && Selected != None && Selected.bHidden && !Selected.bDeleteMe)
        {
            SetPadText(Panel, "Y", PadScanId);
            SetPadActive(Panel, "Y", TRUE);
        }
        else
        {
            SetPadActive(Panel, "Y", FALSE);
        }
    }
    else
    {
        SetPadText(Panel, "A", Pads[I].SavedText);
        SetPadActive(Panel, "A", Selected != None && !Selected.bHidden && !Selected.bDeleteMe
            && !Selected.bStatic && !Selected.bTickIsDisabled);
    }
    PlanLog("pad " $ Pads[I].Key $ " given back (" $ Why $ "; " $ Pads[I].Rewrites $ " writes over the game's)");
}

// ---- the tabs and the two side buttons ----------------------------------------------------------------------------

public function UpdateButtons(float DeltaTime)
{
    local int I;
    local bool bMouse;

    if (ButtonPanel != Live.MapPanel)
    {
        for (I = 0; I < Buttons.Length; I++)
        {
            SetButton(I, EPlanButton.PK_None);
            Buttons[I].Attaches = 0;
            Buttons[I].RetryAt = 0.0;
        }
        SetIcons(EViewClip.VC_None);
        IconTries = 0;
        ButtonPanel = Live.MapPanel;
    }
    bMouse = !Live.bPadInput && Live.bPointerLive && ButtonPanel != None;
    if (bMouse && Live.bMapSettled && Browsing() && CanZoomIn())
    {
        UpdateButton(0, ZoomInWord, Live.SideHover == 0, DeltaTime);
    }
    else
    {
        HideButton(0, !bMouse || !Live.bMapSettled);
    }
    if (bMouse && Live.bMapSettled && Browsing() && Live.MapLevel > 1)
    {
        UpdateButton(1, ZoomOutWord, Live.SideHover == 1, DeltaTime);
    }
    else if (bMouse && Plan == EPlan.PL_Off && Live.TripViewState() != 0 && Live.ArriveOffered())
    {
        UpdateButton(1, Live.Keys.Has('R') ? WithKey(ArriveWord, "R") : ArriveWord, Live.SideHover == 1, DeltaTime);
    }
    else
    {
        HideButton(1, TRUE);
    }
    UpdateTabs(DeltaTime);
}

// The lit tab is gold (Live Travel) or blue (Instant Travel) with white words, the other one dimmed; it names its key
// where the keyboard has one, and the controller's LB and RB stand beside the two.
public function UpdateTabs(float DeltaTime)
{
    local int I;
    local bool bLit;
    local bool bCan;
    local string Label;

    if (ButtonPanel == None || !Live.Tabs.Visible())
    {
        HideButton(2, TRUE);
        HideButton(3, TRUE);
        SetIcons(EViewClip.VC_Hidden);
        LastHover = -1;
        return;
    }
    for (I = 2; I <= 3; I++)
    {
        bLit = (I == 3) == (Live.Tabs.Tab == ELiveTab.TB_Live);
        bCan = I == 2 || Live.Tabs.LiveOffered();
        Label = I == 2 ? InstantWord : LiveWord;
        if (!bLit && bCan && !Live.bPadInput && Live.Keys.Has('F'))
        {
            Label = WithKey(Label, "F");
        }
        UpdateButton(I, Label, bLit && I == 3, DeltaTime);
        SetTone(I, bLit ? 100.0 : (!bCan ? OffAlpha : (Live.SideHover == I ? HoverAlpha : IdleAlpha)),
            bLit ? LitInk : PlainInk);
        if (!bLit && bCan && Live.SideHover == I && LastHover != I && Live.MapHandler != None)
        {
            Live.MapHandler.PlayGuiSoundString(HoverSound);
        }
    }
    LastHover = Live.SideHover;
    SetIcons(Live.bPadInput ? EViewClip.VC_Shown : EViewClip.VC_Hidden);
}

// A tab's strength and the colour of its words, written on a change only.
public function SetTone(int I, float Alpha, int Ink)
{
    if (Buttons[I].State == EPlanButton.PK_None || !IsLivePanel(ButtonPanel))
    {
        return;
    }
    if (Buttons[I].Alpha != Alpha)
    {
        ButtonPanel.SetVariableFloat(ButtonPath(I) $ "._alpha", Alpha);
        Buttons[I].Alpha = Alpha;
    }
    if (Buttons[I].Ink != Ink)
    {
        ButtonPanel.SetVariableInt(ButtonPath(I) $ ".backBtn.buttonText.text.textColor", Ink);
        Buttons[I].Ink = Ink;
    }
}

// The only writer of IconState: the LB and RB pictures beside the tabs, together. None: not in the movie, tried at most
// ButtonAttachTries times in each opening.
public function SetIcons(EViewClip NewState)
{
    local BioSFPanel Panel;
    local int I;

    if (NewState == IconState)
    {
        return;
    }
    Panel = IsLivePanel(ButtonPanel) ? ButtonPanel : None;
    if (NewState == EViewClip.VC_None || Panel == None)
    {
        for (I = 0; Panel != None && I < IconNames.Length; I++)
        {
            // Hidden first: removeMovieClip does nothing at a depth over 1048575.
            if (Panel.IsAvailable("_root." $ IconNames[I]))
            {
                Panel.SetClipVisibility("_root." $ IconNames[I], FALSE);
                Panel.InvokeMethod("_root." $ IconNames[I] $ ".removeMovieClip");
            }
        }
        IconState = EViewClip.VC_None;
        return;
    }
    if (IconState == EViewClip.VC_None)
    {
        if (NewState != EViewClip.VC_Shown || !Panel.bInitialized || IconTries >= ButtonAttachTries)
        {
            return;
        }
        IconTries++;
        for (I = 0; I < IconNames.Length; I++)
        {
            if (!AttachIcon(I, Panel))
            {
                return;
            }
        }
    }
    for (I = 0; I < IconNames.Length; I++)
    {
        Panel.SetClipVisibility("_root." $ IconNames[I], NewState == EViewClip.VC_Shown);
    }
    IconState = NewState;
}

// One picture, scaled to IconSize and placed by its middle, where the console library has its origin.
public function bool AttachIcon(int I, BioSFPanel Panel)
{
    local array<ASParams> Args;
    local string Path;
    local float Tall;
    local float Wide;

    Path = "_root." $ IconNames[I];
    Args.Length = 3;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = IconSymbols[I];
    Args[1].Type = ASParamTypes.ASParam_String;
    Args[1].sVar = IconNames[I];
    Args[2].Type = ASParamTypes.ASParam_Integer;
    Args[2].nVar = 1500010 + I;
    if (!Panel.IsAvailable(Path))
    {
        Panel.InvokeMethodArgs("_root.attachMovie", Args);
    }
    if (!Panel.IsAvailable(Path) || Panel.GetVariableString(Path $ "._name") != IconNames[I])
    {
        PlanLog("the picture " $ IconSymbols[I] $ " is not in the map's movie (try " $ IconTries $ ")");
        return FALSE;
    }
    Panel.SetClipVisibility(Path, FALSE);
    Tall = Panel.GetVariableFloat(Path $ "._height");
    Wide = Panel.GetVariableFloat(Path $ "._width");
    if (Tall > 0.0)
    {
        Panel.SetVariableFloat(Path $ "._xscale", 100.0 * IconSize / Tall);
        Panel.SetVariableFloat(Path $ "._yscale", 100.0 * IconSize / Tall);
        Wide *= IconSize / Tall;
    }
    Panel.SetClipLocation(Path, IconX[I], IconY);
    PlanLog("the picture " $ IconSymbols[I] $ " is on the map: " $ Wide $ " wide, native height " $ Tall);
    return TRUE;
}

public function UpdateButton(int I, string Label, bool bHover, float DeltaTime)
{
    local BioSFPanel Panel;

    Panel = ButtonPanel;
    EnsureButton(I, Panel);
    if (Buttons[I].State == EPlanButton.PK_None)
    {
        return;
    }
    SetButtonLabel(I, Panel, Label);
    if (bHover && IsButtonShown(I))
    {
        SetButton(I, EPlanButton.PK_Hover);
    }
    else if (Buttons[I].State == EPlanButton.PK_Hover)
    {
        SetButton(I, EPlanButton.PK_Shrinking);
    }
    else if (Buttons[I].State == EPlanButton.PK_Shrinking)
    {
        Buttons[I].ShrinkTime += DeltaTime;
        if (Buttons[I].ShrinkTime >= ButtonShrinkTime
            || Panel.GetVariableInt(ButtonPath(I) $ ".backBtn._currentframe") >= ButtonMouseOffFrame)
        {
            SetButton(I, EPlanButton.PK_Shown);
        }
    }
    else
    {
        SetButton(I, EPlanButton.PK_Shown);
    }
}

public function string ButtonPath(int I)
{
    return "_root." $ Buttons[I].ClipName;
}

public function bool IsButtonShown(int I)
{
    return Buttons[I].State == EPlanButton.PK_Shown || Buttons[I].State == EPlanButton.PK_Hover
        || Buttons[I].State == EPlanButton.PK_Shrinking;
}

// The clip in a new movie, after its first try failed at most ButtonAttachTries times, ButtonAttachDelay apart.
public function EnsureButton(int I, BioSFPanel Panel)
{
    if (Buttons[I].State != EPlanButton.PK_None && !Panel.IsAvailable(ButtonPath(I)))
    {
        PlanLog("the button " $ ButtonPath(I) $ " left the map's movie");
        SetButton(I, EPlanButton.PK_None);
    }
    if (Buttons[I].State != EPlanButton.PK_None || !Panel.bInitialized || Buttons[I].Attaches >= ButtonAttachTries
        || Live.Director.WorldInfo.RealTimeSeconds < Buttons[I].RetryAt)
    {
        return;
    }
    Buttons[I].Attaches++;
    Buttons[I].RetryAt = Live.Director.WorldInfo.RealTimeSeconds + ButtonAttachDelay;
    SetButton(I, EPlanButton.PK_Hidden);
}

public function HideButton(int I, bool bInstant)
{
    if (Buttons[I].State == EPlanButton.PK_None)
    {
        return;
    }
    SetButton(I, bInstant ? EPlanButton.PK_Hidden : EPlanButton.PK_FadingOut);
}

// The only writer of a side button state, with the movie calls of each change (the director's SetEnterButton): every call goes to
// ButtonPanel, and only while the game still runs it; else the state drops to none with no call.
public function SetButton(int I, EPlanButton NewState)
{
    local BioSFPanel Panel;
    local EPlanButton OldState;

    if (NewState == Buttons[I].State)
    {
        return;
    }
    OldState = Buttons[I].State;
    Panel = IsLivePanel(ButtonPanel) ? ButtonPanel : None;
    if (NewState == EPlanButton.PK_None || Panel == None)
    {
        if (Panel != None && OldState != EPlanButton.PK_Hidden && Panel.IsAvailable(ButtonPath(I)))
        {
            Panel.SetClipVisibility(ButtonPath(I), FALSE);
        }
        Buttons[I].State = EPlanButton.PK_None;
        Buttons[I].Label = "";
        Buttons[I].Widen = 1.0;
        Buttons[I].ShrinkTime = 0.0;
        return;
    }
    if (OldState == EPlanButton.PK_None)
    {
        if (NewState == EPlanButton.PK_Hidden && AttachButton(I, Panel))
        {
            Buttons[I].State = EPlanButton.PK_Hidden;
        }
        return;
    }
    if (NewState == EPlanButton.PK_Hidden)
    {
        Panel.SetClipVisibility(ButtonPath(I), FALSE);
    }
    else if (NewState == EPlanButton.PK_FadingOut)
    {
        if (OldState == EPlanButton.PK_Hidden)
        {
            return;
        }
        Panel.GotoLabelAndPlay(ButtonPath(I), "fadeOut");
    }
    else if (NewState == EPlanButton.PK_Shown)
    {
        if (OldState == EPlanButton.PK_Hidden || OldState == EPlanButton.PK_FadingOut)
        {
            ShowButton(I, Panel);
        }
        else
        {
            Panel.GotoLabelAndStop(ButtonPath(I) $ ".backBtn", "normal");
            RestoreButtonLabel(I, Panel);
        }
    }
    else if (NewState == EPlanButton.PK_Hover)
    {
        if (OldState == EPlanButton.PK_Hidden || OldState == EPlanButton.PK_FadingOut)
        {
            ShowButton(I, Panel);
        }
        Panel.GotoLabelAndPlay(ButtonPath(I) $ ".backBtn", "grow");
        if (I < 2 && OldState != EPlanButton.PK_Shrinking && Live.MapHandler != None)
        {
            Live.MapHandler.PlayGuiSoundString(HoverSound);
        }
    }
    else if (NewState == EPlanButton.PK_Shrinking)
    {
        if (OldState != EPlanButton.PK_Hover)
        {
            return;
        }
        Panel.GotoLabelAndPlay(ButtonPath(I) $ ".backBtn", "shrink");
        Buttons[I].ShrinkTime = 0.0;
    }
    Buttons[I].State = NewState;
}

// _root.attachMovie(ButtonSymbol, Buttons[I].ClipName, Buttons[I].Depth), as the director's AttachEnterButton.
public function bool AttachButton(int I, BioSFPanel Panel)
{
    local array<ASParams> Args;
    local string Field;

    if (Buttons[I].ClipName == "")
    {
        return FALSE;
    }
    if (Panel.IsAvailable(ButtonPath(I)))
    {
        Panel.InvokeMethod(ButtonPath(I) $ ".removeMovieClip");
    }
    Args.Length = 3;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = ButtonSymbol;
    Args[1].Type = ASParamTypes.ASParam_String;
    Args[1].sVar = Buttons[I].ClipName;
    Args[2].Type = ASParamTypes.ASParam_Integer;
    Args[2].nVar = Buttons[I].Depth;
    Panel.InvokeMethodArgs("_root.attachMovie", Args);
    if (!Panel.IsAvailable(ButtonPath(I)) || Panel.GetVariableString(ButtonPath(I) $ "._name") != Buttons[I].ClipName)
    {
        if (Panel.IsAvailable(ButtonPath(I)))
        {
            Panel.InvokeMethod(ButtonPath(I) $ ".removeMovieClip");
        }
        if (Buttons[I].Attaches >= ButtonAttachTries)
        {
            PlanLog("_root.attachMovie(" $ ButtonSymbol $ ", " $ Buttons[I].ClipName $ ", " $ Buttons[I].Depth $ ") made no clip in "
                $ Buttons[I].Attaches $ " tries: no button in this map");
        }
        return FALSE;
    }
    Panel.SetClipVisibility(ButtonPath(I), FALSE);
    Field = ButtonPath(I) $ ".backBtn.buttonText.text";
    Buttons[I].FieldScale = Panel.GetVariableFloat(Field $ "._xscale");
    Buttons[I].FieldMid = Panel.GetVariableFloat(Field $ "._x") + Panel.GetVariableFloat(Field $ "._width") / 2.0;
    if (Buttons[I].FieldScale <= 0.0 || Buttons[I].FieldMid <= 0.0)
    {
        Buttons[I].FieldScale = ButtonFieldScale;
        Buttons[I].FieldMid = ButtonFieldMid;
    }
    Panel.SetVariableString(Field $ ".autoSize", "center");
    Buttons[I].TextY = Panel.GetVariableFloat(ButtonPath(I) $ ".backBtn.buttonText._y");
    Buttons[I].TextScale = Panel.GetVariableFloat(ButtonPath(I) $ ".backBtn.buttonText._yscale");
    Buttons[I].Label = "";
    Buttons[I].Widen = 1.0;
    Buttons[I].Alpha = 100.0;
    Buttons[I].Ink = 0;
    PlaceButton(I, Panel);
    PlanLog("the button " $ ButtonPath(I) $ " attached at depth " $ Buttons[I].Depth $ ", centre " $ Buttons[I].CentreX
        $ ", " $ Buttons[I].Y);
    return TRUE;
}

// The words of an upside down button the right way up: their clip mirrored about the art's middle.
public function FlipLabel(int I, BioSFPanel Panel)
{
    local string Words;

    if (!Buttons[I].bFlip || Buttons[I].TextScale <= 0.0)
    {
        return;
    }
    Words = ButtonPath(I) $ ".backBtn.buttonText";
    Panel.SetVariableFloat(Words $ "._yscale", -Buttons[I].TextScale);
    Panel.SetVariableFloat(Words $ "._y", ButtonArtHeight - Buttons[I].TextY);
}

public function ShowButton(int I, BioSFPanel Panel)
{
    PlaceButton(I, Panel);
    Panel.SetClipVisibility(ButtonPath(I), TRUE);
    Panel.GotoLabelAndStop(ButtonPath(I) $ ".backBtn", "normal");
    RestoreButtonLabel(I, Panel);
    Panel.GotoLabelAndPlay(ButtonPath(I), "fadeIn");
}

public function PlaceButton(int I, BioSFPanel Panel)
{
    Panel.SetVariableFloat(ButtonPath(I) $ "._xscale", 100.0 * Buttons[I].Widen);
    Panel.SetVariableFloat(ButtonPath(I) $ "._yscale", Buttons[I].bFlip ? -ButtonYScale : ButtonYScale);
    Panel.SetClipLocation(ButtonPath(I), ButtonX(I), Buttons[I].Y);
}

// The clip's x: its origin is the art's right edge.
public function float ButtonX(int I)
{
    return Buttons[I].CentreX - Buttons[I].Widen * (ButtonArtLeft + ButtonArtWidth / 2.0);
}

public function SetButtonLabel(int I, BioSFPanel Panel, string Label)
{
    if (Label != Buttons[I].Label && Buttons[I].State != EPlanButton.PK_None)
    {
        LayoutButtonLabel(I, Panel, Label);
    }
}

// As the director's LayoutEnterLabel: plain text, autoSize, a long word widens the art up to ButtonMaxWiden (never a
// tab's, whose neighbour touches it), then narrows its letters.
public function LayoutButtonLabel(int I, BioSFPanel Panel, string Label)
{
    local string Field;
    local float Width;
    local float Widen;
    local float Fit;

    Field = ButtonPath(I) $ ".backBtn.buttonText.text";
    Panel.SetVariableString(Field $ ".text", Label);
    Width = Panel.GetVariableFloat(Field $ ".textWidth") * Buttons[I].FieldScale / 100.0;
    Fit = ButtonLabelRoom > 0.0 ? FMax(Width / ButtonLabelRoom, 1.0) : 1.0;
    Widen = I >= 2 ? 1.0 : FMin(Fit, FMax(ButtonMaxWiden, 1.0));
    Panel.SetVariableFloat(Field $ "._xscale", Buttons[I].FieldScale / Fit);
    Panel.SetVariableFloat(Field $ "._x", Buttons[I].FieldMid - Panel.GetVariableFloat(Field $ "._width") / 2.0);
    Buttons[I].Label = Label;
    if (Widen != Buttons[I].Widen)
    {
        PlanLog(ButtonPath(I) $ ": '" $ Label $ "' is " $ Width $ " units wide, art widened " $ Widen $ " times");
        Buttons[I].Widen = Widen;
        PlaceButton(I, Panel);
    }
}

public function RestoreButtonLabel(int I, BioSFPanel Panel)
{
    if (Buttons[I].Label != "" && Panel.GetVariableString(ButtonPath(I) $ ".backBtn.buttonText.text.text") != Buttons[I].Label)
    {
        LayoutButtonLabel(I, Panel, Buttons[I].Label);
    }
    FlipLabel(I, Panel);
    Buttons[I].Ink = 0;
}

// The art in stage units while it is drawn (the director's arrow tests it every frame).
public function bool ButtonRect(int I, out float Left, out float Top, out float Width, out float Height)
{
    if (I < 0 || I >= Buttons.Length || !IsButtonShown(I))
    {
        return FALSE;
    }
    Left = ButtonX(I) + Buttons[I].Widen * ButtonArtLeft;
    Top = Buttons[I].bFlip ? Buttons[I].Y - ButtonYScale / 100.0 * (ButtonArtTop + ButtonArtHeight)
        : Buttons[I].Y + ButtonYScale / 100.0 * ButtonArtTop;
    Width = Buttons[I].Widen * ButtonArtWidth;
    Height = ButtonYScale / 100.0 * ButtonArtHeight;
    return TRUE;
}

// ---- the banners (design 4.7: PlanetName clones, as the relay's) ---------------------------------------------------

public function string ClipPath(int I)
{
    return "_root." $ Clips[I].Name;
}

// The clips' panel is the map's: a new one drops them (out of the old movie while it still runs).
public function BindClips(BioSFPanel Panel)
{
    local int I;

    if (Panel == ClipPanel)
    {
        return;
    }
    for (I = 0; I < Clips.Length; I++)
    {
        SetClip(I, EViewClip.VC_None);
    }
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

// Clip I in the movie with Text on Frame.
public function WantClip(int I, int Frame, string Text)
{
    if (ClipPanel == None)
    {
        return;
    }
    if (Clips[I].State != EViewClip.VC_None && !ClipPanel.IsAvailable(ClipPath(I)))
    {
        PlanLog(ClipPath(I) $ " left the map's movie");
        SetClip(I, EViewClip.VC_None);
    }
    if (Clips[I].State == EViewClip.VC_None)
    {
        SetClip(I, EViewClip.VC_Hidden);
    }
    if (Clips[I].State != EViewClip.VC_None && (Frame != Clips[I].Frame || Text != Clips[I].Text))
    {
        ApplyClip(ClipPanel, I, Frame, Text);
    }
}

// The only writer of a clip's state, with its movie calls, made only on ClipPanel while the game still runs it.
public function SetClip(int I, EViewClip NewState)
{
    local BioSFPanel Panel;
    local EViewClip OldState;

    OldState = Clips[I].State;
    if (NewState == OldState)
    {
        return;
    }
    Panel = IsLivePanel(ClipPanel) ? ClipPanel : None;
    if (OldState == EViewClip.VC_None && Panel == None)
    {
        return;
    }
    if (NewState == EViewClip.VC_None || Panel == None)
    {
        if (Panel != None && Panel.IsAvailable(ClipPath(I)))
        {
            Panel.InvokeMethod(ClipPath(I) $ ".removeMovieClip");
        }
        Clips[I].State = EViewClip.VC_None;
        Clips[I].Frame = 0;
        Clips[I].Text = "";
        return;
    }
    if (OldState == EViewClip.VC_None)
    {
        if (NewState == EViewClip.VC_Hidden && AttachClip(Panel, I))
        {
            Clips[I].State = EViewClip.VC_Hidden;
            PlanLog(ClipPath(I) $ " attached at depth " $ Clips[I].Depth);
        }
        return;
    }
    if (NewState == EViewClip.VC_Shown && Clips[I].Frame == 0)
    {
        return;
    }
    Panel.SetClipVisibility(ClipPath(I), NewState == EViewClip.VC_Shown);
    Clips[I].State = NewState;
}

public function HideClip(int I)
{
    if (Clips[I].State == EViewClip.VC_Shown)
    {
        SetClip(I, EViewClip.VC_Hidden);
    }
}

// _root.attachMovie("PlanetName", Name, Depth), as the relay's banners.
public function bool AttachClip(BioSFPanel Panel, int I)
{
    local array<ASParams> Args;
    local string Path;

    if (!Panel.bInitialized || Clips[I].Attaches >= ClipAttachTries
        || Live.Director.WorldInfo.RealTimeSeconds < Clips[I].NextAttachTime)
    {
        return FALSE;
    }
    Clips[I].Attaches = Clips[I].Attaches + 1;
    Clips[I].NextAttachTime = Live.Director.WorldInfo.RealTimeSeconds + ClipAttachDelay;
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
            PlanLog("_root.attachMovie(PlanetName, " $ Clips[I].Name $ ", " $ Clips[I].Depth $ ") made no clip in "
                $ Clips[I].Attaches $ " tries");
        }
        return FALSE;
    }
    Clips[I].Attaches = 0;
    Clips[I].NextAttachTime = 0.0;
    Panel.SetClipVisibility(Path, FALSE);
    Panel.SetVariableFloat(Path $ "._xscale", ClipScale);
    Panel.SetVariableFloat(Path $ "._yscale", ClipScale);
    Clips[I].Frame = 0;
    Clips[I].Text = "";
    return TRUE;
}

// The banner in the movie's own order (the relay's ApplyClip): frame 3 the blue box alone, frames 4 and 5 the text under
// a bar.
public function ApplyClip(BioSFPanel Panel, int I, int Frame, string Text)
{
    local string Path;
    local string Field;
    local int Banner;
    local float TextWidth;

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
    Panel.SetVariableFloat(Field $ "._xscale", 100.0);
    TextWidth = Panel.GetVariableFloat(Field $ "._width");
    if (TextWidth > 476.0)
    {
        Panel.SetVariableFloat(Field $ "._xscale", 100.0 * 476.0 / TextWidth);
    }
    Banner = Clamp(int((TextWidth - 156.0) / 64.0 + 1.0), 1, 5);
    if (Frame == 3)
    {
        Panel.SetClipVisibility(Path $ ".PlanetNameBackGround", FALSE);
        Panel.GotoFrameAndStop(Path $ ".PlanetNameBackGround2", Banner);
    }
    else
    {
        Panel.GotoFrameAndStop(Path $ ".PlanetNameBackGround", Banner);
    }
    Clips[I].Frame = Frame;
    Clips[I].Text = Text;
    Clips[I].Box = (222.0 + 64.0 * float(Banner - 1)) * ClipScale / 100.0;
}

// A map point (offset from the star) on the cursor's plane, as the director's LivePlanePoint.
public function bool MapPoint(Vector Offset, out Vector World)
{
    local Rotator Plane;
    local Vector X;
    local Vector Y;
    local Vector Z;

    if (Live.MapCam == None || Live.MapCam.m_pCenterObject == None)
    {
        return FALSE;
    }
    Plane.Yaw = Live.MapCam.m_pov.Rotation.Yaw;
    Plane.Pitch = int(Live.MapCam.m_fPlanarPitch);
    GetAxes(Plane, X, Y, Z);
    World = Live.MapCam.m_pCenterObject.Location;
    World.X += Offset.X;
    World.Y += Offset.Y;
    if (Abs(Z.Z) > 0.01)
    {
        World.Z = Live.MapCam.m_pCenterObject.Location.Z - (Z.X * Offset.X + Z.Y * Offset.Y) / Z.Z;
    }
    return TRUE;
}

// A world point in stage units; FALSE behind the camera (the relay's ToStage).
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
    PC = Live.Director.GetALocalPlayerController();
    if (PC == None)
    {
        return TRUE;
    }
    PC.GetPlayerViewPoint(ViewLocation, ViewRotation);
    return ((World - ViewLocation) Dot Vector(ViewRotation)) > 0.0;
}

// Drawn every frame while the map draws (the director's DrawMap): the line under the pick, the trip's box, the ring and
// the route preview.
public function DrawMap(Canvas C)
{
    local BioSFPanel Panel;

    if (Live == None || Live.Director == None || C == None)
    {
        return;
    }
    // The map can close after the tick that saw it (the HUD draws once more): never a call on a panel on its way out.
    Panel = Live.MapPanel;
    if (!IsLivePanel(Panel))
    {
        return;
    }
    UpdatePads();
    BindClips(Panel);
    PlaceLine(C, Panel);
    PlaceBox(Panel);
    DotsDrawn = 0;
    if (C.SizeX <= 0 || C.SizeY <= 0)
    {
        return;
    }
    if (Live.MovingChart != None)
    {
        Live.MovingChart.Draw(Live, C);
    }
    DrawDots(C);
    DrawRouteLinks(C);
    DrawPick(C);
}

// The banner the map itself draws for Item: its place, frame and scale. The map gives its clips PlanetName0 to n-1 to the
// objects of m_pScaleformObjects in order, and keeps the ones it does not draw far off the stage (the relay's
// MainNativeBanner).
public function bool NativeBanner(BioSFPanel Panel, Actor Item, out float X, out float Y, out int Frame, out float Scale)
{
    local string Path;
    local int K;

    for (K = 0; K < Live.MapCam.m_pScaleformObjects.Length; K++)
    {
        Path = "_root.PlanetName" $ K;
        if (Live.MapCam.m_pScaleformObjects[K] != Item || !Panel.IsAvailable(Path) || !Panel.GetVariableBool(Path $ "._visible"))
        {
            continue;
        }
        X = Panel.GetVariableFloat(Path $ "._x");
        if (Abs(X) >= OffStage)
        {
            continue;
        }
        Y = Panel.GetVariableFloat(Path $ "._y");
        Frame = Panel.GetVariableInt(Path $ "._currentframe");
        Scale = Panel.GetVariableFloat(Path $ "._xscale");
        return TRUE;
    }
    return FALSE;
}

// The line in the blue strip right under the picked place's name, where the map hangs a mission's name
// (Live.LineWorld has the mission lines leave that row free), or under our "Mass Relay" there. Without a banner of the
// map's (the relay in system view, an unscanned planet) it hangs from the place itself.
public function PlaceLine(Canvas C, BioSFPanel Panel)
{
    local Vector World;
    local float X;
    local float Y;
    local float Scale;
    local int Frame;
    local Vector2D Under;

    if (EtaText == "" || !Browsing() || !Live.bMapSettled || bKept || FocusTarget == None || Live.MapCam == None
        || Live.MapCam.m_pCenterObject == None)
    {
        HideClip(0);
        return;
    }
    if (Live.bLineStack && Live.LineWorld != 0)
    {
        X = Live.LineX;
        Y = Live.LineY;
        Frame = Live.LineFrame;
        Scale = Live.LineScale;
    }
    else if (bFocusRelay || !NativeBanner(Panel, FocusTarget, X, Y, Frame, Scale))
    {
        Frame = 4;
        Scale = ClipScale;
        if (!MapPoint(bFocusRelay ? Live.PreviewOffset : (FocusTarget.Location - Live.MapCam.m_pCenterObject.Location), World)
            || !ToStage(C, World, X, Y))
        {
            HideClip(0);
            return;
        }
    }
    WantClip(0, BoxFrame, EtaText);
    if (Clips[0].State == EViewClip.VC_None || Clips[0].Frame == 0)
    {
        return;
    }
    Under = UnderFrame[Clamp(Frame, 1, UnderFrame.Length) - 1];
    if (bFocusRelay && !(Live.bLineStack && Live.LineWorld != 0))
    {
        Under = UnderRelay;
    }
    Panel.SetClipLocation(ClipPath(0), float(int(X + Under.X * Scale / 100.0)), float(int(Y + Under.Y * Scale / 100.0)));
    SetClip(0, EViewClip.VC_Shown);
}

// Under the tabs, one box for the whole flight: the place and the time left. The same box shows a course still to be set
// to a place that is out of view (bKept).
public function PlaceBox(BioSFPanel Panel)
{
    local string Text;

    if (bLeftWanted)
    {
        Text = LeftText;
    }
    else if (bKept && Browsing() && Live.bMapSettled && EtaText != "")
    {
        Text = BoxText(MarkName, Live.Plan != None && Live.Plan.IsReady() ? TimeText(Live.PlanSeconds()) : EtaText);
    }
    if (Text == "" || !Live.Tabs.Visible())
    {
        HideClip(1);
        return;
    }
    WantClip(1, BoxFrame, Text);
    if (Clips[1].State == EViewClip.VC_None || Clips[1].Frame == 0)
    {
        return;
    }
    Panel.SetClipLocation(ClipPath(1), float(int(LeftX - TextRight - Clips[1].Box / 2.0)), LeftY + TextUp);
    SetClip(1, EViewClip.VC_Shown);
}

// Near the eye plane Project can return an infinite or undefined coordinate.
// Require both coordinates in range before computing distances. Leave one screen
// of margin to draw paths that cross the edges of the view.
public function bool NearScreen(Canvas C, Vector P)
{
    return P.X > -float(C.SizeX) && P.X < 2.0 * float(C.SizeX)
        && P.Y > -float(C.SizeY) && P.Y < 2.0 * float(C.SizeY);
}

public function bool OnScreen(Canvas C, float X, float Y)
{
    return X >= 0.0 && X <= float(C.SizeX) && Y >= 0.0 && Y <= float(C.SizeY);
}

// The same bow and time as the ship. Use the actual actors so map mods can move them.
// During a flight only the remaining arc stays lit. In planning, highlight every relay
// link at galaxy view and the local faster-than-light legs at cluster view.
public function DrawRouteLinks(Canvas C)
{
    local GalaxyMapNormandyCourse Route;
    local Actor A;
    local Actor B;
    local Vector P;
    local Vector W;
    local Vector Q;
    local Vector Start;
    local Vector D;
    local float F;
    local float Px;
    local float Space;
    local float S;
    local float Remaining;
    local int N;
    local int L;
    local int I;
    local bool bGalaxy;
    local bool bFlying;

    if (!Live.bMapSettled || Live.MapCam == None || (Live.MapLevel != 1 && Live.MapLevel != 2))
    {
        return;
    }
    bFlying = Live.InTransit();
    Route = GalaxyMapNormandyCourse(bFlying ? Live.Trip : Live.Plan);
    if (Route == None || !Route.IsReady() || (!bFlying && Plan != EPlan.PL_Marked))
    {
        return;
    }
    bGalaxy = Live.MapLevel == 1;
    Px = FMax(0.5, float(C.SizeY) / 1080.0);
    Space = FMax(3.0, DotSpacing * Px);
    for (L = 0; L < Route.Legs.Length; L++)
    {
        if ((bFlying && L != Live.Leg) || Route.Legs[L].Kind != (bGalaxy ? 4 : 3)
            || (!bGalaxy && Route.Legs[L].FromCode / 10000 != Live.Navigation.ClusterNumber()))
        {
            continue;
        }
        A = Live.Navigation.FindPlace(Route.Legs[L].FromCode, bGalaxy, TRUE);
        B = Live.Navigation.FindPlace(Route.Legs[L].ToCode, bGalaxy, TRUE);
        if (A == None || B == None)
        {
            continue;
        }
        Start = A.Location;
        D = B.Location - A.Location;
        D.Z = 0.0;
        P = C.Project(A.Location);
        Q = C.Project(B.Location);
        if (!NearScreen(C, P) || !NearScreen(C, Q))
        {
            continue;
        }
        N = Clamp(Round(VSize2D(Q - P) / Space), 4, 240);
        Remaining = bFlying ? Live.Smooth(Live.LegFraction()) : 0.0;
        S = (Live.Director.WorldInfo.RealTimeSeconds * DotDrift * Px) % Space / Space;
        for (I = 0; I < N && DotsDrawn < FrameDotLimit; I++)
        {
            F = (float(I) + S) / float(N);
            if (F < FMax(Remaining, 0.06) || F > 0.94)
            {
                continue;
            }
            W = Route.BowPoint(Start, Start + D, 0.081 * VSize(D), F);
            W.Z = Lerp(A.Location.Z, B.Location.Z, F);
            P = C.Project(W);
            DrawDot(C, P.X, P.Y, FMax(2.0, float(Round(Px * DotSize))));
        }
        if (bFlying && Live.TransitScale > 0.0 && BracketRadius > 0.0)
        {
            // Derivative of the same quadratic the ship follows. Project a second point
            // on its plane to get the screen heading, including the camera's tilt.
            D += Route.Rot2(Route.Unit2(D), 90.0) * (0.324 * VSize(D) * (1.0 - 2.0 * Remaining));
            if (MapPoint(Live.TransitAt - Live.MapCam.m_pCenterObject.Location + D * 0.05, W))
            {
                P = C.Project(Live.TransitAt);
                Q = C.Project(W);
                if (NearScreen(C, Q))
                {
                    DrawLocator(C, P, Q - P, Px);
                }
            }
        }
    }
}

// In galaxy and cluster view the engines can disappear in the blue of the map.
// Leave the ship unobstructed. Two short arcs mark its sides and a point shows its heading.
public function DrawLocator(Canvas C, Vector Centre, Vector Forward, float Px)
{
    local Vector Right;
    local Vector A;
    local Vector B;
    local Vector Tip;
    local float Radius;
    local float Angle;
    local int Side;
    local int J;
    local int K;
    local int Width;
    local Color Ink;

    Forward.Z = 0.0;
    if (!OnScreen(C, Centre.X, Centre.Y) || !(VSize2D(Forward) >= 0.01))
    {
        return;
    }
    Forward = Normal(Forward);
    Right.X = -Forward.Y;
    Right.Y = Forward.X;
    Width = Clamp(Round(1.7 * Px), 1, 4);
    for (Side = -1; Side <= 1; Side += 2)
    {
        for (K = -1; K <= Width; K++)
        {
            Ink = K == -1 || K == Width ? Rim : Bracket;
            Radius = BracketRadius * Px * FClamp(Live.TransitScale, 0.75, 2.0) + K;
            for (J = -5; J <= 5; J++)
            {
                Angle = 0.12 * float(J);
                B = Centre + Radius * (Sin(Angle) * Forward + float(Side) * Cos(Angle) * Right);
                if (J > -5)
                {
                    C.Draw2DLine(A.X, A.Y, B.X, B.Y, Ink);
                }
                A = B;
            }
            Tip = Centre + Forward * (Radius + 6.0 * Px);
            B = Tip - Forward * (6.0 * Px) + Right * (float(Side) * 5.0 * Px);
            C.Draw2DLine(Tip.X, Tip.Y, B.X, B.Y, Ink);
        }
    }
}

// The ring: orange on the cursor's plane around the pick, and small and faint at the cursor itself while there is none.
// The game's own ring stays hidden, so the ring never stands beside the place it picked.
public function DrawPick(Canvas C)
{
    local Actor Item;
    local Vector World;
    local Vector Centre;
    local Vector P;
    local Vector Q;
    local Vector X;
    local Vector Y;
    local Vector A;
    local Vector B;
    local float Radius;
    local float Px;
    local float Scale;
    local float Angle;
    local int J;
    local int K;
    local Color Ink;

    if (!Browsing() || !Live.bMapSettled || Live.MapCam == None || Live.MapCam.m_pCenterObject == None
        || Live.MapCam.m_pCrossHairObject == None)
    {
        return;
    }
    Centre = Live.MapCam.m_pCenterObject.Location;
    Item = bKept ? None : FocusTarget;
    if (bFocusRelay)
    {
        World = Live.PreviewOffset;
        Radius = RelayRadius;
    }
    else if (Item != None)
    {
        World = Item.Location - Centre;
        Radius = Live.MapLevel == 3 ? PickRadius : WideRadius;
    }
    else
    {
        World = Live.MapCam.m_pCrossHairObject.Location - Centre;
        Radius = CursorRadius;
    }
    if (!MapPoint(World, A))
    {
        return;
    }
    P = C.Project(A);
    if (!OnScreen(C, P.X, P.Y))
    {
        return;
    }
    // One map unit along each axis of the plane, on the screen.
    MapPoint(World + vect(1,0,0), A);
    MapPoint(World + vect(0,1,0), B);
    X = C.Project(A) - P;
    Y = C.Project(B) - P;
    X.Z = 0.0;
    Y.Z = 0.0;
    Scale = FMax(VSize2D(X), VSize2D(Y));
    if (Scale <= 0.0001 || !NearScreen(C, P + X) || !NearScreen(C, P + Y))
    {
        return;
    }
    Px = FMax(0.5, float(C.SizeY) / StageHeight);
    for (K = -1; K <= 2; K++)
    {
        Ink = PickColor;
        Ink.A = K == -1 || K == 2 ? 70 : 255;
        if (Item == None && !bFocusRelay)
        {
            Ink.A = Ink.A / 2;
        }
        for (J = 0; J <= 48; J++)
        {
            Angle = 0.1308997 * float(J);
            Q = P + (X * Cos(Angle) + Y * Sin(Angle)) * ((Radius * Px + float(K)) / Scale);
            if (J > 0)
            {
                C.Draw2DLine(A.X, A.Y, Q.X, Q.Y, Ink);
            }
            A = Q;
        }
    }
}

// ---- the route preview (design 4.6: Canvas dots, no words) ---------------------------------------------------------

// The plan's points every DotSample map units, once per ready plan.
public function BuildDots(GalaxyMapNormandyRoute R)
{
    local Vector P;
    local int N;
    local int I;
    local int Hidden;

    DotRoute = R;
    DotPoints.Length = 0;
    DotHidden.Length = 0;
    N = Clamp(int(R.PlanLength / FMax(DotSample, 0.1)) + 1, 2, Max(DotMax, 2));
    for (I = 0; I < N; I++)
    {
        if (!R.ArcPoint(R.PlanLength * float(I) / float(N - 1), P))
        {
            break;
        }
        DotPoints.AddItem(P);
        if (R.InsideBody(P, DotGap))
        {
            DotHidden.AddItem(1);
            Hidden++;
        }
        else
        {
            DotHidden.AddItem(0);
        }
    }
    PlanLog("route preview to " $ MarkWorld $ ": " $ DotPoints.Length $ " points over " $ R.Tenth(R.PlanLength)
        $ " units, " $ Hidden $ " inside a body or the star");
}

// The dots: the points projected each frame, a dot every DotSpacing pixels along the projected line (at 1080p), moving
// along the route at DotDrift pixels a second; none inside a body, none behind the camera.
public function DrawDots(Canvas C)
{
    local PlayerController PC;
    local Vector ViewLocation;
    local Rotator ViewRotation;
    local Rotator Plane;
    local Vector ViewDir;
    local Vector Centre;
    local Vector AxisX;
    local Vector AxisY;
    local Vector AxisZ;
    local Vector World;
    local Vector A;
    local Vector B;
    local float Px;
    local float Spacing;
    local float Size;
    local float Next;
    local float L;
    local float T;
    local bool bPrevious;
    local int Used;
    local int Count;
    local int I;
    local int J;

    if (Plan != EPlan.PL_Marked || DotRoute == None || DotRoute != Live.Plan || DotPoints.Length < 2 || !MapSettled()
        || !Live.Navigation.AtSystem(MarkWorld)
        || Live.MapCam.m_pCenterObject == None)
    {
        return;
    }
    Centre = Live.MapCam.m_pCenterObject.Location;
    Plane.Yaw = Live.MapCam.m_pov.Rotation.Yaw;
    Plane.Pitch = int(Live.MapCam.m_fPlanarPitch);
    GetAxes(Plane, AxisX, AxisY, AxisZ);
    PC = Live.Director.GetALocalPlayerController();
    if (PC == None)
    {
        return;
    }
    PC.GetPlayerViewPoint(ViewLocation, ViewRotation);
    ViewDir = Vector(ViewRotation);
    Px = float(C.SizeY) / 1080.0;
    Spacing = FMax(DotSpacing * Px, 2.0);
    Size = FMax(1.0, float(Round(DotSize * Px)));
    // The first dot DotDrift pixels a second further along the line, so the dots flow from the ship to the mark.
    Next = (Live.Director.WorldInfo.RealTimeSeconds * DotDrift * Px) % Spacing;
    for (I = 0; I < DotPoints.Length && Used < FrameDotLimit; I++)
    {
        World = Centre;
        World.X += DotPoints[I].X;
        World.Y += DotPoints[I].Y;
        if (Abs(AxisZ.Z) > 0.01)
        {
            World.Z = Centre.Z - (AxisZ.X * DotPoints[I].X + AxisZ.Y * DotPoints[I].Y) / AxisZ.Z;
        }
        if (((World - ViewLocation) Dot ViewDir) <= 0.0)
        {
            bPrevious = FALSE;
            continue;
        }
        B = C.Project(World);
        if (!NearScreen(C, B))
        {
            bPrevious = FALSE;
            continue;
        }
        if (bPrevious)
        {
            // Only carry the distance to the next dot. A running total in pixels
            // can grow so large that adding Spacing never changes it. Bound the
            // work with an integer count even for hidden or off-screen samples.
            L = VSize2D(B - A);
            if (L > 0.0 && Next <= L)
            {
                Count = Min(FrameDotLimit - Used, 1 + int((L - Next) / Spacing));
                for (J = 0; J < Count; J++)
                {
                    T = (Next + float(J) * Spacing) / L;
                    if ((T < 0.5 ? DotHidden[I - 1] : DotHidden[I]) == 0)
                    {
                        DrawDot(C, A.X + (B.X - A.X) * T, A.Y + (B.Y - A.Y) * T, Size);
                    }
                }
                Used += Count;
                Next += float(Count) * Spacing;
            }
            Next = FMax(0.0, Next - L);
        }
        A = B;
        bPrevious = TRUE;
    }
}

// One soft dot of Size pixels: the middle rows full width, the first and last rows narrower.
public function DrawDot(Canvas C, float X, float Y, float Size)
{
    local float Top;
    local float Row;
    local float Inset;

    if (!OnScreen(C, X, Y) || !(Size >= 1.0 && Size <= 32.0) || DotsDrawn >= FrameDotLimit)
    {
        return;
    }
    Top = Y - Size / 2.0;
    for (Row = 0.0; Row < Size; Row += 1.0)
    {
        Inset = 0.0;
        if (Size >= 3.0 && (Row == 0.0 || Row >= Size - 1.0))
        {
            Inset = 1.0;
        }
        C.Draw2DLine(X - Size / 2.0 + Inset, Top + Row, X + Size / 2.0 - Inset, Top + Row, DotColor);
    }
    DotsDrawn++;
}

// ---- the debug calls (D11) -----------------------------------------------------------------------------------------

public function string Debug(int Command, int World)
{
    if (Command == 15 && World != 0 && Plan == EPlan.PL_Off)
    {
        Live.Tabs.SetTab(ELiveTab.TB_Live, "live_call LiveDebugMark");
        Open("live_call LiveDebugMark", 0, FALSE);
    }
    switch (Command)
    {
        case 14:
            Live.Tabs.TakeCommand(25);
            Live.Tabs.Follow(0.0);
            break;
        case 15:
            DebugMark(World, "live_call LiveDebugMark");
            break;
        case 16:
            TakeCommand(16);
            break;
        case 18:
            Confirm("live_call LiveDebugConfirm");
            break;
        default:
            break;
    }
    return StatusText();
}

public function string StatusText()
{
    local string S;
    local int I;

    S = Live.Tabs.StatusText() $ "; plan " $ PlanName(Plan) $ " (" $ PlanWhy $ ", " $ int(PlanAge) $ " s)";
    if (MarkWorld != 0)
    {
        S = S $ ", mark " $ MarkWorld $ " '" $ MarkName $ "' " $ (MarkActor != None ? string(MarkActor.Name) : "none")
            $ (bKept ? " kept" : "") $ ", may set course " $ CanConfirm();
    }
    S = S $ ", line '" $ EtaText $ "'; plan mode " $ (Live.PlanBlock == "" ? "can open" : ("blocked: " $ Live.PlanBlock))
        $ "; buttons";
    for (I = 0; I < Buttons.Length; I++)
    {
        S = S $ " " $ string(GetEnum(Enum'EPlanButton', Buttons[I].State)) $ " '" $ Buttons[I].Label $ "'";
    }
    return S $ "; pads Y " $ PadText(0) $ ", A " $ PadText(1) $ "; dots " $ DotPoints.Length $ " points, " $ DotsDrawn
        $ " drawn";
}

public function string PadText(int I)
{
    if (!Pads[I].bTaken)
    {
        return "the game's";
    }
    return Pads[I].Wanted $ (Pads[I].bWantShown ? " shown" : " hidden") $ " ('" $ Pads[I].ReadBack $ "', "
        $ Pads[I].Rewrites $ " rewrites, " $ Pads[I].Reshows $ " reshows)";
}

defaultproperties
{
    Clips = ({Name = "gmnPlanEta", Depth = 1042200}, {Name = "gmnTripLeft", Depth = 1042201})
    Pads = ({Key = "Y"}, {Key = "A"})
    PreviewDelay = 0.25
    EtaRound = 5.0
    Buttons = ({ClipName = "gmnZoomIn", Depth = 999001, CentreX = 390.0, Y = 655.1}, {ClipName = "gmnZoomOut", Depth = 999002, CentreX = 890.0, Y = 655.1}, {ClipName = "gmnTabInstant", Depth = 1500001, CentreX = 546.0, Y = 36.94, bFlip = TRUE}, {ClipName = "gmnTabLive", Depth = 1500002, CentreX = 734.0, Y = 36.94, bFlip = TRUE})
    LastHover = -1
    IdleAlpha = 66.0
    HoverAlpha = 90.0
    OffAlpha = 35.0
    LitInk = 16777215
    PlainInk = 6737151
    IconSymbols = ("xboxLBumper", "xboxRBumper")
    IconNames = ("gmnTabLB", "gmnTabRB")
    IconX = (436.0, 844.0)
    IconY = 22.0
    IconSize = 24.0
    ButtonSymbol = "backAnim"
    ButtonArtLeft = -188.0
    ButtonArtTop = 1.2
    ButtonArtWidth = 187.8
    ButtonArtHeight = 26.9
    ButtonYScale = 103.0
    ButtonFieldMid = 55.75
    ButtonFieldScale = 107.2
    ButtonLabelRoom = 135.0
    ButtonMaxWiden = 1.25
    ButtonShrinkTime = 1.0
    ButtonMouseOffFrame = 20
    ButtonAttachTries = 3
    ButtonAttachDelay = 1.0
    HoverSound = "PCMouseHover"
    ClipScale = 60.0
    StageWidth = 1280.0
    StageHeight = 720.0
    ClipAttachTries = 3
    ClipAttachDelay = 1.0
    BoxFrame = 3
    LeftX = 640.0
    LeftY = 49.0
    TextRight = 84.0
    TextUp = 34.0
    UnderFrame = ({X = 0.0, Y = 0.0}, {X = 0.0, Y = 0.0}, {X = 0.0, Y = 35.0}, {X = -33.0, Y = 46.0}, {X = -33.0, Y = 46.0})
    UnderRelay = {X = -33.0, Y = 110.5}
    OffStage = 5000.0
    PickRadius = 29.0
    RelayRadius = 36.0
    WideRadius = 26.0
    CursorRadius = 11.0
    KeptReach = 3.0
    KeptSeconds = 0.3
    PickColor = {R = 255, G = 120, B = 40, A = 255}
    BracketRadius = 34.0
    Bracket = {R = 255, G = 173, B = 64, A = 246}
    Rim = {R = 24, G = 15, B = 13, A = 181}
    DotSpacing = 8.0
    DotSize = 3.0
    DotDrift = 12.0
    DotGap = 4.0
    DotSample = 2.0
    DotMax = 600
    DotColor = {R = 255, G = 140, B = 30, A = 204}
    PadScanId = "$136916"
}
