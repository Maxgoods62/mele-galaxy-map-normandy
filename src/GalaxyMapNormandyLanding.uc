Class GalaxyMapNormandyLanding extends Object;

// A trip to the Citadel itself ends in the dock. Landing by hand writes int 13 and moves to the
// Citadel's map, so this does the same two things once nothing else has the player: under the
// black screen of the closing map, or under one of our own when the map is down.
// SetStage is the only writer of Stage. It takes the black screen. On every way out it gives back that
// and the cinematic mode, as far as they are still ours.
enum ECitadelLanding
{
    LND_Off,
    LND_Due,
    LND_ClosingMap,
    LND_Fading,
    LND_Moving
};

var transient GalaxyMapNormandyLive Live;
var transient ECitadelLanding Stage;
var transient float Age;
// Seconds in a row with nothing in the way, and the real time of the last tick counted.
var transient float Calm;
var transient float CalmTick;
// Real time without a map panel while closing it, and the calls to close it so far.
var transient float Cleared;
var transient int Closes;
// What the landing waits for ("" when nothing), for how long, and the reason logged last.
var transient string Waiting;
var transient float Waited;
var transient string WaitLogged;
var transient float StreamAge;
// The ship on the open map: where it was when the landing first saw it, and in the last tick.
// Each spot is also kept from the park, which moves with its planet in some systems.
var transient bool bSpot;
var transient Vector SpotAt;
var transient Vector SpotFrom;
var transient Vector LastAt;
var transient Vector LastFrom;
// Ours while set: the black screen's handler, and the start time our cinematic mode wrote (-1 for none).
var transient BioSFHandler_BlackScreen Dark;
var transient float CinemaAt;
// The park, given back when the level never changes.
var transient Vector ParkSpot;
var transient int ParkNose;

// ---- tuning ----
var int City;
var Name Area;
var Name StartPoint;
var string LoadingMovie;
var float CalmSeconds;
var float StreamSeconds;
var float CloseSeconds;
var float FadeSeconds;
var float BlackSeconds;
var float MoveSeconds;
var float AwayUnits;

public function BioWorldInfo World()
{
    return Live.Director != None ? BioWorldInfo(Live.Director.WorldInfo) : None;
}

public function BioPlayerController Player()
{
    return Live.Director != None ? BioPlayerController(Live.Director.GetALocalPlayerController()) : None;
}

public function MassEffectGuiManager Gui()
{
    local BioPlayerController PC;

    PC = Player();
    return PC != None ? MassEffectGuiManager(PC.GetScaleFormManager()) : None;
}

// The landing has the map or the screen: no save, no arrival and no automation of the map until it is over.
public function bool Acting()
{
    return Stage == ECitadelLanding.LND_ClosingMap || Stage == ECitadelLanding.LND_Fading
        || Stage == ECitadelLanding.LND_Moving;
}

// Int 779 bit 2: this trip ends with a landing, or the parked ship is about to land.
public function bool Promised()
{
    if (Live.LiveTrip == ELiveTrip.LT_Parked)
    {
        return Stage != ECitadelLanding.LND_Off;
    }
    return Live.Flying() && Live.LiveTrip != ELiveTrip.LT_Stopping && Live.TripDest == City && Live.Trip != None
        && !Live.Trip.bStarDest && !Live.GoingToRelay() && Forbidden() == "";
}

// Why the story allows no landing, "" when it does: the Land button's own test, the first visit still to be made,
// the Normandy locked down, or the trip home the game forces on the player. The docking scene also
// needs int 45 to name another place than the dock, and any place at all.
public function string Forbidden()
{
    local BioWorldInfo W;
    local BioGlobalVariableTable G;
    local int Before;

    W = World();
    G = Live.Globals();
    if (W == None || G == None)
    {
        return "no game";
    }
    Before = G.GetInt(45);
    if (Before == 0 || Before == City)
    {
        return "int 45 is " $ Before;
    }
    if (!W.CheckConditional(836, 0))
    {
        return "the Citadel takes no landing (conditional 836)";
    }
    if (!G.GetBool(3214))
    {
        return "no first visit yet (bool 3214)";
    }
    if (W.CheckConditional(791, 0))
    {
        return "the Normandy is locked down (conditional 791)";
    }
    if (W.CheckConditional(898, 0))
    {
        return "the story calls the ship home (conditional 898)";
    }
    return "";
}

