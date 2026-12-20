Class GalaxyMapNormandyArrival extends Object;

// Only the destination runs the game's travel sequence. When the map is down the checkpoint
// carries that obligation, even over a load where the game has already copied 13 into 45.
enum ECourseArrival
{
    GCA_Off,
    GCA_Pending,
    GCA_System,
    GCA_Cluster
};

struct ArrivalLink
{
    var SeqCond_CompareInt Row;
    var int Output;
    var SequenceOp Before;
    var SequenceOp Skip;
};

var transient GalaxyMapNormandyLive Live;
var transient ECourseArrival Stage;
var transient array<ArrivalLink> Edits;
var transient int World;
var transient int FromWorld;
var transient int ResumeBefore;
var transient int Attempts;
var transient float Age;
var transient BioSFPanel Panel;
var transient int OldView;

public function bool Pending()
{
    return Stage != ECourseArrival.GCA_Off;
}

public function bool Holding()
{
    return Stage == ECourseArrival.GCA_System || Stage == ECourseArrival.GCA_Cluster;
}

public function SetStage(ECourseArrival Next, string Why)
{
    if (Stage == Next)
    {
        return;
    }
    Live.LiveLog("arrival " $ GetEnum(Enum'ECourseArrival', Stage) $ " -> " $ GetEnum(Enum'ECourseArrival', Next)
        $ " at " $ World $ " (" $ Why $ ")");
    if (Stage == ECourseArrival.GCA_System)
    {
        RestoreLinks();
    }
    if (Stage == ECourseArrival.GCA_Cluster && Live.GetI(13) == World && Live.GetI(105) == World / 10000 * 10000
        && Live.LiveStart == ELiveStart.LV_Started && Live.ContractMine("arrival camera"))
    {
        Live.Globals().SetInt(105, OldView);
    }
    Stage = Next;
    Age = 0.0;
    Live.bArrivalBusy = Pending();
    if (!Holding())
    {
        Panel = None;
    }
}

public function Arm(int Code, int StartWorld)
{
    World = Code;
    FromWorld = StartWorld;
    Attempts = 0;
    SetStage(ECourseArrival.GCA_Pending, "destination reached");
}

public function Cancel(string Why)
{
    SetStage(ECourseArrival.GCA_Off, Why);
}

public function Gone()
{
    Cancel("the director is gone");
}

public function int ResumeCount()
{
    local SequenceOp Op;
    Op = SequenceOp(FindObject(Live.Navigation.MapPath $ "BioSeqAct_PauseGalaxyMap_6", Class'BioSeqAct_PauseGalaxyMap'));
    return Op != None ? Op.ActivateCount : -1;
}

public function bool CheckRow(string Path, string RowName, string MovieName, SequenceOp Skip)
{
    local SeqCond_CompareInt Row;
    local SequenceOp Movie;
    local int I;
    local ArrivalLink E;

    Row = SeqCond_CompareInt(FindObject(Path $ RowName, Class'SeqCond_CompareInt'));
    Movie = SequenceOp(FindObject(Path $ MovieName, Class'BioSeqAct_BioToggleCinematicMode'));
    if (Row == None || Movie == None || Row.ParentSequence != Skip.ParentSequence || Row.OutputLinks.Length < 4)
    {
        return FALSE;
    }
    for (I = 1; I <= 3; I += 2)
    {
        if (Row.OutputLinks[I].Links.Length != 1 || Row.OutputLinks[I].Links[0].InputLinkIdx != 0)
        {
            return FALSE;
        }
        E.Before = Row.OutputLinks[I].Links[0].LinkedOp;
        if (E.Before != Movie && E.Before != Skip)
        {
            return FALSE;
        }
        E.Row = Row;
        E.Output = I;
        E.Skip = Skip;
        Edits[Edits.Length] = E;
    }
    return TRUE;
}

// Validate all four outputs before touching the first. Restore the exact previous choices,
// including a movie already disabled in settings, when the sequence resumes or leaves the map.
public function bool SkipMovies()
{
    local string Path;
    local SequenceOp Skip;
    local ArrivalLink E;
    local int I;

    Path = Live.Navigation.MapPath $ "TravelScene.";
    Skip = SequenceOp(FindObject(Path $ "BioSeqAct_BlackScreen_2", Class'BioSeqAct_BlackScreen'));
    if (Skip == None || !CheckRow(Path, "SeqCond_CompareInt_1", "BioSeqAct_BioToggleCinematicMode_1", Skip)
        || !CheckRow(Path, "SeqCond_CompareInt_0", "BioSeqAct_BioToggleCinematicMode_4", Skip))
    {
        Edits.Length = 0;
        return FALSE;
    }
    for (I = 0; I < Edits.Length; I++)
    {
        E = Edits[I];
        E.Row.OutputLinks[E.Output].Links[0].LinkedOp = Skip;
    }
    return TRUE;
}

public function RestoreLinks()
{
    local ArrivalLink E;
    local int I;
    for (I = 0; I < Edits.Length; I++)
    {
        E = Edits[I];
        if (E.Row != None && E.Row.OutputLinks.Length > E.Output && E.Row.OutputLinks[E.Output].Links.Length == 1
            && E.Row.OutputLinks[E.Output].Links[0].LinkedOp == E.Skip)
        {
            E.Row.OutputLinks[E.Output].Links[0].LinkedOp = E.Before;
        }
    }
    Edits.Length = 0;
}

