Class GalaxyMapNormandyMissionLines extends GalaxyMapNormandyLinesBase;

// Galaxy Map Normandy's mission lines (docs/how-it-works.md, "Mission lines"). As
// in Mass Effect 2 and 3, small blue boxes under the names on the galaxy map list the missions and assignments that
// wait there, in the journal's own words (so every language shows its own text, with no translation work):
// - galaxy view: under each cluster's name; cluster view: under each system's; system view: under the banner of each
//   arrow at the system's edge (the relay's edge banners), for the system the arrow points to.
// - Main missions first, then by quest id. At most MaxLines boxes (SelectedMaxLines under the cursor, EdgeMaxLines on an
//   arrow); with more, the last box reads "+N more" (string 74220072).
// - A place whose name the map does not show gets our own blue name banner, the lines under it (bOwnBanners).
// - Under the relay's own stacks (the relay system's "Mass Relay" and planet boxes, the edge banners), the lines follow
//   where the relay noted that its stack ends (StackEnd).
// The class is compiled into GalaxyMapNormandy_NOR10.pcc (package tree GalaxyMapNormandyMissions) with the mission table
// GalaxyMapNormandyMissionTable, which tools/missions/make_table.py writes at build time from src/missions/*.tsv (script
// cannot read the game's quest maps). Nothing of it is loaded at boot. It never names the director's or the relay's
// class: that would pull copies of them into the level's package.
// What waits where (Recompute): one snapshot of the plot table and the journal (SFXSaveGame.SavePlotData, read only, the
// way Quest Tracker reads it), then for each place of the table: its quest is open, its latest task is one of the place's
// tasks, its "until" bool is not set, and the map's own landing or visibility tests of the place pass. The line's words
// are the title of the quest's latest journal goal whose test is true (else its first goal).
// Every line is a box clip of the movie's own PlanetName symbol, on frame 3 with only its blue sub box shown, as the
// relay's "Mass Relay" box. A stack of boxes sits in one empty clip of its own (a container, gmnMis<n>), so that a frame
// moves one clip per stack, not one per box (spike S2, 2026-12-08: attachMovie inside a createEmptyMovieClip container
// works on the map's panel). The two calls that take arguments go through LE1's GFxUI objects (GFxMovie.GetVariableObject,
// GFxValue.CreateEmptyMovieClip and AttachMovie), the route the spike ran; the rest goes through BioSFPanel, as the
// relay's banners do. Nothing here is saved.

// The missions this object knows. SetData makes each change.
//   None: never worked out. Dirty: worked out before a close, a Kismet pause (an arrival call) or a new map panel, to be
//   done again at the next tick the lines are wanted. Fresh: worked out on this opening (and checked again every
//   RecheckSeconds while the map is calm).
enum EMissionData
{
    MD_None,
    MD_Dirty,
    MD_Fresh
};

// A clip of ours in the map's movie: a stack's container, a name banner, or a box in a container. SetClip (containers
// and names) and SetBox (boxes) make each change.
//   None: no clip in the movie. Hidden: made, not drawn. Shown: drawn where the last frame put it.
enum EMissionClip
{
    MC_None,
    MC_Hidden,
    MC_Shown
};

// A place with a mission waiting: the quest, the place's world (ccsspp planet, ccss00 system, cc0000 cluster), the
// line's words and whether it is a main mission.
struct MissionLit
{
    var int Quest;
    var int World;
    var string Text;
    var bool bMission;
};

// A place on the map that carries lines in this view: a cluster at galaxy view (cc0000), a system at cluster view, an
// edge arrow's system at system view (ccss00), and the map's actor of it (None for an edge arrow). Total: lines that
// wait there (each title once, none that repeats a word of the stack above); Count: the boxes that show (at most the
// cap). Clip: its container in Clips, Name: its name banner in Clips (-1: none). Native: the slot K of the map's own
// banner drawn for it (_root.PlanetName<K>), with that banner's frame, scale and sub-line words, read every
// NativeScanInterval. Dedupe: the words of the stack above the lines when they were last worked out (FitLines); bNamed:
// they were worked out under our own name banner. NameText: its name from the map's tables, once read (bNameRead).
struct MissionAnchor
{
    var int World;
    var Actor Item;
    var int Total;
    var int Count;
    var int Clip;
    var int Name;
    var int Native;
    var int NativeFrame;
    var float NativeXScale;
    var float NativeYScale;
    var string NativeText;
    var string Dedupe;
    var bool bNamed;
    var bool bNameRead;
    var string NameText;
};

// A container or a name banner. Name and Depth are fixed by its index (EnsureClip); World is the place it serves now (0:
// free). Attaches and NextAttachTime count the failed tries to make it on the current panel. X, Y, XScale and YScale are
// where and how large the movie has it (a move or scale is sent only on a change). A container shows Lines boxes (Text:
// its first line, for reading only); a name banner shows Want on NameFrame, Text and Frame being what it holds (Frame 0
// until a word is in it). Drawn: the DrawSerial of the last frame that placed it. PlacedWorld and PlacedUnder: the place
// a container served and what it hung under when NotePlace last logged it, so that line comes once per container and
// base, not per frame.
struct MissionClip
{
    var string Name;
    var int Depth;
    var bool bName;
    var EMissionClip State;
    var int Attaches;
    var float NextAttachTime;
    var int World;
    var int Lines;
    var float X;
    var float Y;
    var float XScale;
    var float YScale;
    var int Frame;
    var string Text;
    var string Want;
    var int Drawn;
    var int PlacedWorld;
    var string PlacedUnder;
};

// A box in a container (Boxes[container * MisBoxSlots + slot], clip l<slot> at local y LinePitch * slot): its state, its
// failed tries on this panel, the words it should hold and the words it holds.
struct MissionBox
{
    var EMissionClip State;
    var int Attaches;
    var float NextAttachTime;
    var string Want;
    var string Text;
};

// The clips' ranges, in the Scaleform depths the mod keeps for them (1042000-1042199): containers gmnMis0-63 at
// 1042000-1042063 (Clips[0..63]), name banners gmnMisName0-15 at 1042100-1042115 (Clips[64..79]), and up to MisBoxSlots
// boxes per container.
const MisStackCap = 64;
const MisNameCap = 16;
const MisBoxSlots = 8;
const MisStackDepth = 1042000;
const MisNameDepth = 1042100;
// What a stack of lines hangs under in a frame (BaseOf): nothing, a stack of the relay's, a banner of the map's, our own
// name banner.
const MisBaseNone = 0;
const MisBaseStack = 1;
const MisBaseNative = 2;
const MisBaseName = 3;

var transient EMissionData Data;
// The places lit now, in display order (the table's order: main missions first, then quest, then world). DataSerial
// counts the changes. LitClusters and LitSystems: the clusters (cc) and systems (ccss) that hold at least one of them.
var transient array<MissionLit> Lit;
var transient int DataSerial;
var transient array<int> LitClusters;
var transient array<int> LitSystems;
// The one snapshot object (Recompute), made on first use and let go at each release.
var transient SFXSaveGame Save;
var transient float RecheckTime;
// Quests whose title gave no words (logged once each).
var transient array<int> EmptyTitles;
var transient array<MissionAnchor> Anchors;
var transient array<MissionClip> Clips;
var transient array<MissionBox> Boxes;
// The panel the clips are in, and the panel their failed tries were counted on (BindPanel).
var transient BioSFPanel ClipPanel;
var transient BioSFPanel AttachPanel;
// One per DrawLines frame; what the anchors were last built for (ScanDue); the last layout line logged.
var transient int DrawSerial;
var transient float NextScanTime;
var transient int ScanLevel;
var transient int ScanCluster;
var transient int ScanSerial;
var transient Actor ScanSelected;
var transient int ScanStacks;
var transient string LayoutNote;
// Attaches and applies left in this frame (AttachBudget).
var transient int Budget;
// Some clip of ours is in the movie (so a release has something to take out).
var transient bool bOnMap;
// The "+{0} more" pattern of this opening, from the mod's strings; the place names read from the map's tables.
var transient string MorePattern;
var transient array<int> NameWorlds;
var transient array<string> NameTexts;
var transient bool bCapLogged;
var transient bool bMovieLogged;