public function SetStage(ECitadelLanding Next, string Why)
{
    local ECitadelLanding Old;

    if (Stage == Next)
    {
        return;
    }
    Live.LiveLog("landing " $ GetEnum(Enum'ECitadelLanding', Stage) $ " -> " $ GetEnum(Enum'ECitadelLanding', Next)
        $ " (" $ Why $ ")");
    Old = Stage;
    Stage = Next;
    Age = 0.0;
    Calm = 0.0;
    CalmTick = 0.0;
    Cleared = 0.0;
    Closes = 0;
    Waiting = "";
    Waited = 0.0;
    WaitLogged = "";
    StreamAge = 0.0;
    bSpot = FALSE;
    Live.NoteBusy();
    if (Old == ECitadelLanding.LND_Moving || (Old == ECitadelLanding.LND_Fading && Next != ECitadelLanding.LND_Moving))
    {
        ReleaseScreen();
    }
    if (Next == ECitadelLanding.LND_Fading)
    {
        TakeScreen();
    }
}

// Before the parked block is written, so the block says it.
public function Arm(string Why)
{
    local string No;

    if (Live.GetI(13) / 100 * 100 != City / 100 * 100 || Live.GetI(13) == City)
    {
        return;
    }
    No = Forbidden();
    if (No != "")
    {
        Live.LiveLog("no landing at the Citadel, the ship stays in orbit: " $ No);
        return;
    }
    SetStage(ECitadelLanding.LND_Due, Why);
}

// The park ends or changes and its own writer sees to the contract, or the director goes and the
// contract keeps the landing for the next one. A move already asked for is left alone: int 13 names
// the dock by then, which ends the park by itself.
public function Drop(string Why)
{
    if (Stage != ECitadelLanding.LND_Moving)
    {
        SetStage(ECitadelLanding.LND_Off, Why);
    }
}

// The ship stays parked, and the parked block no longer promises a landing.
public function Cancel(string Why)
{
    if (Stage == ECitadelLanding.LND_Off || Stage == ECitadelLanding.LND_Moving)
    {
        return;
    }
    SetStage(ECitadelLanding.LND_Off, Why);
    if (Live.LiveTrip == ELiveTrip.LT_Parked)
    {
        Live.WriteParked("no landing: " $ Why);
    }
}

// ---- the screen ----

// The op the game's own map close runs (BioSeqAct_BioToggleCinematicMode_3 and _2), so the squad, the
// input, the HUD and the game mode follow it both ways. It works on the player of the current world.
public function SetCinema(bool bOn)
{
    local BioSeqAct_BioToggleCinematicMode Op;

    Op = new (self) Class'BioSeqAct_BioToggleCinematicMode';
    Op.InputLinks[bOn ? 0 : 1].bHasImpulse = TRUE;
    Op.Activated();
}

// Each toggle writes its time. Another time means that a scene took the mode over, and will end it itself.
public function bool OwnsCinema()
{
    local BioPlayerController PC;

    PC = Player();
    return CinemaAt >= 0.0 && PC != None && PC.bCinematicMode && World().m_fCinematicStartTime == CinemaAt;
}

// The menus stay shut from here to the black, by the timer that the game itself starts after a scene. It ends
// by itself within a second.
public function TakeScreen()
{
    local MassEffectGuiManager Manager;

    Manager = Gui();
    World().StartNoBrowserWheelTimer();
    Manager.ShowBlackScreen(TRUE);
    Dark = Manager.m_oBlackScreenHandler;
}

// A fade cut short goes at once: the movie can only fade back from full black.
public function ReleaseScreen()
{
    local MassEffectGuiManager Manager;

    Manager = Gui();
    if (Dark != None && Manager != None && Manager.m_oBlackScreenHandler == Dark && Dark.oPanel != None
        && !Dark.oPanel.bToBeRemoved && Dark.m_eFadeMode != BlackScreenFadeModes.BlackScreenFadeMode_FadeFromBlack)
    {
        Manager.HideBlackScreen(!Dark.m_bFadeInProgress);
    }
    Dark = None;
    if (OwnsCinema())
    {
        SetCinema(FALSE);
    }
    else if (CinemaAt >= 0.0)
    {
        Live.LiveLog("landing: the cinematic mode is not ours any more, left as it is");
    }
    CinemaAt = -1.0;
}

