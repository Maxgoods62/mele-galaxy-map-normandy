Class GalaxyMapNormandyTripView extends Object;

// A trip on the open
// galaxy map. Compiled with the live classes into GalaxyMapNormandy_NOR10.pcc; made by GalaxyMapNormandyLive (Init), its
// only caller. The watch itself is the live object's and the director's: the live object gives the ship's pose and a
// still framing point, eased from one leg's centre to the next (GalaxyMapNormandyLive.CurrentFrame, FrameSeconds), and the
// director puts the ship there and the hidden cursor on the framing point, which the camera follows (LiveWatchTick; on a
// new opening the camera starts on that point). What this class owns: ETripView (SetTripView is its only writer), which
// puts the map in the trip gate (G_Trip: B and Esc close the map, Select and Y are ignored), and the time left
// box a mid-trip opening shows for LeftSeconds (drawn by GalaxyMapNormandyPlanView, which owns the banner clips).
// TV_Moving holds the controls across zooms, transit and arrival. TV_Waiting means the map is
// at the trip's system view and the trip is not under way yet (WillOwnMap: a saved trip whose route is still being
// planned). The map is the trip's from then on: the same gate, the ship hidden and the cursor held until there is a pose
// to show, so Back never takes the map up to cluster view while the trip gets under way. It comes last so the other
// states keep their numbers. Every line it logs starts with "Live:" (D11).

enum ETripView
{
    TV_Off,
    TV_Moving,
    TV_Following,
    TV_Arriving,
    TV_Waiting
};

var transient GalaxyMapNormandyLive Live;
var transient ETripView View;
var transient string ViewWhy;
// Seconds the time left box still shows (from the opening; it fades out over its last LeftFade seconds).
var transient float LeftTime;

// ---- tuning (live_set on this object) -------------------------------------------------------------------------------
var float LeftSeconds;
var float LeftFade;

public function Init(GalaxyMapNormandyLive InLive)
{
    Live = InLive;
}

public function int ViewStateInt()
{
    return int(View);
}

public function string ViewName(ETripView State)
{
    return string(GetEnum(Enum'ETripView', State));
}

// The only writer of View; each change logs one line.
public function SetTripView(ETripView NewView, string Why)
{
    local ETripView OldView;

    if (NewView == View)
    {
        return;
    }
    OldView = View;
    View = NewView;
    ViewWhy = Why;
    LogInternal("Live: trip view " $ ViewName(OldView) $ " -> " $ ViewName(NewView) $ " (" $ Why $ ")", 'GalaxyMapNormandy');
    if (NewView == ETripView.TV_Off)
    {
        LeftTime = 0.0;
        Live.PlanView.WantTimeLeft(FALSE, 0.0, 0.0);
    }
}

// Every director tick (GalaxyMapNormandyLive.TickLive): watched while the trip owns the open map (OwnsMap: under way,
// spooling or stopping, at system view of its system), arriving on its last approach leg or once it stops; waiting while
// it is about to (WillOwnMap). The wait ends with the departure (the planner's end, then DepartTimeout, bound it): under
// way, parked or none.
// A Kismet pause keeps the view.
public function TickView(float DeltaTime)
{
    if (Live == None)
    {
        return;
    }
    if (!Live.bMapPanel)
    {
        SetTripView(ETripView.TV_Off, "the map closed");
        return;
    }
    if (!Live.bMapActive)
    {
        return;
    }
    if (Live.LiveTrip == ELiveTrip.LT_Departing && Live.PlanState() == 0 && Live.GoingToRelay())
    {
        SetTripView(ETripView.TV_Waiting, "the ship is lining up for a jump");
        return;
    }
    if ((Live.InTransit() || Live.Arrival.Holding() || (Live.bParkAway && Live.MapLevel < 3))
        && Live.PlanState() == 0)
    {
        SetTripView(ETripView.TV_Moving, "following the flight across the map");
        return;
    }
    if (!Live.OwnsMap())
    {
        if (Live.WillOwnMap())
        {
            SetTripView(ETripView.TV_Waiting, "the trip is " $ Live.TripName(Live.LiveTrip)
                $ ": the map waits for it, the ship is hidden, B and Esc close the map");
        }
        else if (View != ETripView.TV_Off)
        {
            SetTripView(ETripView.TV_Off, Live.Flying() ? ("the map is at level " $ Live.MapLevel $ ", world "
                $ Live.MapWorld) : ("the trip is " $ Live.TripName(Live.LiveTrip)));
        }
        return;
    }
    if (Live.TripState() == 5)
    {
        SetTripView(ETripView.TV_Arriving, "the trip is stopping");
    }
    else if (Live.Trip != None && Live.Leg == Live.Trip.Legs.Length - 1 && Live.Trip.Legs[Live.Leg].Kind == 6)
    {
        SetTripView(ETripView.TV_Arriving, "the last leg, the approach to " $ Live.TripDest);
    }
    else
    {
        SetTripView(ETripView.TV_Following, "the trip owns the map, leg " $ Live.Leg);
    }
    if (LeftTime > 0.0 && Live.bMapSettled)
    {
        LeftTime = FMax(LeftTime - DeltaTime, 0.0);
    }
}

// Each active tick of the open map (PlanTick): the time left box while it is due.
public function UiTick(float DeltaTime)
{
    if (View != ETripView.TV_Off && Live.Flying() && GalaxyMapNormandyCourse(Live.Trip) != None)
    {
        Live.PlanView.WantTimeLeft(TRUE, Live.RemainingSeconds(), 1.0);
        return;
    }
    if (View == ETripView.TV_Off || View == ETripView.TV_Waiting || LeftTime <= 0.0)
    {
        Live.PlanView.WantTimeLeft(FALSE, 0.0, 0.0);
        return;
    }
    Live.PlanView.WantTimeLeft(TRUE, Live.RemainingSeconds(), LeftFade > 0.0 ? LeftTime / LeftFade : 1.0);
}

// A new opening of the map (design 7.5): during a trip in flight, or a saved one whose route is still being planned, the
// time left shows for LeftSeconds once the trip owns the map.
public function MapOpened()
{
    if (Live.WatchSystem(TRUE) == 0)
    {
        return;
    }
    LeftTime = LeftSeconds;
    LogInternal("Live: the map opened mid-trip: the time left (" $ (Live.Flying() ? (Class'GalaxyMapNormandyRoute'.static.Tenth(
        Live.RemainingSeconds()) $ " s") : "not known yet, the trip is not under way") $ ") shows for " $ LeftSeconds
        $ " s once the trip owns the map", 'GalaxyMapNormandy');
}

// The trip gate's commands (G_Trip, design 7.2): a busy trip consumes them. TRUE: taken.
public function bool TakeCommand(int Command)
{
    if (View == ETripView.TV_Off)
    {
        return FALSE;
    }
    LogInternal("Live: ignored command " $ Command $ " during a trip", 'GalaxyMapNormandy');
    return TRUE;
}

public function Leave(string Why)
{
    SetTripView(ETripView.TV_Off, Why);
    LeftTime = 0.0;
}

public function Gone()
{
    Leave("the director is destroyed");
}

public function string StatusText()
{
    return "trip view " $ ViewName(View) $ " (" $ ViewWhy $ ")" $ (LeftTime > 0.0 ? (", time left box "
        $ Class'GalaxyMapNormandyRoute'.static.Tenth(LeftTime) $ " s more") : "");
}

defaultproperties
{
    LeftSeconds = 5.0
    LeftFade = 1.0
}