// Tuning; all can be changed live on this object while the map is open.
// The boxes per place: MaxLines, SelectedMaxLines for the place under the cursor, EdgeMaxLines on an edge arrow (at most
// MisBoxSlots). bOwnBanners: a place with lines whose name the map does not show gets our name banner (user call 1, on).
var int MaxLines;
var int SelectedMaxLines;
var int EdgeMaxLines;
var bool bOwnBanners;
// The PlanetName frames: LineFrame for a box (3: the blue sub box alone), NameFrame for a name banner (4: blue, as the
// map's banner of an unselected place). LinePitch: the distance from one box to the next in the container, in clip units
// (the sub box's height). A box's words wider than LineMaxWidth are squeezed sideways, to no less than LineShrinkMin of
// their width: the box's background has BannerFrames widths, the widest for words up to 476 units (the movie's own rule:
// frame = (width - 156) / 64 + 1).
var int LineFrame;
var int NameFrame;
var float LinePitch;
var float LineMaxWidth;
var float LineShrinkMin;
var int BannerFrames;
// The missions are checked again every RecheckSeconds while the map is calm; the map's own banners are read every
// NativeScanInterval and on every change of the cursor's object.
var float RecheckSeconds;
var float NativeScanInterval;
// At most AttachBudget clips made or filled per frame; at most ClipAttachTries failed tries per clip and map panel,
// ClipAttachDelay seconds apart.
var int AttachBudget;
var int ClipAttachTries;
var float ClipAttachDelay;
// The relay's numbers (GalaxyMapNormandyRelay): our name banners are drawn at ClipScale percent, as the map's own; a box
// goes under a banner on frame F at SubOffsets[F - 1] times the banner's scale; the stage is StageWidth x StageHeight,
// shown whole (showAll); a banner of the map's at |_x| of OffStage or more is not drawn.
var float ClipScale;
var array<Vector2D> SubOffsets;
var float StageWidth;
var float StageHeight;
var float OffStage;
// A container moves only when it is more than this off, in stage units.
var float MoveEpsilon;
// English for when the mod's string 74220072 gives nothing; MoreText logs it.
var string MoreFallback;

// ---- what the director calls ------------------------------------------------------------------------------------------

// Every director tick while the map is open: the missions are worked out on the first tick the lines are wanted after an
// opening or a pause, then checked again every RecheckSeconds while the map is calm.
public function TickLines(float DeltaTime)
{
    local string Why;

    BindPanel();
    if (!bWanted)
    {
        RecheckTime = 0.0;
        return;
    }
    if (Data != EMissionData.MD_Fresh)
    {
        Why = "the map is back";
        if (Data == EMissionData.MD_None)
        {
            Why = "first look";
        }
        RecheckTime = 0.0;
        if (Recompute(Why))
        {
            SetData(EMissionData.MD_Fresh, Lit.Length $ " places lit of " $ Class'GalaxyMapNormandyMissionTable'.default.Places.Length);
        }
        return;
    }
    if (!bMapSettled)
    {
        return;
    }
    RecheckTime += DeltaTime;
    if (RecheckTime >= RecheckSeconds)
    {
        RecheckTime = 0.0;
        Recompute("recheck");
    }
}

// Every HUD draw while the map is open, after the relay drew and noted its stacks: each place's boxes go under what is
// drawn there in this frame. Nothing shows while the camera zooms, the map is paused, or the lines are not wanted. The
// panel is checked once for the whole frame (FramePanel).
public function DrawLines(Canvas C)
{
    local BioSFPanel Panel;
    local int Level;
    local int I;

    if (C == None)
    {
        return;
    }
    Panel = FramePanel();
    if (Panel == None)
    {
        return;
    }
    DrawSerial++;
    if (!ShowNow())
    {
        HideShown(Panel);
        return;
    }
    Level = MapCam.m_nCurrentState;
    if (ScanDue(Level))
    {
        Scan(Panel, Level);
    }
    Budget = AttachBudget;
    for (I = 0; I < Anchors.Length; I++)
    {
        PlaceAnchor(C, Panel, Level, I);
    }
    HideUndrawn(Panel);
}

// The map closed or paused, the lines changed class, or the director goes: every clip leaves the movie while its panel
// still runs (a closed movie gets no call), the snapshot object is let go, and the missions will be worked out again at
// the next opening. A second call does nothing.
public function ReleaseLines(string Why)
{
    local BioSFPanel Panel;
    local int I;
    local int Stacked;
    local int Named;

    ClearStacks();
    if (!bOnMap && Data != EMissionData.MD_Fresh && Save == None && Anchors.Length == 0)
    {
        return;
    }
    if (IsLivePanel(ClipPanel))
    {
        Panel = ClipPanel;
    }
    for (I = 0; I < Clips.Length; I++)
    {
        if (Clips[I].State != EMissionClip.MC_None)
        {
            if (Clips[I].bName)
            {
                Named++;
            }
            else
            {
                Stacked++;
            }
            SetClip(Panel, I, EMissionClip.MC_None);
        }
        Clips[I].World = 0;
        Clips[I].Lines = 0;
        Clips[I].Want = "";
    }
    for (I = 0; I < Boxes.Length; I++)
    {
        Boxes[I].State = EMissionClip.MC_None;
        Boxes[I].Text = "";
        Boxes[I].Want = "";
    }
    Anchors.Length = 0;
    NameWorlds.Length = 0;
    NameTexts.Length = 0;
    Save = None;
    MorePattern = "";
    LayoutNote = "";
    bCapLogged = FALSE;
    bOnMap = FALSE;
    ScanLevel = -1;
    // The attach tries belong to a panel, not to a release: a pause releases, the panel stays (BindPanel).
    if (!IsLivePanel(AttachPanel))
    {
        AttachPanel = None;
    }
    ClipPanel = None;
    if (Panel != None)
    {
        LogInternal("Missions: released (" $ Why $ "): " $ Stacked $ " stacks and " $ Named
            $ " name banners taken off the map", 'GalaxyMapNormandy');
    }
    else
    {
        LogInternal("Missions: released (" $ Why $ "): " $ Stacked $ " stacks and " $ Named
            $ " name banners gone with the map's panel", 'GalaxyMapNormandy');
    }
    if (Data == EMissionData.MD_Fresh)
    {
        SetData(EMissionData.MD_Dirty, Why);
    }
}

// ---- what waits where -------------------------------------------------------------------------------------------------

// The one place Data changes.
public function SetData(EMissionData NewData, string Why)
{
    if (NewData == Data)
    {
        return;
    }
    LogInternal("Missions: " $ DataName(Data) $ " -> " $ DataName(NewData) $ " (" $ Why $ ")", 'GalaxyMapNormandy');
    Data = NewData;
}

// Works out which places of the table have a mission waiting now (see the top of the class), and takes the result
// (TakeLit). FALSE, with nothing changed, while the game has no plot table.
public function bool Recompute(string Why)
{
    local BioWorldInfo BWI;
    local array<MissionPlace> Places;
    local array<MissionGoal> Goals;
    local array<int> IDs;
    local array<int> History;
    local array<MissionLit> Found;
    local int I;
    local int Q;
    local int Task;
    local int LastQuest;
    local string LastText;

    if (Director == None)
    {
        return FALSE;
    }
    BWI = BioWorldInfo(Director.WorldInfo);
    if (BWI == None || BWI.GetGlobalVariables() == None)
    {
        return FALSE;
    }
    if (Save == None)
    {
        Save = new (self) Class'SFXSaveGame';
    }
    if (Save == None)
    {
        return FALSE;
    }
    Save.SavePlotData();
    IDs = Save.PlotRecord.QuestIDs;
    Places = Class'GalaxyMapNormandyMissionTable'.default.Places;
    Goals = Class'GalaxyMapNormandyMissionTable'.default.Goals;
    for (I = 0; I < Places.Length; I++)
    {
        // The quest first: rows of a mod that is not installed (Pinnacle Station) have no quest, and their tests are not
        // run.
        Q = IDs.Find(Places[I].Quest);
        if (Q < 0 || Q >= Save.PlotRecord.QuestProgress.Length)
        {
            continue;
        }
        History = Save.PlotRecord.QuestProgress[Q].History;
        if (History.Length == 0)
        {
            continue;
        }
        Task = History[History.Length - 1];
        if (Task < 0 || Task > 30 || ((Places[I].Tasks >> Task) & 1) == 0)
        {
            continue;
        }
        if (Places[I].UntilBool != 0 && BWI.GetGlobalVariables().GetBool(Places[I].UntilBool))
        {
            continue;
        }
        if (Places[I].Gate != 0 && !BWI.CheckConditional(Places[I].Gate, Places[I].GateParam))
        {
            continue;
        }
        if (Places[I].Gate2 != 0 && !BWI.CheckConditional(Places[I].Gate2, Places[I].Gate2Param))
        {
            continue;
        }
        // The places of one quest follow each other in the table: its title is read once.
        if (Places[I].Quest != LastQuest)
        {
            LastQuest = Places[I].Quest;
            LastText = TitleText(BWI, Goals, Places[I].Quest, Places[I].GoalFirst, Places[I].GoalCount);
        }
        if (LastText == "")
        {
            continue;
        }
        Q = Found.Length;
        Found.Length = Q + 1;
        Found[Q].Quest = Places[I].Quest;
        Found[Q].World = Places[I].World;
        Found[Q].Text = LastText;
        Found[Q].bMission = Places[I].bMission;
    }
    TakeLit(Found, Why);
    return TRUE;
}

