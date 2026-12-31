Class GalaxyMapNormandyTabs extends Object;

// The two tabs at the top of the open galaxy map. Instant Travel is the map as it is without Better Normandy Cockpit: a
// pick travels at once. In Live Travel the player picks a place, sees the flight time and the ship flies there. Compiled
// with the live classes into GalaxyMapNormandy_Live.pcc and made by GalaxyMapNormandyLive (Init), its only caller.
// GalaxyMapNormandyPlanView draws the tabs.
// Tab is what the player chose, and SetTab is its only writer. Tick brings the map in step with it, never the other way
// round: the plan opens as soon as the map can take it, or closes with the view back at the ship. A switch never sends
// the ship anywhere. A trip belongs to the Live Travel tab: when one starts the tab lights up, and Instant Travel during
// a trip stops the ship where it is (after the tunnel or the relay jump it is in). The place it was going to is kept, so
// back in Live Travel one press flies on. After an arrival the Live Travel tab stays.
// The map opens on Instant Travel, or on Live Travel during a trip.

enum ELiveTab
{
    TB_Instant,
    TB_Live
};

var transient GalaxyMapNormandyLive Live;
var transient ELiveTab Tab;
var transient string TabWhy;
// The director has announced this opening (MapOpened). Its first active tick comes before that, with the tab still as the
// last close left it, and nothing may follow that tab.
var transient bool bOpened;
// This opening of the map has stood settled once. The tabs do not show before.
var transient bool bReady;
var transient bool bWasBusy;
// Seconds the plan could have opened, against Hold; seconds something that will not pass by itself has kept it shut.
var transient float Calm;
var transient float Hold;
var transient float Stuck;
// Seconds a save has been due on a map free to make it. The game may refuse one for as long as it likes, so the plan
// waits SaveSeconds at most.
var transient float SaveAge;
// Where the ship was going when Instant Travel stopped it (0: nowhere).
var transient int BackDest;
var transient bool bBackRelay;
// The map closed on Instant Travel before the ship could stop (EndTrip waits for the way out of a tunnel or a relay jump,
// or for a trip out of a save to be under way): she still stops as soon as she can.
var transient bool bStopDue;

// ---- tuning (live_set on this object) ------------------------------------------------------------------------------
// OrbitHold: after Enter Orbit the game takes the map to planet view, so the plan must not open again before that zoom.
var float OrbitHold;
var float StuckSeconds;
var float SaveSeconds;
var string SwitchSound;

public function TabLog(string Line)
{
    LogInternal("Tabs: " $ Line, 'GalaxyMapNormandy');
}

public function string TabName(ELiveTab Which)
{
    return string(GetEnum(Enum'ELiveTab', Which));
}

public function SetTab(ELiveTab NewTab, string Why)
{
    Calm = 0.0;
    Hold = 0.0;
    Stuck = 0.0;
    if (NewTab == Tab)
    {
        return;
    }
    TabLog(TabName(Tab) $ " -> " $ TabName(NewTab) $ " (" $ Why $ ")");
    Tab = NewTab;
    TabWhy = Why;
    Live.bPlanDue = FALSE;
}

public function MapOpened()
{
    bReady = FALSE;
    BackDest = 0;
    bStopDue = FALSE;
    bWasBusy = Live.IsBusy();
    SetTab(bWasBusy ? ELiveTab.TB_Live : ELiveTab.TB_Instant, bWasBusy ? "the map opened during a trip" : "the map opened");
    bOpened = TRUE;
}

public function MapClosed()
{
    if (bOpened)
    {
        bStopDue = Tab == ELiveTab.TB_Instant && Live.IsBusy() && Live.TripState() != 5;
    }
    bOpened = FALSE;
    bReady = FALSE;
    BackDest = 0;
    SetTab(ELiveTab.TB_Instant, "the map closed");
}

