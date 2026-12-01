Class GalaxyMapNormandyLiveProbe extends GalaxyMapNormandyLiveProbeBase;

// Live travel spike S8 (SP-CLASSPKG): a class built outside the startup package, found and made by the startup director
// by its path (GalaxyMapNormandyDirector.SpikeProbeRoute). build.sh (MELE_GMN_SPIKE=1) compiles it into the level
// package GalaxyMapNormandy_NOR10 (the level route) and, as GalaxyMapNormandyLiveProbeOD, into the on-demand package
// GalaxyMapNormandy_Live.pcc (fallback 1 of section 7.1).
// It also carries the enums of the design's state machines (section 7.2) with every value name, each used below, so the
// compile is the enum-name clash check of section 7.1 for the prefixes PL_, VO_, PN_, LT_, AC_, TV_, TL_, TS_ (build.sh
// also compiles it with every startup class of the mod in one compile). LEC wants the values qualified (EPlan.PL_Off):
// a bare PL_Off does not resolve, even inside the class that declares the enum.

enum EPlan
{
    PL_Off,
    PL_Browsing,
    PL_Marked,
    PL_Committing
};

enum EViewOnly
{
    VO_None,
    VO_Held
};

enum EPlanner
{
    PN_Idle,
    PN_Building,
    PN_Ready,
    PN_Failed
};

enum ELiveTrip
{
    LT_None,
    LT_Departing,
    LT_Spooling,
    LT_Underway,
    LT_Held,
    LT_Stopping,
    LT_Parked
};

enum EArrivalChain
{
    AC_NotYet,
    AC_Pending,
    AC_Running,
    AC_Done
};

enum ETripView
{
    TV_Off,
    TV_Moving,
    TV_Following,
    TV_Arriving
};

enum ETravelLinks
{
    TL_Vanilla,
    TL_Setting,
    TL_Live,
    TL_Undock
};

enum ETimeLapse
{
    TS_Normal,
    TS_Up,
    TS_Fast,
    TS_Down
};

var transient EPlan Plan;
var transient EViewOnly ViewOnly;
var transient EPlanner Planner;
var transient ELiveTrip LiveTrip;
var transient EArrivalChain ArrivalChain;
var transient ETripView TripView;
var transient ETravelLinks TravelLinks;
var transient ETimeLapse TimeLapse;

// Sets each machine to its last value and sums the values: 3 + 1 + 3 + 6 + 3 + 3 + 3 + 3 = 25 when every name resolved
// to its own enum.
public function string ProbeHello(Actor Caller, int Ticket)
{
    local int Sum;

    Plan = EPlan.PL_Off;
    if (Plan == EPlan.PL_Off)
    {
        Plan = EPlan.PL_Browsing;
    }
    if (Plan == EPlan.PL_Browsing)
    {
        Plan = EPlan.PL_Marked;
    }
    if (Plan == EPlan.PL_Marked)
    {
        Plan = EPlan.PL_Committing;
    }
    ViewOnly = EViewOnly.VO_None;
    if (ViewOnly == EViewOnly.VO_None)
    {
        ViewOnly = EViewOnly.VO_Held;
    }
    Planner = EPlanner.PN_Idle;
    if (Planner != EPlanner.PN_Building && Planner != EPlanner.PN_Ready)
    {
        Planner = EPlanner.PN_Failed;
    }
    LiveTrip = ELiveTrip.LT_None;
    if (LiveTrip != ELiveTrip.LT_Departing && LiveTrip != ELiveTrip.LT_Spooling && LiveTrip != ELiveTrip.LT_Underway && LiveTrip != ELiveTrip.LT_Held
        && LiveTrip != ELiveTrip.LT_Stopping)
    {
        LiveTrip = ELiveTrip.LT_Parked;
    }
    ArrivalChain = EArrivalChain.AC_NotYet;
    if (ArrivalChain != EArrivalChain.AC_Pending && ArrivalChain != EArrivalChain.AC_Running)
    {
        ArrivalChain = EArrivalChain.AC_Done;
    }
    TripView = ETripView.TV_Off;
    if (TripView != ETripView.TV_Moving && TripView != ETripView.TV_Following)
    {
        TripView = ETripView.TV_Arriving;
    }
    TravelLinks = ETravelLinks.TL_Vanilla;
    if (TravelLinks != ETravelLinks.TL_Setting && TravelLinks != ETravelLinks.TL_Live)
    {
        TravelLinks = ETravelLinks.TL_Undock;
    }
    TimeLapse = ETimeLapse.TS_Normal;
    if (TimeLapse != ETimeLapse.TS_Up && TimeLapse != ETimeLapse.TS_Fast)
    {
        TimeLapse = ETimeLapse.TS_Down;
    }
    Sum = int(Plan) + int(ViewOnly) + int(Planner) + int(LiveTrip) + int(ArrivalChain) + int(TripView) + int(TravelLinks)
        + int(TimeLapse);
    LogInternal("LiveSpike: S8 probe " $ PathName(Class) $ " runs: ticket " $ Ticket $ " from " $ PathName(Caller)
        $ ", made in " $ PathName(Outer) $ ", enum sum " $ Sum $ " (25 expected)", 'GalaxyMapNormandy');
    return string(Class.Name) $ ":" $ string(Ticket * 2) $ ":" $ string(Sum);
}