// The words of the quest's line: the title of its latest journal goal whose test is true (a conditional, or a bool),
// else of its first goal, as Quest Tracker picks it. "" when the talk files have no such string (logged once a quest).
public function string TitleText(BioWorldInfo BWI, out array<MissionGoal> Goals, int Quest, int First, int Count)
{
    local int J;
    local int Title;
    local string Text;

    if (First < 0 || Count <= 0 || First + Count > Goals.Length)
    {
        return "";
    }
    Title = Goals[First].Title;
    for (J = First + Count - 1; J > First; J--)
    {
        if ((Goals[J].Cond != 0 && BWI.CheckConditional(Goals[J].Cond, 0))
            || (Goals[J].Bool != 0 && BWI.GetGlobalVariables().GetBool(Goals[J].Bool)))
        {
            Title = Goals[J].Title;
            break;
        }
    }
    if (Title > 0)
    {
        Text = string(stringref(Title));
    }
    if (Text == "" && EmptyTitles.Find(Quest) < 0)
    {
        EmptyTitles.AddItem(Quest);
        LogInternal("Missions: quest " $ Quest $ "'s title, string " $ Title $ ", gave '': no line for it",
            'GalaxyMapNormandy');
    }
    return Text;
}

// The new list of lit places. Only a change is logged (one line per place that came, went or changed its words), and
// counted in DataSerial, so the layout is built again.
public function TakeLit(array<MissionLit> Found, string Why)
{
    local int I;
    local int J;
    local int Changes;

    for (I = 0; I < Lit.Length; I++)
    {
        J = LitIndex(Found, Lit[I].Quest, Lit[I].World);
        if (J < 0)
        {
            Changes++;
            LogInternal("Missions: - quest " $ Lit[I].Quest $ " at " $ Lit[I].World $ " (" $ Lit[I].Text $ ")",
                'GalaxyMapNormandy');
        }
        else if (Found[J].Text != Lit[I].Text)
        {
            Changes++;
            LogInternal("Missions: * quest " $ Lit[I].Quest $ " at " $ Lit[I].World $ " now reads (" $ Found[J].Text
                $ "), was (" $ Lit[I].Text $ ")", 'GalaxyMapNormandy');
        }
    }
    for (J = 0; J < Found.Length; J++)
    {
        if (LitIndex(Lit, Found[J].Quest, Found[J].World) < 0)
        {
            Changes++;
            LogInternal("Missions: + quest " $ Found[J].Quest $ " at " $ Found[J].World $ " (" $ Found[J].Text $ ")",
                'GalaxyMapNormandy');
        }
    }
    if (Changes == 0)
    {
        return;
    }
    Lit = Found;
    DataSerial++;
    LitClusters.Length = 0;
    LitSystems.Length = 0;
    for (I = 0; I < Lit.Length; I++)
    {
        if (LitClusters.Find(Lit[I].World / 10000) < 0)
        {
            LitClusters.AddItem(Lit[I].World / 10000);
        }
        if (Lit[I].World % 10000 != 0 && LitSystems.Find(Lit[I].World / 100) < 0)
        {
            LitSystems.AddItem(Lit[I].World / 100);
        }
    }
    LogInternal("Missions: " $ Lit.Length $ " places lit (" $ Why $ "), " $ Changes $ " changes, serial " $ DataSerial,
        'GalaxyMapNormandy');
}

public function int LitIndex(out array<MissionLit> List, int Quest, int World)
{
    local int I;

    for (I = 0; I < List.Length; I++)
    {
        if (List[I].Quest == Quest && List[I].World == World)
        {
            return I;
        }
    }
    return -1;
}

// ---- where the lines go -----------------------------------------------------------------------------------------------

// The lines may show in this frame: wanted, worked out on this opening (the list of an earlier opening waits for the
// next tick), the camera still (no zoom), the map not paused, at galaxy, cluster or system view. A zoom or pause can
// start between the director's tick and this draw; the map then hides its own banners at once, and ours go with them.
public function bool ShowNow()
{
    return bWanted && Data == EMissionData.MD_Fresh && MapCam != None && MapCam.m_fZoomTime == 0.0 && !MapCam.m_bPaused && MapCam.m_nCurrentState >= 1
        && MapCam.m_nCurrentState <= 3;
}

// The places are built again on a change of view, cluster, missions, the cursor's object or the relay's stacks, and
// every NativeScanInterval (the map's own banners change with the cursor and the map's visibility tests).
public function bool ScanDue(int Level)
{
    return Level != ScanLevel || ViewedCluster != ScanCluster || DataSerial != ScanSerial
        || MapCam.m_pSelectedObject != ScanSelected || (Level == 3 && Stacks.Length != ScanStacks)
        || Director.WorldInfo.RealTimeSeconds >= NextScanTime;
}

// The places that carry lines in this view, what each hangs under, and their words; clips no place uses any more are
// let go for others.
public function Scan(BioSFPanel Panel, int Level)
{
    local string Dedupe;
    local int Kind;
    local int I;

    ScanLevel = Level;
    ScanCluster = ViewedCluster;
    ScanSerial = DataSerial;
    ScanSelected = MapCam.m_pSelectedObject;
    ScanStacks = Stacks.Length;
    NextScanTime = Director.WorldInfo.RealTimeSeconds + NativeScanInterval;
    Anchors.Length = 0;
    if (Level == 3)
    {
        for (I = 0; I < Stacks.Length; I++)
        {
            AddAnchor(Stacks[I].World, None, Level);
        }
    }
    else
    {
        for (I = 0; I < MapCam.m_pDynamicObjects.Length; I++)
        {
            AddActorAnchor(MapCam.m_pDynamicObjects[I], Level);
        }
        for (I = 0; I < MapCam.m_pScaleformObjects.Length; I++)
        {
            AddActorAnchor(MapCam.m_pScaleformObjects[I], Level);
        }
        ScanNatives(Panel, Level);
    }
    for (I = 0; I < Clips.Length; I++)
    {
        if (Clips[I].World != 0 && AnchorAt(Clips[I].World) < 0)
        {
            FreeClip(Panel, I);
        }
    }
    for (I = 0; I < Anchors.Length; I++)
    {
        Kind = BaseOf(I, Level, Dedupe);
        FitLines(Panel, Level, I, Dedupe, Kind == MisBaseName);
    }
    NoteLayout(Level);
}

// A place the map shows (not hidden), when a mission waits there.
public function AddActorAnchor(Actor Item, int Level)
{
    if (Item != None && !Item.bDeleteMe && !Item.bHidden)
    {
        AddAnchor(WorldOfItem(Item, Level), Item, Level);
    }
}

// The place of a map object in this view, 0 for none: a cluster at galaxy view (tag ClusterNN: NN0000), a system of the
// shown cluster at cluster view (tag SystemNN: ccNN00). Places are matched by this, never by actor, so that two objects
// of the map for one place (a dynamic object and a banner's object) count as one.
public function int WorldOfItem(Actor Item, int Level)
{
    local string Tag;
    local int Number;

    if (Item == None)
    {
        return 0;
    }
    Tag = string(Item.Tag);
    if (Level == 1 && Left(Tag, 7) ~= "Cluster")
    {
        Number = int(Mid(Tag, 7));
        if (Number > 0 && Number < 100)
        {
            return Number * 10000;
        }
    }
    else if (Level == 2 && ViewedCluster > 0 && Left(Tag, 6) ~= "System")
    {
        Number = int(Mid(Tag, 6));
        if (Number > 0 && Number < 100)
        {
            return ViewedCluster * 10000 + Number * 100;
        }
    }
    return 0;
}