// The tabs are on the map: galaxy, cluster and system view, never planet view or a dock, whose pages fill that corner.
public function bool Visible()
{
    return bReady && Live.bMapActive && Live.MapPanel != None && Live.bSinkProven && Live.MapLevel >= 1 && Live.MapLevel <= 3
        && Live.DockedWhy() == "";
}

// Live Travel can be chosen now, or is.
public function bool LiveOffered()
{
    return Tab == ELiveTab.TB_Live || Live.IsBusy() || Lasting() == "";
}

// Why the plan cannot open here and will not by waiting, "" when it can or soon will. A plan starts from the ship: at
// galaxy view in Instant Travel the map is on its way through the relay.
public function string Lasting()
{
    if (Live.bParkAway || Live.TripViewState() != 0 || Live.MapLevel < 1 || Live.MapLevel > 3)
    {
        return "";
    }
    if (Live.TravelLock != "")
    {
        return "travel locked: " $ Live.TravelLock;
    }
    if (Live.DockedWhy() != "")
    {
        return Live.DockedWhy();
    }
    if (!Live.bSinkProven)
    {
        return "no sink in this map";
    }
    if (Live.MapLevel == 1)
    {
        return "galaxy view: a plan starts from the ship";
    }
    if (Live.bMapSettled && (Live.MapWorld / 100 != Live.GetI(13) / 100
        || (Live.MapLevel == 2 && Live.Navigation.ClusterNumber() != Live.GetI(13) / 10000)))
    {
        return "the map does not show the ship's own place";
    }
    return "";
}

// What passes by itself: a zoom, the arrival, its save, a landing, the ship on its way to its spot.
public function bool Passing()
{
    return !Live.bMapSettled || Live.PlanBlock != "" || Live.bParkAway || (Live.bSaveDue && SaveAge < SaveSeconds)
        || Live.bArrivalBusy || Live.Arrival.Pending() || Live.Landing.Stage != ECitadelLanding.LND_Off;
}

// Every director tick, after the plan and the trip view. bPlanDue: Live Travel is lit and its plan opens as soon as it can,
// so a press on the map must not travel at once in the meantime.
public function Tick(float DeltaTime)
{
    if (!Live.bSaveDue || Live.IsBusy() || Live.bArrivalBusy || Live.bParkAway || Live.TripViewState() != 0
        || !Live.bMapSettled)
    {
        SaveAge = 0.0;
    }
    else
    {
        SaveAge += DeltaTime;
    }
    Follow(DeltaTime);
    Live.bPlanDue = Tab == ELiveTab.TB_Live && bReady && Live.bMapActive && Hold <= 0.0 && Live.MapLevel >= 1
        && Live.MapLevel <= 3 && Live.PlanState() == 0 && Live.TripViewState() == 0 && !Live.IsBusy() && Lasting() == "";
}

public function Follow(float DeltaTime)
{
    local bool bBusy;
    local string Why;

    bBusy = Live.IsBusy();
    if (bBusy && !bWasBusy && Live.bMapPanel)
    {
        BackDest = 0;
        SetTab(ELiveTab.TB_Live, "a trip is under way");
    }
    bWasBusy = bBusy;
    if (bStopDue && !Live.InTransit() && !JumpNear() && !Live.bResume && !Live.Landing.Acting())
    {
        bStopDue = FALSE;
        if (bBusy)
        {
            Live.StopTrip(FALSE, "the Instant Travel tab, chosen before the map closed");
        }
    }
    if (!Live.bMapActive || !bOpened)
    {
        return;
    }
    if (Live.MapLevel == 4)
    {
        // Enter Orbit's zoom has begun: nothing left to hold for, so the plan is due again as soon as the view comes back.
        Hold = 0.0;
    }
    if (Live.bMapSettled && !bReady)
    {
        bReady = TRUE;
        TabLog("shown: " $ TabName(Tab) $ ", level " $ Live.MapLevel);
    }
    if (Tab == ELiveTab.TB_Instant)
    {
        if (bBusy)
        {
            EndTrip();
        }
        else
        {
            Live.PlanView.Close("the Instant Travel tab");
        }
        return;
    }
    if (bBusy || Live.PlanState() != 0)
    {
        Calm = 0.0;
        Stuck = 0.0;
        return;
    }
    Why = Lasting();
    if (Why != "")
    {
        Calm = 0.0;
        Stuck += DeltaTime;
        if (Stuck >= StuckSeconds)
        {
            SetTab(ELiveTab.TB_Instant, Why);
        }
        return;
    }
    Stuck = 0.0;
    if (Passing())
    {
        Calm = 0.0;
        return;
    }
    Calm += DeltaTime;
    if (Calm >= Hold)
    {
        Hold = 0.0;
        Live.PlanView.Open("the Live Travel tab", BackDest, bBackRelay);
        BackDest = 0;
    }
}