// Full black. bLate: long enough for any fade, even one whose movie never reported its end.
public function bool Black(bool bLate)
{
    local MassEffectGuiManager Manager;
    local BioSFHandler_BlackScreen Screen;

    Manager = Gui();
    Screen = Manager != None ? Manager.m_oBlackScreenHandler : None;
    return Screen != None && Screen.oPanel != None && !Screen.oPanel.bToBeRemoved
        && Screen.m_eFadeMode != BlackScreenFadeModes.BlackScreenFadeMode_FadeFromBlack
        && (bLate || !Screen.m_bFadeInProgress);
}

// ---- what has to be over first ----

// Tested up to the last moment, under our own black and cinematic mode too. A conversation is the
// interface's, as in the director's SaveBlocked: the controller's flag can stay set after one.
public function string Trouble()
{
    local BioWorldInfo W;
    local BioPlayerController PC;
    local MassEffectGuiManager Manager;

    W = World();
    PC = Player();
    Manager = Gui();
    if (W == None || W.CurrentGame == None || PC == None || PC.Pawn == None || PC.Pawn.Health <= 0)
    {
        return "no player on foot";
    }
    if (W.bPlayersOnly || W.Pauser != None)
    {
        return "the game is paused";
    }
    if (W.CurrentGame.m_bSavingGame)
    {
        return "the game is saving";
    }
    if (Manager == None)
    {
        return "no interface";
    }
    if (Manager.IsInConversation())
    {
        return "a conversation";
    }
    return "";
}

// Everything, while the landing is only due.
public function string Waits(float DeltaTime)
{
    local BioWorldInfo W;
    local BioPlayerController PC;
    local LevelStreaming L;
    local string Why;

    Why = Trouble();
    if (Why != "")
    {
        return Why;
    }
    W = World();
    PC = Player();
    if (PC.bCinematicMode)
    {
        return "a scene";
    }
    if (Gui().m_oBlackScreenHandler != None || (PC.PlayerCamera != None && PC.PlayerCamera.bEnableFading
        && PC.PlayerCamera.FadeAmount > 0.01))
    {
        return "the screen is black or fading";
    }
    if (W.CurrentGame.m_fAutoSaveGUITimer != 0.0)
    {
        return "the save notice";
    }
    if (!W.IsAbleToSave(Why))
    {
        return "the game allows no save now" $ (Why != "" ? " (" $ Why $ ")" : "");
    }
    if (Live.PlanState() != 0 || Live.TripViewState() != 0 || Live.bRelayBusy || Live.Arrival.Holding())
    {
        return "the map is in use";
    }
    Why = Live.bMapPanel ? MapWaits(DeltaTime) : DeckWaits();
    if (Why != "")
    {
        return Why;
    }
    L = Streaming();
    if (L == None)
    {
        StreamAge = 0.0;
        return "";
    }
    StreamAge += DeltaTime;
    return StreamAge < StreamSeconds ? ("level " $ L.PackageName $ " is streaming") : "";
}

// On foot with the map down.
public function string DeckWaits()
{
    local BioPlayerController PC;
    local MassEffectGuiManager Manager;
    local BioSFPanel Panel;

    bSpot = FALSE;
    PC = Player();
    Manager = Gui();
    if (PC.GameModeManager == None || PC.GameModeManager.CurrentMode != EGameModes.GameMode_Default)
    {
        return "another game mode (" $ (PC.GameModeManager != None ? int(PC.GameModeManager.CurrentMode) : -1) $ ")";
    }
    if (Manager.m_lstModalStack.Length != 0)
    {
        return "a menu";
    }
    foreach Manager.m_lstPanels(Panel)
    {
        if (Panel != None && !Panel.bToBeRemoved && Panel.IsVisible && Panel.nmTag == 'MessageBox')
        {
            return "a message box";
        }
    }
    return "";
}

// The open map counts once it shows the parked ship and nothing of ours or the game's is under way in it
// (PlanBlock asks for all of that). A ship that the player flies away has no landing to make.
public function string MapWaits(float DeltaTime)
{
    local Vector At;
    local Vector From;
    local float Step;

    if (!Live.bMapSettled || Live.MapPanel == None)
    {
        return "the map is busy";
    }
    if (Live.MapLevel != 3 || Live.bParkAway || !Live.Navigation.AtSystem(Live.ParkSystem))
    {
        return "the map shows another place";
    }
    if (Live.PlanBlock != "")
    {
        return "the map: " $ Live.PlanBlock;
    }
    At = Live.ShipSpotOffset;
    From = At - Live.CurrentSpot();
    From.Z = 0.0;
    if (!bSpot)
    {
        bSpot = TRUE;
        SpotAt = At;
        SpotFrom = From;
        LastAt = At;
        LastFrom = From;
    }
    Step = FMin(VSize(At - LastAt), VSize(From - LastFrom));
    LastAt = At;
    LastFrom = From;
    if (FMin(VSize(At - SpotAt), VSize(From - SpotFrom)) > AwayUnits)
    {
        Cancel("the player flew the ship away");
        return "the ship left";
    }
    return Step > 2.0 * DeltaTime ? "the ship is moving" : "";
}