// A place, once, when a mission waits there: in the cluster at galaxy view (cluster codes included), in the system or on
// one of its planets otherwise.
public function AddAnchor(int World, Actor Item, int Level)
{
    local int I;

    if (World <= 0 || AnchorAt(World) >= 0)
    {
        return;
    }
    if (Level == 1)
    {
        if (World % 10000 != 0 || LitClusters.Find(World / 10000) < 0)
        {
            return;
        }
    }
    else if (World % 100 != 0 || (World / 100) % 100 == 0 || LitSystems.Find(World / 100) < 0)
    {
        return;
    }
    I = Anchors.Length;
    Anchors.Length = I + 1;
    Anchors[I].World = World;
    Anchors[I].Item = Item;
    Anchors[I].Clip = ClipOf(World, FALSE);
    Anchors[I].Name = ClipOf(World, TRUE);
    Anchors[I].Native = -1;
}

// The container (or name banner, bName) that serves World already, -1 for none: the anchors are built again at every
// scan, the clips stay with their places.
public function int ClipOf(int World, bool bName)
{
    local int I;

    for (I = 0; I < Clips.Length; I++)
    {
        if (Clips[I].World == World && Clips[I].bName == bName)
        {
            return I;
        }
    }
    return -1;
}

public function int AnchorAt(int World)
{
    local int I;

    for (I = 0; I < Anchors.Length; I++)
    {
        if (Anchors[I].World == World)
        {
            return I;
        }
    }
    return -1;
}

// The map's own banner of each place, as the relay finds the one of its relay system (MainNativeBanner): the map gives
// its clips PlanetName0 to n-1 to the objects of m_pScaleformObjects in order; a clip it does not draw is hidden or
// stands far off the stage. Of two for one place, one on another frame than 4 wins. Its frame, scale and sub line are
// read here; its place on the stage every frame.
public function ScanNatives(BioSFPanel Panel, int Level)
{
    local Actor Item;
    local string Path;
    local int Frame;
    local int I;
    local int K;

    for (I = 0; I < Anchors.Length; I++)
    {
        Anchors[I].Native = -1;
    }
    for (K = 0; K < MapCam.m_pScaleformObjects.Length; K++)
    {
        Item = MapCam.m_pScaleformObjects[K];
        I = AnchorAt(WorldOfItem(Item, Level));
        if (I < 0 || Item.bDeleteMe)
        {
            continue;
        }
        Path = NativePath(K);
        if (!Panel.IsAvailable(Path) || !Panel.GetVariableBool(Path $ "._visible")
            || Abs(Panel.GetVariableFloat(Path $ "._x")) >= OffStage)
        {
            continue;
        }
        Frame = Panel.GetVariableInt(Path $ "._currentframe");
        if (Anchors[I].Native < 0 || (Anchors[I].NativeFrame == 4 && Frame != 4))
        {
            Anchors[I].Native = K;
            Anchors[I].NativeFrame = Frame;
        }
    }
    for (I = 0; I < Anchors.Length; I++)
    {
        if (Anchors[I].Native >= 0)
        {
            Path = NativePath(Anchors[I].Native);
            Anchors[I].NativeText = Panel.GetVariableString(Path $ ".PlanetTextSub.text");
            Anchors[I].NativeXScale = Panel.GetVariableFloat(Path $ "._xscale");
            Anchors[I].NativeYScale = Panel.GetVariableFloat(Path $ "._yscale");
        }
    }
}

// What place I's lines hang under in this frame, and the words already shown there (Dedupe), first match wins:
// - a stack of the relay's for the place (system view: an edge arrow's banner; cluster view: the relay system, which
//   never falls through to the next two, as the relay decides what shows there);
// - the map's own banner of the place (ScanNatives);
// - our own name banner (bOwnBanners), named from the map's tables.
// MisBaseNone when nothing is drawn there in this frame; Dedupe is then the one the lines were made with.
public function int BaseOf(int I, int Level, out string Dedupe)
{
    local int St;
    local string Text;

    Dedupe = Anchors[I].Dedupe;
    St = StackIndex(Anchors[I].World);
    if (St >= 0 || Level == 3 || (Level == 2 && Anchors[I].World == RelayHostWorld))
    {
        if (St < 0 || Stacks[St].bSuppressed)
        {
            return MisBaseNone;
        }
        Dedupe = Stacks[St].Shown;
        return MisBaseStack;
    }
    if (Anchors[I].Native >= 0)
    {
        Dedupe = Anchors[I].NativeText;
        return MisBaseNative;
    }
    if (!bOwnBanners || Anchors[I].Item == None || Anchors[I].Item.bDeleteMe)
    {
        return MisBaseNone;
    }
    Text = NameTextOf(I);
    if (Text == "")
    {
        return MisBaseNone;
    }
    Dedupe = Text;
    return MisBaseName;
}

// Place I's lines: each lit title once, none that repeats a word of the stack above (Dedupe: the relay's words, the
// sub line of the map's banner, which Galaxy Map Trackers writes its words in, or the place's name), in display order;
// at most the cap of boxes, the last one "+N more" when more wait. The place takes a container (and a name banner
// when bName) for them, or lets go of what it held when it has none.
public function FitLines(BioSFPanel Panel, int Level, int I, string Dedupe, bool bName)
{
    local array<string> Texts;
    local string Set;
    local int Cap;
    local int Shown;
    local int C;
    local int N;
    local int J;
    local int S;

    Anchors[I].Dedupe = Dedupe;
    Anchors[I].bNamed = bName;
    Set = Dedupe;
    for (J = 0; J < Lit.Length; J++)
    {
        if (!LitIn(J, Anchors[I].World, Level) || InShown(Set, Lit[J].Text))
        {
            continue;
        }
        Texts.AddItem(Lit[J].Text);
        Set = AddShown(Set, Lit[J].Text);
    }
    Cap = CapOf(I, Level);
    Shown = Min(Texts.Length, Cap);
    Anchors[I].Total = Texts.Length;
    Anchors[I].Count = Shown;
    N = Anchors[I].Name;
    if (bName && Shown > 0)
    {
        if (N < 0)
        {
            N = TakeClip(Anchors[I].World, TRUE);
            Anchors[I].Name = N;
        }
        if (N >= 0)
        {
            Clips[N].Want = NameTextOf(I);
        }
    }
    else if (N >= 0)
    {
        FreeClip(Panel, N);
        Anchors[I].Name = -1;
    }
    C = Anchors[I].Clip;
    if (Shown == 0)
    {
        if (C >= 0)
        {
            FreeClip(Panel, C);
            Anchors[I].Clip = -1;
        }
        return;
    }
    if (C < 0)
    {
        C = TakeClip(Anchors[I].World, FALSE);
        Anchors[I].Clip = C;
    }
    if (C < 0)
    {
        return;
    }
    Clips[C].Lines = Shown;
    Clips[C].Text = Texts[0];
    for (S = 0; S < Shown; S++)
    {
        if (S == Shown - 1 && Texts.Length > Shown)
        {
            WantBox(C, S, MoreText(Texts.Length - Shown + 1));
        }
        else
        {
            WantBox(C, S, Texts[S]);
        }
    }
}

// Lit place J goes under World: same cluster at galaxy view, same system at cluster and system view (a cluster code
// never matches a system, so those lines show only at galaxy view).
public function bool LitIn(int J, int World, int Level)
{
    if (Level == 1)
    {
        return Lit[J].World / 10000 == World / 10000;
    }
    return Lit[J].World / 100 == World / 100;
}

// Text is one of the words of Set (joined by Chr(10), AddShown).
public function bool InShown(string Set, string Text)
{
    return Set != "" && InStr(Chr(10) $ Set $ Chr(10), Chr(10) $ Text $ Chr(10)) >= 0;
}

public function int CapOf(int I, int Level)
{
    local int Cap;

    Cap = MaxLines;
    if (Level == 3)
    {
        Cap = EdgeMaxLines;
    }
    else if (WorldOfItem(MapCam.m_pSelectedObject, Level) == Anchors[I].World)
    {
        Cap = SelectedMaxLines;
    }
    return Clamp(Cap, 1, MisBoxSlots);
}