// The ship stops where it is. In a tunnel or a relay jump the trip goes on to the way out first, and so it does when the
// ship could not stop before one. A course just set waits for the camera to be back at the ship, and a trip out of a save
// waits until it is under way again.
public function EndTrip()
{
    local int Dest;
    local bool bRelay;

    if (Live.TripState() == 5 || Live.InTransit() || JumpNear() || Live.Navigation.Returning() || Live.Landing.Acting()
        || Live.bArriveDue || Live.bResume)
    {
        return;
    }
    Dest = Live.TripDest;
    bRelay = Live.GoingToRelay();
    Live.StopTrip(FALSE, "the Instant Travel tab");
    BackDest = Dest;
    bBackRelay = bRelay;
}

// The stop eases out over Live.RateEaseSeconds, and what the ship still flies in that time reaches into the next leg, a
// tunnel or a relay jump.
public function bool JumpNear()
{
    local int I;

    I = Live.Leg;
    if (!Live.Flying() || Live.Trip == None || Live.Trip.Legs.Length <= I + 1
        || Live.Trip.Legs[I + 1].FromCode == Live.Trip.Legs[I + 1].ToCode)
    {
        return FALSE;
    }
    return Live.Trip.Legs[I].T - Live.LegTime < Live.PlanAhead(Live.RateEaseSeconds * 0.6);
}

// Enter Orbit: the game takes the map to planet view from here.
public function LetGo()
{
    Calm = 0.0;
    Hold = OrbitHold;
    Live.bPlanDue = FALSE;
}

// 22 Instant Travel, 23 Live Travel, 25 the other one. TRUE: taken.
public function bool TakeCommand(int Command)
{
    local ELiveTab Wanted;
    local string Why;

    if (Command != 22 && Command != 23 && Command != 25)
    {
        return FALSE;
    }
    if (!Visible())
    {
        return TRUE;
    }
    Wanted = Command == 22 || (Command == 25 && Tab == ELiveTab.TB_Live) ? ELiveTab.TB_Instant : ELiveTab.TB_Live;
    if (Wanted == Tab)
    {
        return TRUE;
    }
    if (Wanted == ELiveTab.TB_Live)
    {
        Why = Live.IsBusy() ? "" : Lasting();
    }
    else if (Live.Landing.Acting())
    {
        Why = "the ship is docking";
    }
    if (Why != "")
    {
        TabLog(TabName(Wanted) $ " refused: " $ Why);
        Live.Refuse();
        return TRUE;
    }
    SetTab(Wanted, "the player");
    if (Live.MapHandler != None)
    {
        Live.MapHandler.PlayGuiSoundString(SwitchSound);
    }
    return TRUE;
}

public function string StatusText()
{
    return "tab " $ TabName(Tab) $ " (" $ TabWhy $ ")" $ (Visible() ? "" : ", not shown") $ (Lasting() != "" ? (", Live Travel "
        $ "refused: " $ Lasting()) : "") $ (BackDest != 0 ? (", keeps " $ BackDest) : "") $ "; " $ Live.Keys.StatusText();
}

defaultproperties
{
    OrbitHold = 1.0
    StuckSeconds = 3.0
    SaveSeconds = 4.0
    SwitchSound = "MainMenuSwitchMenus"
}
