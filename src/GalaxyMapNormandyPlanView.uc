Class GalaxyMapNormandyPlanView extends Object;

// The planning controls on the open
// galaxy map. Compiled with the live classes into GalaxyMapNormandy_NOR10.pcc; made by GalaxyMapNormandyLive (Init), which
// is the only caller, and it never names the director: the map's facts come through the live object's fields
// (GalaxyMapNormandyLiveBase), and the director follows PlanState for its own part (the gate G_Plan, the game's ring
// shown, the game's cursor speed and orbit clamp, no edge, the ship and the kept spot held, the key P row).
// What it owns: EPlan (SetPlan is its only writer), the mark and its plan (GalaxyMapNormandyLive.RequestPlan), the
// travel time box and the marked body's banner (PlanetName clones of the movie's own symbol, as the relay's banners),
// the route preview (Canvas dots), the Plan Course / Close Planning button (a clone of LE1's Back button, as the Enter
// button), and the controller bar's Y and A labels (X stays the game's Exit). Every way out of plan mode goes through
// SetPlan(PL_Off), which puts back what plan mode changed here; Leave and Gone also drop what a closed map took with it.
// Back climbs the map, then returns to the ship. The last mark survives a change of level.
// The mod's talk tables and the game's own Zoom Out label provide all the words.

enum EPlan
{
    PL_Off,
    PL_Browsing,
    PL_Marked,
    PL_Committing,
    PL_Returning
};

// The Plan button's clip, as the Enter button's (the director's EEnterButtonState).
enum EPlanButton
{
    PK_None,
    PK_Hidden,
    PK_FadingOut,
    PK_Shown,
    PK_Hover,
    PK_Shrinking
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
};

// One button of the controller bar while plan mode writes it: what it read before (SavedText, bSavedShown), what plan
// mode wrote (Wanted: a "$id", "" for a hidden button) and read back after the write (ReadBack). Rewrites counts the
// times the game wrote another label over ours (its setSelectorState at each selection change) and plan mode wrote it
// again; Reshows the times the game hid or showed it against ours while the pad's bar was on screen and plan mode set it
// back (round 4: a visibility the bar does not show is never fought, and a reshow does not keep the checks going).
struct PlanPad
{
    var string Key;
    var bool bTaken;
    var string SavedText;
    var bool bSavedShown;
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
// The mark: the map's actor, its world code (ActiveWorld), its name's string id and text. EtaShown: seconds the final
// travel time has been drawn (Set Course waits ConfirmDelay); bEtaDrawn: drawn in the last frame.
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
var transient string TravelPattern;
var transient string LeftPattern;
var transient string ClockPattern;
var transient string SecondsPattern;
var transient string NoRouteWord;
var transient string JumpPattern;
var transient string Computing;
// The banner clips (0 the marked body's name, 1 the travel time box, 2 the trip's time left box), in ClipPanel. Their
// depths, 1042200 to 1042202, are above the mission lines' (1042000 to 1042199), so a line box never covers the mark's
// name or a time box; 1042200 to 1042299 are kept for live travel's clips.
var transient BioSFPanel ClipPanel;
var transient BioSFPanel AttachPanel;
var array<PlanClip> Clips;
// The trip's time left box (GalaxyMapNormandyTripView asks for it each tick: WantTimeLeft).
var transient bool bLeftWanted;
var transient string LeftText;
var transient float LeftAlpha;
// The Plan button.
var transient EPlanButton PlanButton;
var transient BioSFPanel ButtonPanel;
var transient int ButtonAttaches;
var transient float ButtonNextAttach;
var transient string ButtonLabel;
var transient float ButtonWiden;
var transient float FieldMid;
var transient float FieldScale;
var transient float ShrinkTime;
// The controller bar's Y and A (Pads 0, 1), in PadPanel. X is the game's: it closes the map, with its own Exit label
// and sound. PadChecks: the ticks left in which UpdatePads reads and writes the bar (PadCheckTicks after each change of
// the PadSeen facts, or after a write of the game's over ours); PadSeen*: those facts at the last check.
var transient BioSFPanel PadPanel;
var array<PlanPad> Pads;
var transient int PadChecks;
// PadRewriteMax: past this many writes of the game's over our labels (both pads, since taken), a write over ours no
// longer keeps the checks going.
var int PadRewriteMax;
var transient BioSFPanel PadSeenPanel;
var transient Actor PadSeenSelected;
var transient bool bPadSeenHidden;
var transient EPlan PadSeenPlan;
var transient Actor PadSeenMark;
var transient bool bPadSeenOffered;
var transient bool bPadSeenConfirm;
var transient int PadSeenLevel;
var transient bool bPadSeenInput;
var transient bool bPadSeenSettled;
var int PadCheckTicks;
// The route preview: points along the plan in the map's frame, every DotSample units, flagged inside a body (1).
var transient GalaxyMapNormandyRoute DotRoute;
var transient array<Vector> DotPoints;
var transient array<int> DotHidden;
var transient int DotsDrawn;

// ---- tuning (live_set on this object; its path is in the "Plan: plan view" line) ---------------------------------
// ConfirmDelay: seconds the final travel time is drawn before Set Course takes (design 4.1). EtaRound: the travel time is
// shown to this many seconds.
var float ConfirmDelay;
var float EtaRound;
// The Plan button: LE1's Back button (backAnim) again, at PlanButtonCentreX (placed by eye), PlanButtonY; its art's
// numbers are the Enter button's (the director's ButtonArt*, ButtonField*, measured in 0.26).
var float PlanButtonCentreX;
var float PlanButtonY;
var string ButtonSymbol;
var string ButtonName;
var int ButtonDepth;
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
// The banners: PlanetName clips at ClipScale percent, the frame of the name (NameFrame: orange, as a highlighted
// banner) and of the box (BoxFrame: the blue box alone); SubOffsets as the relay's. Under the map's own banner of the mark
// the box goes by that banner's frame and scale; one the map draws upside down (system view) moves it FlipDrop more.
var float ClipScale;
var array<Vector2D> SubOffsets;
var float StageWidth;
var float StageHeight;
var float OffStage;
var int ClipAttachTries;
var float ClipAttachDelay;
var int NameFrame;
var int BoxFrame;
var float FlipDrop;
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
// The controller bar's words (TextFieldEx resolves "$id"): Plan Course, Close Planning, Set Course, the game's Scan for
// the way back.
var string PadPlanId;
var string PadCloseId;
var string PadCourseId;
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
    ButtonWiden = 1.0;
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
    PlanWord = Word(string($74220038), EnglishPlan, 74220038, "");
    CloseWord = Word(string($74220039), EnglishClose, 74220039, "");
    CourseWord = Word(string($74220040), EnglishCourse, 74220040, "");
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

// The only writer of Plan. Each change logs one line. Leaving the mark (to PL_Browsing or PL_Off) drops it and its plan;
// PL_Off also gives the controller bar's A back and hides the banners and dots (Y follows in UpdatePads: it reads
// "Plan Course" again where plan mode can open, so it is not given back for one frame first). PL_Committing hides the
// banners: the course is set.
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
        HideClip(0);
        HideClip(1);
        HideClip(3);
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
        return Live.Navigation.AtSystem(Live.Navigation.Origin) ? "returned to the ship" : "";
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
    SetButton(EPlanButton.PK_None);
    bLeftWanted = FALSE;
    ClipPanel = None;
    AttachPanel = None;
    ButtonPanel = None;
    PadPanel = None;
    PadSeenPanel = None;
    PadChecks = 0;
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
    HideButton(TRUE);
}

