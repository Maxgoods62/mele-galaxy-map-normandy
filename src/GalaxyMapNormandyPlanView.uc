Class GalaxyMapNormandyPlanView extends Object;

// Planning controls on the open galaxy map. Compiled with the live classes in
// GalaxyMapNormandy_NOR10.pcc and made by GalaxyMapNormandyLive (Init), which
// is the only caller, and it never names the director: the map's facts come through the live object's fields
// (GalaxyMapNormandyLiveBase), and the director follows PlanState for its own part (the gate G_Plan, the game's ring
// shown, the game's cursor speed and orbit clamp, no edge, the ship and the kept spot held, the key P row).
// What it owns: EPlan (SetPlan is its only writer), the mark and its plan (GalaxyMapNormandyLive.RequestPlan), the
// route summary and instructions under the title (copies of the native PlanetName box),
// the route preview (Canvas dots), the Destinations and Zoom Out buttons (copies of the game's Back button),
// and the controller bar's Y and A labels (X stays the game's Exit). Every way out of plan mode goes through
// SetPlan(PL_Off), which puts back what plan mode changed here; Leave and Gone also drop what a closed map took with it.
// Back climbs the map, then returns to the ship. The last mark survives a change of level.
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

// A full copy of the game's Back button. The two side buttons have independent animation
// and hit boxes. Travel can never take the place of Zoom Out under the mouse.
struct SideButton
{
    var string ClipName;
    var int Depth;
    var float CentreX;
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
    var float Alpha;
    var float LastY;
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
// Star and relay use the same centre actor, so distinguish the relay explicitly.
var transient Actor FocusTarget;
var transient bool bFocusRelay;
var transient float FocusAge;
var transient string FocusNotice;
var float PreviewDelay;
// The mark: the map actor, its world code, its name's string id and text. EtaShown counts
// how long the travel time has been visible. A new press after ConfirmDelay can start a trip.
var transient Actor MarkActor;
var transient int MarkWorld;
var transient bool bMarkRelay;
var transient int PreviewSystem;
var transient float PreviewClearance;
var transient int MarkNameRef;
var transient string MarkName;
var transient string EtaText;
var transient float EtaShown;
var transient bool bEtaDrawn;
var transient bool bEtaLogged;
// The bodies of the Normandy's system (GalaxyMapNormandyRoute.LoadSystem), to find a map actor's world code.
var transient GalaxyMapNormandyRoute Probe;
var transient int ProbeSys;
// The words, read once from the string table (ReadWords).
var transient bool bWordsRead;
var transient string PlanWord;
var transient string CloseWord;
var transient string CourseWord;
var transient string ClusterWord;
var transient string SystemWord;
var transient string ZoomWord;
var transient string ShortcutPattern;
var transient string AcceptPattern;
var transient string DestinationHint;
var transient string PointerHint;
var transient string RoutePattern;
var transient string SystemHint;
var transient string ClusterHint;
var transient string HereWord;
var transient string LockedWord;
var transient string ScanFirstWord;
var transient string TravelPattern;
var transient string LeftPattern;
var transient string ClockPattern;
var transient string SecondsPattern;
var transient string NoRouteWord;
var transient string JumpPattern;
var transient string Computing;
// The route, travel time, time left, jump count, hint and notice use depths
// 1042200 to 1042205, above the mission lines (1042000 to 1042199).
var transient BioSFPanel ClipPanel;
var transient BioSFPanel AttachPanel;
var array<PlanClip> Clips;
// The trip's time left box (GalaxyMapNormandyTripView asks for it each tick: WantTimeLeft).
var transient bool bLeftWanted;
var transient string LeftText;
var transient float LeftAlpha;
// Button 0 switches between flight and destinations. Button 1 zooms out.
var transient BioSFPanel ButtonPanel;
var array<SideButton> Buttons;
// The controller's Y and A (pads 0, 1). The director handles B and X.
var transient BioSFPanel PadPanel;
var array<PlanPad> Pads;
var transient string OrbitWord;
// The route preview: points along the plan in the map's frame, every DotSample units, flagged inside a body (1).
var transient GalaxyMapNormandyRoute DotRoute;
var transient array<Vector> DotPoints;
var transient array<int> DotHidden;
var transient int DotsDrawn;
// Enough for nearly four screen diagonals at the default spacing. This bound
// also applies when the projected length or the camera changes mid-frame.
const FrameDotLimit = 1024;

// ---- tuning (live_set on this object; its path is in the "Plan: plan view" line) ---------------------------------
// ConfirmDelay: seconds the travel time is drawn before Travel appears. EtaRound: the travel time is
// shown to this many seconds.
var float ConfirmDelay;
var float EtaRound;
// Side buttons: LE1's Back button (backAnim) again, at PlanButtonY. The art's
// numbers are the Enter button's (the director's ButtonArt*, ButtonField*, measured in 0.26).
var float PlanButtonY;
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
// The route summary below the title and the timer use the blue box from PlanetName.
var float ClipScale;
var float StageWidth;
var float StageHeight;
var int ClipAttachTries;
var float ClipAttachDelay;
var int BoxFrame;
// The trip's time left box: this far from the ship on the stage.
var float LeftOffsetX;
var float LeftOffsetY;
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
var string EnglishPlan;
var string EnglishClose;
var string EnglishCourse;
var string EnglishTravel;
var string EnglishLeft;
var string EnglishClock;
var string EnglishSeconds;
var string EnglishNoRoute;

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
    PlanWord = Word(string($74220038), EnglishPlan, 74220038, "");
    CloseWord = Word(string($74220039), EnglishClose, 74220039, "");
    CourseWord = Word(string($74220040), EnglishCourse, 74220040, "");
    ClusterWord = Word(string($74220080), "View Cluster", 74220080, "");
    SystemWord = Word(string($74220081), "View System", 74220081, "");
    DestinationHint = Word(string($74220082), "Move the ring to preview a route", 74220082, "");
    SystemHint = Word(string($74220083), "Choose a system", 74220083, "");
    ClusterHint = Word(string($74220084), "Choose a cluster", 74220084, "");
    HereWord = Word(string($74220085), "Already here", 74220085, "");
    LockedWord = Word(string($74220086), "Travel locked", 74220086, "");
    ZoomWord = Word(string($74220087), "Zoom Out [Esc]", 74220087, "");
    ShortcutPattern = Word(string($74220088), "{0} [P]", 74220088, "{0}");
    AcceptPattern = Word(string($74220089), "{0} [Enter]", 74220089, "{0}");
    ScanFirstWord = Word(string($74220090), "Scan in manual flight", 74220090, "");
    RoutePattern = Word(string($74220092), "Route to {0}", 74220092, "{0}");
    PointerHint = Word(string($74220091), "Click a destination or use the arrow keys", 74220091, "");
    TravelPattern = Word(string($74220045), EnglishTravel, 74220045, "{0}");
    LeftPattern = Word(string($74220046), EnglishLeft, 74220046, "{0}");
    ClockPattern = Word(string($74220047), EnglishClock, 74220047, "{1}");
    SecondsPattern = Word(string($74220048), EnglishSeconds, 74220048, "{0}");
    JumpPattern = Word(string($74220050), "Relay jumps {0}", 74220050, "{0}");
    Computing = Word(string($74220052), "Plotting course", 74220052, "");
    NoRouteWord = Word(string($74220051), EnglishNoRoute, 74220051, "");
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
        HideClip(1);
        HideClip(3);
        HideClip(4);
        HideClip(5);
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
        ReleasePad(1, "plan mode closed");
        PlanPanel = None;
    }
}