// A level on its way in or out. One that never gets there holds the landing back for StreamSeconds only.
public function LevelStreaming Streaming()
{
    local WorldInfo W;
    local LevelStreaming L;

    W = World();
    foreach W.StreamingLevels(L)
    {
        if (L != None && (L.bHasLoadRequestPending || L.bShouldBeVisible != L.bIsVisible))
        {
            return L;
        }
    }
    return None;
}

// One line for each reason that lasts, so a landing that never comes explains itself.
public function NoteWait(string Why, float DeltaTime)
{
    if (Why != Waiting)
    {
        Waiting = Why;
        Waited = 0.0;
    }
    Waited += DeltaTime;
    if (Why != "" && Waited > 2.0 && Why != WaitLogged)
    {
        WaitLogged = Why;
        Live.LiveLog("landing waits: " $ Why);
    }
}

// ---- the tick ----

// An int 13 that another writer changed is TickLive's: it ends the park in this same tick.
public function TickLanding(float DeltaTime)
{
    local string Why;

    if (Stage == ECitadelLanding.LND_Off)
    {
        return;
    }
    Age += DeltaTime;
    if (Stage == ECitadelLanding.LND_Moving)
    {
        if (Age > MoveSeconds)
        {
            GiveUp();
        }
        return;
    }
    if (Live.LiveTrip != ELiveTrip.LT_Parked || Live.GetI(13) != Live.ExpectedWorld)
    {
        return;
    }
    if (!Live.ContractMine("the landing"))
    {
        Drop("the contract is another writer's");
        return;
    }
    Why = Forbidden();
    if (Why != "")
    {
        Cancel(Why);
        return;
    }
    switch (Stage)
    {
        case ECitadelLanding.LND_Due:
            TickDue(DeltaTime);
            break;
        case ECitadelLanding.LND_ClosingMap:
            TickClosing(DeltaTime);
            break;
        case ECitadelLanding.LND_Fading:
            TickFading();
            break;
        default:
            break;
    }
}

// A pause stops the director's ticks, so a gap in real time also starts the second of calm again.
public function TickDue(float DeltaTime)
{
    local string Why;
    local float RealNow;

    Why = Waits(DeltaTime);
    if (Stage != ECitadelLanding.LND_Due)
    {
        return;
    }
    NoteWait(Why, DeltaTime);
    RealNow = World().RealTimeSeconds;
    Calm = (Why == "" && RealNow - CalmTick < 0.5) ? (Calm + DeltaTime) : 0.0;
    CalmTick = RealNow;
    if (Calm < CalmSeconds)
    {
        return;
    }
    if (!Live.bMapPanel)
    {
        SetStage(ECitadelLanding.LND_Fading, "all calm with the map closed");
        return;
    }
    SetStage(ECitadelLanding.LND_ClosingMap, "all calm on the map");
    Closes = 1;
    Live.Navigation.CloseView();
}

// The movie ignores a close while it zooms, so it is asked again once a second. The game's own close then
// turns the screen black, and gives it back by itself when the landing does not follow.
public function TickClosing(float DeltaTime)
{
    local string Why;

    if (Live.bMapPanel)
    {
        Cleared = 0.0;
        if (Age > CloseSeconds)
        {
            SetStage(ECitadelLanding.LND_Due, "the map did not close");
        }
        else if (Live.bMapSettled && Age > float(Closes))
        {
            Closes++;
            Live.Navigation.CloseView();
        }
        return;
    }
    Cleared += DeltaTime;
    Why = Trouble();
    if (Why != "")
    {
        SetStage(ECitadelLanding.LND_Due, Why);
    }
    else if (Black(Cleared > 0.5))
    {
        Move("the map closed to black");
    }
    else if (Cleared > 1.0)
    {
        SetStage(ECitadelLanding.LND_Due, "the map closed without a black screen");
    }
}