// ---- the commands (design 4.1, 4.2: sink 14 toggle, 15 mark or confirm, 16 back, 18 Set Course button) -------------
// Set Course on the pad is A (or Enter) on the mark: MarkOrConfirm. The controller's X stays the game's Close (its
// InGameGuiExit sound with it), so it closes the map and plan mode with it. A command that does what the player asked
// (plan mode opened or closed, a mark set or moved, the course set) sets Live.bCommandActed, which the director's click
// waits for; a refusal leaves it FALSE and plays nothing.

public function bool TakeCommand(int Command)
{
    switch (Command)
    {
        case 14:
            Toggle("Y, P or the Plan button");
            return TRUE;
        case 15:
            MarkOrConfirm(0, "A, Enter or a click");
            return TRUE;
        case 16:
            Back("B or Esc");
            return TRUE;
        case 18:
            if (Plan == EPlan.PL_Browsing)
            {
                Back("the Zoom Out button");
            }
            else
            {
                Confirm("the Set Course button");
            }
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
        SetPlan(Live.Navigation.AtSystem(Live.Navigation.Origin) ? EPlan.PL_Off : EPlan.PL_Returning, How);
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
        Live.bCommandActed = TRUE;
    }
}

// A press on the selection: Set Course when it is the mark, else the selection becomes the mark. World, for the debug
// call, marks that world code's map object instead.
public function MarkOrConfirm(int World, string How)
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
        if (OnMark(None))
        {
            Confirm(How $ " on the mark");
            return;
        }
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
    }
    else if (Live.MapCam != None)
    {
        Selected = Live.MapCam.m_pSelectedObject;
    }
    if (OnMark(Selected))
    {
        Confirm(How $ " on the mark");
        return;
    }
    Mark(Selected, How);
}