// "+N more" from the mod's string 74220072 ({0}: the number, digits only), read once per opening. An empty string gets
// the English default, and the log says so.
public function string MoreText(int More)
{
    if (MorePattern == "")
    {
        MorePattern = string($74220072);
        if (MorePattern == "")
        {
            LogInternal("Missions: string 74220072 gave '': English stands in (" $ MoreFallback $ ")",
                'GalaxyMapNormandy');
            MorePattern = MoreFallback;
        }
    }
    return Repl(MorePattern, "{0}", string(More));
}

// Place I's name, the game's own string from the map's cluster or system table, read once per place and opening. A
// place with no name is logged once; it gets no banner of ours.
public function string NameTextOf(int I)
{
    local int K;
    local int Ref;
    local string Text;

    if (Anchors[I].bNameRead)
    {
        return Anchors[I].NameText;
    }
    K = NameWorlds.Find(Anchors[I].World);
    if (K >= 0)
    {
        Text = NameTexts[K];
    }
    else
    {
        Ref = NameRefOf(Anchors[I].World);
        if (Ref > 0)
        {
            Text = string(stringref(Ref));
        }
        if (Text == "")
        {
            LogInternal("Missions: " $ Anchors[I].World $ " has no name in the map's tables (string " $ Ref
                $ "): no banner of ours there", 'GalaxyMapNormandy');
        }
        NameWorlds.AddItem(Anchors[I].World);
        NameTexts.AddItem(Text);
    }
    Anchors[I].bNameRead = TRUE;
    Anchors[I].NameText = Text;
    return Text;
}

// The Name (a string id) of a cluster (cc0000) or a system (ccss00) in the map's tables, 0 when not found: the director's
// ClusterRowOf and SystemNameRef.
public function int NameRefOf(int World)
{
    local Bio2DA Table;
    local name Label;
    local string Wanted;
    local int ClusterRow;
    local int Cluster;
    local int Row;
    local int Ref;

    if (MapCam == None)
    {
        return 0;
    }
    if (World % 10000 == 0)
    {
        Table = MapCam.m_pClusterTable;
        Wanted = "Cluster" $ TwoDigits(World / 10000);
        for (Row = 0; Table != None && Row < Table.GetNumRows(); Row++)
        {
            if (Table.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= Wanted)
            {
                return Table.GetIntEntryIN(Row, 'Name', Ref) ? Ref : 0;
            }
        }
        return 0;
    }
    ClusterRow = ClusterRowOf(World / 10000);
    Table = MapCam.m_pSystemTable;
    Wanted = "System" $ TwoDigits((World / 100) % 100);
    for (Row = 0; ClusterRow >= 0 && Table != None && Row < Table.GetNumRows(); Row++)
    {
        if (Table.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= Wanted
            && Table.GetIntEntryIN(Row, 'Cluster', Cluster) && Cluster == ClusterRow)
        {
            return Table.GetIntEntryIN(Row, 'Name', Ref) ? Ref : 0;
        }
    }
    return 0;
}

// The row number, in the map's cluster table, of the cluster with this number, -1 for none (the system table names a
// system's cluster by it).
public function int ClusterRowOf(int Number)
{
    local Bio2DA Table;
    local name Label;
    local int Row;

    Table = MapCam.m_pClusterTable;
    for (Row = 0; Table != None && Row < Table.GetNumRows(); Row++)
    {
        if (Table.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= ("Cluster" $ TwoDigits(Number)))
        {
            return Table.GetRowNumber(Row);
        }
    }
    return -1;
}

public function string TwoDigits(int Number)
{
    if (Number < 10)
    {
        return "0" $ Number;
    }
    return string(Number);
}

// One line when the places with lines (and how many wait at each) changed.
public function NoteLayout(int Level)
{
    local string Note;
    local int I;

    Note = "level " $ Level;
    if (Level >= 2)
    {
        Note = Note $ ", cluster " $ ViewedCluster;
    }
    Note = Note $ ":";
    for (I = 0; I < Anchors.Length; I++)
    {
        if (Anchors[I].Total > 0)
        {
            Note = Note $ " " $ Anchors[I].World $ " (" $ Anchors[I].Total $ ")";
        }
    }
    if (Note != LayoutNote)
    {
        LayoutNote = Note;
        LogInternal("Missions: lines at " $ Note, 'GalaxyMapNormandy');
    }
}

// ---- drawing ----------------------------------------------------------------------------------------------------------

// Place I's lines in this frame, under what BaseOf finds there. A change of the words above them works them out again.
public function PlaceAnchor(Canvas C, BioSFPanel Panel, int Level, int I)
{
    local string Dedupe;
    local string Path;
    local int Kind;
    local int St;
    local int N;
    local float X;
    local float Y;

    Kind = BaseOf(I, Level, Dedupe);
    if (Kind == MisBaseNone)
    {
        return;
    }
    if (Dedupe != Anchors[I].Dedupe || (Kind == MisBaseName) != Anchors[I].bNamed)
    {
        FitLines(Panel, Level, I, Dedupe, Kind == MisBaseName);
    }
    if (Anchors[I].Count <= 0 || Anchors[I].Clip < 0)
    {
        return;
    }
    if (Kind == MisBaseStack)
    {
        St = StackIndex(Anchors[I].World);
        PlaceStack(Panel, I, Stacks[St].X, Stacks[St].Y, Stacks[St].Frame, Stacks[St].XScale, Stacks[St].YScale,
            "the relay's stack");
        return;
    }
    if (Kind == MisBaseNative)
    {
        // The slot must still hold the place: the map reorders its slots when the cursor's object changes (a scan
        // follows at once, ScanDue).
        N = Anchors[I].Native;
        if (N >= MapCam.m_pScaleformObjects.Length
            || WorldOfItem(MapCam.m_pScaleformObjects[N], Level) != Anchors[I].World)
        {
            return;
        }
        Path = NativePath(N);
        X = Panel.GetVariableFloat(Path $ "._x");
        Y = Panel.GetVariableFloat(Path $ "._y");
        if (Abs(X) >= OffStage)
        {
            return;
        }
        PlaceStack(Panel, I, X, Y, Anchors[I].NativeFrame, Anchors[I].NativeXScale, Anchors[I].NativeYScale,
            "the map's banner");
        return;
    }
    N = Anchors[I].Name;
    if (N >= 0 && PlaceName(C, Panel, I, X, Y))
    {
        PlaceStack(Panel, I, X, Y, NameFrame, Clips[N].XScale, Clips[N].YScale, "our name banner");
    }
}

// Place I's container under a banner or box at X, Y (stage units) on frame Frame at XScale, YScale percent: its first
// box where the relay puts a box under such a banner (SubOffsets), the container at that banner's scale, so that its
// boxes, LinePitch apart inside it, chain as the relay's boxes do. Shown once its first box holds its words. Under names
// what it hangs under, for the one line logged when a container first hangs under a base (NotePlace).
public function PlaceStack(BioSFPanel Panel, int I, float X, float Y, int Frame, float XScale, float YScale,
    string Under)
{
    local string Path;
    local float BaseX;
    local float BaseY;
    local int C;

    C = Anchors[I].Clip;
    if (C < 0 || Frame < 1 || Frame > SubOffsets.Length || XScale <= 0.0 || YScale <= 0.0)
    {
        return;
    }
    if (Clips[C].State == EMissionClip.MC_None)
    {
        if (Budget <= 0 || !TryDue(Clips[C].Attaches, Clips[C].NextAttachTime))
        {
            return;
        }
        Budget--;
        SetClip(Panel, C, EMissionClip.MC_Hidden);
        if (Clips[C].State == EMissionClip.MC_None)
        {
            return;
        }
    }
    if (!FillBoxes(Panel, C))
    {
        return;
    }
    Path = ClipPath(C);
    BaseX = X;
    BaseY = Y;
    X = float(int(X + SubOffsets[Frame - 1].X * XScale / 100.0));
    Y = float(int(Y + (SubOffsets[Frame - 1].Y + (LineWorld != 0 && Anchors[I].World == LineWorld ? LinePitch : 0.0))
        * YScale / 100.0));
    if (XScale != Clips[C].XScale)
    {
        Panel.SetVariableFloat(Path $ "._xscale", XScale);
        Clips[C].XScale = XScale;
    }
    if (YScale != Clips[C].YScale)
    {
        Panel.SetVariableFloat(Path $ "._yscale", YScale);
        Clips[C].YScale = YScale;
    }
    if (Abs(X - Clips[C].X) > MoveEpsilon || Abs(Y - Clips[C].Y) > MoveEpsilon)
    {
        Panel.SetClipLocation(Path, X, Y);
        Clips[C].X = X;
        Clips[C].Y = Y;
    }
    NotePlace(Panel, I, C, Under, Frame, XScale, YScale, BaseX, BaseY);
    Clips[C].Drawn = DrawSerial;
    SetClip(Panel, C, EMissionClip.MC_Shown);
}