// The mark goes, and the plan for it (never a course already set: SetCourse took it from Live.Plan).
public function ClearMark(string Why)
{
    MarkActor = None;
    MarkWorld = 0;
    bMarkRelay = FALSE;
    MarkNameRef = 0;
    MarkName = "";
    EtaText = "";
    EtaShown = 0.0;
    bEtaDrawn = FALSE;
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
    if (MarkWorld % 100 != 0 && Live.Navigation.AtSystem(MarkWorld)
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
    SetButton(0, EPlanButton.PK_None);
    SetButton(1, EPlanButton.PK_None);
    bLeftWanted = FALSE;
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
    HideButton(0, TRUE);
    HideButton(1, TRUE);
}

// ---- the commands (14 switch mode, 15 A / Enter, 16 zoom out, 18 centre button) --------------------------------
// The controller's X stays the game's Close (its
// InGameGuiExit sound with it), so it closes the map and plan mode with it. A command that does what the player asked
// (plan mode opened or closed, a mark set or moved, the course set) sets Live.bCommandActed, which the director's click
// waits for; a refusal leaves it FALSE and plays nothing.

public function bool TakeCommand(int Command)
{
    switch (Command)
    {
        case 14:
            Toggle("Destinations or manual flight");
            return TRUE;
        case 15:
            SelectDestination("A or Enter");
            return TRUE;
        case 16:
            Back("B or Esc");
            return TRUE;
        case 18:
            SelectDestination("the centre button");
            return TRUE;
        default:
            break;
    }
    return FALSE;
}

public function Toggle(string How)
{
    if (Plan == EPlan.PL_Off)
    {
        if (Live.IsBusy())
        {
            PlanLog(How $ " ignored while a trip is in progress");
            return;
        }
        if (Live.PlanBlock != "")
        {
            PlanLog(How $ ": plan mode cannot open here: " $ Live.PlanBlock);
            return;
        }
        SetPlan(EPlan.PL_Browsing, How);
        Live.bCommandActed = TRUE;
        return;
    }
    if (Plan == EPlan.PL_Committing)
    {
        PlanLog(How $ " while the course is being set: nothing done");
        return;
    }
    if (Plan != EPlan.PL_Returning)
    {
        SetPlan(Live.Navigation.AtOrigin() ? EPlan.PL_Off : EPlan.PL_Returning, How);
        Live.bCommandActed = TRUE;
    }
}

// Back climbs one level with the ship still parked. At galaxy view it cancels and returns.
public function Back(string How)
{
    if (Plan == EPlan.PL_Committing)
    {
        Live.Navigation.bCloseRequested = TRUE;
        return;
    }
    if ((Plan != EPlan.PL_Browsing && Plan != EPlan.PL_Marked) || !Live.bMapSettled)
    {
        return;
    }
    if (Live.MapLevel == 1)
    {
        Toggle(How);
        return;
    }
    if (Live.Navigation.Up())
    {
        ResetFocus();
        Live.bCommandActed = TRUE;
    }
}

// The primary action follows the highlighted place. A press never commits a different
// destination, even if the native selection changed between drawing and this tick.
public function SelectDestination(string How)
{
    if ((Plan != EPlan.PL_Browsing && Plan != EPlan.PL_Marked) || !Live.bMapSettled || Live.MapCam == None)
    {
        return;
    }
    if (Live.MapLevel < 3)
    {
        Live.bCommandActed = Live.Navigation.Browse(0);
    }
    else if (OnMark(Live.MapCam.m_pSelectedObject))
    {
        Confirm(How);
    }
}

public function ResetFocus()
{
    FocusTarget = None;
    bFocusRelay = FALSE;
    FocusAge = 0.0;
    FocusNotice = "";
}

// Keep a preview while zoomed out so the player can trace the jumps. On returning
// to system view only the place under the ring can own a Travel action. A flyover
// doesn't start a route search, and staying on a failed route never retries per tick.
public function FollowRing(float DeltaTime)
{
    local Actor Target;
    local bool bRelay;

    if ((Plan != EPlan.PL_Browsing && Plan != EPlan.PL_Marked) || !Live.bMapSettled
        || Live.MapLevel != 3 || Live.MapCam == None)
    {
        return;
    }
    Target = Live.MapCam.m_pSelectedObject;
    if (Target == None)
    {
        bRelay = OverRelay();
        if (bRelay || Live.bPreviewStar)
        {
            Target = Live.MapCam.m_pCenterObject;
        }
    }
    else if (MarkRefusal(Target) != "")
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
        if (Target != None && OnMark(Live.MapCam.m_pSelectedObject))
        {
            return;
        }
        // A test or a scripted selection can place the ring and request its
        // route together. Let the camera catch up for one update in that case.
        if (PlanAge <= DeltaTime && MarkActor != None && MarkWorld % 100 != 0
            && Live.MapCam.m_pCrossHairObject != None
            && VSize2D(Live.MapCam.m_pCrossHairObject.Location - MarkActor.Location) < 0.01)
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
    if (FocusAge < PreviewDelay)
    {
        return;
    }
    if (Target == Live.MapCam.m_pCenterObject)
    {
        MarkPoint(bRelay, "ring");
    }
    else
    {
        Mark(Target, "ring");
    }
    if (Plan != EPlan.PL_Marked && FocusNotice == "")
    {
        FocusNotice = NoRouteWord;
    }
}

// The click's point comes from the same camera plane as the orange ring. Pick the
// nearest visible place within native selection range. A click on a planet moves
// the ring, never the Normandy. In the two wider views a hit zooms straight in.
public function bool PointAt(Vector Point)
{
    local BioCameraBehaviorGalaxy Cam;
    local Actor Item;
    local Actor Pick;
    local float D;
    local float Best;
    local string Prefix;

    Cam = Live.MapCam;
    if ((Plan != EPlan.PL_Browsing && Plan != EPlan.PL_Marked) || !Live.bMapSettled
        || Cam == None || Cam.m_pCrossHairObject == None || Cam.m_pCenterObject == None)
    {
        return FALSE;
    }
    Best = Sqrt(float(Live.MovingChart != None && Live.MovingChart.AppliedRange > 0
        && Live.MovingChart.Camera == Cam ? Live.MovingChart.SavedRange : Cam.m_nScanRange));
    Prefix = Live.MapLevel == 1 ? "Cluster" : "System";
    foreach Cam.m_pDynamicObjects(Item)
    {
        if (Item == None || Item.bDeleteMe || Item.bHidden)
        {
            continue;
        }
        D = VSize2D(Point - Item.Location);
        if (D < Best && (Live.MapLevel == 3 ? MarkRefusal(Item) == "" : Left(string(Item.Tag), Len(Prefix)) ~= Prefix))
        {
            Best = D;
            Pick = Item;
        }
    }
    if (Pick != None && Live.MapLevel < 3)
    {
        return Live.Navigation.Browse(0, Pick);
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

    if (Plan == EPlan.PL_Off || Plan == EPlan.PL_Committing || Plan == EPlan.PL_Returning || !Live.bMapSettled)
    {
        PlanLog(How $ " in " $ PlanName(Plan) $ ": nothing done");
        return;
    }
    if (Live.MapLevel < 3)
    {
        Live.bCommandActed = Live.Navigation.Browse(World);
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

// Travel takes the ready route once the player has had time to see the estimate.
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
        return;
    }
    // The Normandy is locked down: refused as the relay's press is, with the refusal sound and no click. Plan mode, the
    // mark and its route stay; Back or X leave.
    if (Live.TravelLock != "")
    {
        PlanLog("Travel refused (Set Course, " $ How $ "): " $ Live.TravelLock);
        if (Live.RefuseSound != "" && Live.MapHandler != None)
        {
            Live.MapHandler.PlayGuiSoundString(Live.RefuseSound);
        }
        return;
    }
    if (EtaShown < ConfirmDelay)
    {
        PlanLog("Set Course (" $ How $ "): the travel time has been shown " $ EtaShown $ " s of " $ ConfirmDelay
            $ ": nothing done");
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

    if ((MarkWorld != 30103 && MarkWorld != 30110) || Live.MapLevel != 3 || !Live.LunarReady())
    {
        return TRUE;
    }
    return Live.MapCam != None && Live.MapCam.m_pSelectedObject == MarkActor
        && MarkRefusal(MarkActor) == "" && WorldOfActor(MarkActor, NameRef) == MarkWorld;
}

public function bool CanConfirm()
{
    return Plan == EPlan.PL_Marked && Live.Plan != None && Live.PlanDest == MarkWorld && Live.Plan.IsReady()
        && EtaShown >= ConfirmDelay && Live.TravelLock == "" && SameSelection();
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
    if (Plan != EPlan.PL_Marked || !Live.Navigation.AtSystem(MarkWorld))
    {
        return FALSE;
    }
    if (MarkWorld % 100 == 0)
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
    MarkPlace(Selected, World, NameRef, FALSE, How);
}

public function MarkPoint(bool bRelay, string How)
{
    local int Code;
    local int I;
    local int NameRef;

    Code = Live.Navigation.ViewedSystem();
    I = Live.Chart.SystemIndex(Code);
    if (I < 0 || !Live.Chart.Systems.GetIntEntryIN(I, 'Name', NameRef))
    {
        return;
    }
    MarkPlace(Live.MapCam.m_pCenterObject, Code, bRelay ? 74220034 : NameRef, bRelay, How);
}

public function MarkPlace(Actor Selected, int World, int NameRef, bool bRelay, string How)
{
    local string Answer;

    Answer = Live.PlanTo(World, bRelay);
    if (Left(Answer, 7) == "refused")
    {
        PlanLog("no mark of " $ World $ " (" $ How $ "): " $ Answer);
        FocusNotice = Live.bAlreadyHere ? HereWord : NoRouteWord;
        SetPlan(EPlan.PL_Browsing, "the mark was refused");
        return;
    }
    MarkActor = Selected;
    bMarkRelay = bRelay;
    MarkWorld = World;
    MarkNameRef = NameRef;
    MarkName = NameRef > 0 ? string(stringref(NameRef)) : "";
    EtaText = "";
    EtaShown = 0.0;
    bEtaDrawn = FALSE;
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
    UpdateEta(DeltaTime);
    UpdateButtons(DeltaTime);
    if (Plan == EPlan.PL_Marked && Live.Plan != None && Live.Plan.IsReady() && DotRoute != Live.Plan)
    {
        BuildDots(Live.Plan);
    }
}

// The time, the work in progress or why departure isn't available. Only frames
// showing the final time count towards the delay before Travel appears.
public function UpdateEta(float DeltaTime)
{
    EtaText = "";
    if (Plan == EPlan.PL_Marked && Live.Plan != None && Live.PlanDest == MarkWorld)
    {
        if (Live.TravelLock != "")
        {
            EtaText = LockedWord;
            EtaShown = 0.0;
        }
        else if (Live.Plan.IsReady())
        {
            EtaText = Repl(TravelPattern, "{0}", TimeText(Live.Plan.PlanTime));
            if (!bEtaLogged)
            {
                bEtaLogged = TRUE;
                PlanLog("travel time to " $ MarkWorld $ " '" $ MarkName $ "': '" $ EtaText $ "' ("
                    $ Live.Plan.Tenth(Live.Plan.PlanTime) $ " s, " $ Live.Plan.Legs.Length $ " legs, pace " $ Live.PlanPace
                    $ " %); Set Course takes once it has shown " $ ConfirmDelay $ " s");
            }
        }
        else if (Live.Plan.IsBuilding())
        {
            EtaText = Computing;
            bEtaDrawn = FALSE;
        }
        else
        {
            EtaText = NoRouteWord;
            if (!bEtaLogged)
            {
                bEtaLogged = TRUE;
                PlanLog("no route to " $ MarkWorld $ " '" $ MarkName $ "': " $ Live.Plan.Problem);
            }
        }
    }
    // A movie that refuses the box (its attaches used up) would never let Set Course take: the wait then counts on a
    // settled map from the plan's ready time, and the log says so once.
    if (Live.bMapSettled && Live.TravelLock == "" && Live.Plan != None && Live.Plan.IsReady() && EtaText != ""
        && (bEtaDrawn || (MapSettled() && Clips[1].State == EViewClip.VC_None && Clips[1].Attaches >= ClipAttachTries)))
    {
        if (!bEtaDrawn && EtaShown == 0.0)
        {
            PlanLog("the travel time box cannot be drawn in this map: Set Course waits " $ ConfirmDelay
                $ " settled s from the plan's ready time");
        }
        EtaShown += FMin(DeltaTime, 0.1);
    }
}

// The trip's time left box (GalaxyMapNormandyTripView), at Alpha (0 to 1).
public function WantTimeLeft(bool bWanted, float Seconds, float Alpha)
{
    bLeftWanted = bWanted;
    if (bWanted)
    {
        ReadWords();
        LeftText = Repl(LeftPattern, "{0}", TimeText(Seconds, TRUE));
        LeftAlpha = FClamp(Alpha, 0.0, 1.0);
    }
}

// A, Enter and the centre button share one action. A route on the wider maps
// is for inspection only. Selecting a system or cluster always zooms in.
public function string PrimaryLabel()
{
    local Actor Selected;

    if ((Plan != EPlan.PL_Browsing && Plan != EPlan.PL_Marked) || !Live.bMapSettled || Live.MapCam == None)
    {
        return "";
    }
    Selected = Live.MapCam.m_pSelectedObject;
    if (Live.MapLevel == 3)
    {
        return CanConfirm() && OnMark(Selected) ? CourseWord : "";
    }
    if (Selected == None || Selected.bHidden || Selected.bDeleteMe)
    {
        return "";
    }
    if (Live.MapLevel == 1 && Left(string(Selected.Tag), 7) ~= "Cluster")
    {
        return ClusterWord;
    }
    return Live.MapLevel == 2 && Left(string(Selected.Tag), 6) ~= "System" ? SystemWord : "";
}

public function string EnterLabel()
{
    local string Label;
    Label = PrimaryLabel();
    return Label != "" ? Repl(AcceptPattern, "{0}", Label) : "";
}

// ---- the controller bar (design 4.2: Y and A, kept as the director's KeepPadB keeps B) -------------------------------

// The camera can rewrite Travel and hide Y on every frame, even when the
// selection has not changed. Check the borrowed labels after the camera update
// in DrawMap. Write only differences. Leave the bar alone outside these actions.
public function UpdatePads()
{
    local Actor Selected;
    local string Action;
    local bool bOrbit;
    local bool bOffer;

    if (Live.MapPanel != PadPanel)
    {
        Pads[0].bTaken = FALSE;
        Pads[1].bTaken = FALSE;
        PadPanel = Live.MapPanel;
    }
    Selected = Live.MapCam != None ? Live.MapCam.m_pSelectedObject : None;
    bOrbit = Live.PlanBlock == "" && Live.MapLevel == 3 && Selected != None
        && !Selected.bHidden && !Selected.bDeleteMe && !Selected.bStatic && !Selected.bTickIsDisabled;
    bOffer = Live.PlanBlock == "" && !Live.IsBusy() && (Live.MapLevel == 2 || (Live.MapLevel == 3
        && (Selected == None || Selected.bDeleteMe || !Selected.bHidden)));
    if (!Live.bPadInput || (Plan == EPlan.PL_Off && Live.TripViewState() == 0 && !bOffer))
    {
        ReleasePad(0, "normal controls");
        ReleasePad(1, "normal controls");
        return;
    }
    if (!PadPanel.GetVariableBool("_root.bInitializeGalaxy"))
    {
        return;
    }
    if (Plan == EPlan.PL_Browsing || Plan == EPlan.PL_Marked)
    {
        Action = PrimaryLabel();
        WantPad(0, CloseWord, TRUE);
        WantPad(1, Action, Action != "");
    }
    else if (Plan != EPlan.PL_Off || Live.TripViewState() != 0)
    {
        WantPad(0, "", FALSE);
        WantPad(1, "", FALSE);
    }
    else
    {
        WantPad(0, PlanWord, TRUE);
        if (bOrbit)
        {
            WantPad(1, OrbitWord, TRUE);
        }
        else
        {
            ReleasePad(1, "manual flight");
        }
    }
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

// ---- the two side buttons ------------------------------------------------------------------------------------

public function UpdateButtons(float DeltaTime)
{
    local int I;
    local bool bBrowsing;
    local bool bVisible;
    local string Label;

    if (ButtonPanel != Live.MapPanel)
    {
        for (I = 0; I < Buttons.Length; I++)
        {
            SetButton(I, EPlanButton.PK_None);
            Buttons[I].Attaches = 0;
            Buttons[I].RetryAt = 0.0;
        }
        ButtonPanel = Live.MapPanel;
    }
    bBrowsing = Plan == EPlan.PL_Browsing || Plan == EPlan.PL_Marked;
    bVisible = !Live.bPadInput && Live.bPointerLive && Live.bMapSettled && ButtonPanel != None;
    if (bVisible && (bBrowsing || (Plan == EPlan.PL_Off && Live.PlanBlock == "" && !Live.IsBusy())))
    {
        Label = bBrowsing ? CloseWord : PlanWord;
        if (Live.bPlanShortcut)
        {
            Label = Repl(ShortcutPattern, "{0}", Label);
        }
        UpdateButton(0, Label, Live.bPlanButtonHover, DeltaTime);
    }
    else
    {
        HideButton(0, !bVisible);
    }
    if (bVisible && bBrowsing && Live.MapLevel > 1)
    {
        UpdateButton(1, ZoomWord, Live.bZoomButtonHover, DeltaTime);
    }
    else
    {
        HideButton(1, TRUE);
    }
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
        if (OldState != EPlanButton.PK_Shrinking && Live.MapHandler != None)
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
    Buttons[I].Label = "";
    Buttons[I].Widen = 1.0;
    PlaceButton(I, Panel);
    PlanLog("the button " $ ButtonPath(I) $ " attached at depth " $ Buttons[I].Depth $ ", centre " $ Buttons[I].CentreX
        $ ", " $ PlanButtonY);
    return TRUE;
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
    Panel.SetVariableFloat(ButtonPath(I) $ "._yscale", ButtonYScale);
    Panel.SetClipLocation(ButtonPath(I), ButtonX(I), PlanButtonY);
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

// As the director's LayoutEnterLabel: plain text, autoSize, a long word widens the art up to ButtonMaxWiden.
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
    Widen = FMin(Fit, FMax(ButtonMaxWiden, 1.0));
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
}

// The art in stage units while it is drawn (the director's arrow tests it every frame).
public function bool ButtonRect(int I, out float Left, out float Top, out float Width, out float Height)
{
    if (I < 0 || I >= Buttons.Length || !IsButtonShown(I))
    {
        return FALSE;
    }
    Left = ButtonX(I) + Buttons[I].Widen * ButtonArtLeft;
    Top = PlanButtonY + ButtonYScale / 100.0 * ButtonArtTop;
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
        Clips[I].Alpha = 1.0;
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
    Clips[I].Alpha = 1.0;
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
}

public function SetClipAlpha(int I, float Alpha)
{
    if (ClipPanel != None && Clips[I].State != EViewClip.VC_None && Abs(Alpha - Clips[I].Alpha) > 0.01)
    {
        ClipPanel.SetVariableFloat(ClipPath(I) $ "._alpha", 100.0 * Alpha);
        Clips[I].Alpha = Alpha;
    }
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

// Drawn every frame while the map draws (the director's DrawMap): the mark's banner and travel time, the trip's time
// left, the route preview.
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
    PlaceHint(Panel);
    PlaceMark(Panel);
    PlaceTimeLeft(C, Panel);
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
}

// A short instruction below the map title, in the same blue strip as mission
// text. The estimate beside the destination takes over once the route is known.
public function PlaceHint(BioSFPanel Panel)
{
    local string Line;
    local string Notice;

    if (Live.bMapSettled && (Plan == EPlan.PL_Browsing || Plan == EPlan.PL_Marked))
    {
        if (Live.MapLevel == 1)
        {
            Line = ClusterHint;
        }
        else if (Live.MapLevel == 2)
        {
            Line = SystemHint;
        }
        else if (Plan == EPlan.PL_Browsing)
        {
            Line = Live.bPadInput ? DestinationHint : PointerHint;
            if (Live.TravelLock != "")
            {
                Notice = LockedWord;
            }
            else if (Live.MapCam != None && Live.MapCam.m_pSelectedObject != None && Live.MapCam.m_pSelectedObject.bHidden)
            {
                Notice = ScanFirstWord;
            }
            else
            {
                Notice = FocusNotice;
            }
        }
    }
    PlaceHintLine(Panel, 4, Line, 135.0);
    PlaceHintLine(Panel, 5, Notice, 156.0);
}

public function PlaceHintLine(BioSFPanel Panel, int I, string Line, float Y)
{
    if (Line == "")
    {
        HideClip(I);
        return;
    }
    WantClip(I, BoxFrame, Line);
    if (Clips[I].State == EViewClip.VC_Hidden || (Clips[I].State == EViewClip.VC_Shown && Clips[I].LastY != Y))
    {
        // Frame 3 draws its text 84 units right and 34 up from the clip origin.
        Panel.SetClipLocation(ClipPath(I), -4.0, Y);
        Clips[I].LastY = Y;
        SetClip(I, EViewClip.VC_Shown);
    }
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

// Keep the route together under the title. Planet-name banners may already
// carry mission names, and a route can cross those banners on its way in.
// While looking at the links leave the first line for the navigation hint.
public function PlaceMark(BioSFPanel Panel)
{
    local GalaxyMapNormandyCourse Route;
    local float Y;

    bEtaDrawn = FALSE;
    if (Plan != EPlan.PL_Marked || EtaText == "" || !Live.bMapSettled)
    {
        HideClip(0);
        HideClip(1);
        HideClip(3);
        return;
    }
    Y = Live.MapLevel == 3 ? 135.0 : 166.0;
    if (MarkName != "")
    {
        PlaceHintLine(Panel, 0, Repl(RoutePattern, "{0}", MarkName), Y);
        Y += 21.0;
    }
    else
    {
        HideClip(0);
    }
    PlaceHintLine(Panel, 1, EtaText, Y);
    bEtaDrawn = Clips[1].State == EViewClip.VC_Shown && Live.TravelLock == ""
        && Live.Plan != None && Live.Plan.IsReady();
    Route = GalaxyMapNormandyCourse(Live.Plan);
    if (bEtaDrawn && Route != None && Route.JumpCount > 0)
    {
        PlaceHintLine(Panel, 3, Repl(JumpPattern, "{0}", string(Route.JumpCount)), Y + 21.0);
    }
    else
    {
        HideClip(3);
    }
}

// A single-system trip briefly shows the clock beside the ship. Longer routes
// keep it in one corner of the map through every change of coordinate system.
public function PlaceTimeLeft(Canvas C, BioSFPanel Panel)
{
    local Vector World;
    local float X;
    local float Y;

    if (!bLeftWanted || LeftText == "" || !Live.bMapSettled || !Live.bPose)
    {
        HideClip(2);
        return;
    }
    if (GalaxyMapNormandyCourse(Live.Trip) != None)
    {
        X = 28.0 - LeftOffsetX;
        Y = StageHeight - 76.0 - LeftOffsetY;
    }
    else if (!MapSettled() || !MapPoint(Live.PoseOffset, World) || !ToStage(C, World, X, Y))
    {
        HideClip(2);
        return;
    }
    WantClip(2, BoxFrame, LeftText);
    if (Clips[2].State == EViewClip.VC_None || Clips[2].Frame == 0)
    {
        return;
    }
    Panel.SetClipLocation(ClipPath(2), float(int(X + LeftOffsetX)), float(int(Y + LeftOffsetY)));
    SetClipAlpha(2, LeftAlpha);
    SetClip(2, EViewClip.VC_Shown);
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
        Toggle("live_call LiveDebugMark");
    }
    switch (Command)
    {
        case 14:
            Toggle("live_call LiveDebugPlanToggle");
            break;
        case 15:
            DebugMark(World, "live_call LiveDebugMark");
            break;
        case 16:
            Back("live_call LiveDebugPlanBack");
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

    S = "plan " $ PlanName(Plan) $ " (" $ PlanWhy $ ", " $ int(PlanAge) $ " s)";
    if (MarkWorld != 0)
    {
        S = S $ ", mark " $ MarkWorld $ " '" $ MarkName $ "' " $ (MarkActor != None ? string(MarkActor.Name) : "none")
            $ ", travel time '" $ EtaText $ "' shown " $ Class'GalaxyMapNormandyRoute'.static.Tenth(EtaShown)
            $ " s, may set course " $ CanConfirm();
    }
    S = S $ "; plan mode " $ (Live.PlanBlock == "" ? "can open" : ("blocked: " $ Live.PlanBlock)) $ "; button "
        $ string(GetEnum(Enum'EPlanButton', Buttons[0].State)) $ " '" $ Buttons[0].Label $ "'; pads Y " $ PadText(0) $ ", A "
        $ PadText(1) $ "; dots " $ DotPoints.Length $ " points, " $ DotsDrawn $ " drawn";
    return S;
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
    Clips = ({Name = "gmnPlanName", Depth = 1042200}, {Name = "gmnPlanEta", Depth = 1042201}, {Name = "gmnTripLeft", Depth = 1042202}, {Name = "gmnJumpCount", Depth = 1042203}, {Name = "gmnDestinationHint", Depth = 1042204}, {Name = "gmnDestinationNotice", Depth = 1042205})
    Pads = ({Key = "Y"}, {Key = "A"})
    ConfirmDelay = 0.5
    PreviewDelay = 0.25
    EtaRound = 5.0
    Buttons = ({ClipName = "gmnPlan", Depth = 999001, CentreX = 390.0}, {ClipName = "gmnZoom", Depth = 999002, CentreX = 890.0})
    PlanButtonY = 655.1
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
    LeftOffsetX = -20.0
    LeftOffsetY = 28.0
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
    EnglishPlan = "Destinations"
    EnglishClose = "Fly Manually"
    EnglishCourse = "Travel"
    EnglishTravel = "Travel time {0}"
    EnglishLeft = "Time left {0}"
    EnglishClock = "{0}:{1}"
    EnglishSeconds = "{0} s"
    EnglishNoRoute = "No route"
}