public function bool Fire(bool bCluster)
{
    local BioSeqEvt_GalaxyMap E;
    local SeqAct_Gate Gate;
    local Pawn PC;
    local bool bPlayers;
    local Actor SystemActor;
    local int Saved;

    E = bCluster ? Live.Navigation.MapEvent(1, "ClusterTransition") : Live.Navigation.MapEvent(2, "SystemTransition");
    Gate = SeqAct_Gate(FindObject(Live.Navigation.MapPath $ (bCluster ? "SeqAct_Gate_4" : "SeqAct_Gate_5"), Class'SeqAct_Gate'));
    if (Live.Director.GetALocalPlayerController() != None)
    {
        PC = Live.Director.GetALocalPlayerController().Pawn;
    }
    ResumeBefore = ResumeCount();
    if (E == None || !E.bEnabled || PC == None || ResumeBefore < 0 || Gate == None || !Gate.bOpen)
    {
        return FALSE;
    }
    if (!bCluster && !SkipMovies())
    {
        Live.LiveLog("arrival cannot start: the travel sequence has changed");
        return FALSE;
    }
    Live.MapCam.m_nActiveWorld = World;
    Live.Navigation.SelectCluster(World);
    SystemActor = Live.Navigation.FindPlace(World, FALSE, FALSE);
    if (SystemActor != None)
    {
        Live.MapCam.m_pSelectedSystem = SystemActor;
    }
    Saved = Live.GetI(105);
    Live.Globals().SetInt(105, bCluster ? World / 10000 * 10000 : World);
    bPlayers = Live.Director.WorldInfo.bPlayersOnly;
    Live.Director.WorldInfo.bPlayersOnly = FALSE;
    if (!E.CheckActivate(PC, PC))
    {
        Live.Director.WorldInfo.bPlayersOnly = bPlayers;
        Live.Globals().SetInt(105, Saved);
        RestoreLinks();
        return FALSE;
    }
    OldView = Saved;
    Panel = Live.MapPanel;
    SetStage(bCluster ? ECourseArrival.GCA_Cluster : ECourseArrival.GCA_System, "game event accepted");
    return TRUE;
}

public function bool HasClusterCall()
{
    local BioSeqAct_PMCheckConditional Check;
    local int Was;
    local bool bDue;

    if (FromWorld / 10000 == World / 10000)
    {
        return FALSE;
    }
    Check = BioSeqAct_PMCheckConditional(FindObject(Live.Navigation.MapPath
        $ "TransitionEvents.BioSeqAct_PMCheckConditional_3", Class'BioSeqAct_PMCheckConditional'));
    if (Check == None)
    {
        return FALSE;
    }
    Was = Live.GetI(105);
    Live.Globals().SetInt(105, World / 10000 * 10000);
    bDue = BioWorldInfo(Live.Director.WorldInfo).CheckConditional(Check.m_nIndex, Check.Param);
    Live.Globals().SetInt(105, Was);
    return bDue;
}

public function Done(string Why)
{
    Cancel(Why);
    if (Live.GetI(45) == World)
    {
        Live.Watch45 = World;
    }
    // A Kismet Resume puts the cursor on the first body, even for an arrival deferred until
    // opening. Re-arm the normal parking restore after the resume rebuilt the map actors.
    if (Live.LiveTrip == ELiveTrip.LT_Parked && Live.bMapPanel)
    {
        Live.bParkAway = TRUE;
    }
    Live.SaveArrival(Why);
}

public function TickArrival(float DeltaTime)
{
    if (!Pending())
    {
        return;
    }
    if (Live.GetI(13) != World || !Live.ContractMine("arrival"))
    {
        Cancel("world or contract changed");
        return;
    }
    Age += DeltaTime;
    if (Holding())
    {
        if (ResumeCount() > ResumeBefore)
        {
            if (Stage == ECourseArrival.GCA_System && Live.GetI(45) == World)
            {
                Live.Watch45 = World;
                if (Live.bMapSettled && HasClusterCall() && Fire(TRUE))
                {
                    return;
                }
            }
            Done("the game resumed the map");
        }
        else if (!Live.PlanView.IsLivePanel(Panel))
        {
            Done("the map closed after the fire");
        }
        else if (Age > 20.0 && Live.bMapActive && Live.bMapSettled)
        {
            Done("the game did not pause after the fire");
        }
        return;
    }
    if (!Live.bMapSettled || Live.MapPanel == None || Live.bRelayBusy || Live.PlanState() != 0
        || !Live.Navigation.AtSystem(World) || Live.LiveTrip == ELiveTrip.LT_Departing
        || (Live.InTransit() && Live.LegFraction() < 0.7))
    {
        return;
    }
    if (Age > 0.12 && !Fire(FALSE))
    {
        Age = 0.0;
        Attempts++;
        if (Attempts >= 8)
        {
            Done("no compatible travel event, movies left untouched");
        }
    }
}