// The cinematic mode waits for full black: it cuts to another camera in one frame, and it ends the look from a chair
// in Better Normandy Cockpit. Shepard can still walk and act until then, so anything that starts sends the landing
// back, and so does a screen that never gets black. The move then waits BlackSeconds more, since a quicksave asked for
// in the last frame of the fade is written in the next one.
public function TickFading()
{
    local string Why;

    Why = Trouble();
    if (Why == "" && Live.bMapPanel)
    {
        Why = "the map opened";
    }
    if (Why == "" && (CinemaAt >= 0.0 || Player().bCinematicMode) && !OwnsCinema())
    {
        Why = "a scene took over";
    }
    if (Why == "" && CinemaAt < 0.0)
    {
        Why = DeckWaits();
    }
    if (Why == "" && (Dark == None || Gui().m_oBlackScreenHandler != Dark))
    {
        Why = "the black screen is not ours any more";
    }
    if (Why != "")
    {
        SetStage(ECitadelLanding.LND_Due, Why);
    }
    else if (CinemaAt >= 0.0)
    {
        if (World().TimeSeconds - CinemaAt >= BlackSeconds)
        {
            Move("the screen is black");
        }
    }
    else if (Black(Age > FadeSeconds))
    {
        SetCinema(TRUE);
        CinemaAt = World().m_fCinematicStartTime;
    }
    else if (Age > FadeSeconds)
    {
        SetStage(ECitadelLanding.LND_Due, "the screen did not turn black");
    }
    else
    {
        World().StartNoBrowserWheelTimer();
    }
}

// ---- the move ----

// The map's opening prepares this movie, and any loading screen since then has put the relay's back. The game
// keeps one manager for the whole session, which only its name leads to from script.
public function PrepareMovie()
{
    local SFXLoadMovieManager Manager;
    local BioLoadingMovie Movie;
    local int I;

    for (I = 0; I < 4 && Manager == None; I++)
    {
        Manager = SFXLoadMovieManager(FindObject("Transient.SFXLoadMovieManager_" $ I, Class'SFXLoadMovieManager'));
    }
    if (Manager == None)
    {
        Live.LiveLog("landing: no loading movie manager found, the default movie plays");
        return;
    }
    Movie = new (self) Class'BioLoadingMovie';
    Movie.MovieName = LoadingMovie;
    Manager.SetupLoadingMovie(Movie, FALSE, FALSE, FALSE);
    Live.LiveLog("landing: loading movie " $ Manager.LoadingMovieName);
}

// Int 45 keeps the place the ship came from: the docking scene plays only when it differs from 13.
public function Move(string Why)
{
    ParkSpot = Live.CurrentSpot();
    ParkNose = Live.ParkYaw;
    SetStage(ECitadelLanding.LND_Moving, Why);
    PrepareMovie();
    Live.Globals().SetInt(13, City);
    World().MoveToArea(Area, StartPoint);
    Live.LiveLog("landing at " $ Area $ ", " $ StartPoint $ ": " $ Live.Ints());
}

// The level never changed: the ship is back in the orbit it had, and this visit makes no other try.
public function GiveUp()
{
    if (Live.GetI(13) == City)
    {
        Live.Globals().SetInt(13, City / 100 * 100);
    }
    SetStage(ECitadelLanding.LND_Off, "no level change in " $ int(MoveSeconds) $ " s");
    if (Live.LiveTrip == ELiveTrip.LT_None && Live.GetI(13) == City / 100 * 100
        && Live.ContractMine("the park after a landing that did not come"))
    {
        Live.ExpectedWorld = City / 100 * 100;
        Live.PoseOffset = ParkSpot;
        Live.PoseYaw = ParkNose;
        Live.Park(1, "back in orbit");
    }
}

public function string StatusText()
{
    return "landing " $ GetEnum(Enum'ECitadelLanding', Stage) $ (Stage != ECitadelLanding.LND_Off
        ? (" " $ int(Age) $ " s") : "") $ (Waiting != "" ? (", waits: " $ Waiting) : "");
}

defaultproperties
{
    CinemaAt = -1.0
    City = 10101
    Area = 'BIOA_STA00'
    StartPoint = 'start_NOR10_03'
    LoadingMovie = "UCW_Loading_Flyby"
    CalmSeconds = 1.0
    StreamSeconds = 10.0
    CloseSeconds = 4.0
    FadeSeconds = 4.0
    BlackSeconds = 0.1
    MoveSeconds = 10.0
    AwayUnits = 3.0
}