// Set Course (design 4.8): the ready plan of the mark, once its travel time has been drawn ConfirmDelay seconds.
public function Confirm(string How)
{
    local string Answer;

    if (Plan != EPlan.PL_Marked)
    {
        PlanLog("Set Course (" $ How $ ") in " $ PlanName(Plan) $ ": nothing done");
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
    if (EtaShown < ConfirmDelay)
    {
        PlanLog("Set Course (" $ How $ "): the travel time has been shown " $ EtaShown $ " s of " $ ConfirmDelay
            $ ": nothing done");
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

public function bool CanConfirm()
{
    return Plan == EPlan.PL_Marked && Live.Plan != None && Live.PlanDest == MarkWorld && Live.Plan.IsReady()
        && EtaShown >= ConfirmDelay && Live.TravelLock == "";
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
    if (Probe != None && ProbeSys == Sys)
    {
        return TRUE;
    }
    Probe = new (self) Class'GalaxyMapNormandyRoute';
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
    UpdateEta(DeltaTime);
    UpdatePads();
    UpdateButton(DeltaTime);
    if (Plan == EPlan.PL_Marked && Live.Plan != None && Live.Plan.IsReady() && DotRoute != Live.Plan)
    {
        BuildDots(Live.Plan);
    }
}

// The travel time (design 4.7): the plan's own time at its pace (the sum of its legs), rounded; "No route" when the
// planner failed; nothing while it builds. EtaShown counts the seconds it has been drawn.
public function UpdateEta(float DeltaTime)
{
    EtaText = "";
    if (Plan == EPlan.PL_Marked && Live.Plan != None && Live.PlanDest == MarkWorld)
    {
        if (Live.Plan.IsReady())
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
    if (Live.Plan != None && Live.Plan.IsReady() && EtaText != ""
        && (bEtaDrawn || (MapSettled() && Clips[1].State == EViewClip.VC_None && Clips[1].Attaches >= ClipAttachTries)))
    {
        if (!bEtaDrawn && EtaShown == 0.0)
        {
            PlanLog("the travel time box cannot be drawn in this map: Set Course waits " $ ConfirmDelay
                $ " settled s from the plan's ready time");
        }
        EtaShown += DeltaTime;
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

// The Enter button's label in plan mode (the director's UpdateEnterButton): Set Course once the plan may be confirmed.
public function string EnterLabel()
{
    ReadWords();
    if (Plan == EPlan.PL_Browsing && Live.MapLevel > 1)
    {
        return string($136914);
    }
    return CanConfirm() ? CourseWord : "";
}

// ---- the controller bar (design 4.2: Y and A, kept as the director's KeepPadB keeps B) -------------------------------

// The game writes the bar only on a change (setSelectorState on a selection, SetState on a level, InitializeGalaxyMapGui
// on a new movie, the pad or the mouse), so the bar is read and written only for PadCheckTicks ticks after a change of
// what it shows (the panel, the level, the settled map, the selection and its scan, the pad or the mouse, the plan's
// state, the mark, whether plan mode can open and whether the course may be set; all script facts, no Scaleform read),
// again for PadCheckTicks after a write of the game's over ours, and every tick while the movie has no bar yet.
public function UpdatePads()
{
    local BioSFPanel Panel;
    local Actor Selected;
    local bool bOffered;
    local bool bConfirm;
    local bool bHidden;
    local bool bReached;
    local int Rewrites;

    Panel = Live.MapPanel;
    if (Panel == None)
    {
        return;
    }
    if (Panel != PadPanel)
    {
        // A new movie: what the old one held went with it.
        Pads[0].bTaken = FALSE;
        Pads[1].bTaken = FALSE;
        PadPanel = Panel;
    }
    Selected = Live.MapCam != None ? Live.MapCam.m_pSelectedObject : None;
    bHidden = Selected != None && Selected.bHidden;
    bOffered = Live.PlanBlock == "" && !Live.IsBusy();
    bConfirm = CanConfirm() && OnMark(Selected);
    if (Panel != PadSeenPanel || Selected != PadSeenSelected || bHidden != bPadSeenHidden || Plan != PadSeenPlan
        || MarkActor != PadSeenMark || bOffered != bPadSeenOffered || bConfirm != bPadSeenConfirm
        || Live.MapLevel != PadSeenLevel || Live.bPadInput != bPadSeenInput || Live.bMapSettled != bPadSeenSettled)
    {
        PadSeenPanel = Panel;
        PadSeenSelected = Selected;
        bPadSeenHidden = bHidden;
        PadSeenPlan = Plan;
        PadSeenMark = MarkActor;
        bPadSeenOffered = bOffered;
        bPadSeenConfirm = bConfirm;
        PadSeenLevel = Live.MapLevel;
        bPadSeenInput = Live.bPadInput;
        bPadSeenSettled = Live.bMapSettled;
        PadChecks = PadCheckTicks;
    }
    if (PadChecks <= 0)
    {
        return;
    }
    if (!Panel.GetVariableBool("_root.bInitializeGalaxy"))
    {
        // The movie has not written its bar yet: the same checks next tick.
        return;
    }
    PadChecks--;
    Rewrites = Pads[0].Rewrites + Pads[1].Rewrites;
    bReached = TRUE;
    if (Plan != EPlan.PL_Off)
    {
        bReached = WantPad(0, PadCloseId, TRUE, FALSE);
    }
    else if (bOffered && !bHidden)
    {
        bReached = WantPad(0, PadPlanId, TRUE, FALSE);
    }
    else
    {
        ReleasePad(0, bOffered ? "an unscanned object is selected: Y scans" : "plan mode cannot open here");
    }
    if (bConfirm)
    {
        bReached = WantPad(1, PadCourseId, TRUE, TRUE) && bReached;
    }
    else
    {
        ReleasePad(1, "no course to set on the selection");
    }
    if (!bReached || (Pads[0].Rewrites + Pads[1].Rewrites != Rewrites && Rewrites < PadRewriteMax))
    {
        // A button the movie does not have yet, or the game wrote another label over ours: look again for a while
        // (a reshow does not, nor a game that has written over ours PadRewriteMax times since the pads were taken:
        // the checks run out and the next change of what the bar shows starts them again).
        PadChecks = Max(PadChecks, PadCheckTicks);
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

// Pad I shows Id ("" leaves the text), shown or hidden (bKeepShown: as the game has it). The label is written only when
// it is not what plan mode last wrote and read back (a new wish, or the game wrote another word over it); the
// visibility only for a new wish, or when the game changed it while the bar is on screen (Live.bPadInput: with the
// mouse the bar is hidden and its buttons' visibility is the game's business). The first write saves what the button
// read, and each write of the game's over ours since replaces it (the game's latest wish), so ReleasePad gives back what
// the game last wrote, never a stale word. FALSE when the movie has no such button (nothing written).
public function bool WantPad(int I, string Id, bool bShow, bool bKeepShown)
{
    local BioSFPanel Panel;
    local string Clip;
    local string NowText;
    local bool bNowShown;
    local bool bNew;
    local bool bLabel;
    local bool bVis;

    Panel = PadPanel;
    Clip = PadClip(Panel, Pads[I].Key) $ ".Text";
    if (!Panel.IsAvailable(Clip))
    {
        return FALSE;
    }
    NowText = Panel.GetVariableString(Clip $ ".TextInput.text");
    bNowShown = Panel.GetVariableBool(Clip $ "._visible");
    if (bKeepShown)
    {
        bShow = bNowShown;
    }
    if (!Pads[I].bTaken)
    {
        Pads[I].bTaken = TRUE;
        Pads[I].SavedText = NowText;
        Pads[I].bSavedShown = bNowShown;
        Pads[I].Wanted = "-";
        Pads[I].Rewrites = 0;
        Pads[I].Reshows = 0;
        PlanLog("pad " $ Pads[I].Key $ " taken (it read '" $ NowText $ "', " $ (bNowShown ? "shown" : "hidden") $ ")");
    }
    bNew = Pads[I].Wanted != Id || Pads[I].bWantShown != bShow;
    bLabel = bNew || (Id != "" && NowText != Pads[I].ReadBack);
    bVis = bNew || (bNowShown != bShow && Live.bPadInput);
    if (!bLabel && !bVis)
    {
        return TRUE;
    }
    if (!bNew && bLabel)
    {
        Pads[I].Rewrites++;
        if (Pads[I].Rewrites == 1)
        {
            PlanLog("pad " $ Pads[I].Key $ ": the game wrote '" $ NowText $ "' over ours ('" $ Pads[I].ReadBack
                $ "'): written again, and its word is what the release gives back");
        }
        Pads[I].SavedText = NowText;
    }
    if (!bNew && bVis)
    {
        Pads[I].Reshows++;
        if (Pads[I].Reshows == 1)
        {
            PlanLog("pad " $ Pads[I].Key $ ": the game " $ (bNowShown ? "showed" : "hid") $ " it on the pad's bar: set "
                $ (bShow ? "shown" : "hidden") $ " again (the label is left as it is)");
        }
        Pads[I].bSavedShown = bNowShown;
    }
    if (Id != "" && bLabel)
    {
        SetPadText(Panel, Pads[I].Key, Id);
    }
    if (bVis)
    {
        SetPadActive(Panel, Pads[I].Key, bShow);
    }
    if (bNew)
    {
        Pads[I].Wanted = Id;
        Pads[I].bWantShown = bShow;
        Pads[I].ReadBack = Panel.GetVariableString(Clip $ ".TextInput.text");
        PlanLog("pad " $ Pads[I].Key $ ": " $ (Id != "" ? Id : "(text kept)") $ ", " $ (bShow ? "shown" : "hidden")
            $ ", reads '" $ Pads[I].ReadBack $ "'");
    }
    else
    {
        Pads[I].ReadBack = Panel.GetVariableString(Clip $ ".TextInput.text");
    }
    return TRUE;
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
    local bool bNowShown;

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
    bNowShown = Panel.GetVariableBool(Clip $ "._visible");
    if (Pads[I].Wanted == "-" || NowText != Pads[I].ReadBack || (bNowShown != Pads[I].bWantShown && Live.bPadInput))
    {
        PlanLog("pad " $ Pads[I].Key $ " left as the game wrote it ('" $ NowText $ "', " $ Why $ ")");
        return;
    }
    Selected = Live.MapCam != None ? Live.MapCam.m_pSelectedObject : None;
    if (Pads[I].Key == "Y")
    {
        if (Selected != None && Selected.bHidden && !Selected.bDeleteMe)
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
    }
    PlanLog("pad " $ Pads[I].Key $ " given back (" $ Why $ "; " $ Pads[I].Rewrites $ " writes over the game's)");
}

// ---- the Plan button (design 4.1: Plan Course / Close Planning, the mouse only) ------------------------------------

public function UpdateButton(float DeltaTime)
{
    local BioSFPanel Panel;
    local bool bWanted;

    Panel = Live.MapPanel;
    if (Panel == None)
    {
        return;
    }
    if (Panel != ButtonPanel)
    {
        // A new movie: the old clip went with the old one (no call on it).
        PlanButton = EPlanButton.PK_None;
        ButtonLabel = "";
        ButtonWiden = 1.0;
        ButtonPanel = Panel;
        ButtonAttaches = 0;
        ButtonNextAttach = 0.0;
    }
    bWanted = !Live.bPadInput && Live.bPointerLive && Live.MapLevel >= 1 && Live.MapLevel <= 3
        && (Plan == EPlan.PL_Browsing || Plan == EPlan.PL_Marked
            || (Plan == EPlan.PL_Off && Live.PlanBlock == "" && !Live.IsBusy()));
    if (!bWanted || !Live.bMapSettled)
    {
        HideButton(Live.bPadInput || !Live.bMapSettled);
        return;
    }
    EnsureButton(Panel);
    if (PlanButton == EPlanButton.PK_None)
    {
        return;
    }
    SetButtonLabel(Panel, Plan == EPlan.PL_Off ? PlanWord : CloseWord);
    if (Live.bPlanButtonHover && IsButtonShown())
    {
        SetButton(EPlanButton.PK_Hover);
    }
    else if (PlanButton == EPlanButton.PK_Hover)
    {
        SetButton(EPlanButton.PK_Shrinking);
    }
    else if (PlanButton == EPlanButton.PK_Shrinking)
    {
        ShrinkTime += DeltaTime;
        if (ShrinkTime >= ButtonShrinkTime
            || Panel.GetVariableInt(ButtonPath() $ ".backBtn._currentframe") >= ButtonMouseOffFrame)
        {
            SetButton(EPlanButton.PK_Shown);
        }
    }
    else
    {
        SetButton(EPlanButton.PK_Shown);
    }
}

public function string ButtonPath()
{
    return "_root." $ ButtonName;
}

public function bool IsButtonShown()
{
    return PlanButton == EPlanButton.PK_Shown || PlanButton == EPlanButton.PK_Hover
        || PlanButton == EPlanButton.PK_Shrinking;
}

// The clip in a new movie, after its first try failed at most ButtonAttachTries times, ButtonAttachDelay apart.
public function EnsureButton(BioSFPanel Panel)
{
    if (PlanButton != EPlanButton.PK_None && !Panel.IsAvailable(ButtonPath()))
    {
        PlanLog("the Plan button " $ ButtonPath() $ " left the map's movie");
        PlanButton = EPlanButton.PK_None;
        ButtonLabel = "";
    }
    if (PlanButton != EPlanButton.PK_None || !Panel.bInitialized || ButtonAttaches >= ButtonAttachTries
        || Live.Director.WorldInfo.RealTimeSeconds < ButtonNextAttach)
    {
        return;
    }
    ButtonAttaches++;
    ButtonNextAttach = Live.Director.WorldInfo.RealTimeSeconds + ButtonAttachDelay;
    SetButton(EPlanButton.PK_Hidden);
}

public function HideButton(bool bInstant)
{
    if (PlanButton == EPlanButton.PK_None)
    {
        return;
    }
    SetButton(bInstant ? EPlanButton.PK_Hidden : EPlanButton.PK_FadingOut);
}

// The only writer of PlanButton, with the movie calls of each change (the director's SetEnterButton): every call goes to
// ButtonPanel, and only while the game still runs it; else the state drops to none with no call.
public function SetButton(EPlanButton NewState)
{
    local BioSFPanel Panel;
    local EPlanButton OldState;

    if (NewState == PlanButton)
    {
        return;
    }
    OldState = PlanButton;
    Panel = IsLivePanel(ButtonPanel) ? ButtonPanel : None;
    if (NewState == EPlanButton.PK_None || Panel == None)
    {
        if (Panel != None && OldState != EPlanButton.PK_Hidden && Panel.IsAvailable(ButtonPath()))
        {
            Panel.SetClipVisibility(ButtonPath(), FALSE);
        }
        PlanButton = EPlanButton.PK_None;
        ButtonLabel = "";
        ButtonWiden = 1.0;
        ShrinkTime = 0.0;
        return;
    }
    if (OldState == EPlanButton.PK_None)
    {
        if (NewState == EPlanButton.PK_Hidden && AttachButton(Panel))
        {
            PlanButton = EPlanButton.PK_Hidden;
        }
        return;
    }
    if (NewState == EPlanButton.PK_Hidden)
    {
        Panel.SetClipVisibility(ButtonPath(), FALSE);
    }
    else if (NewState == EPlanButton.PK_FadingOut)
    {
        if (OldState == EPlanButton.PK_Hidden)
        {
            return;
        }
        Panel.GotoLabelAndPlay(ButtonPath(), "fadeOut");
    }
    else if (NewState == EPlanButton.PK_Shown)
    {
        if (OldState == EPlanButton.PK_Hidden || OldState == EPlanButton.PK_FadingOut)
        {
            ShowButton(Panel);
        }
        else
        {
            Panel.GotoLabelAndStop(ButtonPath() $ ".backBtn", "normal");
            RestoreButtonLabel(Panel);
        }
    }
    else if (NewState == EPlanButton.PK_Hover)
    {
        if (OldState == EPlanButton.PK_Hidden || OldState == EPlanButton.PK_FadingOut)
        {
            ShowButton(Panel);
        }
        Panel.GotoLabelAndPlay(ButtonPath() $ ".backBtn", "grow");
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
        Panel.GotoLabelAndPlay(ButtonPath() $ ".backBtn", "shrink");
        ShrinkTime = 0.0;
    }
    PlanButton = NewState;
}

// _root.attachMovie(ButtonSymbol, ButtonName, ButtonDepth), as the director's AttachEnterButton.
public function bool AttachButton(BioSFPanel Panel)
{
    local array<ASParams> Args;
    local string Field;

    if (ButtonName == "")
    {
        return FALSE;
    }
    if (Panel.IsAvailable(ButtonPath()))
    {
        Panel.InvokeMethod(ButtonPath() $ ".removeMovieClip");
    }
    Args.Length = 3;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = ButtonSymbol;
    Args[1].Type = ASParamTypes.ASParam_String;
    Args[1].sVar = ButtonName;
    Args[2].Type = ASParamTypes.ASParam_Integer;
    Args[2].nVar = ButtonDepth;
    Panel.InvokeMethodArgs("_root.attachMovie", Args);
    if (!Panel.IsAvailable(ButtonPath()) || Panel.GetVariableString(ButtonPath() $ "._name") != ButtonName)
    {
        if (Panel.IsAvailable(ButtonPath()))
        {
            Panel.InvokeMethod(ButtonPath() $ ".removeMovieClip");
        }
        if (ButtonAttaches >= ButtonAttachTries)
        {
            PlanLog("_root.attachMovie(" $ ButtonSymbol $ ", " $ ButtonName $ ", " $ ButtonDepth $ ") made no clip in "
                $ ButtonAttaches $ " tries: no Plan button in this map");
        }
        return FALSE;
    }
    Panel.SetClipVisibility(ButtonPath(), FALSE);
    Field = ButtonPath() $ ".backBtn.buttonText.text";
    FieldScale = Panel.GetVariableFloat(Field $ "._xscale");
    FieldMid = Panel.GetVariableFloat(Field $ "._x") + Panel.GetVariableFloat(Field $ "._width") / 2.0;
    if (FieldScale <= 0.0 || FieldMid <= 0.0)
    {
        FieldScale = ButtonFieldScale;
        FieldMid = ButtonFieldMid;
    }
    Panel.SetVariableString(Field $ ".autoSize", "center");
    ButtonLabel = "";
    ButtonWiden = 1.0;
    PlaceButton(Panel);
    PlanLog("the Plan button " $ ButtonPath() $ " attached at depth " $ ButtonDepth $ ", centre " $ PlanButtonCentreX
        $ ", " $ PlanButtonY);
    return TRUE;
}

public function ShowButton(BioSFPanel Panel)
{
    PlaceButton(Panel);
    Panel.SetClipVisibility(ButtonPath(), TRUE);
    Panel.GotoLabelAndStop(ButtonPath() $ ".backBtn", "normal");
    RestoreButtonLabel(Panel);
    Panel.GotoLabelAndPlay(ButtonPath(), "fadeIn");
}

public function PlaceButton(BioSFPanel Panel)
{
    Panel.SetVariableFloat(ButtonPath() $ "._xscale", 100.0 * ButtonWiden);
    Panel.SetVariableFloat(ButtonPath() $ "._yscale", ButtonYScale);
    Panel.SetClipLocation(ButtonPath(), ButtonX(), PlanButtonY);
}

// The clip's x: its origin is the art's right edge.
public function float ButtonX()
{
    return PlanButtonCentreX - ButtonWiden * (ButtonArtLeft + ButtonArtWidth / 2.0);
}

public function SetButtonLabel(BioSFPanel Panel, string Label)
{
    if (Label != ButtonLabel && PlanButton != EPlanButton.PK_None)
    {
        LayoutButtonLabel(Panel, Label);
    }
}

// As the director's LayoutEnterLabel: plain text, autoSize, a long word widens the art up to ButtonMaxWiden.
public function LayoutButtonLabel(BioSFPanel Panel, string Label)
{
    local string Field;
    local float Width;
    local float Widen;

    Field = ButtonPath() $ ".backBtn.buttonText.text";
    Panel.SetVariableString(Field $ ".text", Label);
    Width = Panel.GetVariableFloat(Field $ ".textWidth") * FieldScale / 100.0;
    Widen = 1.0;
    if (ButtonLabelRoom > 0.0)
    {
        Widen = FClamp(Width / ButtonLabelRoom, 1.0, FMax(ButtonMaxWiden, 1.0));
    }
    Panel.SetVariableFloat(Field $ "._xscale", FieldScale / Widen);
    Panel.SetVariableFloat(Field $ "._x", FieldMid - Panel.GetVariableFloat(Field $ "._width") / 2.0);
    ButtonLabel = Label;
    if (Widen != ButtonWiden)
    {
        PlanLog("the Plan button: '" $ Label $ "' is " $ Width $ " units wide, art widened " $ Widen $ " times");
        ButtonWiden = Widen;
        PlaceButton(Panel);
    }
}

public function RestoreButtonLabel(BioSFPanel Panel)
{
    if (ButtonLabel != "" && Panel.GetVariableString(ButtonPath() $ ".backBtn.buttonText.text.text") != ButtonLabel)
    {
        LayoutButtonLabel(Panel, ButtonLabel);
    }
}

// The art in stage units while it is drawn (the director's arrow tests it every frame).
public function bool ButtonRect(out float Left, out float Top, out float Width, out float Height)
{
    if (!IsButtonShown())
    {
        return FALSE;
    }
    Left = ButtonX() + ButtonWiden * ButtonArtLeft;
    Top = PlanButtonY + ButtonYScale / 100.0 * ButtonArtTop;
    Width = ButtonWiden * ButtonArtWidth;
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

// The map's banner clip that shows Host on the stage now (the relay's MainNativeBanner), -1 for none.
public function int NativeBanner(BioSFPanel Panel, Actor Host)
{
    local string Path;
    local int Main;
    local int K;

    Main = -1;
    if (Live.MapCam == None)
    {
        return -1;
    }
    for (K = 0; K < Live.MapCam.m_pScaleformObjects.Length; K++)
    {
        Path = "_root.PlanetName" $ K;
        if (Live.MapCam.m_pScaleformObjects[K] != Host || !Panel.IsAvailable(Path)
            || !Panel.GetVariableBool(Path $ "._visible") || Abs(Panel.GetVariableFloat(Path $ "._x")) >= OffStage)
        {
            continue;
        }
        if (Main < 0)
        {
            Main = K;
        }
    }
    return Main;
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
    BindClips(Panel);
    PlaceMark(C, Panel);
    PlaceTimeLeft(C, Panel);
    DrawDots(C);
    DrawRouteLinks(C);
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
        N = Clamp(Round(VSize2D(Q - P) / Space), 4, 240);
        Remaining = bFlying ? Live.Smooth(Live.LegFraction()) : 0.0;
        S = (Live.Director.WorldInfo.RealTimeSeconds * DotDrift * Px) % Space / Space;
        for (I = 0; I < N; I++)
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
                DrawLocator(C, P, Q - P, Px);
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
    if (VSize2D(Forward) < 0.01 || Centre.X < 0.0 || Centre.X > C.SizeX || Centre.Y < 0.0 || Centre.Y > C.SizeY)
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

public function DrawJumpCount(BioSFPanel Panel, float X, float Y)
{
    local GalaxyMapNormandyCourse Route;

    Route = GalaxyMapNormandyCourse(Live.Plan);
    if (Route == None || !Route.IsReady() || Route.JumpCount == 0)
    {
        HideClip(3);
        return;
    }
    WantClip(3, BoxFrame, Repl(JumpPattern, "{0}", string(Route.JumpCount)));
    if (Clips[3].State != EViewClip.VC_None && Clips[3].Frame != 0)
    {
        Panel.SetClipLocation(ClipPath(3), float(int(X)), float(int(Y + 35.0 * ClipScale / 100.0)));
        SetClip(3, EViewClip.VC_Shown);
    }
}

// The travel time box under the mark's own banner when the map draws one, else under an orange banner of ours with the
// mark's name (design 4.7). Hidden while the map zooms or pauses, and while nothing is to say (the route still builds).
public function PlaceMark(Canvas C, BioSFPanel Panel)
{
    local string Path;
    local float X;
    local float Y;
    local float XS;
    local float YS;
    local int K;
    local int Frame;
    local bool bLocal;
    local Vector Marker;

    bEtaDrawn = FALSE;
    if (Plan != EPlan.PL_Marked || EtaText == "" || !Live.bMapSettled)
    {
        HideClip(0);
        HideClip(1);
        HideClip(3);
        return;
    }
    bLocal = Live.Navigation.AtSystem(MarkWorld) && MarkActor != None && !MarkActor.bDeleteMe;
    if (bLocal)
    {
        Marker = MarkActor.Location;
        if (MarkWorld % 100 == 0)
        {
            Marker = Live.MapCam.m_pCenterObject.Location;
            if (bMarkRelay)
            {
                Marker += Live.PreviewOffset;
            }
        }
    }
    K = bLocal && MarkWorld % 100 != 0 ? NativeBanner(Panel, MarkActor) : -1;
    // The relay already draws its own inverted name banner. Stack the two travel lines
    // under that label as for a planet, without drawing a second name on top of it.
    if (bLocal && bMarkRelay && Panel.IsAvailable("_root.gmnRelayTag")
        && Panel.GetVariableBool("_root.gmnRelayTag._visible"))
    {
        Path = "_root.gmnRelayTag";
    }
    else if (K >= 0)
    {
        Path = "_root.PlanetName" $ K;
    }
    if (Path != "")
    {
        HideClip(0);
        X = Panel.GetVariableFloat(Path $ "._x");
        Y = Panel.GetVariableFloat(Path $ "._y");
        XS = Panel.GetVariableFloat(Path $ "._xscale");
        YS = Panel.GetVariableFloat(Path $ "._yscale");
        Frame = Clamp(Panel.GetVariableInt(Path $ "._currentframe"), 1, SubOffsets.Length);
        X += SubOffsets[Frame - 1].X * XS / 100.0;
        Y += SubOffsets[Frame - 1].Y * Abs(YS) / 100.0;
        if (YS < 0.0)
        {
            // The inverted relay banner places the text field 18 units lower
            // than a regular planet label at 100 percent scale.
            Y += (FlipDrop + (bMarkRelay ? 18.0 : 0.0)) * Abs(YS) / 100.0;
        }
    }
    else
    {
        if (!bLocal || (Live.MapCam.m_pSelectedObject != None && !OnMark(Live.MapCam.m_pSelectedObject))
            || !ToStage(C, Marker, X, Y) || X < 40.0 || X > StageWidth - 250.0
            || Y < 70.0 || Y > StageHeight - 140.0)
        {
            // Mark may be outside the window, or in a different cluster while reviewing the path.
            // Leave room for the game labels along the right side of the galaxy.
            X = 43.0;
            Y = StageHeight - 144.0;
        }
        X = float(int(X));
        Y = float(int(Y));
        if (MarkName != "")
        {
            WantClip(0, NameFrame, MarkName);
            if (Clips[0].State != EViewClip.VC_None && Clips[0].Frame != 0)
            {
                Panel.SetClipLocation(ClipPath(0), X, Y);
                SetClip(0, EViewClip.VC_Shown);
                X += SubOffsets[NameFrame - 1].X * ClipScale / 100.0;
                Y += SubOffsets[NameFrame - 1].Y * ClipScale / 100.0;
            }
        }
        else
        {
            HideClip(0);
        }
    }
    X = FClamp(X, 16.0, StageWidth - 244.0);
    Y = FClamp(Y, 30.0, StageHeight - 119.0);
    DrawJumpCount(Panel, X, Y);
    WantClip(1, BoxFrame, EtaText);
    if (Clips[1].State == EViewClip.VC_None || Clips[1].Frame == 0)
    {
        return;
    }
    Panel.SetClipLocation(ClipPath(1), float(int(X)), float(int(Y)));
    SetClip(1, EViewClip.VC_Shown);
    bEtaDrawn = Clips[1].State == EViewClip.VC_Shown;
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
    local float Run;
    local float L;
    local float T;
    local bool bBack;
    local bool bPrevBack;
    local int I;

    DotsDrawn = 0;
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
    Run = 0.0;
    for (I = 0; I < DotPoints.Length; I++)
    {
        World = Centre;
        World.X += DotPoints[I].X;
        World.Y += DotPoints[I].Y;
        if (Abs(AxisZ.Z) > 0.01)
        {
            World.Z = Centre.Z - (AxisZ.X * DotPoints[I].X + AxisZ.Y * DotPoints[I].Y) / AxisZ.Z;
        }
        bBack = ((World - ViewLocation) Dot ViewDir) <= 0.0;
        B = C.Project(World);
        if (I > 0 && !bBack && !bPrevBack)
        {
            L = Sqrt((B.X - A.X) * (B.X - A.X) + (B.Y - A.Y) * (B.Y - A.Y));
            while (Next <= Run + L)
            {
                T = L > 0.0 ? (Next - Run) / L : 0.0;
                if (DotHidden[I - 1] == 0 || DotHidden[I] == 0)
                {
                    if ((T < 0.5 ? DotHidden[I - 1] : DotHidden[I]) == 0)
                    {
                        DrawDot(C, A.X + (B.X - A.X) * T, A.Y + (B.Y - A.Y) * T, Size);
                    }
                }
                Next += Spacing;
            }
            Run += L;
        }
        A = B;
        bPrevBack = bBack;
    }
}

// One soft dot of Size pixels: the middle rows full width, the first and last rows narrower.
public function DrawDot(Canvas C, float X, float Y, float Size)
{
    local float Top;
    local float Row;
    local float Inset;

    if (X < 0.0 || Y < 0.0 || X > float(C.SizeX) || Y > float(C.SizeY))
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
            MarkOrConfirm(World, "live_call LiveDebugMark");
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
        $ string(GetEnum(Enum'EPlanButton', PlanButton)) $ " '" $ ButtonLabel $ "'; pads Y " $ PadText(0) $ ", A "
        $ PadText(1) $ " (checks left " $ PadChecks $ "); dots " $ DotPoints.Length $ " points, " $ DotsDrawn $ " drawn";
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
    Clips = ({Name = "gmnPlanName", Depth = 1042200}, {Name = "gmnPlanEta", Depth = 1042201}, {Name = "gmnTripLeft", Depth = 1042202}, {Name = "gmnJumpCount", Depth = 1042203})
    Pads = ({Key = "Y"}, {Key = "A"})
    PadCheckTicks = 3
    PadRewriteMax = 12
    ConfirmDelay = 0.5
    EtaRound = 5.0
    PlanButtonCentreX = 390.0
    PlanButtonY = 655.1
    ButtonSymbol = "backAnim"
    ButtonName = "gmnPlan"
    ButtonDepth = 999001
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
    SubOffsets = ({X = 0.0, Y = 0.0}, {X = 0.0, Y = 0.0}, {X = 0.0, Y = 35.0}, {X = -33.0, Y = 46.0}, {X = -33.0, Y = 46.0})
    StageWidth = 1280.0
    StageHeight = 720.0
    OffStage = 100000.0
    ClipAttachTries = 3
    ClipAttachDelay = 1.0
    NameFrame = 5
    BoxFrame = 3
    FlipDrop = 41.3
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
    PadPlanId = "$74220038"
    PadCloseId = "$74220039"
    PadCourseId = "$74220040"
    PadScanId = "$136916"
    EnglishPlan = "Plan Course"
    EnglishClose = "Close Planning"
    EnglishCourse = "Set Course"
    EnglishTravel = "Travel time {0}"
    EnglishLeft = "Time left {0}"
    EnglishClock = "{0}:{1}"
    EnglishSeconds = "{0} s"
    EnglishNoRoute = "No route"
}