// One line when container C first hangs under a base for place I (again after a release or a new panel): the base's
// origin (whole stage units, as PlaceStack cuts them), frame and scale; where the container's first line stands from
// that origin, as the movie has it (read back) and as it was sent (whole units both, so they match exactly when the
// movie holds what was sent); and SubOffsets' rule for that frame at that scale. The tests read it: under the relay's
// stack (frame 3), a first line straight under the stack's last box, 0 across and below it.
public function NotePlace(BioSFPanel Panel, int I, int C, string Under, int Frame, float XScale, float YScale,
    float BaseX, float BaseY)
{
    if (Clips[C].PlacedWorld == Anchors[I].World && Clips[C].PlacedUnder == Under)
    {
        return;
    }
    Clips[C].PlacedWorld = Anchors[I].World;
    Clips[C].PlacedUnder = Under;
    LogInternal("Missions: " $ Anchors[I].World $ " hangs under " $ Under $ " (frame " $ Frame $ " at " $ Round(YScale)
        $ " %, origin " $ int(BaseX) $ ", " $ int(BaseY) $ "): its first line at "
        $ (Round(Panel.GetVariableFloat(ClipPath(C) $ "._x")) - int(BaseX)) $ ", "
        $ (Round(Panel.GetVariableFloat(ClipPath(C) $ "._y")) - int(BaseY)) $ " from it in the movie (sent: "
        $ (Round(Clips[C].X) - int(BaseX)) $ ", " $ (Round(Clips[C].Y) - int(BaseY)) $ "; the rule: "
        $ int(SubOffsets[Frame - 1].X * XScale / 100.0) $ ", " $ int(SubOffsets[Frame - 1].Y * YScale / 100.0) $ ")",
        'GalaxyMapNormandy');
}

// Container C's boxes: the first Lines made, filled with their words and shown (within this frame's budget), the
// others hidden. A box whose words changed is filled again, and hidden until it is. TRUE when the first box shows.
public function bool FillBoxes(BioSFPanel Panel, int C)
{
    local int S;
    local int B;

    for (S = 0; S < MisBoxSlots; S++)
    {
        B = C * MisBoxSlots + S;
        if (S >= Clips[C].Lines)
        {
            if (B < Boxes.Length && Boxes[B].State == EMissionClip.MC_Shown)
            {
                SetBox(Panel, C, S, EMissionClip.MC_Hidden);
            }
            continue;
        }
        if (B >= Boxes.Length)
        {
            Boxes.Length = B + 1;
        }
        if (Boxes[B].State == EMissionClip.MC_None)
        {
            if (Budget <= 0 || !TryDue(Boxes[B].Attaches, Boxes[B].NextAttachTime))
            {
                continue;
            }
            Budget--;
            SetBox(Panel, C, S, EMissionClip.MC_Hidden);
            if (Boxes[B].State == EMissionClip.MC_None)
            {
                continue;
            }
        }
        if (Boxes[B].Text != Boxes[B].Want)
        {
            if (Budget <= 0 || Boxes[B].Want == "")
            {
                SetBox(Panel, C, S, EMissionClip.MC_Hidden);
                continue;
            }
            Budget--;
            Boxes[B].Text = ApplyBanner(Panel, BoxPath(C, S), LineFrame, Boxes[B].Want);
        }
        SetBox(Panel, C, S, EMissionClip.MC_Shown);
    }
    B = C * MisBoxSlots;
    return B < Boxes.Length && Boxes[B].State == EMissionClip.MC_Shown;
}

// Place I's own name banner, its tip on the place's point as the map's banners are (the relay's PlaceHostBanner). A
// point far off the screen stops one stage beyond the part the screen shows, so that int() never overflows; a point
// behind the camera hides it. X and Y come back as the banner's origin. FALSE when it is not drawn in this frame.
public function bool PlaceName(Canvas C, BioSFPanel Panel, int I, out float X, out float Y)
{
    local float MinX;
    local float MaxX;
    local float MinY;
    local float MaxY;
    local int N;

    N = Anchors[I].Name;
    if (N < 0 || Anchors[I].Item == None || Anchors[I].Item.bDeleteMe)
    {
        return FALSE;
    }
    if (Clips[N].State == EMissionClip.MC_None)
    {
        if (Budget <= 0 || !TryDue(Clips[N].Attaches, Clips[N].NextAttachTime))
        {
            return FALSE;
        }
        Budget--;
        SetClip(Panel, N, EMissionClip.MC_Hidden);
        if (Clips[N].State == EMissionClip.MC_None)
        {
            return FALSE;
        }
    }
    if (Clips[N].Text != Clips[N].Want || Clips[N].Frame != NameFrame)
    {
        if (Budget <= 0 || Clips[N].Want == "")
        {
            return FALSE;
        }
        Budget--;
        Clips[N].Text = ApplyBanner(Panel, ClipPath(N), NameFrame, Clips[N].Want);
        Clips[N].Frame = NameFrame;
    }
    if (!StageBounds(C, MinX, MaxX, MinY, MaxY) || !ToStage(C, Anchors[I].Item.Location, X, Y))
    {
        return FALSE;
    }
    X = float(int(FClamp(X, MinX - StageWidth, MaxX + StageWidth)));
    Y = float(int(FClamp(Y, MinY - StageHeight, MaxY + StageHeight)));
    if (Abs(X - Clips[N].X) > MoveEpsilon || Abs(Y - Clips[N].Y) > MoveEpsilon)
    {
        Panel.SetClipLocation(ClipPath(N), X, Y);
        Clips[N].X = X;
        Clips[N].Y = Y;
    }
    Clips[N].Drawn = DrawSerial;
    SetClip(Panel, N, EMissionClip.MC_Shown);
    return TRUE;
}

// The words into a PlanetName clip at Path, in the movie's own order (the relay's ApplyClip). Going to a frame makes the
// frame's fields again with the movie's defaults, so all of it is set after every change.
// - frame 3: the main box and its leader (PlanetNameBackGround) hidden, which leaves the blue box under it,
//   PlanetNameBackGround2, with the words in PlanetTextSub.
// - frames 4 and 5: the words in PlanetTextSub, under a bar; PlanetNameBackGround takes the width.
// PlanetText (the main name) and ActiveQuest (the quest mark) are never used. Words wider than LineMaxWidth are squeezed
// sideways in their field, to no less than LineShrinkMin: the field keeps its left edge, and the box's width is picked
// for the squeezed words, so they stay inside it (squeezing the whole clip would shrink the box with them). Returns Text.
public function string ApplyBanner(BioSFPanel Panel, string Path, int Frame, string Text)
{
    local string Field;
    local float Width;
    local float Squeeze;
    local int Banner;

    Field = Path $ ".PlanetTextSub";
    Panel.GotoFrameAndStop(Path, Frame);
    if (Panel.IsAvailable(Path $ ".ActiveQuest"))
    {
        Panel.SetClipVisibility(Path $ ".ActiveQuest", FALSE);
    }
    Panel.SetVariableString(Path $ ".PlanetText.text", "");
    Panel.SetClipVisibility(Path $ ".PlanetText", FALSE);
    Panel.SetClipVisibility(Field, TRUE);
    Panel.SetVariableFloat(Field $ "._xscale", 100.0);
    Panel.SetVariableString(Field $ ".text", Text);
    Panel.SetVariableString(Field $ ".autoSize", "left");
    Width = Panel.GetVariableFloat(Field $ "._width");
    if (Width > LineMaxWidth && LineMaxWidth > 0.0)
    {
        Squeeze = FMax(LineShrinkMin, LineMaxWidth / Width);
        Panel.SetVariableFloat(Field $ "._xscale", 100.0 * Squeeze);
        Width *= Squeeze;
    }
    Banner = Clamp(int((Width - 156.0) / 64.0 + 1.0), 1, Max(1, BannerFrames));
    if (Frame == 3)
    {
        Panel.SetClipVisibility(Path $ ".PlanetNameBackGround", FALSE);
        Panel.GotoFrameAndStop(Path $ ".PlanetNameBackGround2", Banner);
    }
    else
    {
        Panel.GotoFrameAndStop(Path $ ".PlanetNameBackGround", Banner);
    }
    return Text;
}

// Nothing of ours shows in this frame (a zoom, a pause, the lines not wanted): what shows is hidden, nothing is let go.
public function HideShown(BioSFPanel Panel)
{
    local int I;

    for (I = 0; I < Clips.Length; I++)
    {
        if (Clips[I].State == EMissionClip.MC_Shown)
        {
            SetClip(Panel, I, EMissionClip.MC_Hidden);
        }
    }
}

// A container or name banner this frame did not place is hidden.
public function HideUndrawn(BioSFPanel Panel)
{
    local int I;

    for (I = 0; I < Clips.Length; I++)
    {
        if (Clips[I].State == EMissionClip.MC_Shown && Clips[I].Drawn != DrawSerial)
        {
            SetClip(Panel, I, EMissionClip.MC_Hidden);
        }
    }
}

// ---- the clips --------------------------------------------------------------------------------------------------------

// The panel of this frame: the map's panel, the clips' panel, and still run by the game. Checked once per frame: a call
// on a closed movie's panel crashes the game (0x1aead0).
public function BioSFPanel FramePanel()
{
    BindPanel();
    if (ClipPanel == None || ClipPanel != MapPanel || !IsLivePanel(ClipPanel))
    {
        return None;
    }
    return ClipPanel;
}

// Each opening of the map loads a new movie in a new panel. When the map's panel is not the one the clips are in, they
// went with the old movie (or leave it, while it still runs), and the missions are worked out again; a new panel gets
// fresh attach tries. With no map panel (a pause, a close), nothing changes here: ReleaseLines takes the clips out.
public function BindPanel()
{
    local BioSFPanel Panel;
    local int I;

    if (MapPanel == None || MapPanel == ClipPanel)
    {
        return;
    }
    if (ClipPanel != None)
    {
        if (IsLivePanel(ClipPanel))
        {
            Panel = ClipPanel;
        }
        for (I = 0; I < Clips.Length; I++)
        {
            SetClip(Panel, I, EMissionClip.MC_None);
            Clips[I].World = 0;
            Clips[I].Lines = 0;
        }
        Anchors.Length = 0;
        ScanLevel = -1;
        bOnMap = FALSE;
        LogInternal("Missions: the map's panel changed; our clips went with the old one", 'GalaxyMapNormandy');
        if (Data == EMissionData.MD_Fresh)
        {
            SetData(EMissionData.MD_Dirty, "a new map panel");
        }
    }
    if (MapPanel != AttachPanel)
    {
        for (I = 0; I < Clips.Length; I++)
        {
            Clips[I].Attaches = 0;
            Clips[I].NextAttachTime = 0.0;
        }
        for (I = 0; I < Boxes.Length; I++)
        {
            Boxes[I].Attaches = 0;
            Boxes[I].NextAttachTime = 0.0;
        }
        AttachPanel = MapPanel;
        bMovieLogged = FALSE;
    }
    ClipPanel = MapPanel;
}

// A panel the game still runs: the Scaleform manager lists it and it is not on its way out (the relay's IsLivePanel).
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

// Clips[I] exists, with the name and depth of its index (containers first, then name banners).
public function EnsureClip(int I)
{
    local int K;
    local int Old;

    if (I < Clips.Length)
    {
        return;
    }
    Old = Clips.Length;
    Clips.Length = I + 1;
    for (K = Old; K <= I; K++)
    {
        if (K < MisStackCap)
        {
            Clips[K].Name = "gmnMis" $ K;
            Clips[K].Depth = MisStackDepth + K;
            Clips[K].bName = FALSE;
        }
        else
        {
            Clips[K].Name = "gmnMisName" $ (K - MisStackCap);
            Clips[K].Depth = MisNameDepth + K - MisStackCap;
            Clips[K].bName = TRUE;
        }
        ForgetPlace(K);
    }
}

// The clip of World (a container, or a name banner when bName), or a free one for it; -1 when all are taken (logged
// once per opening).
public function int TakeClip(int World, bool bName)
{
    local int First;
    local int Last;
    local int Free;
    local int I;

    First = 0;
    Last = MisStackCap;
    if (bName)
    {
        First = MisStackCap;
        Last = MisStackCap + MisNameCap;
    }
    Free = -1;
    for (I = First; I < Last; I++)
    {
        if (I >= Clips.Length)
        {
            if (Free < 0)
            {
                Free = I;
            }
            break;
        }
        if (Clips[I].World == World)
        {
            return I;
        }
        if (Free < 0 && Clips[I].World == 0)
        {
            Free = I;
        }
    }
    if (Free < 0)
    {
        if (!bCapLogged)
        {
            bCapLogged = TRUE;
            LogInternal("Missions: all " $ (Last - First) $ " clips of this kind are in use: " $ World
                $ " and later places get no lines", 'GalaxyMapNormandy');
        }
        return -1;
    }
    EnsureClip(Free);
    Clips[Free].World = World;
    Clips[Free].Lines = 0;
    return Free;
}

// Clip I serves no place any more: hidden, ready for another.
public function FreeClip(BioSFPanel Panel, int I)
{
    if (Clips[I].State == EMissionClip.MC_Shown)
    {
        SetClip(Panel, I, EMissionClip.MC_Hidden);
    }
    Clips[I].World = 0;
    Clips[I].Lines = 0;
}

public function WantBox(int C, int S, string Text)
{
    local int B;

    B = C * MisBoxSlots + S;
    if (B >= Boxes.Length)
    {
        Boxes.Length = B + 1;
    }
    Boxes[B].Want = Text;
}

// Unknown place and scale: the next placement sends both, and logs where it went (NotePlace).
public function ForgetPlace(int I)
{
    Clips[I].X = -1000000.0;
    Clips[I].Y = -1000000.0;
    Clips[I].XScale = 0.0;
    Clips[I].YScale = 0.0;
    Clips[I].PlacedWorld = 0;
    Clips[I].PlacedUnder = "";
}

// The one place a container's or name banner's state changes, with the movie calls each change needs, all to Panel
// (the clips' live panel, or None: no call).
//   None: no clip. From a live panel the clip leaves the movie (a container takes its boxes with it).
//   Hidden: from None, made (AttachClip), after at most ClipAttachTries failures in a row per panel; else _visible off.
//   Shown: _visible on, from Hidden only (a name banner only once it holds its words).
public function SetClip(BioSFPanel Panel, int I, EMissionClip NewState)
{
    local EMissionClip OldState;
    local int S;
    local int B;

    OldState = Clips[I].State;
    if (NewState == OldState)
    {
        return;
    }
    if (NewState == EMissionClip.MC_None)
    {
        if (Panel != None && Panel.IsAvailable(ClipPath(I)))
        {
            Panel.InvokeMethod(ClipPath(I) $ ".removeMovieClip");
        }
        Clips[I].State = EMissionClip.MC_None;
        Clips[I].Frame = 0;
        Clips[I].Text = "";
        ForgetPlace(I);
        if (!Clips[I].bName)
        {
            for (S = 0; S < MisBoxSlots; S++)
            {
                B = I * MisBoxSlots + S;
                if (B < Boxes.Length)
                {
                    Boxes[B].State = EMissionClip.MC_None;
                    Boxes[B].Text = "";
                }
            }
        }
        return;
    }
    if (Panel == None)
    {
        return;
    }
    if (OldState == EMissionClip.MC_None)
    {
        if (NewState == EMissionClip.MC_Hidden && AttachClip(Panel, I))
        {
            Clips[I].State = EMissionClip.MC_Hidden;
            bOnMap = TRUE;
            LogInternal("Missions: " $ ClipPath(I) $ " none -> hidden, made at depth " $ Clips[I].Depth,
                'GalaxyMapNormandy');
        }
        return;
    }
    if (NewState == EMissionClip.MC_Shown && Clips[I].bName && Clips[I].Frame == 0)
    {
        return;
    }
    Panel.SetClipVisibility(ClipPath(I), NewState == EMissionClip.MC_Shown);
    Clips[I].State = NewState;
}

// The one place a box's state changes (container C, slot S), with its movie calls, to Panel (or none).
//   None: no box (it leaves the movie with its container, SetClip). Hidden: from None, made in its container
//   (AttachBox); else _visible off. Shown: _visible on, from Hidden, once it holds its words.
public function SetBox(BioSFPanel Panel, int C, int S, EMissionClip NewState)
{
    local int B;

    B = C * MisBoxSlots + S;
    if (B >= Boxes.Length || Boxes[B].State == NewState)
    {
        return;
    }
    if (NewState == EMissionClip.MC_None)
    {
        if (Panel != None && Panel.IsAvailable(BoxPath(C, S)))
        {
            Panel.InvokeMethod(BoxPath(C, S) $ ".removeMovieClip");
        }
        Boxes[B].State = EMissionClip.MC_None;
        Boxes[B].Text = "";
        return;
    }
    if (Panel == None)
    {
        return;
    }
    if (Boxes[B].State == EMissionClip.MC_None)
    {
        if (NewState == EMissionClip.MC_Hidden && Clips[C].State != EMissionClip.MC_None && AttachBox(Panel, C, S))
        {
            Boxes[B].State = EMissionClip.MC_Hidden;
        }
        return;
    }
    if (NewState == EMissionClip.MC_Shown && Boxes[B].Text == "")
    {
        return;
    }
    Panel.SetClipVisibility(BoxPath(C, S), NewState == EMissionClip.MC_Shown);
    Boxes[B].State = NewState;
}

// The movie object at Path, through LE1's GFxUI (the spike's route). The value belongs to the movie, which lets go of it
// when the map closes. None when the panel has no movie object (logged once per panel).
public function GFxValue MovieValue(BioSFPanel Panel, string Path)
{
    local GFxMovie Movie;

    Movie = GFxMovie(Panel.MovieRef);
    if (Movie == None)
    {
        if (!bMovieLogged)
        {
            bMovieLogged = TRUE;
            LogInternal("Missions: the map's panel " $ Panel.Name $ " has no GFxMovie (MovieRef " $ Panel.MovieRef
                $ "): no lines on this map", 'GalaxyMapNormandy');
        }
        return None;
    }
    return Movie.GetVariableObject(Path);
}

// A container (_root.createEmptyMovieClip(Name, Depth)) or a name banner (_root.attachMovie("PlanetName", Name, Depth),
// at ClipScale), hidden. A clip already at that path is ours from before (the names are the mod's own), so it goes
// first; a call that made no clip of that name leaves nothing behind either.
public function bool AttachClip(BioSFPanel Panel, int I)
{
    local GFxValue Root;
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
    Root = MovieValue(Panel, "_root");
    if (Root != None)
    {
        if (Clips[I].bName)
        {
            Root.AttachMovie("PlanetName", Clips[I].Name, Clips[I].Depth);
        }
        else
        {
            Root.CreateEmptyMovieClip(Clips[I].Name, Clips[I].Depth);
        }
    }
    if (Root == None || !Panel.IsAvailable(Path) || Panel.GetVariableString(Path $ "._name") != Clips[I].Name)
    {
        if (Panel.IsAvailable(Path))
        {
            Panel.InvokeMethod(Path $ ".removeMovieClip");
        }
        if (Clips[I].Attaches >= ClipAttachTries)
        {
            LogInternal("Missions: " $ Path $ " at depth " $ Clips[I].Depth $ " made no clip in " $ Clips[I].Attaches
                $ " tries: no such clip in this map", 'GalaxyMapNormandy');
        }
        return FALSE;
    }
    Clips[I].Attaches = 0;
    Clips[I].NextAttachTime = 0.0;
    Panel.SetClipVisibility(Path, FALSE);
    ForgetPlace(I);
    if (Clips[I].bName)
    {
        Panel.SetVariableFloat(Path $ "._xscale", ClipScale);
        Panel.SetVariableFloat(Path $ "._yscale", ClipScale);
        Clips[I].XScale = ClipScale;
        Clips[I].YScale = ClipScale;
    }
    Clips[I].Frame = 0;
    Clips[I].Text = "";
    return TRUE;
}

// Box S in container C: attachMovie("PlanetName", "l<S>", S) on the container, LinePitch * S below its origin, hidden.
public function bool AttachBox(BioSFPanel Panel, int C, int S)
{
    local GFxValue Holder;
    local string Path;
    local int B;

    B = C * MisBoxSlots + S;
    if (!Panel.bInitialized || Boxes[B].Attaches >= ClipAttachTries
        || Director.WorldInfo.RealTimeSeconds < Boxes[B].NextAttachTime)
    {
        return FALSE;
    }
    Boxes[B].Attaches = Boxes[B].Attaches + 1;
    Boxes[B].NextAttachTime = Director.WorldInfo.RealTimeSeconds + ClipAttachDelay;
    Path = BoxPath(C, S);
    if (Panel.IsAvailable(Path))
    {
        Panel.InvokeMethod(Path $ ".removeMovieClip");
    }
    Holder = MovieValue(Panel, ClipPath(C));
    if (Holder != None)
    {
        Holder.AttachMovie("PlanetName", "l" $ S, S);
    }
    if (Holder == None || !Panel.IsAvailable(Path) || Panel.GetVariableString(Path $ "._name") != ("l" $ S))
    {
        if (Panel.IsAvailable(Path))
        {
            Panel.InvokeMethod(Path $ ".removeMovieClip");
        }
        if (Boxes[B].Attaches >= ClipAttachTries)
        {
            LogInternal("Missions: " $ Path $ " made no clip in " $ Boxes[B].Attaches $ " tries: no such box in this map",
                'GalaxyMapNormandy');
        }
        return FALSE;
    }
    Boxes[B].Attaches = 0;
    Boxes[B].NextAttachTime = 0.0;
    Panel.SetClipVisibility(Path, FALSE);
    if (S > 0)
    {
        Panel.SetVariableFloat(Path $ "._y", LinePitch * float(S));
    }
    Boxes[B].Text = "";
    return TRUE;
}

// ---- small helpers ----------------------------------------------------------------------------------------------------

// A clip or box that is not in the movie may be tried now: tries left on this panel, and the wait after the last one
// over. A try counts against the frame's budget only then.
public function bool TryDue(int Attaches, float NextAttachTime)
{
    return Attaches < ClipAttachTries && Director.WorldInfo.RealTimeSeconds >= NextAttachTime;
}

public function string ClipPath(int I)
{
    return "_root." $ Clips[I].Name;
}

public function string BoxPath(int C, int S)
{
    return "_root." $ Clips[C].Name $ ".l" $ S;
}

public function string NativePath(int K)
{
    return "_root.PlanetName" $ K;
}

// The movie shows its stage whole, as large as the screen allows and centred (showAll), so a screen pixel goes to stage
// units through one scale and an offset (the relay's ToStage). FALSE for a point behind the camera, which Canvas.Project
// mirrors.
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

// The part of the stage the screen shows, in stage units (the relay's StageBounds).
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

public function string DataName(EMissionData D)
{
    switch (D)
    {
        case EMissionData.MD_Dirty:
            return "MD_Dirty";
        case EMissionData.MD_Fresh:
            return "MD_Fresh";
    }
    return "MD_None";
}

defaultproperties
{
    MaxLines = 3
    SelectedMaxLines = 6
    EdgeMaxLines = 2
    bOwnBanners = TRUE
    LineFrame = 3
    NameFrame = 4
    LinePitch = 35.0
    LineMaxWidth = 476.0
    LineShrinkMin = 0.75
    BannerFrames = 5
    RecheckSeconds = 2.0
    NativeScanInterval = 0.2
    AttachBudget = 8
    ClipAttachTries = 3
    ClipAttachDelay = 1.0
    ClipScale = 60.0
    SubOffsets = ({X = 0.0, Y = 0.0}, {X = 0.0, Y = 0.0}, {X = 0.0, Y = 35.0}, {X = -33.0, Y = 46.0}, {X = -33.0, Y = 46.0})
    StageWidth = 1280.0
    StageHeight = 720.0
    OffStage = 100000.0
    MoveEpsilon = 0.5
    MoreFallback = "+{0} more"
    ScanLevel = -1
    RelayHostWorld = -1
}
