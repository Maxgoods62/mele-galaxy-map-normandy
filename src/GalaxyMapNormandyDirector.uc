Class GalaxyMapNormandyDirector extends Actor
    placeable;

// Galaxy Map Normandy: while the galaxy map is open, a lit SR-1 follows the map cursor (the orange ring) at cluster and
// system level and turns toward where it flies. Its sound works like ME3's travel_start/travel_stop events: a whoosh
// when it starts to fly, and an engine loop that lasts as long as it flies, then fades out. The ship brings its own
// sky light (GalaxyMapNormandyShipLight): nothing else lights the hub's persistent level out in the map scene.
// One of these sits in GalaxyMapNormandy_NOR10, a level LE1CP's Sideloader loads with the Normandy's levels, so the
// vanilla galaxy map handler stays in place (a handler subclass broke zooming out of the planet view).
// With the mouse it plays like ME2: an arrow pointer moves freely, and holding the left button flies the ship (the map
// cursor) toward it; a short click selects what the ship is on. The pad keeps LE1's own control (UpdatePointer).
// A mouse player also gets ME2's Enter System, Enter Orbit and Scan button when the ship is on something the map can
// enter. It is LE1's own button, the Back button's symbol, put into the map's movie (UpdateEnterButton).
// Mass relays as in ME2 and ME3 (docs/how-it-works.md): each cluster has one relay, in its relay system (ClusterHosts). In system
// view it shows beside the star (GalaxyMapNormandyRelay draws it); with the cursor on it, Select goes up to galaxy view
// in one short pull-out, and there a pick of another cluster is the jump: the mass relay cinematic, then system view of
// that cluster's relay system, the ship parked beside the relay. Back, or a pick of the Normandy's own cluster, dives back
// to the relay. In manual flight, a system pick in the cluster skips the prompt and flyby. Esc closes the map.
// In system and cluster views Y opens Destinations, where the ring moves on its own and Back goes up the map.
// The trip (ERelayTrip, SetTrip) and the movie's Back and Select messages (EGate, SetGate)
// are the two lifecycles; the movie's presses reach the director through GalaxyMapNormandySink.
// The map opens where the ship was left, as in ME2 (EKeptSpot, SetKeptSpot): the director notes the ship's spot at
// cluster and system view of the Normandy's place, the last one before a planet's own view included, and the next opening
// with the same Active_World cuts there (UpdateKeptSpot). The spot also goes into the save, in plot ints 752-756
// (StoreKeptSpot), and a load takes it back while int 13 has not changed (TakeSavedState, TakeStoredSpot).
// The game's own autosave runs when the map opens, on arrival in another system and when the map closes, as in ME2
// (EAutoSave, SetAutoSave).
// Docked, the zoom out of the dock planet's view leaves the dock: the game's departure scene plays through the
// map's own SystemTransition chain, and the map comes back in the dock's system view (EUndock, SetUndock).
// The player can scale speed, turn rate, response and size per level, set the flight sound volume, turn the relay
// cinematic off and turn the mission lines on (they are off by default), in LE1CP's Mod Settings Menu (ReadSettings,
// UpdateTravelLinks).
// The flight sound is the variant that FlightSound names, or the original sound if that variant does not load. build.sh
// builds only these two (SetupFlightSound, LoadFlightSound).
// Boot memory: this class loads at boot (Startup_MOD_GalaxyMapNormandy.pcc), and a comment inside a function body
// counts in its DataSize, one byte a character, while one above a function costs nothing (measured 2026-12-09: 500
// characters inside LiveMailbox, +506 bytes). New notes go above the function.

// The Enter button's clip in the map's movie. SetEnterButton makes every change and the movie calls each one needs.
enum EEnterButtonState
{
    EBS_None,
    EBS_Hidden,
    EBS_FadingOut,
    EBS_Shown,
    EBS_Hover,
    EBS_Shrinking
};

// What a left press began on. Keep the action through to release so a mode
// change, a new label or a newly ready route cannot borrow a press.
enum EMapPress
{
    MP_None,
    MP_Flight,
    MP_Ring,
    MP_Enter,
    MP_Choose,
    MP_Destinations,
    MP_Manual,
    MP_ZoomOut
};

// What the director holds of GalaxyMapNormandy_SFX, about 3 MB once loaded (DataSize): the ship's mesh, the engine
// trail, the flight sound's cues, and the audio components that play those cues. SetSFXState makes each change.
enum ESFXState
{
    ESS_Released,
    ESS_Held,
    ESS_Fading
};

// The map lets its sound go on every close. A local flight may continue for minutes.
enum ECabinAudio
{
    CAB_Off,
    CAB_Running,
    CAB_Fading,
    CAB_Missing
};

// A trip through the relay (UpdateTrip): the pull-out to galaxy view after a press on the relay, galaxy view, the jump's
// travel event sent to the map's Kismet and its pause for the cutscene and the cinematic, the dive into the relay system,
// and the landing beside the relay. Landing: the zoom into system view, aimed at the ship already parked beside the relay
// (AimDive); it ends when the zoom does (Land). Parking: system view settles, then the ship parks (only when the zoom
// could not be aimed). RT_Landing comes last so the other states keep their numbers in the trace. SetTrip makes each
// change.
enum ERelayTrip
{
    RT_None,
    RT_Rising,
    RT_Galaxy,
    RT_Sent,
    RT_Away,
    RT_Diving,
    RT_Parking,
    RT_Landing
};

// The dive's steps (UpdateDive): into cluster view, the wait there for the map's own pause and Resume (only when the
// cluster's ClusterTransition event runs: StepToCluster), then into system view of the relay system. SetDiveStep makes
// each change.
enum EDiveStep
{
    DS_ToCluster,
    DS_WaitResume,
    DS_ToSystem
};

// What the map's ClusterTransition event does in the dive's own step into cluster level (StepToCluster): it runs (its
// Kismet pauses and resumes the map, and the dive waits at cluster view for that), the director held it off, or there is
// no enabled event, so the game's own step fires nothing either. Held and no event both let the dive go on into system
// view in the same tick; only a held event is fired late when the dive stops at cluster view.
enum EClusterStep
{
    CS_Runs,
    CS_Held,
    CS_NoEvent
};

// What the movie's Back (B, Esc) and Select (A, Enter, the mouse's click) send (UpdateGate). SetGate is the only writer of
// those messages. G_Plan: Back, Select and Scan (Y) go to the sink. X stays the game's Exit.
// G_Trip: a live trip has the map, under way or about to be (design 7.2, ETripView): Back closes the map, Select and Y go
// to the sink.
enum EGate
{
    G_Vanilla,
    G_ClusterClose,
    G_RelayHover,
    G_GalaxyReturn,
    G_SystemClose,
    G_Plan,
    G_Trip
};

// The controller's B prompt (SetPadB), which follows what Back does in the gate (SetGate). Vanilla: the game's own, B
// shown with its "Zoom Out". Hidden: B has
// no action here (only Esc closes the map, TakeBackClose), so its prompt is gone,
// icon and label. Cancel: galaxy view reached through the relay, where B goes back to the relay: B reads "Cancel", and X
// reads "Exit" (the game leaves X blank at galaxy level, although X closes the map there). Exit: B closes the map, as Esc
// does: a live trip has the map (G_Trip, design 7.2), or no sink to tell B from Esc (system view with the edge up, the
// sink's self-test failed): B reads "Exit".
enum EPadB
{
    PB_Vanilla,
    PB_Hidden,
    PB_Cancel,
    PB_Exit,
    PB_Plan
};

// The device of the last input that can send the movie's Back (NoteBackInput, from the sink, before the movie gets the
// key): the controller's B, or another input (Esc, which sends BUTTON_START then KEY_ESCAPE, or the mouse's left click).
// None: nothing seen since the last Back was taken, or since the map's panel changed. SetBackSource is the only writer.
// The same values also say whose Back waits for the director's tick (BackPending, SetBackPending): None is no Back
// waiting.
enum EBackSource
{
    BS_None,
    BS_Pad,
    BS_Other
};

// The system's edge, as in ME2 (UpdateEdge): in system view a green circle EdgeShare times the widest orbit the map can
// show out (ShownOrbit), with a green arrow on it toward each other system of the cluster under a banner naming it; the
// ship flown out past the circle goes up to cluster view; a system entered from cluster view starts with the ship just
// inside the circle, on the side it came from; Esc closes the map. Off: none of it.
// Building: the circle and the arrows being made (one tick). Armed: up, the cursor's reach set just past the circle.
// Waiting: up as in Armed, but the ship was already past the circle when the edge was built (the map's own reach can be
// wider than the edge's: Widow's), so the way out stays closed until the ship or the cursor has been inside the circle
// (it rests past the line until the player brings the cursor in). Leaving: the way out sent, until cluster view
// settles. Entering: a system picked at cluster view, until its zoom into system view is aimed or, failing that, until
// its system view settles. Landing: the zoom into a system picked at cluster view is aimed at the entry spot and the
// circle and arrows are up; the banners and the way out wait for its end (LandEntry). SetEdge makes each change.
// EG_Waiting and EG_Landing come last so the other states keep their numbers.
enum EEdge
{
    EG_Off,
    EG_Building,
    EG_Armed,
    EG_Leaving,
    EG_Entering,
    EG_Waiting,
    EG_Landing
};

// Where the map opens, as in ME2 (UpdateKeptSpot): None: no spot, the map opens where the game puts it. Noted: a spot at
// cluster or system view of the Normandy's own place, noted again on each settled tick and on the way into a planet's
// own view (NoteKeptSpot). Waiting: the map opened again with the same Active_World; the ship stays hidden
// until the map's first settled tick puts it back (a Kismet pause of that opening keeps it waiting). Placed: that tick,
// from the placement to the reach check after the edge (ClampKept). SetKeptSpot makes each change.
enum EKeptSpot
{
    KS_None,
    KS_Noted,
    KS_Waiting,
    KS_Placed
};

// Leaving a dock by zooming out of its planet view (UpdateUndock, UndockInactive). None: nothing to do. Watching:
// docked, the map has settled in the dock planet's view in this opening and everything the departure needs is in
// place, so the player's zoom out starts it. Sent: the links set, Active_World set to the dock's system and
// SystemTransition fired; waiting for the map's pause. Away: the travel's Kismet has paused the map and plays the
// departure; waiting for its Resume. SetUndock makes each change.
enum EUndock
{
    UD_None,
    UD_Watching,
    UD_Sent,
    UD_Away
};

// The mod's autosaves, as in ME2 (UpdateAutoSave, AutoSaveInactive, FireAutoSave): the game's own autosave call, the
// one BioSeqAct_AutoSave makes, in the career's single autosave slot. None: nothing due. Open: the map opened; Arrival:
// int 13 names another system than the one the map opened or last arrived in. Both wait until the open map has stood
// settled for AutoSaveSettle seconds, so an arrival's save comes after the landing, after any relay movie and after the
// system's own Kismet, and carries the spot the ship was noted at there. Close: the map closed; its save waits until the
// game allows one, AutoSaveCloseDelay to AutoSaveCloseTimeout seconds after the close. A later state replaces a waiting
// one, so one save covers both. SetAutoSave makes each change. Nothing here changes the game before the save itself, so
// no state has anything to undo.
enum EAutoSave
{
    AS_None,
    AS_Open,
    AS_Arrival,
    AS_Close
};

// The mission lines' code (docs/how-it-works.md, "Mission lines"; LinesStartup): where the director's lines class came
// from. None: not looked for yet (each director looks once, at its first tick). Level: GalaxyMapNormandyMissionLines,
// which GalaxyMapNormandy_NOR10.pcc carries (package tree GalaxyMapNormandyMissions) and LE1CP's Sideloader loads with
// the Normandy, as it loads this director. Missing: not found; the lines stay off, and a plain
// GalaxyMapNormandyLinesBase still takes the relay's stack ends. SetMissionLink makes each change.
enum EMissionLink
{
    ML_None,
    ML_Level,
    ML_Missing
};

// The mass relay's code (docs/how-it-works.md, "What loads and when"; RelayStartup): where the director's relay class came
// from. None: not looked for yet (each director looks once, at its first tick). Level: GalaxyMapNormandyRelay, which
// GalaxyMapNormandy_NOR10.pcc carries (package tree GalaxyMapNormandyMassRelay) and LE1CP's Sideloader loads with the
// Normandy, as it loads this director. Missing: not found; no relay is made or drawn, and the map keeps the game's own
// relay travel (RelayWantedAtOpening). SetRelayLink makes each change.
enum ERelayLink
{
    RL_None,
    RL_Level,
    RL_Missing
};

// The game's travel box while the Normandy is locked down (UpdatePrompt's backstop, TravelLockWhy). None: the game waits
// on no box, or the lock does not hold. Searching: it waits on one and FindMessageBox has found none yet; it is looked
// for again on every tick, so a box the game lists a frame late is still answered No before the player can answer it.
// Answered: answered No, once for this wait; the game may still wait for a tick. A box the game stops waiting on while
// Searching was left up, and is logged as such. SetLockBox makes each change.
enum ELockBox
{
    LB_None,
    LB_Searching,
    LB_Answered
};

// For tests only (tests/game's CLOSE_MAP and PAD_X ask through AskTestPress; the mod never does): a press that can close
// the map, made by the director at the start of its next tick (TakeTestPress), in the actors' tick as the map's own Esc
// close is (TakeBackClose), never inside the test's request. MeleBridge runs a request at the first ProcessEvent after
// it comes, which can be the update of one of the map panel's handlers (BioSFHandler.Update, empty in script): the
// game's galaxy handler reads its panel again right after that update with no check, so a close made there crashes the
// game (MassEffect1.exe+0x1a6037, three times on 2026-12-08, each right after a test closed the map from a request).
// None: nothing asked. Exit: the movie's Exit (_root.exitGalaxyMap, the map's Exit button). PadX: the controller's X,
// sent to the game's menus as the pad's binding sends it. PadXRelease: that X closed the map; its release goes at the
// next tick. SetTestPress makes each change.
enum ETestPress
{
    TP_None,
    TP_Exit,
    TP_PadX,
    TP_PadXRelease
};

// A dock UndockingScene knows (Docks): its Active_World (a planet code), the persistent map the Normandy is docked
// in, the level that holds its departure scene, and the conditional UndockingScene checks for it
// (Previous_Active_World is World).
struct DockRow
{
    var int World;
    var string MapName;
    var string DepartureLevel;
    var int LeaveConditional;
};

// Live travel (ai-docs/60-live-travel, design 7.1, D2): where the live object came from. None: not looked for yet.
// Level: the class GalaxyMapNormandy_NOR10.pcc loads with the Normandy (the level route). OnDemand: fallback 1, the
// on-demand GalaxyMapNormandy_Live.pcc. Released: the on-demand class let go while live travel was idle (looked for
// again when the map opens, int 769 is set or a debug call needs it). Missing: neither found (looked for once).
// SetLiveLink makes each change.
enum ELiveLink
{
    LK_None,
    LK_Level,
    LK_OnDemand,
    LK_Released,
    LK_Missing
};

var transient BioCameraBehaviorGalaxy GalaxyCam;
var transient BioSFHandler_GalaxyMap Handler;
var transient Actor Ring;
var transient DynamicSMActor_Spawnable Ship;
var transient StaticMesh ShipMesh;
var transient ECabinAudio CabinAudio;
var transient AudioComponent CabinEngine;
var transient AudioComponent CabinDrive;
var transient AudioComponent OldCabinEngine;
var transient AudioComponent OldCabinDrive;
var transient float CabinGain;
var transient float CabinPower;
var transient float CabinAge;
var transient SoundCue WhooshCue;
var transient SoundCue LoopCue;
var transient SoundCue LoopSystemCue;
var transient SoundCue Loop2Cue;
var transient SoundCue Loop2SystemCue;
var transient SoundCue PlayingLoopCue;
var transient SoundCue PlayingLoop2Cue;
var transient AudioComponent WhooshSound;
var transient AudioComponent OldWhooshSound;
var transient AudioComponent LoopSound;
var transient AudioComponent OldLoopSound;
var transient AudioComponent Loop2Sound;
var transient AudioComponent OldLoop2Sound;
var transient GalaxyMapNormandyShipLight ShipLight;
var transient MaterialInstanceConstant ShipMaterial;
var transient ParticleSystem EngineFX;
var transient array<ParticleSystemComponent> EngineTrails;
var transient float EngineThrust;
var transient float LoopAge;
var transient float Loop2Age;
var transient bool bWhooshPlaying;
// The flight sound: 0 the original sound (v0.24), 1 to 5 the variants of src/sound/flight_sounds.py. build.sh reads
// this value from defaultproperties and builds only that variant's cues.
var int FlightSound;
var transient int LoadedFlightSound;
var transient ESFXState SFXState;
var transient float SFXReleaseTime;
var transient bool bFlying;
var transient float SlowTime;
var transient float PeakSpeed;
var transient Vector LastShipLocation;
var transient float RestTime;
var transient float LastSpeed;
var transient int LastState;
var transient int SystemWorld;
var transient Actor SystemActor;
var transient bool bCheckZoomEnd;
var transient int TickCount;
var transient float TickDelta;
var transient float DiveWait;
var transient bool bRingHiddenByUs;
var transient float PeakMouseRate;
var transient bool bPointerActive;
var transient bool bPointerPlaced;
var transient Vector PointerWorld;
var transient float PointerScreenX;
var transient float PointerScreenY;
var transient float VirtualStickX;
var transient float VirtualStickY;
var transient float PendingMouseX;
var transient float PendingMouseY;
var transient Vector FlyHeading;
var transient bool bHeadingSet;
var transient float FlySpeed;
var transient EMapPress MousePress;
var transient float LeftHeldTime;
var transient Actor PressSelected;
var transient bool bLeftBindTaken;
var transient string SavedLeftBind;
var transient BioPlayerInput BindInput;
var transient BioHUD PointerHUD;
var transient bool bShowHUDForcedByUs;
var transient bool bSettingsRead;
var transient float ClusterSpeedScale;
var transient float ClusterTurnScale;
var transient float ClusterResponseScale;
var transient float ClusterSizeScale;
var transient float SystemSpeedScale;
var transient float SystemTurnScale;
var transient float SystemResponseScale;
var transient float SystemSizeScale;
var transient float FlightVolumeScale;
// The Mass relay size setting as a factor (0.5 to 2), read with the others when the map opens; 0 until then. RelayScale
// gives it, 1 for none.
var transient float RelaySizeScale;
var transient float SpeedScale;
var transient bool bMovementScaled;
var transient float VanillaMovementScalar;
var transient EEnterButtonState EnterState;
var transient BioSFPanel ButtonPanel;
var transient int ButtonAttaches;
var transient float NextAttachTime;
var transient string ShownLabel;
var transient float ButtonWiden;
var transient float ShrinkTime;
var transient float FieldMid;
var transient float FieldScale;
var transient bool bPointerInButtonRect;
var transient bool bHoverSoundDue;
var transient string SystemText;
var transient string OrbitText;
var transient string ScanText;
var transient bool bPointerOnButton;
var transient ERelayTrip Trip;
var transient float TripTime;
var transient float AppliedField;
var transient BioSFPanel TripPanel;
var transient EDiveStep DiveStep;
var transient bool bDivePaused;
// The dive (UpdateDive). DiveFrom: the trip it came from (RT_Galaxy: Back or the Normandy's own cluster picked; RT_Sent:
// a jump that ran within a frame; RT_Away: a jump the map paused for), RT_None outside a dive. DiveResumeCount: the
// count of the map's Resume op (ResumeCount) noted before the step or the fire that may start the cluster's event
// (NoteDiveResume); the wait at cluster view ends once it has grown (DiveResumed). -1 when none was noted, and on every
// change of trip.
var transient ERelayTrip DiveFrom;
var transient int DiveResumeCount;
// The landing (RT_Landing, AimDive): where the cursor and the ship were parked and where the relay was then, both checked
// again when the zoom ends (Land); AimTick is the tick of the aim, when the relay is not drawn yet (UpdateRelay). Zero
// outside RT_Landing (SetTrip).
var transient Vector LandPlace;
var transient Vector LandRelay;
var transient int AimTick;
// The ClusterTransition event ClusterEventIdle last found, for the trace only; None outside a trip and while the map is
// paused or closed (SetTrip, Cleanup), so nothing keeps the Kismet object past the map.
var transient BioSeqEvt_GalaxyMap ClusterEvent;
// The zoom's blur still to skip (StartBlurSkip): a dive that cut a zoom the game started at galaxy level, whose blur
// Matinee may start later in that frame. Tried on each tick of the trip (RetryBlurSkip) until it is seen playing and
// skipped, or the trip ends (SetTrip). BlurSkipTicks counts the tries, for the log. SetBlurSkipDue is the only writer.
var transient bool bBlurSkipDue;
var transient int BlurSkipTicks;
var transient int SavedHighlight;
var transient bool bActiveWorldMoved;
var transient bool bPrevZoomingIn;
var transient int JumpWorld;
var transient int JumpOldWorld;
var transient int JumpOldViewing;
var transient int JumpOldPrevious;
var transient Actor JumpCluster;
var transient Actor JumpOldCluster;
var transient bool bRelayMovie;
var transient bool bTravelLinksLogged;
var transient BioSFPanel LinksPanel;
var transient int LoggedNoHost;
var transient GalaxyMapNormandySink Sink;
var transient BioSFPanel SinkPanel;
var transient int SinkLatched;
var transient bool bSinkProven;
var transient EGate Gate;
var transient BioSFPanel GatePanel;
var transient string GateBackNow;
var transient string GateSelectNow;
var transient string GateClickNow;
// Live travel's row of the gate (design 4.2): the movie's ScanGalaxy (pad Y, and the click on an unscanned planet,
// which the movie copies from it), as this panel was last given it. The movie's CloseGalaxyMapGui (pad X) is never
// rewritten: in plan mode too, X closes the map with the game's own Exit sound.
var transient string GateScanNow;
// The controller's B prompt (EPadB, SetPadB) and the panel it was written to; PadExitLogged is the panel whose B
// that closes the map (PB_Exit) has had its log line, PadExitWhy that line's reason (a new reason logs again); PadXRepairs counts the times KeepPadB showed X again since PB_Cancel
// began (at most PadXRepairsMax, so a write that does not take is not sent every tick). The labels are game strings, so the game translates them:
// BackCloseLabel "Exit" (the movie's own X label), BackVanillaLabel "Zoom Out" (its own B label) and PadCancelLabel
// "Cancel" (the B button of the game's squad selection box, BioSFHandler_PartySelection's srPartyCancel).
var transient EPadB PadB;
var transient BioSFPanel PadBPanel;
var transient BioSFPanel PadExitLogged;
var transient string PadExitWhy;
var transient int PadXRepairs;
var int PadXRepairsMax;
var transient EBackSource BackSource;
// A Back that reached the sink in a close gate, with the input it came from, until the director's tick takes it
// (TakeBackClose). Kept apart from SinkLatched, so a Select in the same frame does not replace it.
var transient EBackSource BackPending;
var string BackCloseLabel;
var string BackVanillaLabel;
var string PadCancelLabel;
var transient BioSFPanel OpenPanel;
var transient bool bVanillaOpening;
// The mass relay (ERelayLink, SetRelayLink). RelayClass: GalaxyMapNormandyRelay, found by its path RelayClassPath at the
// director's first tick (RelayStartup) and held for the director's life (a class nothing holds is collected). Relay: the
// relay object, made at the first active tick of an opening when the class was found, and kept until the director goes;
// the director gives it the map's facts right before each call (SyncRelay).
var transient ERelayLink RelayLink;
var transient GalaxyMapNormandyRelayBase Relay;
var transient Class<GalaxyMapNormandyRelayBase> RelayClass;
var string RelayClassPath;
// The mission lines (docs/how-it-works.md, "Mission lines"; EMissionLink, SetMissionLink). LinesClass: the full lines
// class, found by its path LinesClassPath at the director's first tick (LinesStartup) and held for the director's life
// (a class nothing holds is collected). Lines: the lines object, made on the open map's ticks after the relay
// (UpdateLinesClass): one of LinesClass while the player's option is on (bMissionLines, read with the other settings at
// each opening), the test knob bMissionLinesForceOff is off and the opening is not vanilla; else a plain
// GalaxyMapNormandyLinesBase, which draws nothing but still takes the relay's stack ends (Relay.Lines), for whatever
// hangs under them. A change of class makes a new object, after the old one let go of its clips. The director gives it
// the map's facts on each active tick (UpdateLines) and draws it after the relay (DrawMap). bMissionLinesForceOff:
// tests only, in memory, never saved; it takes effect on the next active tick.
var transient EMissionLink MissionLink;
var transient Class<GalaxyMapNormandyLinesBase> LinesClass;
var transient GalaxyMapNormandyLinesBase Lines;
var transient bool bMissionLines;
var transient bool bMissionLinesForceOff;
var string LinesClassPath;
var transient bool bRelayHovered;
var transient bool bPressOnRelay;
var transient bool bPointerEngaged;
var transient bool bWasWaitingForBox;
// The travel box's backstop while locked down (ELockBox, SetLockBox). LockBoxTicks: ticks of LB_Searching so far.
var transient ELockBox LockBox;
var transient int LockBoxTicks;
var transient bool bPadPromptSet;
// The relay's A prompt (UpdatePadPrompt, KeepPadA): PadARepairs counts the times KeepPadA wrote A again since
// UpdatePadPrompt first wrote it (at most PadARepairsMax, so a write that does not take is not sent every tick);
// bPadAStale is set when the read-back after a write (ReadBackPadA) found another word on A.
var transient int PadARepairs;
var transient bool bPadAStale;
var int PadARepairsMax;
var transient string RelayText;
// The relay's bearing in this system view (RelaySpot), in degrees: the table's, or the one RelayClearBearing turned it
// to. RelayKey* are the inputs it was worked out from: the system (Active_World / 100, so a planet's Active_World, kept
// after a landing or while docked there, counts as its system), the star, the number of objects in the map's list,
// the widest orbit the map can show (ShownOrbit), the table's bearing, the share, the clearance and the turn limit.
// RelaySpot works it out again whenever one of them differs, so nothing has to clear it (an orbit of 0 matches no real
// input). The planets' places are not in the key: they are taken as fixed while the system and the number of objects
// stay the same (LE1's planets do not move in system view).
var transient int RelayBearingNow;
var transient int RelayKeyWorld;
var transient Actor RelayKeyCentre;
var transient int RelayKeyObjects;
var transient float RelayKeyOrbit;
var transient int RelayKeyBearing;
var transient float RelayKeyShare;
var transient float RelayKeyClearance;
var transient int RelayKeyTurnLimit;
// The relay's orbit line (UpdateRelayCircle): drawn while the relay shows in system view, round the star through the
// relay. RelayCircleLine is its material instance (its Intensity follows the hover, SetRelayCircleLit). RelayCircleCentre,
// RelayCircleRadius and RelayCircleWorld are what it was drawn for (the star, the relay's distance from it,
// Active_World / 100); a change of any of them draws it again. bRelayCircleSkip says that the system RelayCircleSkipRead
// names (0: none read yet) shows a nebula (its ShowNebula is set in the map's system table): no line there, as Mass
// Effect 2 draws none. RelayCircleFailWorld is the system where no line could be made, not tried again until the relay
// leaves system view (0: none).
var transient DynamicSMActor_Spawnable RelayCircle;
var transient MaterialInstanceConstant RelayCircleLine;
var transient Actor RelayCircleCentre;
var transient float RelayCircleRadius;
var transient int RelayCircleWorld;
var transient int RelayCircleSkipRead;
var transient bool bRelayCircleSkip;
var transient int RelayCircleFailWorld;
// The widest orbit the map can show in this system view (ShownOrbit), worked out from the inputs ShownKey* hold: the
// system (Active_World / 100), the star, the number of objects in the map's list, the map's own widest orbit
// (TrueOrbit), its planet, system and cluster tables (the rows and the viewed system's row come from them), the farthest
// Planet row's actor with its index in that list (None and -1 for none), so each rebuild of the system's actors works it
// out again, and whether that actor is hidden: a zoom into a planet and back keeps the same actors and the map sets
// their bHidden again. ShownOrbit works it out again whenever one of them differs, so nothing has to clear it (an orbit
// of 0 matches no real input).
var transient float ShownOrbitNow;
var transient int ShownKeyWorld;
var transient Actor ShownKeyCentre;
var transient int ShownKeyObjects;
var transient float ShownKeyOrbit;
var transient Bio2DA ShownKeyTable;
var transient Bio2DA ShownKeySystems;
var transient Bio2DA ShownKeyClusters;
var transient Actor ShownKeyFarthest;
var transient int ShownKeyFarthestAt;
var transient bool ShownKeyFarthestHidden;
var transient int HostTick;
var transient Actor HostActor;
var transient int FallbackHostCluster;
var transient int FallbackHostSystem;
var transient int LoggedHostMiss;
// The edge (EEdge, SetEdge). EdgeOrbit is the widest orbit the map can show in the system (ShownOrbit) and EdgeMapOrbit
// the widest orbit as the map set it (TrueOrbit), both when the edge was built: the circle, the arrows, the reach and
// the way out measure from EdgeOrbit, and DropEdge puts EdgeMapOrbit back into the camera. EdgeRaised is what Armed,
// Waiting and Landing write into the camera's m_fMaxOrbitDistance (0 while nothing is written): more than the map's
// value in most systems, less in Widow. EdgeWorld is the camera's Active_World / 100 the edge was built for, EdgeFailedWorld the one a
// build failed for (no new try until the level changes).
// EdgeSpots, EdgeNames and EdgeRelayArrow are the arrows' points, their systems' name ids and the arrow of the
// cluster's relay system (-1: none), for the banners; EdgeWorlds, index for index, their systems' Active_World (cc ss
// 00), under which the relay notes each banner's stack for the mission lines. EntryYaw is the ship's heading at the
// pick (Entering), and EntryFromWorld the camera's Active_World / 100 then: the system the ship came from. EntryPlace
// is where the entry's aimed zoom put the cursor and the ship (AimEntry), checked again when the zoom ends
// (LandEntry); zero outside EG_Landing (SetEdge).
var transient EEdge Edge;
var transient float EdgeTime;
var transient float EdgeOrbit;
var transient float EdgeMapOrbit;
var transient float EdgeRaised;
var transient int EdgeWorld;
var transient int EdgeFailedWorld;
var transient BioSFPanel EdgePanel;
var transient DynamicSMActor_Spawnable EdgeCircle;
var transient array<DynamicSMActor_Spawnable> EdgeArrows;
var transient array<Vector> EdgeSpots;
var transient array<int> EdgeNames;
var transient array<int> EdgeWorlds;
var transient int EdgeRelayArrow;
var transient int EntryYaw;
var transient int EntryFromWorld;
var transient Vector EntryPlace;
var transient StaticMesh ArrowMesh;
// Where the map opens (EKeptSpot, SetKeptSpot): the level (2 cluster, 3 system), the ship's offset from that level's
// centre object, its yaw (YawOffset in) and int 13 (Active_World) when it was noted. KeptTime: seconds of open,
// paused or zooming map in KS_Waiting.
var transient EKeptSpot KeptSpot;
var transient int KeptLevel;
var transient Vector KeptOffset;
var transient int KeptYaw;
var transient int KeptWorld;
var transient float KeptTime;
// The autosave due (EAutoSave, SetAutoSave). AutoSaveTime: seconds it has waited (settled ticks of the open map for Open
// and Arrival, seconds since the close for Close). AutoSaveTick: TickCount of the last UpdateAutoSave, so a tick that
// left early (a trip, the edge, a departure, a pause) counts as unsettled. AutoSaveWorld: int 13 when the map opened or
// the ship last arrived (a system change against it is an arrival). SettledWorld: int 13 on the last settled tick, a
// system code or the opening's own place, which a close's save needs unchanged (a landing writes a planet code).
// bAutoSaveDryRun: for tests, every check runs and the call is left out. bSaveRead: this director has read what the
// save holds (TakeSavedState); a test sets it FALSE to have the whole pass run again. SaveReadTicks: ticks of that pass
// so far; SaveReadWait: seconds of it in cinematic mode. ClosedPanel: the opening's panel whose close AutoSaveInactive
// has handled (armed, or let go after a pause), so each close is handled once; MapEndTime: WorldInfo.RealTimeSeconds on
// the first inactive tick of the close or pause.
var transient EAutoSave AutoSave;
var transient float AutoSaveTime;
var transient int AutoSaveTick;
var transient int AutoSaveWorld;
var transient int SettledWorld;
var transient bool bAutoSaveDryRun;
var transient bool bSaveRead;
var transient int SaveReadTicks;
var transient float SaveReadWait;
var transient BioSFPanel ClosedPanel;
var transient float MapEndTime;
// The press a test asked for (ETestPress, SetTestPress): tests only.
var transient ETestPress TestPress;
// The late planet panel (WatchLatePanel): the panel of an opening that LeavePlanetView took out of planet view, watched
// for the game's own planet panel, which its opening queued and the movie runs after the cut. None: no watch
// (SetLatePanelWatch is the only writer). LateWatchStart: WorldInfo.RealTimeSeconds at the cut.
var transient BioSFPanel LatePanelWatch;
var transient float LateWatchStart;
// Leaving a dock (EUndock, SetUndock). UndockPanel: the opening's panel. UndockWait: seconds of active ticks in
// UD_Sent, or in UD_Away before the departure's Resume. UndockFireTime: WorldInfo.RealTimeSeconds at the fire.
// UndockRow: the Docks row. UndockOldWorld and UndockOldViewing: ints 13 and 105 before the fire; UndockSystem: the
// dock's system code. UndockAt: the marker ops' ActivateCount at the fire, by UndockMark's index (empty until a fire).
// UndockRefusal: the last reason the checks gave; UndockRetryAt: when they may run again (RealTimeSeconds; -1: not
// before the next opening). UndockLoggedWhy: the last refusal line, logged once per opening and reason. UndockTravel:
// the map's SystemTransition event, found once and kept only while the map is active (UndockWhy, UndockInactive).
var transient EUndock Undock;
var transient BioSFPanel UndockPanel;
var transient float UndockWait;
var transient float UndockFireTime;
var transient int UndockRow;
var transient int UndockOldWorld;
var transient int UndockOldViewing;
var transient int UndockSystem;
var transient array<int> UndockAt;
var transient string UndockRefusal;
var transient float UndockRetryAt;
var transient string UndockLoggedWhy;
var transient BioSeqEvt_GalaxyMap UndockTravel;
var transient bool bUndockEarlyLogged;
var transient bool bUndockAwayLogged;
// The panel whose controller A prompt is hidden while the map, back from a departure, zooms out of the dock planet's
// view, or None (SetPadAPanel is the only writer).
var transient BioSFPanel PadAPanel;
// Seconds of trace: one log line per tick with the camera's state, for tests (0: off). Counted in ticks of 1/60 s.
var float TraceTime;

// Tuning; all can be changed live on this actor while the map is open.
var float ShipScale;
var float SystemShipScale;
var float ChaseSpeed;
var float TurnSpeed;
var float SystemChaseSpeed;
var float SystemTurnSpeed;
var float ClusterMaxSpeed;
var float SystemMaxSpeed;
var float ClusterFlightSpeed;
var float SystemFlightSpeed;
var int YawOffset;
var float MoveSpeedStart;
var float MoveSpeedStop;
var float StopDelay;
var float RestBeforeSound;
var float LoopFadeIn;
var float LoopFadeOut;
var float FullSpeed;
var float LoopPitchMin;
var float LoopPitchMax;
var float LoopVolumeMin;
var float LoopVolumeMax;
var bool bLoopRestart;
var float LoopRestartTime;
var float LoopCrossfade;
var int LoopCurve;
var float SystemFullSpeed;
var float Loop2PitchMin;
var float Loop2PitchMax;
var float Loop2VolumeMin;
var float Loop2VolumeMax;
var int Loop2Curve;
var float WhooshClusterPitch;
var float WhooshSystemPitch;
var float WhooshClusterVolume;
var float WhooshSystemVolume;
var float FlightSystemFullSpeed;
var bool bHideRing;
var LinearColor ShipGlow;
var float ShipLightBrightness;
var bool bEngineTrails;
var array<Vector> EngineNozzles;
var Rotator EngineTrailRotation;
var float EngineTrailScale;
var float EngineTrailLength;
var float EngineGlowRest;
var float EngineGlowFlight;
var float EngineRiseTime;
var float EngineFallTime;
var bool bLimitMouse;
var float MouseScale;
var float MouseMaxRate;
var bool bMousePointer;
var bool bTakeLeftButton;
var float PointerGain;
var float PointerSignX;
var float PointerSignY;
var float PointerSize;
var float PointerMargin;
var Color PointerFill;
var Color PointerOutline;
var float FlyClusterSpeed;
var float FlySystemSpeed;
var float FlyAccelTime;
var float FlyDecelTime;
var float FlyTurnRate;
var float FlyTurnSpeedMin;
var bool bVirtualStick;
var float StickRadius;
var float MouseStickCluster;
var float MouseStickSystem;
var float ClickTime;
var bool bEnterButton;
// Where the button sits, in the movie's stage units (1280 x 720, shown whole and centred on the screen): ButtonCentreX
// is the middle of the art, ButtonY the top of the clip. ButtonDepth is the clip's depth in the movie, read when the
// clip is attached (each opening of the map): 999000 is under the map's labels and rings, as LE1's own buttons are,
// 1500000 over them. The planet panel (2000000) covers either.
var float ButtonCentreX;
var float ButtonY;
var int ButtonDepth;
// A label wider than ButtonLabelRoom stage units widens the art, up to ButtonMaxWiden times (1 turns it off).
var float ButtonLabelRoom;
var float ButtonMaxWiden;
// At most ButtonAttachTries attaches per opening of the map, ButtonAttachDelay seconds apart; then no button.
var int ButtonAttachTries;
var float ButtonAttachDelay;
// The longest wait, in seconds, for the shrink back from the hover look to end.
var float ButtonShrinkTime;
var string ButtonHoverSound;
// The sound of a travel refused while the Normandy is locked down (RefuseTravel): the one the game's map plays for a
// Select it refuses, row GuiError of BIOG_2DA_UI_X.UISounds_GuiSounds. "" is silent.
var string RefuseSound;
// English words for when the mod's strings give nothing; ReadLabels logs it.
var string OrbitLabel;
var string SystemLabel;
var string ScanLabel;
// What the movie holds (GUI_SF_GalaxyMap's GalaxyMap movie, the same in LE1CP): the symbol of LE1's Back button and its
// geometry in the clip's units. backAnim is a fade wrapper (frames fadeIn, solid, fadeOut, invisible) around backBtn
// (normal, grow, mouseOn, shrink, mouseOff...), whose art is ButtonArtWidth x ButtonArtHeight at (ButtonArtLeft,
// ButtonArtTop) from the clip's origin, the art's right edge. Its label is the text field backBtn.buttonText.text,
// $AeroLight 12 in #66ccff, centred; ButtonFieldMid and ButtonFieldScale are its middle in its parent's units and its
// _xscale, read again at each attach. backBtn stops on ButtonMouseOffFrame (_currentframe counts from 1) when its
// shrink ends. ButtonFadeBackFrames gives, for each fadeOut frame (11 to 18), the fadeIn frame with about the same alpha,
// so a fade out turned back fades in from where it was. LE1's clip has _yscale ButtonYScale. Change ButtonSymbol and
// ButtonName with the map closed: a clip attached under the old name would stay in the movie.
var string ButtonSymbol;
var string ButtonName;
var float ButtonArtLeft;
var float ButtonArtTop;
var float ButtonArtWidth;
var float ButtonArtHeight;
var float ButtonYScale;
var float ButtonFieldMid;
var float ButtonFieldScale;
var int ButtonMouseOffFrame;
var array<int> ButtonFadeBackFrames;
var float StageWidth;
var float StageHeight;
// The jump to another cluster (UpdateTrip, FireJump). ClusterHosts gives, for each cluster number (the 08 of Cluster08), the system
// number of its relay system; 0, or no entry, means the cluster's first system in the map's tables, and -1 no jump. JumpSentTimeout is the longest wait, in seconds of open map, for the map to
// pause for the travel.
var bool bClusterJump;
var array<int> ClusterHosts;
var float JumpSentTimeout;
var string TravelScenePath;
// The relay. RelayBearings gives, for each cluster number, the direction of the relay from the star of its relay
// system, in degrees in the map's world (0 is +X, 90 is +Y; 0 is right of the star on the screen, where Mass Effect 2
// and 3 put their relays), and RelayOrbitShares how far out it sits, in widest orbits the map can show in that system
// (ShownOrbit); 0, or no entry, takes RelayOrbitShare (1.15, as in both sequels). A cluster has other entries where Mass
// Effect 3 puts that relay elsewhere, or where a planet would be in the way (or an edge arrow, under the relay's spike
// at the bigger sizes). When a planet still comes within RelayClearMargin of the relay's hover radius plus the map's
// selection radius (one that another mod adds, or one in another mod's cluster), the relay turns round the star a degree
// at a time, either way in turn, up to RelayTurnLimit degrees, to the first clear bearing (RelayClearBearing). It can
// sit up to about 1.24 times the widest orbit out: past the map's own cursor reach (1.2 times), but within the hover
// radius of it. The cursor is on it within HoverRadius. Parking puts the cursor and the ship ParkDistance beside it,
// across the bearing (ParkSide picks the side), outside the hover radius and away from planets, stepping ParkStep toward
// the star until it finds such a spot, within the map's own reach and ParkEdgeMargin widest orbits shown inside the
// edge's circle; with none clear it swings round the relay ParkSwingStep degrees a try, ParkSwingShare hover radii from
// it (Park). HoverRadius, ParkDistance and ParkStep are for the 100% relay size and scale with the Mass relay size
// setting (RelayScale). The
// ship then faces RelayYaw (the relay's own yaw) plus a quarter turn. TripTimeout is the longest
// time, in seconds of open map, of each machine-paced step of a trip. RiseMode 1 starts the pull-out with the map's own
// zoom out of system view (its blur) and cuts the cluster level when that half is RiseChainAt seconds from its end; 0
// cuts at once.
// The dive back to the relay (UpdateDive) goes from galaxy level into the zoom into system view in one tick, as RiseChain
// in reverse, and that zoom ends on the ship parked beside the relay (AimDive). bHoldClusterEvent holds the map's
// ClusterTransition event off for the director's own step from galaxy into cluster level when its Kismet would start
// nothing there (ClusterEventIdle); FALSE is for tests: the event runs as vanilla and the dive waits at cluster view for
// its Resume. DiveClusterTime is the longest wait at cluster view when the cluster's event runs and is not seen pausing
// or resuming the map. DiveMode 1 (the default, the user's pick after seeing both) lets the game's own zoom at galaxy
// level run first, as Mass Effect 2 does (Back with the cursor on the Normandy's cluster, a pick of that cluster, a jump
// with the relay cinematic off), and cuts it DiveChainAt seconds before its end (never under two frames, as
// RiseChainAt); 0 cuts from galaxy level straight into the system half. DiveSystemTime is the length in seconds of the zoom into system view (0.5, the game's own; 0 keeps the
// game's), DiveSystemReach how far out along the line through the relay it starts, in multiples of the camera's end
// distance to the relay (2, the game's own path length; less puts the star farther off-centre at the start; 0 takes 2).
// DiveStarClear is the least distance, in screen widths, the star keeps sideways from the screen centre in every frame
// of that zoom: where the line through the relay would bring it nearer (a relay close to its star, as in Widow), the
// zoom starts nearer the relay, down to DiveReachMin (ClearReach; 0 keeps DiveSystemReach in every system).
// LandTolerance is the most, in world units, the relay's spot or the cursor may move during that zoom before the landing
// parks again, or the cursor during the entry's aimed zoom before it is put back (LandEntry). bRelayInDive draws the
// relay during that zoom, and during the entry's aimed zoom into the relay system (Mass Effect 2 shows it). GalaxyMapPath
// is the path of the map's Kismet sequence, where ClusterEventIdle checks the event's chain.
var bool bHoldClusterEvent;
var int DiveMode;
var float DiveChainAt;
var float DiveSystemTime;
var float DiveSystemReach;
var float DiveStarClear;
var float DiveReachMin;
var float LandTolerance;
var bool bRelayInDive;
var string GalaxyMapPath;
var array<int> RelayBearings;
var array<float> RelayOrbitShares;
var float RelayOrbitShare;
var int RelayTurnLimit;
var float RelayClearMargin;
// The relay's orbit line, as Mass Effect 2 draws one through its relays (Mass Effect 3 shows none): a copy of the map's
// own orbit line in its own colour, its line Width RelayCircleWidthShare times its scale (3, as LE1's own orbits), at
// Intensity RelayCircleIntensity, and RelayCircleLitIntensity while the cursor is on the relay (LE1 lights the line of
// the object it selects at 10, the others at 1). bRelayCircle draws it, bRelayCircleInNebula also in a system that shows
// a nebula (Widow; Mass Effect 2 draws none there).
var bool bRelayCircle;
var bool bRelayCircleInNebula;
var float RelayCircleWidthShare;
var float RelayCircleIntensity;
var float RelayCircleLitIntensity;
var float HoverRadius;
var float ParkDistance;
var float ParkStep;
var float ParkEdgeMargin;
var int ParkSwingStep;
var float ParkSwingShare;
var float ParkSide;
var int RelayYaw;
var float TripTimeout;
var int RiseMode;
var float RiseChainAt;
var float DiveClusterTime;
// The sink's commands (GalaxyMapNormandySink): the relay press, back to the relay from galaxy view, a pick of another
// system of the cluster, Back where only Esc closes the map (TakeBackClose), and the self-test.
var byte SinkRelayPress;
var byte SinkGalaxyBack;
var byte SinkClusterPick;
var byte SinkBackClose;
var byte SinkSelfTestCommand;
var string RelayLabel;
// The edge (UpdateEdge), part of the relays' travel (off with bClusterJump; bSystemEdge turns it off alone). EdgeShare,
// EdgeReach and EntryShare are in widest orbits the map can show (ShownOrbit). The circle is EdgeShare of them out (ME2's
// 1.5), a copy of the map's own orbit line (the level's actor tagged CircleTemplateTag) in EdgeColour, its line Width
// EdgeWidthShare times its scale (LE1's own orbits: 3). With the edge up the cursor reaches EdgeReach of them (the map's
// own reach is 1.2 of its own widest orbit). A system entered from cluster view starts with the ship EntryShare of them
// out, toward the system it came from (EntrySide), turned by EntryTurnStep (in rotation units) until it is more than
// EntryRelayShare hover radii from the relay and clear of the planets. The arrows are ArrowMeshPath at DrawScale
// ArrowScale in every system, as ME2 draws them (about three ship lengths; user, 2026-11-13). Leaving waits at most
// EdgeLeaveTimeout seconds of open map for cluster view, Entering and Landing EntryTimeout for
// system view. EdgeExitMode 1 leaves with the map's own zoom out (its blur), 0 cuts to cluster level.
var bool bSystemEdge;
var float EdgeShare;
var float EdgeReach;
var float EntryShare;
var float EntryRelayShare;
var float ArrowScale;
var float EdgeWidthShare;
var LinearColor EdgeColour;
var float EdgeLeaveTimeout;
var float EntryTimeout;
var int EdgeExitMode;
var int EntryTurnStep;
// The zoom into a system picked at cluster view (AimEntry). bEntryAim aims its half at system level, on its first tick,
// at the ship's entry spot: the zoom moves straight in on the ship, already there by the circle, and ends on the framing
// the settled camera keeps for it, so nothing moves once it ends; off, the ship goes in at the first settled tick with
// one cut of the camera (PlaceEntry). EntrySystemReach is how far out along the line through the ship that zoom starts,
// in multiples of the camera's end distance to the ship (2, the game's own path length; 0 takes 2). EntryStarClear is
// the least distance, in screen widths, the star keeps from the screen centre in any direction in every frame of that
// zoom (at most 0.8 of its distance when the zoom ends, so a small system as Widow still gets a shorter zoom rather than
// the star behind the ship); where the line through the ship would bring it nearer, the zoom starts nearer the ship,
// down to EntryReachMin (ClearReach; 0 keeps EntrySystemReach in every system).
var bool bEntryAim;
var float EntrySystemReach;
var float EntryStarClear;
var float EntryReachMin;
var string ArrowMeshPath;
var Name CircleTemplateTag;
// Where the map opens (UpdateKeptSpot): bRememberSpot opens the map again where the ship was left at cluster or system
// view, or at the planet whose view was open; bSpotFromPlanetView lets an opening in planet view (docked, or after a
// landing) leave for that spot; SpotTimeout is the longest wait, in seconds of open map, for the map's first settled tick.
var bool bRememberSpot;
var bool bSpotFromPlanetView;
var float SpotTimeout;
// Autosaves (EAutoSave): bAutoSave turns them all on (the game's own Autosave option and a game with no career also
// stop them); bAutoSaveOnMap also saves when the map opens and on arrival in another system, with the map open (off:
// the close's save only). AutoSaveNotice shows the game's saving box with each save (AutoSave's bShowSavingGui).
// AutoSaveSettle: seconds the open map stands settled before its open or arrival save. AutoSaveCloseDelay and
// AutoSaveCloseTimeout: the close's save goes no sooner than the first and is dropped after the second, in seconds after
// the close, while the game refuses a save (the close's chain holds cinematic mode for about 0.8 s). AutoSaveCloseLag:
// the opening's panel may leave the game's list up to this many seconds after the galaxy mode ended and still count as
// the close (the two can come apart by a frame); a panel that leaves later left after a Kismet pause, which arms no save.
// CloseStreamOpPath: the map's own close step that streams its deck out (Kismet #1133, "Unload in the Galaxy Map"),
// which a load of a save made with the map open runs once (TakeSavedState).
var bool bAutoSave;
var bool bAutoSaveOnMap;
var bool AutoSaveNotice;
var float AutoSaveSettle;
var float AutoSaveCloseDelay;
var float AutoSaveCloseTimeout;
var float AutoSaveCloseLag;
var string CloseStreamOpPath;
// Leaving a dock (UpdateUndock): with bUndockOnZoomOut, the player's zoom out of a dock planet's view plays the
// dock's departure and leaves the Normandy undocked in that system. Docks: the docks UndockingScene knows.
// DockedConditional: the game's Normandy_is_docked (what the airlock reads); LockdownConditional: its
// Normandy_Locked_Down: no departure, relay press, pick inside the cluster or jump while it is true (TravelLockWhy; 0
// turns the check off). UndockSentTimeout: the longest wait, in seconds of active map, for the departure's pause, and
// for its Resume once the map is active again. UndockRetryInterval: seconds between two runs of the checks while they
// refuse. UndockAwayLogTime: one log line when the departure has not ended after this many seconds. UndockScenePath:
// the map's UndockingScene.
var bool bUndockOnZoomOut;
var array<DockRow> Docks;
var int DockedConditional;
var int LockdownConditional;
var float UndockSentTimeout;
var float UndockRetryInterval;
var float UndockAwayLogTime;
var string UndockScenePath;
// Live travel (design 7.1-7.5): the live object and its class, held from the director's first tick (a class nothing
// holds is collected within a minute). Live is made from LiveClassPath (the level route), else from
// LiveClassFallbackPath (loaded on demand). bLivePanel: Live was told of this opening (MapOpened), so it is told of the
// close (MapClosed) once the panel is gone, never at a Kismet pause. bLiveWatched: the trip placed the ship and the
// cursor this opening (watch mode), so the cursor goes back to the ship when it stops.
var transient ELiveLink LiveLink;
var transient Class<GalaxyMapNormandyLiveBase> LiveClass;
var transient GalaxyMapNormandyLiveBase Live;
// The live object's ParkArrivals as LiveTick last saw it (0 for a new object): a new count is a trip that parked, whose
// arrival save goes when the map's panel is up.
var transient int LiveArrivalsSeen;
var transient bool bLivePanel;
var transient bool bLiveWatched;
var string LiveClassPath;
var string LiveClassFallbackPath;
// Plan mode (design 4, 7.2): the live object's EPlan as the director last acted on it (TrackPlan: the ring back on the
// ship at each way in and out). WatchPanel: the panel the trip's watch last ran in (a new one is an opening mid-trip,
// whose camera starts on the framing point). PaceApplied: the stored Trip pace value last given to the live object (-1:
// none yet), so a debug pace holds until the setting changes.
var transient int PlanSeen;
var transient BioSFPanel WatchPanel;
var transient int PaceApplied;
// A map opened during a live trip (design 7.5): the game opens it where int 13 says, the planet view of the planet the
// trip left (before the first inter-system commit), which the trip does not own. bTripReturn: this opening still has to go to
// the trip's system view at its first settled tick (ArmTripReturn, UpdateTripReturn), as the kept spot's return goes
// for a park; TripReturnTime is that wait while the map is unsettled or the trip held with no pose, bounded by
// SpotTimeout (a departure's wait is bounded by the departure itself). SetTripReturn is the only writer of both.
var transient bool bTripReturn;
var transient float TripReturnTime;
// The veil (round 4): a map opened in planet view during a trip that flies with a pose draws the planet for one frame
// (the movie's Initialize sets planet view after the opening's first tick, so the cut can only come at the next settled
// tick). From that first tick (ArmTripReturn) the player camera's fade covers the 3D view in black, which the cut's tick
// lifts, so the frame before it is black like the opening's own. SetTripVeil is the only writer; it saves the camera's
// fade and gives it back only while the camera still holds the veil (a fade the game set since is left alone). Lifted on
// every way out: the return over (SetTripReturn), the map not active, TripVeilSeconds of veil, the director's end.
var transient bool bTripVeil;
var transient float TripVeilTime;
var transient Camera VeilCamera;
var transient bool bVeilSavedFading;
var transient Color VeilSavedColor;
var transient float VeilSavedAmount;
var transient Vector2D VeilSavedAlpha;
var transient float VeilSavedTime;
var transient float VeilSavedRemaining;
var float TripVeilSeconds;
// The keyboard's arrows and the pad's D-pad, which the GUI sends as Repeat GuiKey BIOGUI_EVENT_CONTROL_UP, _DOWN, _LEFT
// and _RIGHT, and their _RELEASE: bit 1 up, 2 down, 4 left, 8 right, as the sink saw them (NoteArrowKey). Plan mode moves
// the ring by them as the left stick does at full tilt, ArrowStick times one full deflection (PlanArrowTick). In the
// first in-game run (2026-11-26) the arrows did not move the plan ring: the game's handler moves the cursor by the
// stick (m_fLeftStickX/Y) and the mouse (m_fCursorDeltaX/Y), which the director's pointer clears every tick, and whether
// it moves the cursor for these events at all is unproven. SetArrowKeys is the only writer; the keys go when the map's
// panel loses the focus or closes, or a new one opens (a release could go elsewhere), and after a gap in the director's
// ticks (Tick): an unfocused LE1 window ticks only the players (memory le1-focus-pause), and a key released while
// another window had the focus sent its release there. ArrowTickTime: WorldInfo.RealTimeSeconds at the last tick.
var transient int ArrowKeys;
var transient float ArrowTickTime;
var float ArrowStick;
// The ship's cluster coordinates stay separate from the departure point in its system.
var transient Vector PlanClusterPoint;
var transient Rotator PlanClusterFacing;
// P has a separate message. Only a physical Y press or a click can scan.
var transient bool bPlanKeyTaken;
var transient BioPlayerInput PlanKeyInput;
var Name PlanKeyName;
var string PlanKeyCommand;
// Plan mode's inputs as the sink saw them: bInClick while the director's own click runs the movie's click (a Scan it
// sends is that click's, never a toggle); bToggleFromClick for the Scan latched then.
var transient bool bInClick;
var transient bool bToggleFromClick;
var transient bool bPointerOnPlanButton;
var transient bool bPointerOnZoomButton;
var transient int PressLevel;
var transient string PressLabel;
var transient bool bPlanSelectHeld;
// The movie sends Toggle (Scan), Select and Back. The centre button uses
// the same action as Select. X always exits through the game's own handler.
var byte SinkPlanToggle;
var byte SinkPlanKey;
var byte SinkPlanMark;
var byte SinkPlanBack;
var byte SinkPlanCourse;
var string ButtonClickSound;
// bShipMoved: the player moved the ship since the map opened, or since a trip let go of it (LiveMapOpened,
// GoToPark, LiveHandBack). Either the cursor was steered at system view (the mouse's counts, the director's
// pointer flying it, the pad's stick), or the map left system view, and the ship comes back somewhere else: beside the
// relay, inside the edge, on the planet whose view was open. A parked trip's spot follows the ship only then
// (LiveNoteShip): the restore itself, its pull-in (ClampKept) and the camera's own clamp of the cursor never move a park.
var transient bool bShipMoved;

// After the player controller has read this frame's input, before the camera moves the cursor (LimitMouse).
public event function PostBeginPlay()
{
    Super.PostBeginPlay();
    SetTickGroup(ETickingGroup.TG_PostAsyncWork);
}

// Live travel's tick order (design 7.3): (1) the trip, map open or closed; (2, 3) the map as before; (4) the end-of-tick
// checks of the trip.
public event function Tick(float DeltaTime)
{
    // Half a second or more with no tick of the director (the focus pause, a stall): the arrows held are let go, as a
    // release may have gone to another window (ArrowKeys). A key still held sets its bit again with its next press the
    // sink sees (the bind asks the GUI to repeat it; whether the sink sees the repeats is untested).
    if (ArrowKeys != 0 && WorldInfo.RealTimeSeconds - ArrowTickTime > 0.5)
    {
        SetArrowKeys(0, "no director tick for " $ (WorldInfo.RealTimeSeconds - ArrowTickTime)
            $ " s: focus lost, or a stall");
    }
    ArrowTickTime = WorldInfo.RealTimeSeconds;
    if (Live != None)
    {
        Live.RestoreSelection();
    }
    LiveTick(DeltaTime);
    MapTick(DeltaTime);
    PlaceShipIcon();
    UpdateCabinAudio(DeltaTime);
    if (Live != None)
    {
        Live.EndTick();
    }
}

// Keep the cursor and the actor at their real positions. Only displace
// the visible model and its attached exhausts when parked or planning.
public function PlaceShipIcon()
{
    local Vector Shift;
    local float Size;
    local int I;

    if (Ship == None || Ship.bDeleteMe || Ship.StaticMeshComponent == None)
    {
        return;
    }
    if (Live != None)
    {
        if (!Ship.bHidden && (!bShipMoved || PlanOn()) && !bLiveWatched && Ship.DrawScale > 0.0)
        {
            Size = SystemSizeScale;
        }
        Shift = Live.SymbolShift(Ship.Location, Size);
        Shift = (Shift << Ship.Rotation) / FMax(0.0001, Ship.DrawScale);
    }
    if (Shift != Ship.StaticMeshComponent.Translation)
    {
        Ship.StaticMeshComponent.SetTranslation(Shift);
        for (I = 0; I < EngineTrails.Length && I < EngineNozzles.Length; I++)
        {
            EngineTrails[I].SetTranslation(EngineNozzles[I] + Shift);
        }
    }
}

public function MapTick(float DeltaTime)
{
    local SFXGameModeGalaxy Mode;
    local Actor NewRing;
    local Vector NewLocation;
    local Vector Velocity;
    local Rotator Facing;
    local Vector Step;
    local float Chase;
    local float Turn;
    local float Scale;
    local float MaxSpeed;

    TickCount++;
    TickDelta = DeltaTime;
    if (TestPress != ETestPress.TP_None && TakeTestPress())
    {
        return;
    }
    UpdateTripVeil(DeltaTime);
    Mode = FindGalaxyMode();
    TraceTick(Mode, DeltaTime);
    // Once per director, map open or not: the mission lines' class and the relay's class, held from now on.
    if (MissionLink == EMissionLink.ML_None)
    {
        LinesStartup("the director's first tick");
    }
    if (RelayLink == ERelayLink.RL_None)
    {
        RelayStartup("the director's first tick");
    }
    // Once per director, before the drop check: what the save holds (the music, the streaming, the kept spot).
    TakeSavedState(Mode);
    DropStaleSpot();
    if (AutomationBlocked())
    {
        LiveQuietAutomation();
    }
    if (Mode == None || !Mode.bIsActive || Mode.GalaxyCam == None)
    {
        TripInactive();
        UndockInactive();
        EdgeInactive();
        KeptSpotInactive();
        // The first inactive tick of a close or a Kismet pause (Cleanup below clears GalaxyCam): the spot into the save.
        // Then, on every inactive tick, the close's autosave (AutoSaveInactive also takes a panel that leaves a little
        // after the galaxy mode ended).
        if (GalaxyCam != None)
        {
            StoreKeptSpot("the map closed or paused");
        }
        AutoSaveInactive(DeltaTime);
        TripReturnInactive();
        if (bLivePanel && !PanelLive(OpenPanel))
        {
            LiveMapClosed();
        }
        // A Kismet pause keeps the panel, and the watch goes on after the Resume; a close ends it.
        if (LatePanelWatch != None && !PanelLive(LatePanelWatch))
        {
            SetLatePanelWatch(None, "the map closed with no late planet panel");
        }
        if (LinksPanel != None && !PanelLive(LinksPanel))
        {
            UpdateTravelLinks(TRUE);
        }
        Cleanup();
        return;
    }
    if (GalaxyCam != Mode.GalaxyCam)
    {
        RestoreMovementScalar();
    }
    GalaxyCam = Mode.GalaxyCam;
    UpdateLocationMarker(GalaxyCam.m_nCurrentState);
    if (Handler == None || Handler.oPanel == None)
    {
        // No map panel while the mode is still active: the relay's orbit line has no relay to go with, and the key P has
        // no plan mode to open.
        DropRelayCircle("no map panel");
        RestorePlanKey("no map panel");
        return;
    }
    NoteOpening();
    // Out of system view, but not the view the game opened the map in while the restore still waits.
    if (!AutomationBlocked() && GalaxyCam.m_nCurrentState != 3 && KeptSpot != EKeptSpot.KS_Waiting)
    {
        bShipMoved = TRUE;
    }
    TrackArrowKeys();
    // Before the trip and the restore: a trip's ticks return early, and the tick of the cut is never the one checked.
    WatchLatePanel();
    if (!bSettingsRead)
    {
        ReadSettings();
    }
    if (Relay == None && RelayClass != None)
    {
        Relay = new (self) RelayClass;
        Relay.Init(self);
    }
    // The lines of this opening, held hidden until UpdateLines (after the trip and the edge, which can end the tick
    // early) says whether they may show.
    UpdateLinesClass();
    RegisterMapDraw(BioPlayerController(GetALocalPlayerController()));
    UpdateSink();
    HideStaleLabels();
    if (GalaxyCam.m_nCurrentState == 1 && !AutomationBlocked())
    {
        SelectCurrentSystem();
    }
    NewRing = GalaxyCam.m_pCrossHairObject;
    if (NewRing != Ring)
    {
        ShowRing();
        Ring = NewRing;
    }
    PromoteRise();
    // Esc where it closes the map: the game closes it inside this call, and the tick stops there, as when the movie
    // closed the map before the tick.
    if (TakeBackClose())
    {
        return;
    }
    // Leaving a dock: the fire, the wait for its pause and an active tick before the departure's Resume leave the rest
    // of the tick alone.
    if (UpdateUndock(DeltaTime))
    {
        LevelChanged();
        return;
    }
    if (TakeSinkCommand(DeltaTime) || UpdateTrip(DeltaTime))
    {
        LevelChanged();
        return;
    }
    if (!AutomationBlocked())
    {
        UpdateKeptSpot(DeltaTime);
    }
    // A map opened in planet view during a live trip: to the trip's system view, the trip's view in this same tick. A trip
    // that parked while the map did not show it: its ship to the park.
    UpdateTripReturn(Mode, DeltaTime);
    UpdateRelay();
    UpdatePrompt();
    if (!AutomationBlocked() && UpdateEdge(DeltaTime))
    {
        LevelChanged();
        return;
    }
    UpdateLines(DeltaTime);
    ClampKept();
    // Plan mode's way in and out acted on here, before the gate that follows it (design 7.2).
    TrackPlan();
    UpdateGate();
    UpdatePadPrompt();
    UpdateAutoSave(DeltaTime);
    UpdatePlanKey();
    // Plan mode's facts of this tick were set once, in LiveMailbox before TickLive: what this tick's map code changed (a
    // sink proven, a relay trip begun, a spot put back) reaches the gate, the key, the pads and the button next tick.
    if (Live != None)
    {
        Live.bPlanShortcut = bPlanKeyTaken;
        Live.PlanTick(DeltaTime);
    }
    // Keep the planning cursor and its buttons at galaxy level too. While browsing
    // normally the game still owns galaxy view and planet view.
    if (Ring == None || (GalaxyCam.m_nCurrentState < 2 && !(GalaxyCam.m_nCurrentState == 1
        && (PlanOn() || (Live != None && Live.TripViewState() != 0)))) || GalaxyCam.m_nCurrentState > 3)
    {
        LeaveShipLevels();
        return;
    }
    if (Ship == None && !SpawnShip())
    {
        return;
    }
    // Plan mode shows the game's own ring (design 4.3).
    if (PlanOn())
    {
        ShowRing();
    }
    else
    {
        HideRing();
    }
    // The safety net of SelectCurrentSystem: once the zoom from galaxy level into the Normandy's cluster is over
    // (CheckZoomEnd).
    if (GalaxyCam.m_nCurrentState != LastState)
    {
        bCheckZoomEnd = LastState == 1 && GalaxyCam.m_nCurrentState == 2 && IsNormandyCluster(GalaxyCam.m_pSelectedCluster);
    }
    if (bCheckZoomEnd && GalaxyCam.m_fZoomTime == 0.0 && !AutomationBlocked())
    {
        bCheckZoomEnd = FALSE;
        CheckZoomEnd();
    }
    // In system view the camera follows the cursor, so a slow turn shows as the ship swinging around the screen centre;
    // the planets there are also smaller next to the cursor than the systems are at cluster level. The player's settings
    // (ReadSettings) scale each value. Flight speed has no value of its own: ClusterFlightSpeed and SystemFlightSpeed are
    // fractions of the game's cursor speed, and also scale the speed caps and the sound's pitch curve.
    SpeedScale = ClusterFlightSpeed * ClusterSpeedScale;
    Chase = ChaseSpeed * ClusterResponseScale;
    Turn = TurnSpeed * ClusterTurnScale;
    Scale = ShipScale * ClusterSizeScale;
    if (GalaxyCam.m_nCurrentState == 3)
    {
        SpeedScale = SystemFlightSpeed * SystemSpeedScale;
        Chase = SystemChaseSpeed * SystemResponseScale;
        Turn = SystemTurnSpeed * SystemTurnScale;
        Scale = SystemShipScale * SystemSizeScale;
    }
    // Plan mode moves the cursor at the game's own speed (design 4.3).
    if (PlanOn())
    {
        RestoreMovementScalar();
    }
    else
    {
        ScaleMovementScalar(SpeedScale);
    }
    MaxSpeed = ClusterMaxSpeed * SpeedScale;
    if (GalaxyCam.m_nCurrentState == 3)
    {
        MaxSpeed = SystemMaxSpeed * SpeedScale;
    }
    // A live trip in this system places the ship and the cursor (watch mode), or holds them while it gets under way
    // (TV_Waiting); when it stops, the cursor goes back to the ship and the flight below takes over.
    if (Live != None && Live.TripViewState() != 0)
    {
        LiveWatchTick(DeltaTime, Scale);
        return;
    }
    if (bLiveWatched)
    {
        LiveHandBack();
    }
    // Plan mode: the cursor moves, the ship holds its spot (design 4.3).
    if (PlanOn())
    {
        PlanFlightTick(DeltaTime, Scale);
        return;
    }
    if (bMousePointer)
    {
        // A click on the relay (or on its Enter button) pulls the map out to galaxy level inside this call: the same
        // way out as the movie's press, before the ship code below takes the old level's values for the new level's.
        if (UpdatePointer(DeltaTime))
        {
            LevelChanged();
            return;
        }
    }
    else
    {
        HideEnterButton(TRUE);
        LimitMouse(DeltaTime);
    }
    Ship.SetDrawScale(Scale * Ring.DrawScale / 1.5);
    // Until the map's first settled tick puts the kept spot back (UpdateKeptSpot), the ship stays hidden: it never
    // shows on the map's own cursor first.
    if (KeptSpot == EKeptSpot.KS_Waiting)
    {
        return;
    }
    if (GalaxyCam.m_nCurrentState != LastState || Ship.bHidden || DeltaTime <= 0.0)
    {
        // New level of the map: start on the cursor instead of flying in from the old scene.
        LastState = GalaxyCam.m_nCurrentState;
        Ship.SetLocation(Ring.Location);
        Ship.SetHidden(FALSE);
        LastShipLocation = Ring.Location;
        RestTime = RestBeforeSound;
        StopFlying();
        EngineThrust = 0.0;
        UpdateEngines(0.0);
        return;
    }
    // The player's own steering this frame, after LimitMouse and the pointer and before the camera's native tick moves the
    // cursor by it: the mouse's counts or the pointer's virtual stick, the pad's stick, or the pointer's own flight.
    if (GalaxyCam.m_nCurrentState == 3 && (Handler.m_fCursorDeltaX != 0.0 || Handler.m_fCursorDeltaY != 0.0
        || Handler.m_fLeftStickX != 0.0 || Handler.m_fLeftStickY != 0.0 || (bPointerActive && FlySpeed > 0.0)))
    {
        bShipMoved = TRUE;
    }
    NewLocation = VInterpTo(Ship.Location, Ring.Location, DeltaTime, Chase);
    // A last guard on top of LimitMouse: the ship never outruns these speeds, whatever moves the cursor.
    Step = NewLocation - Ship.Location;
    if (VSize(Step) > MaxSpeed * DeltaTime)
    {
        NewLocation = Ship.Location + Normal(Step) * MaxSpeed * DeltaTime;
    }
    Ship.SetLocation(NewLocation);
    Velocity = (NewLocation - LastShipLocation) / DeltaTime;
    Velocity.Z = 0.0;
    LastShipLocation = NewLocation;
    LastSpeed = VSize(Velocity);
    PeakSpeed = FMax(PeakSpeed, LastSpeed);
    // With the heading model (bVirtualStick off) the nose is the flight heading, which already turns at a limited rate
    // (UpdatePointer); otherwise it eases toward the ship's motion, as with the pad.
    if (bPointerActive && bHeadingSet)
    {
        Facing = Rotator(FlyHeading);
        Facing.Pitch = 0;
        Facing.Roll = 0;
        Facing.Yaw += YawOffset;
        Ship.SetRotation(Facing);
    }
    else if (LastSpeed > MoveSpeedStop)
    {
        Facing = Rotator(Velocity);
        Facing.Pitch = 0;
        Facing.Roll = 0;
        Facing.Yaw += YawOffset;
        Ship.SetRotation(RInterpTo(Ship.Rotation, Facing, DeltaTime, Turn));
    }
    UpdateFlightSound(DeltaTime);
    UpdateEngines(DeltaTime);
    if (!AutomationBlocked())
    {
        NoteKeptSpot();
    }
}

// Outside cluster and system view (galaxy and planet view, or no cursor): no ship, the map's own ring, no pointer and no
// Enter button.
public function LeaveShipLevels()
{
    bLiveWatched = FALSE;
    RestoreMovementScalar();
    ShowRing();
    ReleasePointer();
    if (Ship != None)
    {
        Ship.SetHidden(TRUE);
    }
    StopFlying();
    LastState = GalaxyCam.m_nCurrentState;
}

// The director moved the map to another level in this tick (a relay press, a step of the dive). The camera's own tick
// draws the new level in this frame, but the director takes it up only on its next tick, as after a change the game
// makes. So nothing of the old level may stay drawn this frame: out of the ship's levels, what Tick's branch for them
// does (the ship hidden, the ring back, the pointer and the Enter button gone); at another ship level, the ship hidden
// until the next tick puts it on the cursor (the ring stays ours, or it would flash for a frame). A return that did not
// change the level (LastState) hides nothing. The gate drops to vanilla, except in the pull-out at galaxy level, where
// Back already returns to the relay (UpdateGate): a frame long enough to settle the zoom in the camera's tick would
// otherwise leave the next input the vanilla Back, which closes the map at galaxy level.
public function LevelChanged()
{
    if (GalaxyCam.m_nCurrentState != 3
        && (Edge == EEdge.EG_Building || Edge == EEdge.EG_Waiting || Edge == EEdge.EG_Armed
            || Edge == EEdge.EG_Landing))
    {
        SetEdge(EEdge.EG_Off, "the map left system view");
    }
    if (Trip == ERelayTrip.RT_Rising && GalaxyCam.m_nCurrentState == 1)
    {
        UpdateGate();
    }
    else
    {
        SetGate(EGate.G_Vanilla, FALSE);
    }
    UpdateRelay();
    if (GalaxyCam.m_nCurrentState < 2 || GalaxyCam.m_nCurrentState > 3)
    {
        LeaveShipLevels();
    }
    else if (GalaxyCam.m_nCurrentState != LastState && Ship != None)
    {
        Ship.SetHidden(TRUE);
    }
}

// The engines follow the flight sound: thrust rises to the speed fraction the loops use (SpeedAlpha) while the ship
// flies, and falls to 0 once it stops. It brightens the SR-1's own engine glow (its material's Vfx_engine, which LE1's
// cinematics also use) and lengthens the beam of each engine's trail (the effect's Size parameter, as in ME2).
public function UpdateEngines(float DeltaTime)
{
    local float Target;
    local float Time;
    local Vector Size;
    local int I;

    Target = 0.0;
    if (bFlying || (Live != None && Live.RelaySoundActive()))
    {
        Target = SpeedAlpha(GalaxyCam != None && GalaxyCam.m_nCurrentState == 3);
    }
    Time = EngineRiseTime;
    if (Target < EngineThrust)
    {
        Time = EngineFallTime;
    }
    if (Time <= 0.0)
    {
        EngineThrust = Target;
    }
    else
    {
        EngineThrust += FClamp(Target - EngineThrust, -DeltaTime / Time, DeltaTime / Time);
    }
    if (ShipMaterial != None)
    {
        if (AppliedField != (Live != None ? Live.MapField : 0.0))
        {
            AppliedField = Live != None ? Live.MapField : 0.0;
            ShipMaterial.SetScalarParameterValue('VFX_Mass_WarpField', AppliedField);
        }
        ShipMaterial.SetScalarParameterValue('Vfx_engine', Lerp(EngineGlowRest, EngineGlowFlight, EngineThrust));
    }
    Size.X = 1.0;
    Size.Y = 1.0;
    Size.Z = EngineTrailLength * EngineThrust;
    for (I = 0; I < EngineTrails.Length; I++)
    {
        EngineTrails[I].SetVectorParameter('Size', Size);
    }
}

// ME2's galaxy map Normandy: each engine carries Normandy_Engine_Trails, a blue glow, a hot core and a light beam,
// copied by build.sh from ME3's galaxy map as GalaxyMapNormandy_SFX.EngineTrail. The components sit on the ship, so
// EngineNozzles are in the SR-1 mesh's units and the effect scales with the ship. The ship's material gets its own
// instance so its engine glow can change.
public function SetupEngines()
{
    local ParticleSystemComponent Trail;
    local int I;

    ShipMaterial = Ship.StaticMeshComponent.CreateAndSetMaterialInstanceConstant(0);
    AppliedField = 0.0;
    EngineThrust = 0.0;
    EngineTrails.Length = 0;
    if (!bEngineTrails)
    {
        return;
    }
    if (EngineFX == None)
    {
        EngineFX = ParticleSystem(DynamicLoadObject("GalaxyMapNormandy_SFX.EngineTrail", Class'ParticleSystem'));
    }
    if (EngineFX == None)
    {
        return;
    }
    for (I = 0; I < EngineNozzles.Length; I++)
    {
        Trail = new (Ship) Class'ParticleSystemComponent';
        Trail.SetTemplate(EngineFX);
        Trail.SetTranslation(EngineNozzles[I]);
        Trail.SetRotation(EngineTrailRotation);
        Trail.SetScale(EngineTrailScale);
        Ship.AttachComponent(Trail);
        EngineTrails.AddItem(Trail);
    }
}

// Starts above MoveSpeedStart, stops after StopDelay below MoveSpeedStop: a short wobble neither restarts nor cuts it.
// Up to two loops play while the ship flies (the engine, and for the variants also the drive), each with its own
// cue per map level and its own pitch and volume curve on speed (SetupFlightSound).
public function UpdateFlightSound(float DeltaTime)
{
    local float Alpha;
    local bool bSystem;
    local bool bSlow;

    if (Live != None && Live.RelaySoundActive())
    {
        FadeMapFlight();
        RestTime = 0.0;
        return;
    }
    bSystem = GalaxyCam != None && GalaxyCam.m_nCurrentState == 3;
    if (!bFlying)
    {
        RestTime += DeltaTime;
        if (LastSpeed > MoveSpeedStart)
        {
            bFlying = TRUE;
            SlowTime = 0.0;
            if (RestTime >= RestBeforeSound)
            {
                PlayWhoosh(bSystem);
            }
            PlayingLoopCue = LoopCue;
            if (bSystem && LoopSystemCue != None)
            {
                PlayingLoopCue = LoopSystemCue;
            }
            PlayingLoop2Cue = Loop2Cue;
            if (bSystem && Loop2SystemCue != None)
            {
                PlayingLoop2Cue = Loop2SystemCue;
            }
            Alpha = SpeedAlpha(bSystem);
            if (PlayCue(LoopSound, PlayingLoopCue, 1.0, 1.0))
            {
                ShapeLoop(LoopSound, LoopCurve, Alpha, LoopPitchMin, LoopPitchMax, LoopVolumeMin, LoopVolumeMax);
                LoopSound.FadeIn(LoopFadeIn, 1.0);
            }
            if (PlayCue(Loop2Sound, PlayingLoop2Cue, 1.0, 1.0))
            {
                ShapeLoop(Loop2Sound, Loop2Curve, Alpha, Loop2PitchMin, Loop2PitchMax, Loop2VolumeMin, Loop2VolumeMax);
                Loop2Sound.FadeIn(LoopFadeIn, 1.0);
            }
            LoopAge = 0.0;
            Loop2Age = 0.0;
        }
        return;
    }
    RestTime = 0.0;
    bSlow = LastSpeed < MoveSpeedStop;
    if (bSlow)
    {
        SlowTime += DeltaTime;
        if (SlowTime >= StopDelay)
        {
            StopFlying();
            return;
        }
    }
    else
    {
        SlowTime = 0.0;
    }
    // Like ME3's thrust RTPC: the loops get higher and louder as the ship goes faster. While the ship is slow they keep
    // their pitch and volume, but they still play, so their age runs on: a restart left for later would come after the
    // end of the wave.
    Alpha = SpeedAlpha(bSystem);
    if (LoopSound != None && PlayingLoopCue != None)
    {
        if (!bSlow)
        {
            ShapeLoop(LoopSound, LoopCurve, Alpha, LoopPitchMin, LoopPitchMax, LoopVolumeMin, LoopVolumeMax);
        }
        LoopAge += DeltaTime * LoopSound.PitchMultiplier;
        if (bLoopRestart && LoopAge >= LoopRestartTime)
        {
            RestartLoop(LoopSound, OldLoopSound, PlayingLoopCue);
            LoopAge = 0.0;
        }
    }
    if (Loop2Sound != None && PlayingLoop2Cue != None)
    {
        if (!bSlow)
        {
            ShapeLoop(Loop2Sound, Loop2Curve, Alpha, Loop2PitchMin, Loop2PitchMax, Loop2VolumeMin, Loop2VolumeMax);
        }
        Loop2Age += DeltaTime * Loop2Sound.PitchMultiplier;
        if (bLoopRestart && Loop2Age >= LoopRestartTime)
        {
            RestartLoop(Loop2Sound, OldLoop2Sound, PlayingLoop2Cue);
            Loop2Age = 0.0;
        }
    }
}

// Each start plays the whoosh on the other of two components: the last whoosh, maybe still playing after a quick stop
// and start, fades out over LoopFadeOut instead of being cut. A whoosh that has ended keeps that FadeOut until its
// next play, where PlayCue clears it.
public function PlayWhoosh(bool bSystem)
{
    local AudioComponent Ending;
    local float Pitch;
    local float Volume;

    Pitch = WhooshClusterPitch;
    Volume = WhooshClusterVolume;
    if (bSystem)
    {
        Pitch = WhooshSystemPitch;
        Volume = WhooshSystemVolume;
    }
    Volume *= FlightVolumeScale;
    if (WhooshSound != None)
    {
        Ending = WhooshSound;
        WhooshSound = OldWhooshSound;
        OldWhooshSound = Ending;
        OldWhooshSound.FadeOut(LoopFadeOut, 0.0);
    }
    if (PlayCue(WhooshSound, WhooshCue, Pitch, Volume))
    {
        bWhooshPlaying = TRUE;
    }
}

// The ship's speed as a fraction of full speed at this level of the map: what ME2 and ME3 feed their thrust RTPC.
public function float SpeedAlpha(bool bSystem)
{
    local float Full;

    Full = FullSpeed;
    if (bSystem && SystemFullSpeed > 0.0)
    {
        Full = SystemFullSpeed;
    }
    return FClamp(LastSpeed / FMax(Full * SpeedScale, 1.0), 0.0, 1.0);
}

// Curve 0 is a straight line between the multipliers (the original sound). Curves 1 and 2 are Wwise's Log3 and Sine
// curves, run on the pitch in cents and the volume in dB, as Wwise runs an RTPC curve. The player's flight sound volume
// scales the result, never the tuning values, so 0 % gives a gain of 0 (silent) and the curve's log stays defined. LE1
// caps cue volume times component volume at 1.0 per sound. At 140 % Bright thrusters (loop cues 0.5, whoosh 0.678) and
// the original sound (0.5) stay under it; the whoosh of variant 2 reaches it at about 136 % and of variant 3 at 118 %.
public function ShapeLoop(AudioComponent Sound, int Curve, float Alpha, float PitchMin, float PitchMax, float VolumeMin,
    float VolumeMax)
{
    local float T;

    if (Curve == 0)
    {
        Sound.PitchMultiplier = Lerp(PitchMin, PitchMax, Alpha);
        Sound.VolumeMultiplier = Lerp(VolumeMin, VolumeMax, Alpha) * FlightVolumeScale;
        return;
    }
    T = Alpha;
    if (Curve == 1)
    {
        T = 1.0 - (1.0 - Alpha) * (1.0 - Alpha) * (1.0 - Alpha);
    }
    else if (Curve == 2)
    {
        T = Sin(Alpha * 1.5707964);
    }
    Sound.PitchMultiplier = PitchMin * Exp(T * Loge(PitchMax / PitchMin));
    Sound.VolumeMultiplier = VolumeMin * Exp(T * Loge(VolumeMax / VolumeMin)) * FlightVolumeScale;
}

// ISACT plays a loop wave once (neither the cue's SoundNodeLooping nor the loop flag of the wave's sound event makes
// it repeat), so start it again on a second component and crossfade. Ending's VolumeMultiplier already holds the
// player's flight sound volume (ShapeLoop), so it is copied as it is.
public function RestartLoop(out AudioComponent Current, out AudioComponent Old, SoundCue Cue)
{
    local AudioComponent Ending;

    Ending = Current;
    Current = Old;
    Old = Ending;
    if (Old != None)
    {
        Old.FadeOut(LoopCrossfade, 0.0);
    }
    if (PlayCue(Current, Cue, Ending.PitchMultiplier, Ending.VolumeMultiplier))
    {
        Current.FadeIn(LoopCrossfade, 1.0);
    }
}

// Only borrow the two steady flight layers. A start sound on every map close or
// turn into the cockpit would suggest the ship had stopped. PlayCue and RestartLoop
// use the same component and fade handling as the map, on separate channels so the
// map can release its own cues. A missing optional sound is tried once per pass.
public function SetCabinAudio(ECabinAudio Next)
{
    local string Prefix;
    local SoundCue EngineCue;
    local SoundCue DriveCue;

    if (Next == CabinAudio || (CabinAudio == ECabinAudio.CAB_Missing && Next != ECabinAudio.CAB_Off))
    {
        return;
    }
    if (Next == ECabinAudio.CAB_Running && CabinAudio == ECabinAudio.CAB_Off)
    {
        Prefix = "GalaxyMapNormandy_SFX.c_flight" $ FlightSound $ "_";
        if (FlightSound > 0)
        {
            EngineCue = SoundCue(DynamicLoadObject(Prefix $ "engine", Class'SoundCue', TRUE));
            DriveCue = SoundCue(DynamicLoadObject(Prefix $ ((FlightSound == 3 || FlightSound == 4)
                ? "drive" : "drive_system"), Class'SoundCue', TRUE));
        }
        else
        {
            EngineCue = SoundCue(DynamicLoadObject("GalaxyMapNormandy_SFX.c_travel_loop", Class'SoundCue', TRUE));
        }
        if (!PlayCue(CabinEngine, EngineCue, 0.76, 0.001))
        {
            Next = ECabinAudio.CAB_Missing;
        }
        else
        {
            CabinEngine.bStopWhenQuiet = FALSE;
            if (PlayCue(CabinDrive, DriveCue, 0.88, 0.001))
            {
                CabinDrive.bStopWhenQuiet = FALSE;
            }
        }
    }
    if (Next == ECabinAudio.CAB_Off || Next == ECabinAudio.CAB_Missing)
    {
        ReleaseSound(CabinEngine);
        ReleaseSound(CabinDrive);
        ReleaseSound(OldCabinEngine);
        ReleaseSound(OldCabinDrive);
        CabinGain = 0.0;
        CabinPower = 0.0;
        CabinAge = 0.0;
    }
    CabinAudio = Next;
    LogInternal("Cabin audio: " $ GetEnum(Enum'ECabinAudio', Next), 'GalaxyMapNormandy');
}

// A smooth rise at ordinary cruise speeds, with headroom for fast routes.
// ISACT plays a loop just once. Overlap the two 16-second layers together
// before the faster of them ends. No tail keeps the package alive after a fade.
public function UpdateCabinAudio(float Dt)
{
    local float Speed;
    local float Volume;
    local float Pitch;

    Speed = Live != None && FlightVolumeScale > 0.0 ? Live.CabinSpeed : 0.0;
    if (Speed > 0.06)
    {
        SetCabinAudio(ECabinAudio.CAB_Running);
        if (CabinAudio == ECabinAudio.CAB_Missing)
        {
            return;
        }
        CabinGain = FMin(1.0, CabinGain + Dt * 1.65);
        CabinPower += (Speed / (Speed + 5.0) - CabinPower) * (1.0 - Exp(-Dt * 3.8));
    }
    else
    {
        if (CabinAudio == ECabinAudio.CAB_Off)
        {
            return;
        }
        CabinGain = FMax(0.0, CabinGain - Dt * 4.0);
        if (CabinGain <= 0.0 || CabinAudio == ECabinAudio.CAB_Missing)
        {
            SetCabinAudio(ECabinAudio.CAB_Off);
            return;
        }
        SetCabinAudio(ECabinAudio.CAB_Fading);
    }
    Volume = CabinGain * CabinGain * (3.0 - 2.0 * CabinGain) * FlightVolumeScale;
    Pitch = Lerp(0.76, 1.10, CabinPower);
    CabinEngine.PitchMultiplier = Pitch;
    CabinEngine.VolumeMultiplier = Volume * Lerp(0.18, 0.79, CabinPower);
    if (CabinDrive != None && CabinDrive.SoundCue != None)
    {
        CabinDrive.PitchMultiplier = Lerp(0.88, 1.07, CabinPower);
        CabinDrive.VolumeMultiplier = Volume * Lerp(0.06, 0.61, CabinPower);
        Pitch = FMax(Pitch, CabinDrive.PitchMultiplier);
    }
    CabinAge += Dt * Pitch;
    if (CabinAudio == ECabinAudio.CAB_Running && CabinAge >= (FlightSound > 0 ? 15.15 : default.LoopRestartTime))
    {
        CabinAge = 0.0;
        RestartLoop(CabinEngine, OldCabinEngine, CabinEngine.SoundCue);
        if (CabinEngine == None)
        {
            SetCabinAudio(ECabinAudio.CAB_Missing);
            return;
        }
        CabinEngine.bStopWhenQuiet = FALSE;
        if (CabinDrive != None && CabinDrive.SoundCue != None)
        {
            RestartLoop(CabinDrive, OldCabinDrive, CabinDrive.SoundCue);
            if (CabinDrive != None)
            {
                CabinDrive.bStopWhenQuiet = FALSE;
            }
        }
    }
}

// A map close or a live relay takes over from both loops and the
// departure whoosh. Fade once, even when called on every tick.
public function FadeMapFlight()
{
    StopFlying();
    if (bWhooshPlaying)
    {
        bWhooshPlaying = FALSE;
        WhooshSound.FadeOut(LoopFadeOut, 0.0);
    }
}

// The loops fade out; the whoosh plays out, as with ME3's travel_stop.
public function StopFlying()
{
    if (bFlying)
    {
        if (LoopSound != None)
        {
            LoopSound.FadeOut(LoopFadeOut, 0.0);
        }
        if (Loop2Sound != None && PlayingLoop2Cue != None)
        {
            Loop2Sound.FadeOut(LoopFadeOut, 0.0);
        }
    }
    bFlying = FALSE;
    SlowTime = 0.0;
}

// The values of flight sound Variant (FlightSound): 0 is the original sound, the other five are built from ME2's and
// ME3's travel sound by src/sound/flight_sounds.py, whose waves bake in what this cannot do live (pitch, filters,
// reverb). The values here are the live part. Variant 0 takes this class's defaults.
public function SetupFlightSound(int Variant)
{
    WhooshClusterPitch = 1.0;
    WhooshSystemPitch = 1.0;
    WhooshClusterVolume = 1.0;
    WhooshSystemVolume = 1.0;
    LoopPitchMin = default.LoopPitchMin;
    LoopPitchMax = default.LoopPitchMax;
    LoopVolumeMin = default.LoopVolumeMin;
    LoopVolumeMax = default.LoopVolumeMax;
    LoopCurve = default.LoopCurve;
    Loop2PitchMin = 1.0;
    Loop2PitchMax = 1.0;
    Loop2VolumeMin = 1.0;
    Loop2VolumeMax = 1.0;
    Loop2Curve = 0;
    LoopFadeIn = default.LoopFadeIn;
    LoopFadeOut = default.LoopFadeOut;
    LoopRestartTime = default.LoopRestartTime;
    LoopCrossfade = default.LoopCrossfade;
    SystemFullSpeed = default.SystemFullSpeed;
    if (Variant <= 0)
    {
        return;
    }
    // The variants' loop waves are 16 s long.
    LoopRestartTime = 15.5;
    LoopCrossfade = 0.4;
    SystemFullSpeed = FlightSystemFullSpeed;
    if (Variant <= 2)
    {
        // ME3 (1) and ME2 (2): the whoosh's pitch and volume per level (SystemOrCluster RTPC), the engine's pitch
        // -869 to -328 cents and volume -3.4 to +0.1 dB on a Log3 curve, the drive's volume -7.2 to -1.3 dB on a Sine
        // curve (Thrust RTPC). The waves are at full thrust.
        WhooshClusterPitch = 1.2109;
        WhooshSystemPitch = 0.8916;
        WhooshClusterVolume = 0.734;
        WhooshSystemVolume = 0.693;
        LoopPitchMin = 0.7317;
        LoopPitchMax = 1.0;
        LoopVolumeMin = 0.67;
        LoopVolumeMax = 1.0;
        LoopCurve = 1;
        Loop2VolumeMin = 0.511;
        Loop2Curve = 2;
    }
    else if (Variant == 3)
    {
        // Deep rumble: slow to swell and to die away.
        LoopPitchMin = 0.84;
        LoopPitchMax = 1.0;
        LoopVolumeMin = 0.6;
        LoopVolumeMax = 1.0;
        LoopCurve = 1;
        Loop2PitchMin = 0.94;
        Loop2VolumeMin = 0.55;
        Loop2Curve = 2;
        LoopFadeIn = 0.4;
        LoopFadeOut = 1.2;
        LoopCrossfade = 0.5;
    }
    else if (Variant == 4)
    {
        // Soft hum: little change with speed, long fades.
        LoopPitchMin = 0.9;
        LoopPitchMax = 1.0;
        LoopVolumeMin = 0.6;
        LoopVolumeMax = 1.0;
        LoopCurve = 1;
        Loop2VolumeMin = 0.6;
        Loop2Curve = 2;
        LoopFadeIn = 0.7;
        LoopFadeOut = 1.6;
        LoopCrossfade = 0.6;
    }
    else
    {
        // Bright thrusters: a wide sweep with speed, quick fades.
        WhooshSystemPitch = 0.94;
        LoopPitchMin = 0.75;
        LoopPitchMax = 1.04;
        LoopVolumeMin = 0.55;
        LoopVolumeMax = 1.0;
        LoopCurve = 2;
        Loop2PitchMin = 0.9;
        Loop2PitchMax = 1.02;
        Loop2VolumeMin = 0.5;
        Loop2Curve = 2;
        LoopFadeIn = 0.08;
        LoopFadeOut = 0.4;
    }
}

// The cues of FlightSound, loaded by SpawnShip (the first tick at cluster or system level of each opening of the map)
// and held here until the map closes (a cue nobody references is collected about a minute after DynamicLoadObject;
// SetSFXState lets go). A variant that does not load falls back to the original sound.
public function LoadFlightSound()
{
    local string Prefix;

    if (LoadedFlightSound == FlightSound && WhooshCue != None && LoopCue != None)
    {
        return;
    }
    LoopSystemCue = None;
    Loop2Cue = None;
    Loop2SystemCue = None;
    if (FlightSound > 0)
    {
        Prefix = "GalaxyMapNormandy_SFX.c_flight" $ string(FlightSound) $ "_";
        WhooshCue = SoundCue(DynamicLoadObject(Prefix $ "whoosh", Class'SoundCue'));
        LoopCue = SoundCue(DynamicLoadObject(Prefix $ "engine", Class'SoundCue'));
        Loop2Cue = SoundCue(DynamicLoadObject(Prefix $ "drive", Class'SoundCue'));
        if (FlightSound != 3 && FlightSound != 4)
        {
            Loop2SystemCue = SoundCue(DynamicLoadObject(Prefix $ "drive_system", Class'SoundCue'));
        }
        if (WhooshCue == None || LoopCue == None || Loop2Cue == None)
        {
            FlightSound = 0;
            SetupFlightSound(0);
            Loop2Cue = None;
            Loop2SystemCue = None;
        }
    }
    if (FlightSound == 0)
    {
        WhooshCue = SoundCue(DynamicLoadObject("GalaxyMapNormandy_SFX.c_travel_whoosh", Class'SoundCue'));
        LoopCue = SoundCue(DynamicLoadObject("GalaxyMapNormandy_SFX.c_travel_loop", Class'SoundCue'));
    }
    LoadedFlightSound = FlightSound;
}

// The galaxy game mode holds the map camera, and the camera holds the cursor actor (m_pCrossHairObject).
public function SFXGameModeGalaxy FindGalaxyMode()
{
    local BioPlayerController PC;

    PC = BioPlayerController(GetALocalPlayerController());
    if (PC == None || PC.GameModeManager == None || PC.GameModeManager.GameModes.Length <= 9)
    {
        return None;
    }
    return SFXGameModeGalaxy(PC.GameModeManager.GameModes[9]);
}

// The player's settings from LE1CP's Mod Settings Menu (GalaxyMapNormandySettings), read once each time the map opens:
// the menu cannot be open at the same time.
public function ReadSettings()
{
    local Class<GalaxyMapNormandySettings> S;

    S = Class'GalaxyMapNormandySettings';
    ClusterSpeedScale = S.static.GetMultiplier(S.default.ClusterSpeedId);
    ClusterTurnScale = S.static.GetMultiplier(S.default.ClusterTurnId);
    ClusterResponseScale = S.static.GetMultiplier(S.default.ClusterResponseId);
    ClusterSizeScale = S.static.GetMultiplier(S.default.ClusterSizeId);
    SystemSpeedScale = S.static.GetMultiplier(S.default.SystemSpeedId);
    SystemTurnScale = S.static.GetMultiplier(S.default.SystemTurnId);
    SystemResponseScale = S.static.GetMultiplier(S.default.SystemResponseId);
    SystemSizeScale = S.static.GetMultiplier(S.default.SystemSizeId);
    FlightVolumeScale = float(S.static.GetShownPercent(S.default.FlightVolumeId)) / 100.0;
    RelaySizeScale = float(S.static.GetShownPercent(S.default.RelaySizeId)) / 100.0;
    bMissionLines = S.static.IsMissionLinesOn();
    SetupFlightSound(FlightSound);
    UpdateTravelLinks(FALSE);
    ApplyPace();
    bSettingsRead = TRUE;
}

// The native camera moves the cursor by stick + m_fCursorDelta times m_fMovementScalar, so scaling it speeds up the pad
// and the mouse's virtual stick alike. Only at cluster and system level; the galaxy level keeps its own speed.
public function ScaleMovementScalar(float Multiplier)
{
    if (!bMovementScaled)
    {
        VanillaMovementScalar = GalaxyCam.m_fMovementScalar;
        bMovementScaled = TRUE;
    }
    GalaxyCam.m_fMovementScalar = VanillaMovementScalar * Multiplier;
}

public function RestoreMovementScalar()
{
    if (bMovementScaled && GalaxyCam != None)
    {
        GalaxyCam.m_fMovementScalar = VanillaMovementScalar;
    }
    bMovementScaled = FALSE;
}

// BioPlayerInput.PreProcessInput sends the mouse to the GUI as raw counts (no sensitivity, deadzone or limit), and the
// galaxy handler keeps them in m_fCursorDeltaX/Y until the cursor has moved by them, after the camera update, then clears
// them: a flick moved the cursor and the system camera at 670 units/s against the stick's 110 (observed: 200 counts
// moved the ring 106 units in system view). The pad uses m_fLeftStickX/Y, which this never touches. The director ticks
// in between (TG_PostAsyncWork), so it scales this frame's counts and caps their rate.
public function LimitMouse(float DeltaTime)
{
    local Vector Delta;
    local float MaxCounts;

    if (!bLimitMouse || DeltaTime <= 0.0)
    {
        return;
    }
    if (Handler == None)
    {
        Handler = FindGalaxyHandler(BioPlayerController(GetALocalPlayerController()));
        if (Handler == None)
        {
            return;
        }
    }
    Delta.X = Handler.m_fCursorDeltaX;
    Delta.Y = Handler.m_fCursorDeltaY;
    if (VSize(Delta) <= 0.0)
    {
        return;
    }
    PeakMouseRate = FMax(PeakMouseRate, VSize(Delta) / DeltaTime);
    Delta *= MouseScale;
    MaxCounts = MouseMaxRate * DeltaTime;
    if (VSize(Delta) > MaxCounts)
    {
        Delta = Normal(Delta) * MaxCounts;
    }
    Handler.m_fCursorDeltaX = Delta.X;
    Handler.m_fCursorDeltaY = Delta.Y;
}

// The only writer of MousePress. Losing the pointer cancels the press without
// performing an action, even when the map is on its way out.
public function SetMousePress(EMapPress NewPress)
{
    MousePress = NewPress;
    LeftHeldTime = 0.0;
    PressSelected = None;
    PressLevel = 0;
    PressLabel = "";
    bPressOnRelay = FALSE;
    if (NewPress != EMapPress.MP_None)
    {
        PressSelected = GalaxyCam.m_pSelectedObject;
        PressLevel = GalaxyCam.m_nCurrentState;
        PressLabel = ShownLabel;
        bPressOnRelay = bRelayHovered;
    }
}

public function BeginMousePress()
{
    if (bPointerOnButton)
    {
        SetMousePress(PlanOn() ? EMapPress.MP_Choose : EMapPress.MP_Enter);
    }
    else if (bPointerOnPlanButton)
    {
        SetMousePress(PlanOn() ? EMapPress.MP_Manual : EMapPress.MP_Destinations);
    }
    else if (bPointerOnZoomButton)
    {
        SetMousePress(EMapPress.MP_ZoomOut);
    }
    else
    {
        SetMousePress(PlanOn() ? EMapPress.MP_Ring : EMapPress.MP_Flight);
    }
}

// Any length press on a button counts if released on the same action. Off
// buttons, only a short click counts. In Destinations that click moves the
// ring or opens a closer view. Only the centre button can launch a trip.
public function bool FinishMousePress()
{
    local bool bSame;

    if (!bLeftBindTaken || Handler.oPanel == None || GalaxyCam.m_nCurrentState != PressLevel)
    {
        return FALSE;
    }
    bSame = PressSelected == GalaxyCam.m_pSelectedObject && bPressOnRelay == bRelayHovered;
    switch (MousePress)
    {
        case EMapPress.MP_Flight:
            if (!PlanOn() && bSame && LeftHeldTime < ClickTime)
            {
                return Press("click");
            }
            break;
        case EMapPress.MP_Ring:
            if (PlanOn() && bPointerPlaced && LeftHeldTime < ClickTime && !bPointerOnButton
                && !bPointerOnPlanButton && !bPointerOnZoomButton && Live.PointAt(PointerWorld))
            {
                Handler.PlayGuiSoundString(ButtonClickSound);
            }
            break;
        case EMapPress.MP_Enter:
        case EMapPress.MP_Choose:
            if (bPointerOnButton && IsEnterButtonShown() && ShownLabel == PressLabel && bSame
                && PlanOn() == (MousePress == EMapPress.MP_Choose))
            {
                return Press("click");
            }
            break;
        case EMapPress.MP_Destinations:
        case EMapPress.MP_Manual:
            if (bPointerOnPlanButton && PlanOn() == (MousePress == EMapPress.MP_Manual))
            {
                PlanButtonClick();
            }
            break;
        case EMapPress.MP_ZoomOut:
            if (bPointerOnZoomButton && PlanOn())
            {
                Live.TakeCommand(SinkPlanBack);
                PlanClick();
            }
            break;
        default:
            break;
    }
    return FALSE;
}

// ME2's mouse control. The native camera Tick (after this one) moves the cursor by m_fCursorDeltaX/Y, the raw mouse
// counts, then clears them; this takes the counts for the pointer instead (DrawPointer moves it on screen). While the
// left button is held, a virtual stick toward the pointer goes into m_fCursorDelta, so the cursor moves as with the
// pad (bVirtualStick); with bVirtualStick off, this moves the cursor itself: it turns and flies toward the pointer,
// braking to stop on it, and coasts to a stop once released. The cursor is the ship, as in ME2: selection and the
// system camera follow it. The left button's binding (select what is highlighted, on press) is taken in cluster and
// system view, and a short click selects instead. A press on something a click would select may still be a click, so
// there the cursor waits until the press is longer than ClickTime. A quick click then selects that object and the ship
// stays where it is. Anywhere else the ship flies from the first frame of the press.
// The pad's stick (m_fLeftStickX/Y) is left alone: moving it hands the cursor back to the native control.
// TRUE when the click moved the map to another level (Press). The rest still runs first: the click's state is cleared
// as for any release, or the next tick would count a second release and judge a new press by this one's target.
public function bool UpdatePointer(float DeltaTime)
{
    local BioPlayerController PC;
    local BioPlayerInput Input;
    local Vector ToTarget;
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Rotator Nose;
    local float MaxSpeed;
    local float Rate;
    local float Distance;
    local float TargetSpeed;
    local float Heading;
    local float Turn;
    local float MaxTurn;
    local float MaxStick;
    local Vector Stick;
    local bool bHeld;
    local bool bFly;
    local bool bLevelChanged;

    PC = BioPlayerController(GetALocalPlayerController());
    if (PC == None || DeltaTime <= 0.0)
    {
        return FALSE;
    }
    if (Handler == None)
    {
        Handler = FindGalaxyHandler(PC);
        if (Handler == None)
        {
            return FALSE;
        }
    }
    // A message box (the travel prompt) or any other panel on top needs the vanilla left button and no pointer.
    if (!GalaxyPanelHasFocus(PC))
    {
        ReleasePointer();
        return FALSE;
    }
    bPointerEngaged = TRUE;
    TakeLeftButton(PC);
    if (GalaxyCam.m_nCurrentState != LastState)
    {
        bPointerPlaced = FALSE;
        bHeadingSet = FALSE;
        FlySpeed = 0.0;
    }
    if (Handler.m_fLeftStickX != 0.0 || Handler.m_fLeftStickY != 0.0)
    {
        bPointerActive = FALSE;
        bHeadingSet = FALSE;
        FlySpeed = 0.0;
    }
    // The pointer reads this frame's raw counts from LastAxisBuffer: the GUI event behind m_fCursorDelta is only sent
    // when the counts differ from the last frame's, so a steady movement (1, 1, 1...) would lose most of its frames.
    Input = BioPlayerInput(PC.PlayerInput);
    if (Input != None && (Input.LastAxisBuffer[4] != 0.0 || Input.LastAxisBuffer[5] != 0.0))
    {
        if (!bPointerActive)
        {
            bPointerActive = TRUE;
            bPointerPlaced = FALSE;
        }
        PendingMouseX += Input.LastAxisBuffer[4];
        PendingMouseY += Input.LastAxisBuffer[5];
    }
    Handler.m_fCursorDeltaX = 0.0;
    Handler.m_fCursorDeltaY = 0.0;
    UpdateEnterButton(DeltaTime);
    bHeld = PC.PlayerInput.PressedKeys.Find('LeftMouseButton') != -1;
    if (bHeld)
    {
        if (MousePress == EMapPress.MP_None)
        {
            BeginMousePress();
        }
        LeftHeldTime += FMin(DeltaTime, 0.05);
    }
    else if (MousePress != EMapPress.MP_None)
    {
        bLevelChanged = FinishMousePress();
        SetMousePress(EMapPress.MP_None);
    }
    if (MousePress == EMapPress.MP_Ring)
    {
        bFly = PlanOn() && LeftHeldTime >= ClickTime;
    }
    else if (MousePress == EMapPress.MP_Flight && !PlanOn())
    {
        bFly = LeftHeldTime >= ClickTime || (!bPressOnRelay
            && (PressSelected == None || PressSelected.bStatic || PressSelected.bTickIsDisabled));
    }
    if (!bPointerActive || !bPointerPlaced || GalaxyCam.m_bPaused || GalaxyCam.m_fZoomTime > 0.0)
    {
        return bLevelChanged;
    }
    // The pad's feel comes from the native control plus the ship's chase (ChaseSpeed, TurnSpeed): the cursor answers
    // the stick at once and the ship eases after it. A virtual stick from the ship toward the arrow (DrawPointer) goes
    // through the same path: m_fCursorDelta is added to the stick before the native move.
    if (bVirtualStick)
    {
        if (bFly)
        {
            Stick.X = VirtualStickX;
            Stick.Y = VirtualStickY;
            MaxStick = MouseStickCluster;
            if (GalaxyCam.m_nCurrentState == 3)
            {
                MaxStick = MouseStickSystem;
            }
            if (VSize(Stick) > MaxStick)
            {
                Stick = Normal(Stick) * MaxStick;
            }
            Handler.m_fCursorDeltaX = Stick.X;
            Handler.m_fCursorDeltaY = Stick.Y;
        }
        return bLevelChanged;
    }
    MaxSpeed = FlyClusterSpeed * SpeedScale;
    if (GalaxyCam.m_nCurrentState == 3)
    {
        MaxSpeed = FlySystemSpeed * SpeedScale;
    }
    PlaneAxes(X, Y, Z);
    if (!bHeadingSet)
    {
        // Start from where the ship's nose points (the mesh is turned by YawOffset).
        Nose.Yaw = Ship.Rotation.Yaw - YawOffset;
        FlyHeading = Vector(Nose);
        FlyHeading = Normal(FlyHeading - Z * (FlyHeading Dot Z));
        bHeadingSet = TRUE;
    }
    ToTarget = PointerWorld - Ring.Location;
    ToTarget -= Z * (ToTarget Dot Z);
    Distance = VSize(ToTarget);
    TargetSpeed = 0.0;
    if (bFly && Distance > 1.0)
    {
        // ME2's ship: the nose turns toward the pointer at a limited rate and the ship thrusts along it, slower the
        // further off it points, so a reversal is a tight U-turn rather than a slide backwards through a stop.
        Heading = Atan2(FlyHeading Dot Y, FlyHeading Dot X);
        Turn = Atan2(ToTarget Dot Y, ToTarget Dot X) - Heading;
        while (Turn > 3.14159265)
        {
            Turn -= 6.28318531;
        }
        while (Turn < -3.14159265)
        {
            Turn += 6.28318531;
        }
        MaxTurn = FlyTurnRate * 3.14159265 / 180.0 * DeltaTime;
        Heading += FClamp(Turn, -MaxTurn, MaxTurn);
        FlyHeading = X * Cos(Heading) + Y * Sin(Heading);
        // Brake on the way in so the ship stops on the pointer instead of overshooting it.
        TargetSpeed = MaxSpeed * FClamp(FlyHeading Dot Normal(ToTarget), FlyTurnSpeedMin, 1.0);
        TargetSpeed = FMin(TargetSpeed, Sqrt(2.0 * MaxSpeed / FlyDecelTime * Distance));
    }
    Rate = MaxSpeed / FlyDecelTime;
    if (TargetSpeed > FlySpeed)
    {
        Rate = MaxSpeed / FlyAccelTime;
    }
    FlySpeed += FClamp(TargetSpeed - FlySpeed, -Rate * DeltaTime, Rate * DeltaTime);
    if (FlySpeed > 0.0)
    {
        Ring.SetLocation(Ring.Location + FlyHeading * FlySpeed * DeltaTime);
    }
    return bLevelChanged;
}

// The plane the native control moves the cursor on: the camera's yaw, tilted by the level's planar pitch. Z is its normal.
public function PlaneAxes(out Vector X, out Vector Y, out Vector Z)
{
    local Rotator Plane;

    Plane.Yaw = GalaxyCam.m_pov.Rotation.Yaw;
    Plane.Pitch = int(GalaxyCam.m_fPlanarPitch);
    GetAxes(Plane, X, Y, Z);
}

// Drawn by BioHUD.DrawHUD every frame (after the camera update): moves the pointer by the mouse counts on screen, keeps
// it on screen and draws an arrow there, like a desktop pointer that only the mouse moves. The ship's target is the
// spot under it on the cursor's plane, found again every frame, so it follows the view while the system camera moves.
// The pointer moves before the Enter button tests it, so a press or release in the next Tick (UpdatePointer) counts
// where the player saw the arrow. The arrow draws over the movie, so over the button too.
public function DrawPointer(BioHUD H)
{
    local Canvas C;
    local Vector Screen;
    local Vector Origin;
    local Vector Direction;
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Vector Offset;
    local Vector2D Spot;
    local float Scale;
    local float Denom;
    local float Limit;
    local bool bArrow;
    local bool bInRect;

    C = H.Canvas;
    if (C == None)
    {
        return;
    }
    bArrow = GalaxyCam != None && Ring != None && bPointerActive && (Live == None || !Live.bPadInput)
        && (GalaxyCam.m_nCurrentState >= 2 || PlanOn()) && GalaxyCam.m_nCurrentState <= 3;
    Scale = float(C.SizeY) / 1080.0;
    if (bArrow)
    {
        // Kept as a fraction of the screen, so a resolution change does not throw it off.
        if (!bPointerPlaced)
        {
            Screen = C.Project(Ring.Location);
            PointerScreenX = Screen.X / float(C.SizeX);
            PointerScreenY = Screen.Y / float(C.SizeY);
            bPointerPlaced = TRUE;
        }
        // PointerGain 1 moves the arrow 1 pixel per raw count at 1080p, as a desktop pointer without acceleration.
        Spot.X = PointerScreenX * float(C.SizeX) + PendingMouseX * PointerGain * PointerSignX * Scale;
        Spot.Y = PointerScreenY * float(C.SizeY) + PendingMouseY * PointerGain * PointerSignY * Scale;
        PendingMouseX = 0.0;
        PendingMouseY = 0.0;
        Spot.X = FClamp(Spot.X, PointerMargin * Scale, float(C.SizeX) - PointerMargin * Scale);
        Spot.Y = FClamp(Spot.Y, PointerMargin * Scale, float(C.SizeY) - PointerMargin * Scale);
        PointerScreenX = Spot.X / float(C.SizeX);
        PointerScreenY = Spot.Y / float(C.SizeY);
    }
    bInRect = bArrow && bPointerPlaced && EnterState != EEnterButtonState.EBS_None && PointerOnEnterButton(C, Spot.X, Spot.Y);
    if (bInRect && !bPointerInButtonRect)
    {
        bHoverSoundDue = TRUE;
    }
    else if (!bInRect)
    {
        bHoverSoundDue = FALSE;
    }
    bPointerInButtonRect = bInRect;
    bPointerOnButton = bInRect && IsEnterButtonShown();
    bPointerOnPlanButton = bArrow && bPointerPlaced && !bPointerOnButton && PointerOnPlanButton(0, C, Spot.X, Spot.Y);
    bPointerOnZoomButton = bArrow && bPointerPlaced && PlanOn() && !bPointerOnButton
        && PointerOnPlanButton(1, C, Spot.X, Spot.Y);
    if (Live != None)
    {
        Live.bPlanButtonHover = bPointerOnPlanButton;
        Live.bZoomButtonHover = bPointerOnZoomButton;
    }
    if (!bArrow)
    {
        return;
    }
    DrawArrow(C, Spot.X, Spot.Y, PointerSize * Scale);
    // The virtual stick: a full pad deflection when the arrow is StickRadius pixels from the ship, more further out (up
    // to MouseStickCluster/System), less closer, so the ship slows into the arrow as with a stick eased back. Screen
    // up is the stick's +Y.
    Screen = C.Project(Ring.Location);
    VirtualStickX = (Spot.X - Screen.X) / (StickRadius * Scale);
    VirtualStickY = (Screen.Y - Spot.Y) / (StickRadius * Scale);
    C.DeProject(Spot, Origin, Direction);
    PlaneAxes(X, Y, Z);
    Denom = Direction Dot Z;
    if (Abs(Denom) > 0.0001)
    {
        PointerWorld = Origin + Direction * (((Ring.Location - Origin) Dot Z) / Denom);
    }
    // The native control keeps the cursor within 1.2 orbit distances of the centre object; so does the target. With the
    // edge up that is EdgeReach times the widest orbit the map can show (UpdateEdge writes the camera's value), so the
    // ship can fly just past the circle.
    if (GalaxyCam.m_pCenterObject != None && GalaxyCam.m_fMaxOrbitDistance > 0.0)
    {
        Offset = PointerWorld - GalaxyCam.m_pCenterObject.Location;
        Limit = 1.2 * GalaxyCam.m_fMaxOrbitDistance;
        if (VSize(Offset) > Limit)
        {
            PointerWorld = GalaxyCam.m_pCenterObject.Location + Normal(Offset) * Limit;
        }
    }
}

// ME2's Enter System, Enter Orbit and Scan button, for what the pad's A and Y prompts offer. The test is the one native
// code runs before it obeys A: m_pSelectedObject is the object the map cursor is in range of, bStatic or bTickIsDisabled
// mark one that cannot be entered (an asteroid belt), and bHidden one still to be scanned, which a click scans instead
// (the pad's Y prompt). The button is LE1's own Back button: its symbol, attached to the map's movie at each opening
// (EnsureEnterButton), brings LE1's art, $AeroLight label, hover look and fades, and sits in the movie's layers, so
// windows on top of the map cover it. It fades out when the ship leaves what it was on. It hides at once while the map
// zooms or is paused, while the panel is in gamepad mode (the pad's prompts show then; a mouse move alone does not end
// that mode, a click or a key does) and whenever the pointer is released (ReleasePointer): another window has the focus
// (the galaxy movie draws over the Mod Settings Menu's background), galaxy level, planet view, where LE1 shows its own
// buttons. Under the arrow it grows to LE1's brown and gold with LE1's hover sound, as the movie's own buttons do, and
// shrinks back once the arrow leaves. DrawPointer tests the arrow against it (bPointerOnButton).
public function UpdateEnterButton(float DeltaTime)
{
    local Actor Selected;
    local string Label;
    local bool bInstant;

    if (!bEnterButton)
    {
        HideEnterButton(TRUE);
        return;
    }
    EnsureEnterButton();
    Selected = GalaxyCam.m_pSelectedObject;
    bInstant = GalaxyCam.m_fZoomTime != 0.0 || GalaxyCam.m_bPaused || Handler.oPanel.bUsingGamepad
        || (Live != None && Live.bPadInput);
    // Hide an unavailable action immediately. A fading Travel button invites a click on the next destination.
    if (PlanOn())
    {
        if (!bInstant)
        {
            Label = Live.EnterLabel();
        }
    }
    else if (!bInstant && Selected != None && !Selected.bStatic && !Selected.bTickIsDisabled)
    {
        Label = SystemText;
        if (GalaxyCam.m_nCurrentState == 3)
        {
            Label = OrbitText;
        }
        if (Selected.bHidden)
        {
            Label = ScanText;
        }
    }
    // While the Normandy is locked down the relay is no way out (TravelLockWhy): no label, so no button.
    else if (!bInstant && bRelayHovered && TravelLockWhy() == "")
    {
        Label = RelayText;
    }
    if (Label == "" || EnterState == EEnterButtonState.EBS_None)
    {
        HideEnterButton(bInstant || PlanOn());
        return;
    }
    SetEnterLabel(Label);
    if (bPointerOnButton)
    {
        SetEnterButton(EEnterButtonState.EBS_Hover);
    }
    else if (EnterState == EEnterButtonState.EBS_Hover)
    {
        SetEnterButton(EEnterButtonState.EBS_Shrinking);
    }
    else if (EnterState == EEnterButtonState.EBS_Shrinking)
    {
        ShrinkTime += DeltaTime;
        if (ShrinkEnded())
        {
            SetEnterButton(EEnterButtonState.EBS_Shown);
        }
    }
    else
    {
        SetEnterButton(EEnterButtonState.EBS_Shown);
    }
}

// Each opening of the map loads a new movie in a new panel, so the clip is attached again when the panel changes, and
// again if it left the movie under the same panel. Both count against ButtonAttachTries per panel: a movie that refuses
// the clip costs a few calls, then has no button.
public function EnsureEnterButton()
{
    local BioSFPanel Panel;

    Panel = Handler.oPanel;
    if (Panel != ButtonPanel)
    {
        // The old panel is not the map's any more, so this makes no call on it.
        SetEnterButton(EEnterButtonState.EBS_None);
        ButtonPanel = Panel;
        ButtonAttaches = 0;
        NextAttachTime = 0.0;
    }
    if (Panel == None)
    {
        return;
    }
    if (EnterState != EEnterButtonState.EBS_None && !Panel.IsAvailable(ButtonPath()))
    {
        LogInternal("Enter button: " $ ButtonPath() $ " left the map's movie", 'GalaxyMapNormandy');
        SetEnterButton(EEnterButtonState.EBS_None);
    }
    if (EnterState != EEnterButtonState.EBS_None || !Panel.bInitialized || ButtonAttaches >= ButtonAttachTries
        || WorldInfo.RealTimeSeconds < NextAttachTime)
    {
        return;
    }
    ButtonAttaches++;
    NextAttachTime = WorldInfo.RealTimeSeconds + ButtonAttachDelay;
    SetEnterButton(EEnterButtonState.EBS_Hidden);
}

// The one place the button's state changes, with the movie calls of each change. Every call goes to the panel the clip
// was attached to, and only while it is still the map's panel (LiveButtonPanel); without it the state drops to None
// with no call, as the clip went with the movie.
//   None: no clip. From a live panel the clip is hidden first, in case it is still there.
//   Hidden: attached and not drawn. From None it attaches the clip (AttachEnterButton); else _visible off, at once.
//   FadingOut: the wrapper's fadeOut, which stops at alpha 0. From Hidden it stays Hidden.
//   Shown: from Hidden or FadingOut, drawn again with backBtn on its normal frame and the wrapper's fadeIn
//     (ShowEnterButton); from Hover or Shrinking, backBtn on its normal frame.
//   Hover: backBtn's grow (to brown and gold, label to white) and the hover sound; from hidden, shown first.
//   Shrinking: backBtn's shrink, only from Hover. UpdateEnterButton moves it on to Shown when the shrink ends.
public function SetEnterButton(EEnterButtonState NewState)
{
    local BioSFPanel Panel;
    local EEnterButtonState OldState;

    if (NewState == EnterState)
    {
        return;
    }
    OldState = EnterState;
    Panel = LiveButtonPanel();
    if (NewState == EEnterButtonState.EBS_None || Panel == None)
    {
        if (Panel != None && OldState != EEnterButtonState.EBS_Hidden)
        {
            Panel.SetClipVisibility(ButtonPath(), FALSE);
        }
        EnterState = EEnterButtonState.EBS_None;
        ShownLabel = "";
        ButtonWiden = 1.0;
        ShrinkTime = 0.0;
        bPointerOnButton = FALSE;
        return;
    }
    if (OldState == EEnterButtonState.EBS_None)
    {
        if (NewState == EEnterButtonState.EBS_Hidden && AttachEnterButton(Panel))
        {
            EnterState = EEnterButtonState.EBS_Hidden;
        }
        return;
    }
    if (NewState == EEnterButtonState.EBS_Hidden)
    {
        Panel.SetClipVisibility(ButtonPath(), FALSE);
        bPointerOnButton = FALSE;
    }
    else if (NewState == EEnterButtonState.EBS_FadingOut)
    {
        if (OldState == EEnterButtonState.EBS_Hidden)
        {
            return;
        }
        Panel.GotoLabelAndPlay(ButtonPath(), "fadeOut");
        bPointerOnButton = FALSE;
    }
    else if (NewState == EEnterButtonState.EBS_Shown)
    {
        if (OldState == EEnterButtonState.EBS_Hidden || OldState == EEnterButtonState.EBS_FadingOut)
        {
            ShowEnterButton(Panel, OldState);
        }
        else
        {
            Panel.GotoLabelAndStop(ButtonPath() $ ".backBtn", "normal");
            RestoreEnterLabel(Panel);
        }
    }
    else if (NewState == EEnterButtonState.EBS_Hover)
    {
        if (OldState == EEnterButtonState.EBS_Hidden || OldState == EEnterButtonState.EBS_FadingOut)
        {
            ShowEnterButton(Panel, OldState);
        }
        Panel.GotoLabelAndPlay(ButtonPath() $ ".backBtn", "grow");
        // Once per entry of the arrow (DrawPointer): a button that hides and shows again under a still arrow is quiet.
        if (bHoverSoundDue)
        {
            bHoverSoundDue = FALSE;
            Handler.PlayGuiSoundString(ButtonHoverSound);
        }
    }
    else if (NewState == EEnterButtonState.EBS_Shrinking)
    {
        if (OldState != EEnterButtonState.EBS_Hover)
        {
            return;
        }
        Panel.GotoLabelAndPlay(ButtonPath() $ ".backBtn", "shrink");
        ShrinkTime = 0.0;
    }
    EnterState = NewState;
}

// Hidden at once or faded out, if there is a clip at all.
public function HideEnterButton(bool bInstant)
{
    bPointerOnButton = FALSE;
    if (EnterState == EEnterButtonState.EBS_None)
    {
        return;
    }
    if (bInstant)
    {
        SetEnterButton(EEnterButtonState.EBS_Hidden);
    }
    else
    {
        SetEnterButton(EEnterButtonState.EBS_FadingOut);
    }
}

// The panel the clip is in, while it is still the map's: a closed map's panel loses its movie, and Handler.oPanel turns
// None (OnPanelRemoved) or names the next one.
public function BioSFPanel LiveButtonPanel()
{
    if (ButtonPanel == None || Handler == None || Handler.oPanel != ButtonPanel)
    {
        return None;
    }
    return ButtonPanel;
}

public function string ButtonPath()
{
    return "_root." $ ButtonName;
}

public function bool IsEnterButtonShown()
{
    return EnterState == EEnterButtonState.EBS_Shown || EnterState == EEnterButtonState.EBS_Hover
        || EnterState == EEnterButtonState.EBS_Shrinking;
}

// backBtn's shrink stops on its mouseOff frame (ButtonMouseOffFrame), which lacks the normal frame's border, so the
// button then goes back to normal. The wait is capped (ButtonShrinkTime) in case the frame never reads back.
public function bool ShrinkEnded()
{
    local BioSFPanel Panel;

    Panel = LiveButtonPanel();
    return Panel == None || ShrinkTime >= ButtonShrinkTime
        || Panel.GetVariableInt(ButtonPath() $ ".backBtn._currentframe") >= ButtonMouseOffFrame;
}

// _root.attachMovie(ButtonSymbol, ButtonName, ButtonDepth) through the panel. The panel answers '' for a clip (tested
// 2026-11-08), so the attach counts as done when the movie has a clip of that name at that path. The symbol plays its
// own fadeIn, so the clip starts hidden. Nothing in the movie's script knows the clip: LE1's button manager drives only
// the buttons it registered, so the hidden system cursor never hovers it. A clip with a name already in the movie would
// replace that one; ButtonName is the mod's own.
public function bool AttachEnterButton(BioSFPanel Panel)
{
    local array<ASParams> Args;
    local string Field;

    if (ButtonName == "")
    {
        return FALSE;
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
        // Whatever the call left at that path goes, so no unplaced clip stays in the movie.
        if (Panel.IsAvailable(ButtonPath()))
        {
            Panel.InvokeMethod(ButtonPath() $ ".removeMovieClip");
        }
        if (ButtonAttaches >= ButtonAttachTries)
        {
            LogInternal("Enter button: _root.attachMovie(" $ ButtonSymbol $ ", " $ ButtonName $ ", " $ ButtonDepth
                $ ") made no clip in " $ ButtonAttaches $ " tries, no button in this map", 'GalaxyMapNormandy');
        }
        return FALSE;
    }
    Panel.SetClipVisibility(ButtonPath(), FALSE);
    // The field's own scale and middle, before autoSize: autoSize keeps the middle where the field has it at each new
    // text, and LayoutEnterLabel puts it back there after any change of scale.
    Field = ButtonPath() $ ".backBtn.buttonText.text";
    FieldScale = Panel.GetVariableFloat(Field $ "._xscale");
    FieldMid = Panel.GetVariableFloat(Field $ "._x") + Panel.GetVariableFloat(Field $ "._width") / 2.0;
    if (FieldScale <= 0.0 || FieldMid <= 0.0)
    {
        FieldScale = ButtonFieldScale;
        FieldMid = ButtonFieldMid;
    }
    Panel.SetVariableString(Field $ ".autoSize", "center");
    ShownLabel = "";
    ButtonWiden = 1.0;
    PlaceEnterButton(Panel);
    LogInternal("Enter button: " $ ButtonPath() $ " attached at depth " $ ButtonDepth $ ", label field middle " $ FieldMid
        $ ", _xscale " $ FieldScale, 'GalaxyMapNormandy');
    return TRUE;
}

// From hidden: placed again (so tunables changed live apply), drawn again, backBtn back to its normal frame, then the
// wrapper's 0.3 s fadeIn, which stops on its solid frame. A fade out still under way turns back from the fadeIn frame
// of about the same alpha (ButtonFadeBackFrames), so a selection that drops for a moment does not make it blink.
public function ShowEnterButton(BioSFPanel Panel, EEnterButtonState OldState)
{
    local array<ASParams> Args;
    local int Frame;

    PlaceEnterButton(Panel);
    Panel.SetClipVisibility(ButtonPath(), TRUE);
    Panel.GotoLabelAndStop(ButtonPath() $ ".backBtn", "normal");
    RestoreEnterLabel(Panel);
    if (OldState == EEnterButtonState.EBS_FadingOut)
    {
        Frame = Panel.GetVariableInt(ButtonPath() $ "._currentframe") - 11;
        if (Frame >= 0 && Frame < ButtonFadeBackFrames.Length)
        {
            Args.Length = 1;
            Args[0].Type = ASParamTypes.ASParam_Integer;
            Args[0].nVar = ButtonFadeBackFrames[Frame];
            Panel.InvokeMethodArgs(ButtonPath() $ ".gotoAndPlay", Args);
            return;
        }
    }
    Panel.GotoLabelAndPlay(ButtonPath(), "fadeIn");
}

// The art's middle on ButtonCentreX, ButtonWiden times as wide.
public function PlaceEnterButton(BioSFPanel Panel)
{
    Panel.SetVariableFloat(ButtonPath() $ "._xscale", 100.0 * ButtonWiden);
    Panel.SetVariableFloat(ButtonPath() $ "._yscale", ButtonYScale);
    Panel.SetClipLocation(ButtonPath(), EnterButtonX(), ButtonY);
}

// The clip's x: its origin is the art's right edge.
public function float EnterButtonX()
{
    return ButtonCentreX - ButtonWiden * (ButtonArtLeft + ButtonArtWidth / 2.0);
}

// Set only when it changes: the movie keeps it while the clip is hidden.
public function SetEnterLabel(string Label)
{
    local BioSFPanel Panel;

    Panel = LiveButtonPanel();
    if (Panel != None && EnterState != EEnterButtonState.EBS_None && Label != ShownLabel)
    {
        LayoutEnterLabel(Panel, Label);
    }
}

// The label goes into the field as plain text, and the field's autoSize fits the field to it. A label wider than
// ButtonLabelRoom (the longest French and German words) widens the whole clip a little through its _xscale; the field
// gets the inverse scale. Beyond ButtonMaxWiden the letters narrow to stay clear of neighbouring controls.
// Then the field's middle goes back to FieldMid every time:
// autoSize keeps the middle the field had before the new text, which a change of scale moved. Only our clip and the
// field are scaled: LE1's timelines tween backBtn (the fades) and buttonText (the hover colour), and a clip that script
// moves or scales no longer follows its timeline. textWidth is in the field's own units, _x and _width in its parent's.
public function LayoutEnterLabel(BioSFPanel Panel, string Label)
{
    local string Field;
    local float Width;
    local float Widen;
    local float Fit;

    Field = ButtonPath() $ ".backBtn.buttonText.text";
    Panel.SetVariableString(Field $ ".text", Label);
    Width = Panel.GetVariableFloat(Field $ ".textWidth") * FieldScale / 100.0;
    Fit = ButtonLabelRoom > 0.0 ? FMax(Width / ButtonLabelRoom, 1.0) : 1.0;
    Widen = FMin(Fit, FMax(ButtonMaxWiden, 1.0));
    Panel.SetVariableFloat(Field $ "._xscale", FieldScale / Fit);
    Panel.SetVariableFloat(Field $ "._x", FieldMid - Panel.GetVariableFloat(Field $ "._width") / 2.0);
    ShownLabel = Label;
    if (Widen != ButtonWiden)
    {
        LogInternal("Enter button: '" $ Label $ "' is " $ Width $ " units wide, art widened " $ Widen $ " times",
            'GalaxyMapNormandy');
        ButtonWiden = Widen;
        PlaceEnterButton(Panel);
    }
}

// After a jump back to backBtn's normal frame. Flash keeps a child that the frame also holds, so the label stays; if
// this movie rebuilt the field instead, it would show the movie's own word, so the label is laid out again.
public function RestoreEnterLabel(BioSFPanel Panel)
{
    if (ShownLabel != "" && Panel.GetVariableString(ButtonPath() $ ".backBtn.buttonText.text.text") != ShownLabel)
    {
        LayoutEnterLabel(Panel, ShownLabel);
    }
}

// Whether the arrow's tip (screen pixels) is on the art. The movie shows its 1280 x 720 stage whole, as large as the
// screen allows and centred (showAll), so the tip goes to stage units first.
public function bool PointerOnEnterButton(Canvas C, float PointerX, float PointerY)
{
    local float Scale;
    local float StageX;
    local float StageY;
    local float Left;
    local float Top;

    Scale = FMin(float(C.SizeX) / StageWidth, float(C.SizeY) / StageHeight);
    if (Scale <= 0.0)
    {
        return FALSE;
    }
    StageX = (PointerX - (float(C.SizeX) - StageWidth * Scale) / 2.0) / Scale;
    StageY = (PointerY - (float(C.SizeY) - StageHeight * Scale) / 2.0) / Scale;
    Left = EnterButtonX() + ButtonWiden * ButtonArtLeft;
    Top = ButtonY + ButtonYScale / 100.0 * ButtonArtTop;
    return StageX >= Left && StageX <= Left + ButtonWiden * ButtonArtWidth && StageY >= Top
        && StageY <= Top + ButtonYScale / 100.0 * ButtonArtHeight;
}

// The button's words are Mass Effect 2's own, from the mod's strings (src/tlk), so the game's language picks them and
// the movie's font draws every one of them. An empty string gets the English default, and the log says so.
public function ReadLabels()
{
    SystemText = string($74220025);
    OrbitText = string($74220026);
    ScanText = string($74220027);
    if (SystemText == "" || OrbitText == "" || ScanText == "")
    {
        LogInternal("Enter button: strings 74220025-74220027 gave '" $ SystemText $ "', '" $ OrbitText $ "', '"
            $ ScanText $ "': English stands in for each empty one", 'GalaxyMapNormandy');
    }
    if (SystemText == "")
    {
        SystemText = SystemLabel;
    }
    if (OrbitText == "")
    {
        OrbitText = OrbitLabel;
    }
    if (ScanText == "")
    {
        ScanText = ScanLabel;
    }
    RelayText = string($74220035);
    if (RelayText == "")
    {
        LogInternal("Enter button: string 74220035 gave nothing: English stands in", 'GalaxyMapNormandy');
        RelayText = RelayLabel;
    }
}

// A plain arrow pointer, tip at (X, Y): filled row by row, then outlined.
public function DrawArrow(Canvas C, float X, float Y, float Size)
{
    local float Row;
    local float Right;

    for (Row = 0.0; Row <= Size; Row += 1.0)
    {
        Right = Row;
        if (Row > 0.7 * Size)
        {
            Right = 0.7 * Size * (Size - Row) / (0.3 * Size);
        }
        C.Draw2DLine(X, Y + Row, X + Right, Y + Row, PointerFill);
    }
    C.Draw2DLine(X, Y, X, Y + Size, PointerOutline);
    C.Draw2DLine(X, Y, X + 0.7 * Size, Y + 0.7 * Size, PointerOutline);
    C.Draw2DLine(X + 0.7 * Size, Y + 0.7 * Size, X, Y + Size, PointerOutline);
}

// DrawHUD runs the HUD's debug-draw list only while bShowHUD is set; the map may have it off. DrawMap is registered on
// every tick of the open map, whatever the input device, and only Cleanup takes it off (with bShowHUD, if it was ours).
public function RegisterMapDraw(BioPlayerController PC)
{
    local BioHUD H;

    if (PC == None)
    {
        return;
    }
    H = BioHUD(PC.myHUD);
    if (H == None || (H == PointerHUD && H.IsDrawing(DrawMap)))
    {
        return;
    }
    UnregisterMapDraw();
    if (!H.IsDrawing(DrawMap))
    {
        H.ToggleDebugDraw(DrawMap);
    }
    if (!H.bShowHUD)
    {
        H.bShowHUD = TRUE;
        bShowHUDForcedByUs = TRUE;
    }
    PointerHUD = H;
}

public function UnregisterMapDraw()
{
    if (PointerHUD != None)
    {
        if (PointerHUD.IsDrawing(DrawMap))
        {
            PointerHUD.ToggleDebugDraw(DrawMap);
        }
        if (bShowHUDForcedByUs)
        {
            PointerHUD.bShowHUD = FALSE;
        }
    }
    bShowHUDForcedByUs = FALSE;
    PointerHUD = None;
}

// The relay's banners first, each stack noted where it ends on the lines object, emptied first (ClearStacks); then the
// mission lines, which hang under those stack ends; then live travel's plan mode and trip (Live.DrawMap); then the
// pointer over them, only while UpdatePointer runs (cluster and system view, the map's panel in focus).
public function DrawMap(BioHUD H)
{
    if (H.Canvas == None)
    {
        return;
    }
    if (Lines != None)
    {
        Lines.ClearStacks();
    }
    if (Relay != None)
    {
        SyncRelay();
        Relay.Draw(H.Canvas);
    }
    if (Lines != None)
    {
        Lines.DrawLines(H.Canvas);
    }
    if (Live != None)
    {
        Live.DrawMap(H.Canvas);
    }
    if (bPointerEngaged)
    {
        DrawPointer(H);
    }
}

// The only writer of MissionLink; each change logs one "Missions: link" line.
public function SetMissionLink(EMissionLink NewLink, string Why)
{
    local EMissionLink OldLink;

    if (NewLink == MissionLink)
    {
        return;
    }
    OldLink = MissionLink;
    MissionLink = NewLink;
    LogInternal("Missions: link " $ GetEnum(Enum'EMissionLink', OldLink) $ " -> " $ GetEnum(Enum'EMissionLink', NewLink)
        $ " (" $ Why $ ")", 'GalaxyMapNormandy');
}

// Once per director, at its first tick, map open or not: the full lines class by its path (the level route: the
// Normandy's GalaxyMapNormandy_NOR10.pcc carries it, and it is in memory whenever this director is), held from then on.
// Not found: ML_Missing, and every opening gets the plain lines object. The player's option is read here too, so
// bMissionLines says the truth before the first opening (ReadSettings reads it again at each opening).
public function LinesStartup(string Why)
{
    local Object Found;

    bMissionLines = Class'GalaxyMapNormandySettings'.static.IsMissionLinesOn();
    Found = FindObject(LinesClassPath, Class'Class');
    LinesClass = Class<GalaxyMapNormandyLinesBase>(Found);
    if (LinesClass == None)
    {
        SetMissionLink(EMissionLink.ML_Missing, (Found == None ? ("no class at " $ LinesClassPath)
            : (PathName(Found) $ " is not a GalaxyMapNormandyLinesBase"))
            $ ": no mission lines, the plain object stands in");
        return;
    }
    SetMissionLink(EMissionLink.ML_Level, Why $ ": " $ PathName(LinesClass));
}

// The only writer of RelayLink; each change logs one "Relay: link" line.
public function SetRelayLink(ERelayLink NewLink, string Why)
{
    local ERelayLink OldLink;

    if (NewLink == RelayLink)
    {
        return;
    }
    OldLink = RelayLink;
    RelayLink = NewLink;
    LogInternal("Relay: link " $ GetEnum(Enum'ERelayLink', OldLink) $ " -> " $ GetEnum(Enum'ERelayLink', NewLink)
        $ " (" $ Why $ ")", 'GalaxyMapNormandy');
}

// Once per director, at its first tick, map open or not: the relay's class by its path (the level route, as the lines':
// the director's own GalaxyMapNormandy_NOR10.pcc carries it, so it is in memory whenever this director is), held from
// then on. Not found: RL_Missing, no relay object is ever made, and the openings keep the game's relay travel.
public function RelayStartup(string Why)
{
    local Object Found;

    Found = FindObject(RelayClassPath, Class'Class');
    RelayClass = Class<GalaxyMapNormandyRelayBase>(Found);
    if (RelayClass == None)
    {
        SetRelayLink(ERelayLink.RL_Missing, (Found == None ? ("no class at " $ RelayClassPath)
            : (PathName(Found) $ " is not a GalaxyMapNormandyRelayBase")) $ ": no relay, the game's relay travel stays");
        return;
    }
    SetRelayLink(ERelayLink.RL_Level, Why $ ": " $ PathName(RelayClass));
}

// Right before each call into the relay: the map's facts it reads (the galaxy handler, the camera, the size setting).
// The relay has no tick, timer or delegate of its own, so the facts are exact at each call.
public function SyncRelay()
{
    if (Relay != None)
    {
        Relay.SetFacts(Handler, GalaxyCam, RelayScale());
    }
}

// Whether this opening draws the mission lines: the player's option on, the test knob off, the class found, and a map
// that did not open vanilla (at galaxy level: no relay, no gate in that opening).
public function bool LinesOn()
{
    return bMissionLines && !bMissionLinesForceOff && LinesClass != None && !bVanillaOpening;
}

// Why LinesOn says no, for the log.
public function string LinesOffWhy()
{
    if (!bMissionLines)
    {
        return "the player's option is off";
    }
    if (bMissionLinesForceOff)
    {
        return "bMissionLinesForceOff is set";
    }
    if (LinesClass == None)
    {
        return "no lines class (link " $ GetEnum(Enum'EMissionLink', MissionLink) $ ")";
    }
    return "a vanilla opening";
}

// Each active tick, right after the relay is made: the lines object of the class this opening wants (LinesOn: the full
// lines, else the plain base), made anew when the one held is of the other class, after the old one let go of its
// clips; the relay notes its stacks on it. Then the lines are held hidden for this tick: the trip, the departure or the
// edge can end the tick early, and only UpdateLines, after them, may let the lines show.
public function UpdateLinesClass()
{
    local Class<GalaxyMapNormandyLinesBase> Wanted;
    local bool bOn;

    bOn = LinesOn();
    Wanted = Class'GalaxyMapNormandyLinesBase';
    if (bOn)
    {
        Wanted = LinesClass;
    }
    if (Lines == None || Lines.Class != Wanted)
    {
        if (Lines != None)
        {
            Lines.ReleaseLines("the lines object is replaced");
        }
        Lines = new (self) Wanted;
        Lines.Init(self);
        LogInternal("Missions: " $ PathName(Lines)
            $ (bOn ? " draws the mission lines" : (" draws none: " $ LinesOffWhy())), 'GalaxyMapNormandy');
    }
    if (Relay != None)
    {
        Relay.Lines = Lines;
    }
    Lines.bWanted = FALSE;
    Lines.bMapSettled = FALSE;
}

// Each active tick that gets past the trip and the edge: the map's facts for the lines object, then its tick. The lines
// may show on the open, active map with no trip under way, and at the galaxy view while a relay trip waits there
// (RT_Galaxy); not in the relay trip's other steps, a departure from a dock (sent or playing) or the edge's way out,
// entry or landing. They still hide by themselves while the camera zooms or the map is paused. The map is calm, for a
// new look at the missions, with no zoom, no pause and no message box of the map's. RelayHostWorld: the viewed
// cluster's relay system while relays are on in this opening (the relay decides what shows under it), else -1.
public function UpdateLines(float DeltaTime)
{
    local int HostWorld;

    if (Lines == None)
    {
        return;
    }
    Lines.MapCam = GalaxyCam;
    Lines.MapPanel = Handler.oPanel;
    Lines.ViewedCluster = ViewedCluster();
    Lines.RelayHostWorld = -1;
    if (RelayWanted())
    {
        HostWorld = HostWorldOf(Lines.ViewedCluster);
        if (HostWorld > 0)
        {
            Lines.RelayHostWorld = HostWorld;
        }
    }
    // Live travel: no lines while a trip owns the map (the trip view, its wait included); no recheck while a trip is busy,
    // plan mode is on (routes are being planned) or the trip view is up.
    Lines.bWanted = (Trip == ERelayTrip.RT_None || Trip == ERelayTrip.RT_Galaxy) && Undock != EUndock.UD_Sent
        && Undock != EUndock.UD_Away && Edge != EEdge.EG_Leaving && Edge != EEdge.EG_Entering
        && Edge != EEdge.EG_Landing && (Live == None || Live.TripViewState() == 0);
    Lines.bMapSettled = !GalaxyCam.m_bPaused && GalaxyCam.m_fZoomTime == 0.0 && !Handler.m_bWaitingForMsgBox
        && !AutomationBlocked();
    Lines.TickLines(DeltaTime);
}

// The map paused or closed (Cleanup, on every inactive tick), the SFX package let go, or the director goes: the lines
// object has no map, may not show, and takes its clips off the map while the panel still runs (a second call does
// nothing there). The object itself stays, with what it last found lit, for the next opening.
public function DropLines(string Why)
{
    if (Lines == None)
    {
        return;
    }
    Lines.bWanted = FALSE;
    Lines.bMapSettled = FALSE;
    Lines.MapCam = None;
    Lines.MapPanel = None;
    Lines.ReleaseLines(Why);
}

// Pressing the left button selects what is highlighted (the native handler calls selectHighlightedGalaxy), which would
// zoom in at the start of every flight. Its static binding is blanked while the map is at cluster or system level.
public function TakeLeftButton(BioPlayerController PC)
{
    local BioPlayerInput Input;
    local int Idx;

    if (!bTakeLeftButton || bLeftBindTaken)
    {
        return;
    }
    Input = BioPlayerInput(PC.PlayerInput);
    if (Input == None)
    {
        return;
    }
    Idx = Input.StaticPCBinds.Find('Name', 'LeftMouseButton');
    if (Idx == -1)
    {
        return;
    }
    SavedLeftBind = Input.StaticPCBinds[Idx].Command;
    Input.StaticPCBinds[Idx].Command = "";
    BindInput = Input;
    bLeftBindTaken = TRUE;
}

public function RestoreLeftButton()
{
    local int Idx;

    if (bLeftBindTaken && BindInput != None)
    {
        Idx = BindInput.StaticPCBinds.Find('Name', 'LeftMouseButton');
        if (Idx != -1)
        {
            BindInput.StaticPCBinds[Idx].Command = SavedLeftBind;
        }
    }
    bLeftBindTaken = FALSE;
    BindInput = None;
}

public function bool GalaxyPanelHasFocus(BioPlayerController PC)
{
    local BioSFManager Manager;

    Manager = PC.GetScaleFormManager();
    return Manager != None && Handler.oPanel != None && Manager.m_FocusPanel == Handler.oPanel && !Handler.m_bWaitingForMsgBox;
}

// Outside cluster and system view: vanilla left button, no pointer.
public function ReleasePointer()
{
    RestoreLeftButton();
    bPointerEngaged = FALSE;
    SetMousePress(EMapPress.MP_None);
    bPointerActive = FALSE;
    bPointerPlaced = FALSE;
    PendingMouseX = 0.0;
    PendingMouseY = 0.0;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
    bPointerInButtonRect = FALSE;
    bHoverSoundDue = FALSE;
    bPointerOnPlanButton = FALSE;
    bPointerOnZoomButton = FALSE;
    if (Live != None)
    {
        Live.bPlanButtonHover = FALSE;
        Live.bZoomButtonHover = FALSE;
    }
    HideEnterButton(TRUE);
}

// Hides the label clips the map's own code stopped writing. The movie has a clip _root.PlanetName<i> for each slot i
// of m_pScaleformObjects, its first nTagCount entries: 0 the selected object, 1 the Normandy's place, 2 the highlighted
// object, 3 + k the object that shows row k of GalaxyMap_PlotPlanet (a mission name). At each change of level the game
// fills the slots and sends each clip its text, but it skips a clip whose object already holds a lower slot. A skipped
// clip keeps its old text, and the game still moves it onto its object every frame, on top of the lower clips. A
// cluster jump moves Active_World into the new cluster at galaxy level, so after it the Noveria row's clip still held
// its galaxy-level text, the last mission row of Horse Head Nebula: with Galaxy Map Trackers, "UNC: Hostile Takeover"
// from Fortuna, drawn over Pax (a player's report, 2026-12-13; a fresh map showed it right). Such a clip, 3 or more,
// shows nothing that the lower clip of its object does not, so it is hidden, as every clip is in a new movie. The game
// sends it again itself, and shows it, at a later change of level where no lower slot holds its object, slot 0
// included (into and out of planet view slot 0 still holds the planet, so that planet's clips wait for the change
// after). Slot 0 does not count here: the game does not send the row clips again when the selection moves, so a clip
// hidden for it would stay hidden. Clips 0 to 2 are left alone, and only _visible is touched: the movie's
// setSelectorState would also turn off the A and Y prompts. The slot array grows at each resume of the map, so it is
// read up to nTagCount (12 until the movie's Initialize, then the number of clips). A panel on its way out is left.
public function HideStaleLabels()
{
    local BioSFPanel Panel;
    local array<int> Firsts;
    local Actor Item;
    local string Path;
    local int Count;
    local int I;
    local int J;

    if (Handler == None || Handler.oPanel == None || Handler.oPanel.bToBeRemoved || GalaxyCam == None)
    {
        return;
    }
    Panel = Handler.oPanel;
    Count = Min(GalaxyCam.m_pScaleformObjects.Length, Panel.GetVariableInt("_root.nTagCount"));
    for (I = 1; I < Count; I++)
    {
        Item = GalaxyCam.m_pScaleformObjects[I];
        if (Item == None)
        {
            continue;
        }
        for (J = 0; J < Firsts.Length; J++)
        {
            if (GalaxyCam.m_pScaleformObjects[Firsts[J]] == Item)
            {
                break;
            }
        }
        if (J == Firsts.Length)
        {
            Firsts.AddItem(I);
            continue;
        }
        Path = "_root.PlanetName" $ I;
        if (I >= 3 && Panel.IsAvailable(Path) && Panel.GetVariableBool(Path $ "._visible"))
        {
            Panel.SetClipVisibility(Path, FALSE);
            LogInternal("Labels: hid " $ Path $ " ('" $ Panel.GetVariableString(Path $ ".PlanetTextSub.text")
                $ "'), a copy of PlanetName" $ Firsts[J] $ " on " $ Item.Tag, 'GalaxyMapNormandy');
        }
    }
}

// The movie's "you are here" marker (ship outline and ring, one clip) makes no sense next to a ship that flies, so it is
// hidden at cluster and system level (MapState 2 and 3) and shown at galaxy level and in planet view, as in the normal
// game. The movie keeps rewriting the clip's _visible and position but never touches its _alpha (100 in a new movie). The
// name label is another clip. Each opening of the map loads a new movie, so this runs every frame. Keep the oPanel check:
// SetVariableFloat has no null check of its own, and oPanel is what turns None when the game closes the movie.
public function UpdateLocationMarker(int MapState)
{
    local float Alpha;

    if (Handler == None)
    {
        Handler = FindGalaxyHandler(BioPlayerController(GetALocalPlayerController()));
        if (Handler == None)
        {
            return;
        }
    }
    Alpha = 100.0;
    if (MapState == 2 || MapState == 3 || (Live != None && Live.TripViewState() != 0))
    {
        Alpha = 0.0;
    }
    if (Handler.oPanel != None)
    {
        Handler.oPanel.SetVariableFloat("_root.LocationShip._alpha", Alpha);
    }
}

// Zooming in from galaxy level, the game aims the zoom and puts the cursor on m_pSelectedSystem, or on the cluster's first
// system when it is None, as it is at galaxy level. The ship starts on the cursor, so it showed on the first system even
// when the Normandy was at another one of that cluster. While the cluster that holds the Normandy is highlighted at galaxy
// level, this sets m_pSelectedSystem to the Normandy's system, so the game zooms to it; on any other cluster it is None
// again. The game lays the cluster out, then reads the system actor's location, so the actor has to be one of that
// cluster's: one of another cluster stays hidden at the origin, and the zoom flew there (Exodus Cluster, 2026-11-07, when
// the tag alone picked Strenuus' actor for Asgard). Tested live (2026-11-07): set by hand at galaxy level, the zoom flew
// to Strenuus, not Pax; with Strenuus' actor moved 170 units off at galaxy level, the zoom still flew to Strenuus.
public function SelectCurrentSystem()
{
    local Actor Wanted;

    if (IsNormandyCluster(GalaxyCam.m_pSelectedObject))
    {
        Wanted = SystemActor;
    }
    if (GalaxyCam.m_pSelectedSystem != Wanted)
    {
        GalaxyCam.m_pSelectedSystem = Wanted;
    }
}

// Whether Cluster is the map's actor of the cluster that holds the Normandy. Also brings SystemActor up to date: it is
// kept for one Active_World, and Cleanup clears them with the map level whose actors they hold.
public function bool IsNormandyCluster(Actor Cluster)
{
    local BioWorldInfo BioWorld;
    local int ActiveWorld;

    BioWorld = BioWorldInfo(WorldInfo);
    if (Cluster == None || BioWorld == None || BioWorld.GetGlobalVariables() == None)
    {
        return FALSE;
    }
    ActiveWorld = BioWorld.GetGlobalVariables().GetInt(13);
    if (!(string(Cluster.Tag) ~= ("Cluster" $ TwoDigits(ActiveWorld / 10000))))
    {
        return FALSE;
    }
    if (ActiveWorld != SystemWorld)
    {
        SystemWorld = ActiveWorld;
        SystemActor = FindSystemActor(ActiveWorld);
    }
    return TRUE;
}

// Plot int 13 (Active_World) is cluster * 10000 + system * 100 + planet. Those numbers are the Label of the cluster row
// (Cluster08) and of the system row (System02) in the galaxy map tables, which hold the DLC rows too (Asgard, row 2009,
// is Exodus Cluster's System02). The system row names its actor: an InterpActor of the map level named after the row's
// Name string id (Strenuus 135810, a DLC one may carry a suffix, 176126_243) and tagged with its Label. The game makes
// the system actors of a cluster when it builds that cluster: a cluster the map has not built yet has none. None when a
// row or the actor is missing.
public function InterpActor FindSystemActor(int ActiveWorld)
{
    local string RowSystemLabel;
    local string ActorName;
    local int NameRef;
    local InterpActor SystemItem;

    NameRef = SystemNameRef(ActiveWorld);
    if (NameRef == 0)
    {
        return None;
    }
    RowSystemLabel = "System" $ TwoDigits((ActiveWorld / 100) % 100);
    foreach DynamicActors(Class'InterpActor', SystemItem)
    {
        ActorName = string(SystemItem.Name);
        if (string(SystemItem.Tag) ~= RowSystemLabel && (ActorName == string(NameRef) || Left(ActorName, Len(string(NameRef)) + 1) == (string(NameRef) $ "_")))
        {
            return SystemItem;
        }
    }
    return None;
}

// The Name string id of ActiveWorld's system row in the galaxy map tables, 0 when the cluster row or the system row is
// missing.
public function int SystemNameRef(int ActiveWorld)
{
    local Bio2DA Systems;
    local string RowSystemLabel;
    local name Label;
    local int ClusterRow;
    local int Row;
    local int Cluster;
    local int NameRef;

    Systems = GalaxyCam.m_pSystemTable;
    if (Systems == None || (ActiveWorld / 100) % 100 == 0)
    {
        return 0;
    }
    ClusterRow = ClusterRowOf(ActiveWorld / 10000);
    RowSystemLabel = "System" $ TwoDigits((ActiveWorld / 100) % 100);
    for (Row = 0; ClusterRow >= 0 && Row < Systems.GetNumRows(); Row++)
    {
        if (Systems.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= RowSystemLabel
            && Systems.GetIntEntryIN(Row, 'Cluster', Cluster) && Cluster == ClusterRow)
        {
            if (Systems.GetIntEntryIN(Row, 'Name', NameRef))
            {
                return NameRef;
            }
            return 0;
        }
    }
    return 0;
}

// After a zoom into the Normandy's cluster, the cursor must sit on the Normandy's system, where the game laid it out. It
// does not when SelectCurrentSystem found no system (the game zoomed to the first one), when the layout put the system
// somewhere else (a map changed by another mod), or when the game did not use m_pSelectedSystem.
// Then the cursor and the ship go to the system at once, and the camera pans to it, as it follows the cursor: the first
// fix of this bug, which works whatever the game did. Tested live (2026-11-07) with SystemActor cleared at galaxy level:
// the zoom went to Pax, then the cursor and the ship moved to Strenuus. Without FindSystemActor's actor, the system is the
// one actor of the laid out cluster with its tag (System02): the other clusters' systems wait hidden. A hidden system is
// not a place to go to.
public function CheckZoomEnd()
{
    local Actor Wanted;
    local InterpActor Item;

    Wanted = SystemActor;
    if ((Wanted == None || Wanted.bHidden) && (SystemWorld / 100) % 100 != 0)
    {
        Wanted = None;
        foreach DynamicActors(Class'InterpActor', Item)
        {
            if (!Item.bHidden && string(Item.Tag) ~= ("System" $ TwoDigits((SystemWorld / 100) % 100)))
            {
                Wanted = Item;
                break;
            }
        }
    }
    if (Wanted == None || Wanted.bHidden || VSize(Ring.Location - Wanted.Location) <= 1.0)
    {
        return;
    }
    LogInternal("Zoom ended " $ VSize(Ring.Location - Wanted.Location) $ " units from the Normandy's system " $ Wanted.Name
        $ " (Active_World " $ SystemWorld $ "), cursor moved there", 'GalaxyMapNormandy');
    Ring.SetLocation(Wanted.Location);
    bPointerPlaced = FALSE;
    if (Ship != None)
    {
        Ship.SetLocation(Wanted.Location);
        LastShipLocation = Wanted.Location;
    }
}

// The trip through the relay, run on each tick of the open map before the ship. A press on the relay in system view
// (RelayPress) pulls the map out to galaxy view (RT_Rising, RiseChain). There, a pick of another cluster is the jump:
// on the first tick of the game's zoom into it, FireJump sends the map's own travel event (RT_Sent); its Kismet pauses
// the map for the undocking cutscene and the relay cinematic (RT_Away) and resumes it at galaxy level with the zoom's
// first half to run. A pick of the Normandy's own cluster, or Back (GalaxyBack), goes back to the relay. Either way the
// map then dives into system view of the cluster's relay system (RT_Diving, UpdateDive): the ship is parked beside the
// relay before the zoom into system view starts, and that zoom ends on it (RT_Landing, AimDive, Land). When the zoom
// cannot be aimed, system view settles first and the ship parks then (RT_Parking, Park). Anything unexpected ends the
// trip with the vanilla map where it is (SetTrip), never a trap. Returns TRUE when it has moved the map to another level
// in this tick.
public function bool UpdateTrip(float DeltaTime)
{
    local bool bZoomingIn;
    local bool bLevelChanged;

    // The first half of the game's zoom from galaxy level into the cluster under the cursor.
    bZoomingIn = GalaxyCam.m_nCurrentState == 1 && GalaxyCam.m_fZoomTime != 0.0 && GalaxyCam.m_bTransitionDown
        && GalaxyCam.m_bFirstStage;
    if (Trip != ERelayTrip.RT_None && Handler.oPanel != TripPanel)
    {
        SetTrip(ERelayTrip.RT_None, "the map opened again");
    }
    if (bBlurSkipDue)
    {
        RetryBlurSkip();
    }
    if (Trip == ERelayTrip.RT_Rising || Trip == ERelayTrip.RT_Diving || Trip == ERelayTrip.RT_Parking
        || Trip == ERelayTrip.RT_Landing)
    {
        TripTime += DeltaTime;
        if (TripTime > TripTimeout)
        {
            SetTrip(ERelayTrip.RT_None, "the watchdog: " $ TripTimeout $ " s of open map in " $ GetEnum(Enum'ERelayTrip', Trip));
        }
    }
    if (Trip == ERelayTrip.RT_Rising)
    {
        bLevelChanged = UpdateRise(DeltaTime);
    }
    else if (Trip == ERelayTrip.RT_Galaxy)
    {
        // Once per zoom, on its first tick: a zoom the travel has paused and resumed is not a new one.
        if (bZoomingIn && !bPrevZoomingIn)
        {
            if (GalaxyCam.m_pSelectedObject != None && GalaxyCam.m_pSelectedObject == OwnClusterActor())
            {
                SetTrip(ERelayTrip.RT_Diving, "the Normandy's own cluster picked");
            }
            else
            {
                FireJump(DeltaTime);
                if (Trip == ERelayTrip.RT_Galaxy)
                {
                    // No jump (no relay system known, a field missing): the game zooms into that cluster, vanilla.
                    SetTrip(ERelayTrip.RT_None, "no jump to " $ GalaxyCam.m_pSelectedObject);
                }
            }
        }
    }
    else if (Trip == ERelayTrip.RT_Sent)
    {
        TripTime += DeltaTime;
        if (JumpTravelDone())
        {
            // With no cutscene to play (undocked, cinematic off, no arrival event), the travel's Kismet pauses and resumes
            // the map within one frame: the director never sees it paused, and the zoom goes on unbroken.
            LogJumpBack();
            SetTrip(ERelayTrip.RT_Diving, "the travel ran within a frame");
        }
        else if (TripTime > JumpSentTimeout)
        {
            SetTrip(ERelayTrip.RT_None, "the map did not pause for the travel within " $ JumpSentTimeout $ " s");
        }
    }
    else if (Trip == ERelayTrip.RT_Away)
    {
        // The first active tick after the pause. It was the travel's pause when the travel's Kismet got to its end; a
        // pause of something else with the travel never run gets the plot back (SetTrip, RevertJump).
        if (JumpTravelDone() || JumpOldPrevious == JumpWorld)
        {
            LogJumpBack();
            SetTrip(ERelayTrip.RT_Diving, "the travel is over");
        }
        else
        {
            SetTrip(ERelayTrip.RT_None, "the map paused, but the travel did not run");
        }
    }
    if (Trip == ERelayTrip.RT_Diving)
    {
        bLevelChanged = UpdateDive(DeltaTime) || bLevelChanged;
    }
    else if (Trip == ERelayTrip.RT_Parking)
    {
        if (GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0 && !GalaxyCam.m_bPaused && Ship != None && Ring != None)
        {
            SetTrip(ERelayTrip.RT_None, Park() ? "parked" : "no spot to park at");
        }
        else if (GalaxyCam.m_nCurrentState != 3)
        {
            SetTrip(ERelayTrip.RT_None, "the map left system view before the parking");
        }
    }
    else if (Trip == ERelayTrip.RT_Landing)
    {
        // The first settled tick: the camera's own tick of the last frame ended the aimed zoom. A Kismet pause in the
        // zoom keeps the trip, as for the parking: the ship comes back on the cursor after the Resume, then this lands.
        // An Esc of that frame has landed already (TakeBackClose).
        if (LandingDue())
        {
            Land();
        }
        else if (GalaxyCam.m_nCurrentState != 3)
        {
            SetTrip(ERelayTrip.RT_None, "the map left system view before the landing");
        }
    }
    bPrevZoomingIn = bZoomingIn;
    return bLevelChanged;
}

// The pull-out from system view to galaxy view. With RiseMode 1 the map's own zoom out of system view runs first (its
// first half, at system level, with its blur); RiseChain cuts the rest when that half is about to end, before a frame of
// cluster view. Then the galaxy half of the zoom runs, and the trip waits at galaxy level once it has settled.
public function bool UpdateRise(float DeltaTime)
{
    if (GalaxyCam.m_nCurrentState == 3)
    {
        if (GalaxyCam.m_fZoomTime == 0.0 || GalaxyCam.m_bTransitionDown || !GalaxyCam.m_bFirstStage)
        {
            SetTrip(ERelayTrip.RT_None, "the zoom out of system view did not start");
            return FALSE;
        }
        if (GalaxyCam.m_fZoomTime <= FMax(RiseChainAt, 2.0 * DeltaTime))
        {
            return RiseChain(DeltaTime);
        }
        return FALSE;
    }
    if (GalaxyCam.m_nCurrentState == 1)
    {
        // The galaxy half of the zoom runs: PromoteRise moves the trip on once it has settled.
        return FALSE;
    }
    SetTrip(ERelayTrip.RT_None, "the pull-out stopped at level " $ GalaxyCam.m_nCurrentState);
    return FALSE;
}

// The pull-out is at galaxy view once its zoom has settled, or once a pick made in its first settled frame has started
// the zoom into a cluster. The camera settles in its own tick, after the director's, so the input of the next frame
// comes before the director sees it: this runs at the top of the tick, before the sink's command, so a Back or a pick
// of that frame is taken as at galaxy view (GalaxyBack; UpdateTrip's RT_Galaxy branch, on the zoom's first tick). Not in
// UpdateRise: UpdateTrip would skip its RT_Galaxy branch on that tick, then miss the zoom's first tick.
public function PromoteRise()
{
    if (Trip == ERelayTrip.RT_Rising && GalaxyCam.m_nCurrentState == 1
        && (GalaxyCam.m_fZoomTime == 0.0 || (GalaxyCam.m_bTransitionDown && GalaxyCam.m_bFirstStage)))
    {
        SetTrip(ERelayTrip.RT_Galaxy, "at galaxy level");
    }
}

// The camera's zoom from system view to galaxy view, cut down to its last half, in one tick: the end of the zoom out of
// system view, the end of its half at cluster level, then the end of the first half of the zoom out of cluster view
// (CamStep), so the game's own camera tick of this frame shows galaxy level already. The cursor lands on the Normandy's
// cluster, the system on its relay system.
public function bool RiseChain(float DeltaTime)
{
    local Actor Own;
    local int HostWorld;

    Own = OwnClusterActor();
    HostWorld = HostWorldOf(BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) / 10000);
    if (Own == None)
    {
        SetTrip(ERelayTrip.RT_None, "no live actor of the Normandy's cluster for the pull-out");
        return FALSE;
    }
    GalaxyCam.m_pSelectedCluster = Own;
    GalaxyCam.m_pSelectedSystem = FindSystemActor(HostWorld);
    if (GalaxyCam.m_nCurrentState == 3)
    {
        CamStep(TRUE, FALSE, DeltaTime);
    }
    if (GalaxyCam.m_nCurrentState == 2 && GalaxyCam.m_fZoomTime != 0.0)
    {
        CamStep(FALSE, FALSE, DeltaTime);
    }
    if (GalaxyCam.m_nCurrentState == 2)
    {
        CamStep(TRUE, FALSE, DeltaTime);
    }
    LogInternal("Relay: pull-out cut to level " $ GalaxyCam.m_nCurrentState $ ", zoom " $ GalaxyCam.m_fZoomTime
        $ ", cursor on " $ GalaxyCam.m_pSelectedObject, 'GalaxyMapNormandy');
    if (GalaxyCam.m_nCurrentState != 1)
    {
        SetTrip(ERelayTrip.RT_None, "the camera did not reach galaxy level");
    }
    else
    {
        UpdateLocationMarker(1);
    }
    return TRUE;
}

// From wherever the map is (galaxy level, settled or in the zoom's first half; cluster level) into the zoom into system
// view of the cluster's relay system, in one tick, as RiseChain in reverse: the game's own camera tick of this frame,
// which comes after the director's, already draws system level, with no frame of cluster view. DS_ToCluster gets to
// cluster level: the rest of a zoom's galaxy half is cut (EndGalaxyZoom), or a settled galaxy view starts one (CamStep,
// the Normandy's cluster selected), with the map's ClusterTransition event held off when its Kismet would start nothing
// (StepToCluster; with no enabled event the step fires nothing, and the dive goes on as after a held one). With DiveMode
// 1 the game's galaxy half runs first and is cut DiveChainAt before its end. DS_ToSystem, in the same tick, ends the
// zoom at cluster level, selects the relay system's live actor, starts the zoom into it and aims that zoom at the ship
// parked beside the relay (AimDive, RT_Landing). DS_WaitResume runs only when the cluster's event runs (or the cut found
// no relay system): it waits for the event's pause, for the map's Resume, whose rebuild of the map's actors is then
// done (DiveResumed, against the count noted at galaxy level before the step), or DiveClusterTime, then DS_ToSystem goes
// on from cluster view. Inactive ticks are counted by TripInactive. After a held
// step, every stop at cluster view fires the held event late (FireClusterEvent), as the game's own step would have, and
// returns TRUE so LevelChanged runs in the tick of the level change.
public function bool UpdateDive(float DeltaTime)
{
    local Actor Own;
    local Actor Host;
    local int HostWorld;
    local bool bHalf;
    local bool bHeld;
    local bool bChained;
    local string Why;
    local EClusterStep Step;

    if (DiveStep == EDiveStep.DS_ToCluster)
    {
        // An arrival event of the jump may have set the highlight during the travel.
        KeepHighlight();
        if (GalaxyCam.m_nCurrentState == 1)
        {
            // Before any step of this tick, and on each tick DiveMode 1 waits here, so a step the game's own camera
            // makes after this tick also finds the count from before it.
            NoteDiveResume();
            bHalf = GalaxyCam.m_fZoomTime != 0.0 && GalaxyCam.m_bTransitionDown && GalaxyCam.m_bFirstStage;
            if (!bHalf && GalaxyCam.m_fZoomTime != 0.0)
            {
                // Another zoom at galaxy level: wait for it to end.
                return FALSE;
            }
            // DiveMode 1: the game's galaxy half runs until it is about to end (the camera ends a half only when
            // m_fZoomTime is no more than its frame time, so the cut comes before the game's own end). After the relay
            // cinematic (RT_Away) the cut comes at once: Mass Effect 2 shows no galaxy frame after its movie.
            if (bHalf && DiveMode == 1 && DiveFrom != ERelayTrip.RT_Away
                && GalaxyCam.m_fZoomTime > FMax(DiveChainAt, 2.0 * DeltaTime))
            {
                return FALSE;
            }
            // The game's zoom started a blur Matinee of 1.09 s that would peak over the zoom into system view. After the
            // relay cinematic it was skipped when the map paused (TripInactive).
            if (bHalf && DiveMode != 1 && DiveFrom != ERelayTrip.RT_Away)
            {
                StartBlurSkip();
            }
            if (!bHalf)
            {
                Own = OwnClusterActor();
                if (Own == None)
                {
                    SetTrip(ERelayTrip.RT_None, "no live actor of the Normandy's cluster for the dive");
                    return FALSE;
                }
                GalaxyCam.m_pSelectedObject = Own;
            }
            if (!StepToCluster(bHalf, DeltaTime, Step))
            {
                if (bHalf)
                {
                    // The zoom goes on (EndGalaxyZoom logged it); the next tick finds it at cluster level.
                    return FALSE;
                }
                SetTrip(ERelayTrip.RT_None, "the dive did not reach cluster level");
                return TRUE;
            }
            UpdateLocationMarker(2);
            // HostActorAt's answer of this tick may be from galaxy level.
            HostTick = 0;
            HostActor = None;
            if (Step == EClusterStep.CS_Runs)
            {
                SetDiveStep(EDiveStep.DS_WaitResume);
                return TRUE;
            }
            bHeld = Step == EClusterStep.CS_Held;
            SetDiveStep(EDiveStep.DS_ToSystem);
            bChained = TRUE;
        }
        else if (GalaxyCam.m_nCurrentState == 2)
        {
            // The game's own camera tick ended the galaxy half (a long frame with DiveMode 1): its event ran. The count
            // noted on the last tick at galaxy level is from before that step (none on the dive's first tick).
            SetDiveStep(EDiveStep.DS_WaitResume);
        }
        else
        {
            SetTrip(ERelayTrip.RT_None, "the dive started at level " $ GalaxyCam.m_nCurrentState);
            return FALSE;
        }
    }
    if (DiveStep == EDiveStep.DS_WaitResume)
    {
        if (!bDivePaused && !DiveResumed())
        {
            DiveWait += DeltaTime;
            if (DiveWait < DiveClusterTime)
            {
                return FALSE;
            }
        }
        SetDiveStep(EDiveStep.DS_ToSystem);
    }
    if (GalaxyCam.m_nCurrentState != 2)
    {
        SetTrip(ERelayTrip.RT_None, "the dive left cluster level (level " $ GalaxyCam.m_nCurrentState $ ")");
        return FALSE;
    }
    if (GalaxyCam.m_fZoomTime != 0.0)
    {
        if (GalaxyCam.m_bFirstStage)
        {
            // A zoom out of cluster level: not ours.
            if (bHeld)
            {
                FireClusterEvent("another zoom runs at cluster level");
            }
            SetTrip(ERelayTrip.RT_None, "another zoom runs at cluster level");
            return bChained;
        }
        CamStep(FALSE, TRUE, DeltaTime);
        if (GalaxyCam.m_nCurrentState != 2 || GalaxyCam.m_fZoomTime != 0.0)
        {
            if (bHeld && GalaxyCam.m_nCurrentState == 2)
            {
                FireClusterEvent("the zoom into cluster level did not end");
            }
            SetTrip(ERelayTrip.RT_None, "the zoom into cluster level did not end");
            return TRUE;
        }
    }
    HostTick = 0;
    HostActor = None;
    Host = HostActorAt();
    if (Host == None)
    {
        if (bChained)
        {
            // The systems may not be shown yet in the tick of the cut. The map is at cluster view now, so a held event runs
            // there as the game's own step would have run it, and the dive waits for its Resume (with no event, for
            // DiveClusterTime), then looks again.
            LogInternal("Relay: no relay system shown at the cut; the dive waits at cluster view", 'GalaxyMapNormandy');
            NoteDiveResume();
            if (bHeld)
            {
                FireClusterEvent("no relay system shown at the cut");
            }
            SetDiveStep(EDiveStep.DS_WaitResume);
            return TRUE;
        }
        SetTrip(ERelayTrip.RT_None, "no relay system at cluster " $ ViewedCluster() $ ": the dive stops at cluster view");
        return TRUE;
    }
    HostWorld = HostWorldOf(ViewedCluster());
    // Docked, or after a landing, the camera's Active_World holds a planet; the zoom into the system it is in would
    // count as a travel there (SystemTransition). Put back from int 13 at the landing and on every way out (SetTrip).
    if (GalaxyCam.m_nActiveWorld % 100 != 0 && GalaxyCam.m_nActiveWorld / 100 * 100 == HostWorld)
    {
        GalaxyCam.m_nActiveWorld = HostWorld;
        bActiveWorldMoved = TRUE;
    }
    // The zoom into any other system than the camera's would be a second travel (SystemTransition). It happens when the
    // relay system HostActorAt found is not the one the jump went to: another mod's cluster whose lowest system in the
    // tables is hidden. The map stays at cluster view, settled, and the player picks from there.
    if (HostWorld / 100 != GalaxyCam.m_nActiveWorld / 100)
    {
        if (bHeld)
        {
            FireClusterEvent("the relay system is not the Normandy's system");
        }
        SetTrip(ERelayTrip.RT_None, "relay system is not the Normandy's system (Active_World " $ HostWorld
            $ ", the camera's " $ GalaxyCam.m_nActiveWorld $ "): the dive stops at cluster view");
        return bChained;
    }
    KeepHighlight();
    GalaxyCam.m_pSelectedObject = Host;
    CamStep(TRUE, TRUE, DeltaTime);
    LogInternal("Relay: dive into " $ Host $ " (Active_World " $ HostWorld $ "), level " $ GalaxyCam.m_nCurrentState
        $ ", zoom " $ GalaxyCam.m_fZoomTime, 'GalaxyMapNormandy');
    if (GalaxyCam.m_nCurrentState != 3)
    {
        if (bHeld && GalaxyCam.m_nCurrentState == 2)
        {
            FireClusterEvent("the dive did not reach system level");
        }
        SetTrip(ERelayTrip.RT_None, "the dive did not reach system level");
        return TRUE;
    }
    if (AimDive(Why))
    {
        // No level change to report: the ship, the cursor and the marker are already set for system level, and the rest
        // of this tick runs there (the relay, the gate, the ship's snap onto the cursor).
        SetTrip(ERelayTrip.RT_Landing, "parked beside the relay, the zoom into system view aimed there");
        UpdateLocationMarker(3);
        HostTick = 0;
        HostActor = None;
        return FALSE;
    }
    LogInternal("Relay: the zoom into system view is not aimed: " $ Why, 'GalaxyMapNormandy');
    SetTrip(ERelayTrip.RT_Parking, "in the relay system");
    return TRUE;
}

// The map's step from galaxy level into cluster level (bEndZoom: the rest of a galaxy half cut, EndGalaxyZoom; else the
// start of one from a settled galaxy view, CamStep). The game's native step fires the map's ClusterTransition event
// (BIOA_NOR10_03_DSG), whose Kismet pauses the map, runs TransitionEvents' Cluster branch and resumes it, rebuilding the
// map's actors. When that Kismet would start nothing (ClusterEventIdle) and bHoldClusterEvent is on, the event is
// disabled for the length of the step only, so it is never queued and the dive does not wait at cluster view. This is
// the only writer of the event's bEnabled: FALSE only when it was TRUE and the hold applies, then TRUE again right after
// the one synchronous native call, with no return, loop or latent call between the two writes, so no frame, save, pause
// or close ever sees it changed. A held step then sets m_nExitMap to -1, as the skipped Resume (BuildGalaxy) sets it
// on every cluster entry. With no event, or a disabled one, there is nothing to hold: the game's own step fires nothing
// either (native FireEvt stops at the first event of the class, enabled or not), no Resume runs, and m_nExitMap stays
// as it is. Step: what the event did (EClusterStep). FALSE when the map did not get to cluster level. Two safety nets:
// an event that fired although held, and a conditional that BuildCluster turned true (the director then fires the event
// itself, as FireJump does for SystemTransition); both take the wait at cluster view.
public function bool StepToCluster(bool bEndZoom, float DeltaTime, out EClusterStep Step)
{
    local BioSeqEvt_GalaxyMap Evt;
    local int Conditional;
    local int Param;
    local int Count;
    local string Why;
    local bool bIdle;
    local bool bHold;
    local bool bWrote;
    local bool bOk;

    Step = EClusterStep.CS_Runs;
    bIdle = ClusterEventIdle(Evt, Conditional, Param, Why);
    bHold = bHoldClusterEvent && bIdle;
    if (bHold && Evt != None && Evt.bEnabled)
    {
        Count = Evt.TriggerCount;
        Evt.bEnabled = FALSE;
        bWrote = TRUE;
    }
    if (bEndZoom)
    {
        bOk = EndGalaxyZoom(DeltaTime);
    }
    else
    {
        CamStep(TRUE, TRUE, DeltaTime);
        bOk = GalaxyCam.m_nCurrentState == 2;
    }
    if (bWrote)
    {
        Evt.bEnabled = TRUE;
    }
    if (!bOk)
    {
        return FALSE;
    }
    if (!bHold)
    {
        LogInternal("Dive: ClusterTransition runs (" $ (bHoldClusterEvent ? Why : "bHoldClusterEvent is off") $ ")",
            'GalaxyMapNormandy');
        return TRUE;
    }
    if (!bWrote)
    {
        LogInternal("Dive: ClusterTransition not held (" $ Why $ "): the step fires nothing", 'GalaxyMapNormandy');
        Step = EClusterStep.CS_NoEvent;
        return TRUE;
    }
    if (Evt.TriggerCount != Count)
    {
        LogInternal("Dive: ClusterTransition fired although held (TriggerCount " $ Count $ " -> " $ Evt.TriggerCount
            $ "): the dive waits at cluster view", 'GalaxyMapNormandy');
        return TRUE;
    }
    if (Conditional >= 0 && BioWorldInfo(WorldInfo).CheckConditional(Conditional, Param))
    {
        if (FireClusterEvent("conditional " $ Conditional $ " turned true at cluster level"))
        {
            return TRUE;
        }
    }
    if (GalaxyCam.m_nExitMap != -1)
    {
        LogInternal("Dive: exit map " $ GalaxyCam.m_nExitMap $ " -> -1, as the map's Resume (BuildGalaxy) would set it",
            'GalaxyMapNormandy');
        GalaxyCam.m_nExitMap = -1;
    }
    LogInternal("Dive: ClusterTransition held (TriggerCount " $ Evt.TriggerCount $ ", bEnabled back to " $ Evt.bEnabled
        $ ")", 'GalaxyMapNormandy');
    Step = EClusterStep.CS_Held;
    return TRUE;
}

// Whether the map's ClusterTransition event would start nothing now, read only. TRUE with no event (the game fires
// nothing either) or a disabled one. Otherwise its whole chain has to be the game's, op by op with each link and input,
// as found in LE1CP's BIOA_NOR10_03_DSG (read offline 2026-11-25; the base game's copy has the same chain): the event's
// one link to SeqAct_Gate_4, then BioSeqAct_PauseGalaxyMap_3 (Pause), BioSeqAct_BioToggleCinematicMode_5 (Enable),
// SeqAct_Log_2 and SeqAct_Log_6, TransitionEvents' Cluster input (SeqEvent_SequenceActivated_0) to
// BioSeqAct_PMCheckConditional_3, whose False output goes only to SeqAct_FinishSequence ops, the sequence's output for
// each of them only to BioSeqAct_BioToggleCinematicMode_7 (Disable), then BioSeqAct_PauseGalaxyMap_6 (Resume) with no
// link out. Another mod's op spliced in anywhere, or another event fired first, makes it FALSE, and the event runs as
// vanilla. Last, the conditional the game's op checks (1064, "SP114 - entered Armstrong cluster") has to be false: true,
// the Cluster branch plays Hackett's call. Conditional and Param: the op's, -1 when the chain was not read that far.
// Why: the reason it is FALSE (or what made it TRUE), for the log. ClusterEvent keeps the event found, for the trace.
public function bool ClusterEventIdle(out BioSeqEvt_GalaxyMap Evt, out int Conditional, out int Param, out string Why)
{
    local SequenceOp Gate;
    local SequenceOp PauseOp;
    local SequenceOp CinematicOn;
    local SequenceOp LogCluster;
    local SequenceOp LogViewing;
    local SequenceOp CinematicOff;
    local SequenceOp ResumeOp;
    local Sequence Events;
    local SeqEvent_SequenceActivated Entry;
    local BioSeqAct_PMCheckConditional Check;
    local SeqAct_FinishSequence Finish;
    local int Index;
    local int FalseOut;
    local int Output;
    local int Found;

    Conditional = -1;
    Param = 0;
    Evt = FindMapEvent("ClusterTransition");
    ClusterEvent = Evt;
    if (Evt == None)
    {
        Why = "no ClusterTransition event";
        return TRUE;
    }
    if (!Evt.bEnabled)
    {
        Why = "the event is disabled";
        return TRUE;
    }
    Gate = MapOp("SeqAct_Gate_4", Class'SeqAct_Gate');
    PauseOp = MapOp("BioSeqAct_PauseGalaxyMap_3", Class'BioSeqAct_PauseGalaxyMap');
    CinematicOn = MapOp("BioSeqAct_BioToggleCinematicMode_5", Class'BioSeqAct_BioToggleCinematicMode');
    LogCluster = MapOp("SeqAct_Log_2", Class'SeqAct_Log');
    LogViewing = MapOp("SeqAct_Log_6", Class'SeqAct_Log');
    Events = Sequence(MapOp("TransitionEvents", Class'Sequence'));
    CinematicOff = MapOp("BioSeqAct_BioToggleCinematicMode_7", Class'BioSeqAct_BioToggleCinematicMode');
    ResumeOp = MapOp("BioSeqAct_PauseGalaxyMap_6", Class'BioSeqAct_PauseGalaxyMap');
    Entry = SeqEvent_SequenceActivated(FindObject(GalaxyMapPath $ "TransitionEvents.SeqEvent_SequenceActivated_0",
        Class'SeqEvent_SequenceActivated'));
    if (Gate == None || PauseOp == None || CinematicOn == None || LogCluster == None || LogViewing == None
        || Events == None || CinematicOff == None || ResumeOp == None || Entry == None)
    {
        Why = "an op of the game's ClusterTransition chain is missing";
        return FALSE;
    }
    if (!LinksOnlyTo(Evt, Gate, 0) || !LinksOnlyTo(Gate, PauseOp, 0) || !LinksOnlyTo(PauseOp, CinematicOn, 0)
        || !LinksOnlyTo(CinematicOn, LogCluster, 0) || !LinksOnlyTo(LogCluster, LogViewing, 0)
        || !LinksOnlyTo(LogViewing, Events, 0))
    {
        Why = "the event's chain from SeqAct_Gate_4 to TransitionEvents is not the game's";
        return FALSE;
    }
    if (Events.InputLinks.Length == 0 || Events.InputLinks[0].LinkedOp != Entry || Entry.ParentSequence != Events
        || !(Entry.InputLabel ~= "Cluster") || Entry.OutputLinks.Length != 1 || Entry.OutputLinks[0].Links.Length != 1
        || Entry.OutputLinks[0].Links[0].InputLinkIdx != 0)
    {
        Why = "TransitionEvents' Cluster input is not the game's";
        return FALSE;
    }
    Check = BioSeqAct_PMCheckConditional(Entry.OutputLinks[0].Links[0].LinkedOp);
    FalseOut = -1;
    if (Check != None && Check.ParentSequence == Events && Check.OutputLinks.Length == 2)
    {
        for (Output = 0; Output < 2; Output++)
        {
            if (Check.OutputLinks[Output].LinkDesc ~= "False")
            {
                FalseOut = Output;
            }
        }
    }
    if (FalseOut == -1 || Check.OutputLinks[FalseOut].Links.Length == 0)
    {
        Why = "the Cluster branch's check is not the game's";
        return FALSE;
    }
    for (Index = 0; Index < Check.OutputLinks[FalseOut].Links.Length; Index++)
    {
        Finish = SeqAct_FinishSequence(Check.OutputLinks[FalseOut].Links[Index].LinkedOp);
        if (Finish == None || Finish.ParentSequence != Events)
        {
            Why = "the Cluster branch's False output is not the game's";
            return FALSE;
        }
        Found = -1;
        for (Output = 0; Output < Events.OutputLinks.Length && Found == -1; Output++)
        {
            if (Events.OutputLinks[Output].LinkedOp == Finish || Events.OutputLinks[Output].LinkDesc == Finish.OutputLabel)
            {
                Found = Output;
            }
        }
        if (Found == -1 || Events.OutputLinks[Found].Links.Length != 1
            || Events.OutputLinks[Found].Links[0].LinkedOp != CinematicOff
            || Events.OutputLinks[Found].Links[0].InputLinkIdx != 1)
        {
            Why = "TransitionEvents' " $ Finish.OutputLabel $ " output is not the game's";
            return FALSE;
        }
    }
    if (!LinksOnlyTo(CinematicOff, ResumeOp, 1))
    {
        Why = "the chain after TransitionEvents is not the game's";
        return FALSE;
    }
    for (Output = 0; Output < ResumeOp.OutputLinks.Length; Output++)
    {
        if (ResumeOp.OutputLinks[Output].Links.Length != 0)
        {
            Why = "the map's Resume (BioSeqAct_PauseGalaxyMap_6) links on to another op";
            return FALSE;
        }
    }
    Conditional = Check.m_nIndex;
    Param = Check.Param;
    if (BioWorldInfo(WorldInfo).CheckConditional(Conditional, Param))
    {
        Why = "conditional " $ Conditional $ " is true: the cluster's event plays";
        return FALSE;
    }
    Why = "";
    return TRUE;
}

// An op of the map's Kismet sequence (GalaxyMapPath), by name and class; None when there is no such op.
public function SequenceOp MapOp(string OpName, Class OpClass)
{
    return SequenceOp(FindObject(GalaxyMapPath $ OpName, OpClass));
}

// Op's outputs hold one link in all, to Target's input InputIndex. An output with no link starts nothing, so it does
// not count.
public function bool LinksOnlyTo(SequenceOp Op, SequenceOp Target, int InputIndex)
{
    local int Output;
    local int Links;
    local bool bFound;

    if (Op == None || Target == None)
    {
        return FALSE;
    }
    for (Output = 0; Output < Op.OutputLinks.Length; Output++)
    {
        Links += Op.OutputLinks[Output].Links.Length;
        if (Op.OutputLinks[Output].Links.Length == 1 && Op.OutputLinks[Output].Links[0].LinkedOp == Target
            && Op.OutputLinks[Output].Links[0].InputLinkIdx == InputIndex)
        {
            bFound = TRUE;
        }
    }
    return bFound && Links == 1;
}

// Fires the map's ClusterTransition event from the director, as the game's own step into cluster level would have: after
// a held step that ends with the map at cluster view, or when its conditional turned true there. Found again here, never
// kept. As native code does before it fires a map event (and FireJump for SystemTransition), bPlayersOnly is cleared
// first; the native step that was held cleared it already. TRUE when the event started; each outcome logs one line.
public function bool FireClusterEvent(string Why)
{
    local BioSeqEvt_GalaxyMap Evt;
    local Pawn Player;

    Evt = FindMapEvent("ClusterTransition");
    if (GetALocalPlayerController() != None)
    {
        Player = GetALocalPlayerController().Pawn;
    }
    if (Evt != None && Player != None)
    {
        WorldInfo.bPlayersOnly = FALSE;
        if (Evt.CheckActivate(Player, Player))
        {
            LogInternal("Dive: " $ Why $ ": ClusterTransition started by the director", 'GalaxyMapNormandy');
            return TRUE;
        }
    }
    LogInternal("Dive: " $ Why $ ", but ClusterTransition could not be started ("
        $ (Evt == None ? "no event" : (Player == None ? "no player pawn" : "the event refused")) $ ")",
        'GalaxyMapNormandy');
    return FALSE;
}

// How many times the map's Resume op has run: BioSeqAct_PauseGalaxyMap_6 ("Resume Galaxy Map"), where every chain of
// the map's Kismet that pauses the map resumes it (ClusterTransition's through BioSeqAct_BioToggleCinematicMode_7,
// Hackett's call through SequenceReference_1). ActivateCount is the engine's own count: the Kismet loop adds one each
// time it activates an op, right before the op's native Activated, which for this op's Resume input turns the map's
// game mode back on and rebuilds the map's actors, in the same call (both read in the game's exe, 2026-11-25). The
// map's actors themselves cannot tell: the rebuild keeps the same cluster, system and planet actors (a live read before
// and after a Resume, 2026-11-25), so a noted actor is never destroyed. -1 with no such op (another mod's map).
public function int ResumeCount()
{
    local SequenceOp ResumeOp;

    ResumeOp = MapOp("BioSeqAct_PauseGalaxyMap_6", Class'BioSeqAct_PauseGalaxyMap');
    if (ResumeOp == None)
    {
        return -1;
    }
    return ResumeOp.ActivateCount;
}

// Notes the Resume op's count before a step or a fire that may start the cluster's event: on each DS_ToCluster tick at
// galaxy level, before any step, and before the late fire after a held step.
public function NoteDiveResume()
{
    DiveResumeCount = ResumeCount();
}

// The map's Resume has run since NoteDiveResume, so its rebuild is done and the dive can go on from cluster view. FALSE
// when no count was noted (the wait then lasts DiveClusterTime at most). The game's own chain with its conditional
// false runs, Resume included, before the director's next tick (the Kismet logs of 2026-11-25: the event in the
// director's tick, the whole chain within 8 ms, and the next tick finds the map active again after the chain's pause),
// so that wait ends on the first tick at cluster view.
public function bool DiveResumed()
{
    local int Count;

    if (DiveResumeCount < 0)
    {
        return FALSE;
    }
    Count = ResumeCount();
    if (Count <= DiveResumeCount)
    {
        return FALSE;
    }
    LogInternal("Dive: the map's Resume ran (BioSeqAct_PauseGalaxyMap_6 count " $ DiveResumeCount $ " -> " $ Count
        $ "), its rebuild of the map's actors is done", 'GalaxyMapNormandy');
    return TRUE;
}

// Every zoom start clears the map's highlighted world (m_nHighlightWorld), which an arrival event may have just set (the
// Hercules quest's 110301): kept before each zoom the dive starts, and put back at the parking if the map has none then.
public function KeepHighlight()
{
    if (GalaxyCam.m_nHighlightWorld != 0)
    {
        SavedHighlight = GalaxyCam.m_nHighlightWorld;
    }
}

// The parking spot beside the relay, outside its hover radius, off the star and outside every planet's selection
// radius, and within Limit of the star (ParkClear). Limit is the map's own cursor reach (1.2 times TrueOrbit: where the
// cursor can go while the edge is down) and ParkEdgeMargin widest orbits inside the edge's circle (EdgeShare -
// ParkEdgeMargin times ShownOrbit), so the edge never takes the ship out on arrival. First ParkDistance across the
// relay's bearing, stepped ParkStep toward the star, 12 tries. None clear (a small system, a big relay: every step is
// ParkDistance off the relay's line, past the limit): ParkSwingShare hover radii from the relay, just outside the hover
// radius, swung from across toward the star ParkSwingStep degrees a try, up to 180, so the ship stays by the relay (at
// ParkDistance the swing would put it beside the star). Still none: on the relay's line, on the star's side, just
// outside the hover radius (behind the star when that spot is within the star's selection radius), within the limit;
// logged NOT CLEAR when even that fails. The distances, the hover radius and the step follow the relay's size
// (RelayScale): a bigger relay parks the ship farther out. Place: the spot; Spot: the relay's. Writes nothing (RelaySpot
// keeps its own cache); FALSE, logged, when there is no relay spot or no centre.
public function bool ParkSpot(out Vector Place, out Vector Spot)
{
    local Vector Centre;
    local Vector Across;
    local Vector Spot0;
    local Vector Unit;
    local Vector X;
    local Vector Y;
    local Vector Z;
    local float Limit;
    local float Hover;
    local float Keep;
    local float Along;
    local float Angle;
    local float Nearest;
    local string How;
    local int Try;
    local int Swing;
    local bool bClear;

    if (!RelaySpot(Spot) || GalaxyCam.m_pCenterObject == None)
    {
        LogInternal("Relay: no spot to park at", 'GalaxyMapNormandy');
        return FALSE;
    }
    Centre = GalaxyCam.m_pCenterObject.Location;
    PlaneAxes(X, Y, Z);
    Spot0 = Spot - Centre;
    Spot0 -= Z * (Spot0 Dot Z);
    Unit = Normal(Spot0);
    Across = Normal(Z Cross Spot0) * ParkSide;
    Limit = FMin(1.2 * TrueOrbit(), (EdgeShare - ParkEdgeMargin) * ShownOrbit());
    Hover = HoverRadius * RelayScale();
    for (Try = 0; Try < 12 && !bClear; Try++)
    {
        Place = Spot + Across * (ParkDistance * RelayScale()) - Unit * (ParkStep * RelayScale() * float(Try));
        bClear = ParkClear(Place, Spot, Centre, Limit, Hover, Nearest);
        How = "try " $ Try;
    }
    for (Swing = ParkSwingStep; !bClear && ParkSwingStep > 0 && Swing <= 180; Swing += ParkSwingStep)
    {
        Angle = float(Swing) * 3.14159265 / 180.0;
        Place = Spot + (Across * Cos(Angle) - Unit * Sin(Angle)) * (ParkSwingShare * Hover);
        bClear = ParkClear(Place, Spot, Centre, Limit, Hover, Nearest);
        How = "swung " $ Swing $ " deg round the relay";
    }
    if (!bClear)
    {
        // Along: from the star toward the relay, on its line.
        Keep = Sqrt(float(GalaxyCam.m_nScanRange)) + RelayClearMargin;
        Along = VSize(Spot0) - (Hover + RelayClearMargin);
        if (Abs(Along) < Keep)
        {
            Along = -Keep;
        }
        Along = FClamp(Along, -Limit, Limit);
        Place = Spot - Unit * (VSize(Spot0) - Along);
        bClear = ParkClear(Place, Spot, Centre, Limit, Hover, Nearest);
        How = "nothing clear: on the star side of the relay";
    }
    LogInternal("Relay: parked " $ VSize(Place - Spot) $ " from the relay (hover radius " $ Hover $ "), "
        $ VSize(Place - Centre) $ " from the star (limit " $ Limit $ ", circle " $ EdgeShare * ShownOrbit() $ "), "
        $ Nearest $ " from the nearest planet (scan " $ Sqrt(float(GalaxyCam.m_nScanRange)) $ "), " $ How
        $ (bClear ? "" : ", NOT CLEAR") $ "; the relay at " $ RelayBearingNow $ " deg (table " $ RelayKeyBearing $ "), "
        $ RelayKeyShare $ " times the widest orbit shown " $ ShownOrbit() $ " (the map's " $ TrueOrbit() $ ")",
        'GalaxyMapNormandy');
    return TRUE;
}

// The cursor and the ship at Place, nothing selected, the ship facing RelayYaw plus a quarter turn, and the mouse arrow
// and the flight heading to be set again from there.
public function PutShipAt(Vector Place)
{
    local Rotator Facing;

    GalaxyCam.m_pSelectedObject = None;
    Ring.SetLocation(Place);
    Ship.SetLocation(Place);
    LastShipLocation = Place;
    Facing.Yaw = RelayYaw + 16384 + YawOffset;
    Ship.SetRotation(Facing);
    bPointerPlaced = FALSE;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
}

// The highlight an arrival event set before the dive's zooms cleared it (KeepHighlight), put back if the map has none.
public function PutBackHighlight()
{
    if (SavedHighlight != 0 && GalaxyCam.m_nHighlightWorld == 0)
    {
        GalaxyCam.m_nHighlightWorld = SavedHighlight;
        LogInternal("Relay: highlight " $ SavedHighlight $ " put back", 'GalaxyMapNormandy');
    }
}

// The ship parked beside the relay in a settled system view (ParkSpot), when the zoom into it could not be aimed
// (RT_Parking) or the relay moved during the aimed zoom (Land). The camera's eased place is put where it settles for the
// parked cursor, as PlaceKept does, so the view cuts once to the parked framing instead of easing there for two seconds
// with its rotation jumping at once (the camera recomputes its rotation every settled tick, with no easing). The kept
// highlight is put back whether or not there is a spot. FALSE, with the ship left where it is, when there is no spot.
public function bool Park()
{
    local Vector Place;
    local Vector Spot;

    PutBackHighlight();
    if (!ParkSpot(Place, Spot))
    {
        return FALSE;
    }
    PutShipAt(Place);
    if (GalaxyCam.m_pCenterObject != None && GalaxyCam.m_pCameraObject != None)
    {
        GalaxyCam.m_vLastCameraLocation = GalaxyCam.m_pCameraObject.Location
            + 0.5 * (Place - GalaxyCam.m_pCenterObject.Location);
    }
    return TRUE;
}

// Right after the CamStep that started the zoom into system view of the relay system (its half at system level, as the
// game started it, aimed at the star or a planet): the cursor and the ship are parked beside the relay now (ParkSpot),
// and the zoom is rewritten to end on the framing the settled camera keeps for that cursor, on the line through the
// relay (AimZoom, with DiveSystemReach and DiveSystemTime), so the camera moves straight in on the relay and the relay
// keeps its place on the screen, as in Mass Effect 2. The ship is hidden and LastState set to system level, as
// PlaceKept does, so this tick's snap shows it on the cursor at system level's size. Why: what was missing, when FALSE;
// nothing is written then.
public function bool AimDive(out string Why)
{
    local Vector Place;
    local Vector Spot;
    local Vector EndAt;
    local Vector StartAt;
    local Vector GameEnd;
    local float Time;
    local float Reach;

    TakeKeptRing();
    if (GalaxyCam.m_nCurrentState != 3 || GalaxyCam.m_bFirstStage || !GalaxyCam.m_bTransitionDown
        || GalaxyCam.m_fZoomTime < 0.4)
    {
        Why = "no fresh zoom half into system level (level " $ GalaxyCam.m_nCurrentState $ ", zoom "
            $ GalaxyCam.m_fZoomTime $ ", first " $ GalaxyCam.m_bFirstStage $ ", down " $ GalaxyCam.m_bTransitionDown $ ")";
        return FALSE;
    }
    if (Ring == None || GalaxyCam.m_pCenterObject == None || GalaxyCam.m_pCameraObject == None)
    {
        Why = "no cursor, centre or camera object";
        return FALSE;
    }
    if (Ship == None && !SpawnShip())
    {
        Why = "no ship";
        return FALSE;
    }
    if (!ParkSpot(Place, Spot))
    {
        Why = "no spot to park at";
        return FALSE;
    }
    AimZoom(Place, Spot, DiveSystemReach > 0.0 ? DiveSystemReach : 2.0, DiveSystemTime, FALSE, StartAt, EndAt, GameEnd,
        Time, Reach);
    PutShipAt(Place);
    Ship.SetHidden(TRUE);
    LastState = 3;
    bCheckZoomEnd = FALSE;
    LandPlace = Place;
    LandRelay = Spot;
    AimTick = TickCount;
    LogInternal("Relay: dive aimed: start " $ StartAt $ ", end " $ EndAt $ ", through the relay at " $ Spot $ ", " $ Time
        $ " s, reach " $ Reach $ "; the game's aim was " $ GameEnd $ "; planar pitch " $ GalaxyCam.m_fPlanarPitch,
        'GalaxyMapNormandy');
    return TRUE;
}

// The zoom's half at system level, rewritten to end on the framing the settled camera keeps for a cursor at Place
// (AimDive, AimEntry). The settled camera sits at E = the camera object + half the cursor's offset from the centre, and
// looks at 0.9 of the cursor plus 0.1 of the centre (the camera's native tick; checked against live numbers to 0.03
// units, 2026-11-25). The zoom's second half adds 2 (T^2 - T'^2) times m_vZoomDelta each tick (T: the zoom time left),
// so over the half it adds 2 T^2 m_vZoomDelta, and the delta is read every tick: a start S and a delta of
// (E - S) / (2 T^2) end the half exactly on E. S is Full times the end distance out along the line from LineSpot through
// E (less where the star would come near the screen centre: ClearReach), so the camera moves straight in on LineSpot
// (the relay, or the ship itself for the entry) and that spot keeps its place on the screen, as in Mass Effect 2; the
// rotation is the settled one, so the first settled tick moves nothing. TimeOverride sets the half's length when more
// than 0 (DiveSystemTime), else the game's 0.5 s stays. The dive keeps the star DiveStarClear sideways from the centre;
// the entry (bEntry) keeps it EntryStarClear from the centre in any direction, but at most 0.8 of its distance at the
// zoom's end: in a system as small as Widow the star rests about 0.17 screen widths from the centre (measured in game
// 2026-11-25, so its bar is 0.134), and a bar above that would leave the full reach with the star starting right behind
// the ship (worked out from these formulas). The cursor's plane (PlaneAxes) reads the view's yaw,
// still the last frame's here: it does not matter at LE1's planar pitch of 0 (the callers' log lines record it). EndAt,
// StartAt, GameEnd (where the game's own half would have ended), Time and Reach are given back for the log. The callers
// check the centre and the camera object first.
public function AimZoom(Vector Place, Vector LineSpot, float Full, float TimeOverride, bool bEntry, out Vector StartAt,
    out Vector EndAt, out Vector GameEnd, out float Time, out float Reach)
{
    local Vector Centre;
    local Rotator View;
    local float Clear;

    Centre = GalaxyCam.m_pCenterObject.Location;
    EndAt = GalaxyCam.m_pCameraObject.Location + 0.5 * (Place - Centre);
    GameEnd = GalaxyCam.m_vZoomLocation + 2.0 * GalaxyCam.m_fZoomTime * GalaxyCam.m_fZoomTime * GalaxyCam.m_vZoomDelta;
    if (TimeOverride > 0.0 && Abs(TimeOverride - GalaxyCam.m_fZoomTime) > 0.001)
    {
        GalaxyCam.m_fZoomTime = TimeOverride;
    }
    Time = GalaxyCam.m_fZoomTime;
    View = Rotator(0.9 * Place + 0.1 * Centre - EndAt);
    Clear = DiveStarClear;
    if (bEntry)
    {
        Clear = FMin(EntryStarClear, 0.8 * StarClearance(EndAt, EndAt, View, Centre, ViewTanHalf(), TRUE));
    }
    Reach = ClearReach(EndAt, LineSpot, View, Centre, Full, Clear, bEntry);
    StartAt = EndAt - Reach * (LineSpot - EndAt);
    GalaxyCam.m_vZoomLocation = StartAt;
    GalaxyCam.m_vZoomDelta = (EndAt - StartAt) / (2.0 * Time * Time);
    GalaxyCam.m_rZoomRotation = View;
}

// How far out the aimed zoom starts (AimZoom's S, in multiples of the end distance to Spot): Full, unless the star
// would then come within Clear screen widths of the screen centre in some frame of the zoom. The dive measures
// sideways and goes down to DiveReachMin; the entry (bEntry) measures from the centre in both directions
// (StarClearance, bRadial), as its star leaves the screen downward from the ship's spot, past the centre, and goes down
// to EntryReachMin. The zoom moves the camera along the line through Spot with the view held still, so Spot keeps its
// place near the screen centre and the star's track is a straight line out from it: the farther out the zoom starts,
// the nearer the star starts to Spot. In most systems the dive's star stays 0.14 to 0.16 screen widths off at the
// game's reach of 2, but Widow's relay sits 64 units from its star (the others 150 to 175), which put the star 0.04 off
// at the zoom's start (measured on screen 2026-11-25, and the same from these formulas). A shorter path keeps the end and
// drops only the far part of the zoom, so the least distance only grows as the reach shrinks: the longest reach that
// keeps Clear is found by halving, down to the floor (0.45 for Widow's dive at 0.11). When the star is that near the
// centre even at the zoom's end, no reach helps and Full stays (the entry's bar is always under that end distance,
// AimZoom). One log line when the reach changes, "Relay:" for the dive and "Edge:" for the entry.
public function float ClearReach(Vector EndAt, Vector Spot, Rotator View, Vector Star, float Full, float Clear,
    optional bool bEntry)
{
    local float TanHalf;
    local float Least;
    local float Low;
    local float High;
    local float Mid;
    local float ReachMin;
    local string Head;
    local string Noun;
    local string Knob;
    local int Step;

    if (Clear <= 0.0)
    {
        return Full;
    }
    ReachMin = DiveReachMin;
    Head = "Relay";
    Noun = "the relay";
    if (bEntry)
    {
        ReachMin = EntryReachMin;
        Head = "Edge";
        Noun = "the ship";
    }
    TanHalf = ViewTanHalf();
    Least = StarClearance(EndAt - Full * (Spot - EndAt), EndAt, View, Star, TanHalf, bEntry);
    if (Least >= Clear)
    {
        return Full;
    }
    if (StarClearance(EndAt, EndAt, View, Star, TanHalf, bEntry) < Clear)
    {
        LogInternal(Head $ ": the star is " $ Least $ " screen widths from the centre during the zoom and "
            $ StarClearance(EndAt, EndAt, View, Star, TanHalf, bEntry) $ " at its end: the reach stays " $ Full,
            'GalaxyMapNormandy');
        return Full;
    }
    Knob = "DiveStarClear " $ Clear;
    if (bEntry)
    {
        Knob = "the bar " $ Clear $ ": EntryStarClear " $ EntryStarClear $ ", at most 0.8 of the star's "
            $ StarClearance(EndAt, EndAt, View, Star, TanHalf, TRUE) $ " at the zoom's end";
    }
    Low = FClamp(ReachMin, 0.0, Full);
    High = Full;
    if (StarClearance(EndAt - Low * (Spot - EndAt), EndAt, View, Star, TanHalf, bEntry) >= Clear)
    {
        for (Step = 0; Step < 10; Step++)
        {
            Mid = 0.5 * (Low + High);
            if (StarClearance(EndAt - Mid * (Spot - EndAt), EndAt, View, Star, TanHalf, bEntry) >= Clear)
            {
                Low = Mid;
            }
            else
            {
                High = Mid;
            }
        }
    }
    LogInternal(Head $ ": the zoom starts nearer " $ Noun $ " (reach " $ Full $ " -> " $ Low $ "): from " $ Full
        $ " the star comes within " $ Least $ " screen widths of the centre, now "
        $ StarClearance(EndAt - Low * (Spot - EndAt), EndAt, View, Star, TanHalf, bEntry) $ " (" $ Knob $ ")",
        'GalaxyMapNormandy');
    return Low;
}

// The star's least distance from the screen centre, in screen widths (0.5 is the picture's edge), over a zoom from
// StartAt to EndAt with the view held at View; TanHalf is the tangent of half the horizontal field of view, as the
// engine projects (the same projection put the star 0.04 off in Widow's first frame, as measured on screen). Behind the
// camera or past the edge counts as 0.5. Checked at 17 points: along a straight move with the view held still, the
// star's track on the screen is a straight line passed in one direction. Sideways (the dive): its distance from the
// centre line only shrinks to 0 where it crosses that line, which a change of side between two points shows. bRadial
// (the entry): the distance from the centre point, both axes in screen widths, the least over the points and over the
// segment between each two neighbours, so it is exact up to the sampling at the track's ends; a point behind the camera
// breaks the track.
public function float StarClearance(Vector StartAt, Vector EndAt, Rotator View, Vector Star, float TanHalf,
    optional bool bRadial)
{
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Vector Ahead;
    local Vector At;
    local Vector LastAt;
    local Vector Step;
    local float Depth;
    local float Side;
    local float LastSide;
    local float Least;
    local float Along;
    local bool bSeen;
    local int Index;

    GetAxes(View, X, Y, Z);
    Least = 0.5;
    for (Index = 0; Index <= 16; Index++)
    {
        Ahead = Star - (StartAt + (EndAt - StartAt) * (float(Index) / 16.0));
        Depth = Ahead dot X;
        if (Depth <= 0.0)
        {
            bSeen = FALSE;
            continue;
        }
        if (bRadial)
        {
            At.X = 0.5 * (Ahead dot Y) / (Depth * TanHalf);
            At.Y = 0.5 * (Ahead dot Z) / (Depth * TanHalf);
            At.Z = 0.0;
            Least = FMin(Least, VSize(At));
            if (bSeen)
            {
                Step = At - LastAt;
                if ((Step dot Step) > 0.0)
                {
                    Along = FClamp(-(LastAt dot Step) / (Step dot Step), 0.0, 1.0);
                    Least = FMin(Least, VSize(LastAt + Along * Step));
                }
            }
            LastAt = At;
            bSeen = TRUE;
            continue;
        }
        Side = 0.5 * (Ahead dot Y) / (Depth * TanHalf);
        if (bSeen && Side * LastSide < 0.0)
        {
            return 0.0;
        }
        Least = FMin(Least, Abs(Side));
        LastSide = Side;
        bSeen = TRUE;
    }
    return Least;
}

// The tangent of half the horizontal field of view the map is seen with: the map camera's own (90 degrees in every
// capture of it), or 90 degrees when it gives none.
public function float ViewTanHalf()
{
    local float Fov;

    Fov = GalaxyCam != None ? GalaxyCam.m_pov.FOV : 0.0;
    if (Fov < 10.0 || Fov > 170.0)
    {
        Fov = 90.0;
    }
    return Tan(Fov * Pi / 360.0);
}

// The first settled tick after the aimed zoom (RT_Landing). The relay's spot can move when the zoom's end shows the
// system's planets (a system with rows the map never shows keys the widest orbit shown on them): past LandTolerance the
// ship parks again, with one cut of the camera (Park). A cursor moved during the zoom is put back. The mouse arrow and
// the flight heading are set again at the parked framing, as the zoom moved the ship on the screen while the arrow
// stayed where it was placed on the tick of the aim. With no relay spot at the zoom's end (RelaySpot: no centre or no
// orbit), the ship stays where the zoom was aimed and the landing goes on. The trip ends here, with no level change.
public function Land()
{
    local Vector Now;
    local Vector Settled;
    local float Moved;
    local string Why;

    Why = "landed";
    if (!RelaySpot(Now))
    {
        LogInternal("Relay: no relay spot at the landing; the ship stays where the zoom was aimed", 'GalaxyMapNormandy');
        Why = "landed with no relay spot";
    }
    else if (VSize(Now - LandRelay) > LandTolerance)
    {
        Moved = VSize(Now - LandRelay);
        if (Park())
        {
            SetTrip(ERelayTrip.RT_None, "re-parked: the relay moved " $ Moved);
        }
        else
        {
            SetTrip(ERelayTrip.RT_None, "the relay moved " $ Moved $ ", no spot to park at");
        }
        return;
    }
    if (VSize(Ring.Location - LandPlace) > LandTolerance)
    {
        LogInternal("Relay: the cursor moved " $ VSize(Ring.Location - LandPlace) $ " during the zoom: put back",
            'GalaxyMapNormandy');
        Ring.SetLocation(LandPlace);
        Ship.SetLocation(LandPlace);
        LastShipLocation = LandPlace;
    }
    PutBackHighlight();
    bPointerPlaced = FALSE;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
    if (GalaxyCam.m_pCenterObject != None && GalaxyCam.m_pCameraObject != None)
    {
        Settled = GalaxyCam.m_pCameraObject.Location + 0.5 * (LandPlace - GalaxyCam.m_pCenterObject.Location);
        LogInternal("Relay: landed, the camera " $ VSize(GalaxyCam.m_vLastCameraLocation - Settled)
            $ " from the parked framing", 'GalaxyMapNormandy');
    }
    SetTrip(ERelayTrip.RT_None, Why);
}

// The landing is due: the aimed zoom into system view has ended in the trip's own opening of the map, the map is not
// paused, and the ship and the cursor are there (UpdateTrip, and TakeBackClose for an Esc in that first settled frame).
public function bool LandingDue()
{
    return Trip == ERelayTrip.RT_Landing && Handler != None && Handler.oPanel == TripPanel
        && GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0 && !GalaxyCam.m_bPaused && Ship != None
        && Ring != None;
}

// The first settled tick after the entry's aimed zoom (EG_Landing: UpdateEdge, or TakeBackClose first for an Esc of
// that frame). The circle was built for the widest orbit shown at the aim: when that orbit, the system or the circle
// changed during the zoom (its end can show or hide the farthest planet), the edge comes down, the ship goes in again at
// the new entry spot with one cut of the camera (PlaceEntry) and the edge is built again, all in this tick; with no
// spot, the next settled tick builds it with the ship where it is. A cursor moved during the zoom is put back. The mouse
// arrow and the flight heading start again at the landed framing, as the zoom moved the ship on the screen while the
// arrow stayed put. Then Armed, or Waiting when the ship is already past the circle, as BuildEdge decides; the banners
// come with the Armed branch's next tick.
public function LandEntry()
{
    local Vector Settled;

    if (Ship == None && !SpawnShip())
    {
        SetEdge(EEdge.EG_Off, "no ship at the entry's landing");
        return;
    }
    if (ShownOrbit() != EdgeOrbit || GalaxyCam.m_nActiveWorld / 100 != EdgeWorld || EdgeCircle == None
        || EdgeCircle.bDeleteMe)
    {
        SetEdge(EEdge.EG_Off, "the widest orbit shown changed during the entry's zoom (" $ ShownOrbit()
            $ ", the circle's " $ EdgeOrbit $ "), or the circle is gone");
        if (PlaceEntry())
        {
            BuildEdge();
        }
        return;
    }
    if (VSize(Ring.Location - EntryPlace) > LandTolerance)
    {
        LogInternal("Edge: the cursor moved " $ VSize(Ring.Location - EntryPlace) $ " during the entry's zoom: put back",
            'GalaxyMapNormandy');
        Ring.SetLocation(EntryPlace);
        Ship.SetLocation(EntryPlace);
        LastShipLocation = EntryPlace;
    }
    bPointerPlaced = FALSE;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
    if (GalaxyCam.m_pCenterObject != None && GalaxyCam.m_pCameraObject != None)
    {
        Settled = GalaxyCam.m_pCameraObject.Location + 0.5 * (EntryPlace - GalaxyCam.m_pCenterObject.Location);
        LogInternal("Edge: landed, the camera " $ VSize(GalaxyCam.m_vLastCameraLocation - Settled)
            $ " from the entry framing", 'GalaxyMapNormandy');
    }
    if (ShipPastCircle())
    {
        SetEdge(EEdge.EG_Waiting,
            "landed past the circle: the way out opens once the ship or the cursor has been inside");
        return;
    }
    SetEdge(EEdge.EG_Armed, "landed at the entry spot");
}

// The entry's landing is due: its aimed zoom into system view has ended, the map is not paused, and the cursor is there
// (UpdateEdge, and TakeBackClose for an Esc in that first settled frame).
public function bool EntryLandingDue()
{
    return Edge == EEdge.EG_Landing && GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0
        && !GalaxyCam.m_bPaused && Ring != None;
}

// A parking spot within Limit of the star, more than Hover from the relay, and at least the map's selection radius
// (the square root of m_nScanRange) from the star and from every actor tagged Planet in the map's list: hidden ones too,
// a row the map never shows included, as the cursor would select them without a sound. Nearest: the nearest of those
// actors, for the log (the orbit lines are among them, at the star).
public function bool ParkClear(Vector Place, Vector Spot, Vector Centre, float Limit, float Hover, out float Nearest)
{
    local Actor Item;
    local float Scan;

    Nearest = 1000000.0;
    foreach GalaxyCam.m_pDynamicObjects(Item)
    {
        if (Item != None && !Item.bDeleteMe && Left(string(Item.Tag), 6) ~= "Planet")
        {
            Nearest = FMin(Nearest, VSize(Place - Item.Location));
        }
    }
    Scan = float(GalaxyCam.m_nScanRange);
    return VSize(Place - Centre) <= Limit && VSize(Place - Spot) > Hover && Nearest * Nearest >= Scan
        && VSize(Place - Centre) * VSize(Place - Centre) >= Scan;
}

// The only writer of Trip. Each change logs one line, restarts the state's timer and clears what the old state held (the
// dive's marker, the landing's spots outside RT_Landing, a blur skip still due once the dive's trips are over); on the
// way to RT_None it also puts back what the trip wrote: the plot of a jump whose travel did not run (RevertJump), the
// camera's Active_World (UpdateDive), the kept highlight, and lets go of the Kismet event the trace showed.
public function SetTrip(ERelayTrip NewTrip, string Why)
{
    local ERelayTrip OldTrip;

    if (NewTrip == Trip)
    {
        return;
    }
    OldTrip = Trip;
    Trip = NewTrip;
    TripTime = 0.0;
    LogInternal("Trip: " $ GetEnum(Enum'ERelayTrip', OldTrip) $ " -> " $ GetEnum(Enum'ERelayTrip', NewTrip) $ " (" $ Why $ ")", 'GalaxyMapNormandy');
    // The trip wins over the edge: no edge while a trip runs, and the parking's spot beside the relay stays.
    if (NewTrip != ERelayTrip.RT_None)
    {
        SetEdge(EEdge.EG_Off, "a relay trip");
    }
    if (NewTrip == ERelayTrip.RT_None)
    {
        if (OldTrip == ERelayTrip.RT_Sent || OldTrip == ERelayTrip.RT_Away)
        {
            RevertJump(Why);
        }
        if (bActiveWorldMoved && GalaxyCam != None)
        {
            GalaxyCam.m_nActiveWorld = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
        }
        bActiveWorldMoved = FALSE;
        SavedHighlight = 0;
        TripPanel = None;
        JumpWorld = 0;
        DiveFrom = ERelayTrip.RT_None;
        ClusterEvent = None;
    }
    if (NewTrip != ERelayTrip.RT_Sent)
    {
        JumpCluster = None;
        JumpOldCluster = None;
    }
    if (NewTrip == ERelayTrip.RT_Diving)
    {
        bDivePaused = FALSE;
        DiveWait = 0.0;
        DiveStep = EDiveStep.DS_ToCluster;
        DiveFrom = OldTrip;
    }
    DiveResumeCount = -1;
    if (NewTrip != ERelayTrip.RT_Landing)
    {
        LandPlace = vect(0.0, 0.0, 0.0);
        LandRelay = vect(0.0, 0.0, 0.0);
        AimTick = 0;
    }
    if (bBlurSkipDue && NewTrip != ERelayTrip.RT_Diving && NewTrip != ERelayTrip.RT_Landing
        && NewTrip != ERelayTrip.RT_Parking)
    {
        SetBlurSkipDue(FALSE, "the zoom's Matinee was never seen playing before the trip ended (" $ Why $ ")");
    }
}

// The only writer of bBlurSkipDue (and of its count of tries). One log line per change.
public function SetBlurSkipDue(bool bDue, string Why)
{
    if (bDue == bBlurSkipDue)
    {
        return;
    }
    bBlurSkipDue = bDue;
    BlurSkipTicks = 0;
    LogInternal("Dive: blur skip " $ (bDue ? "due" : "over") $ " (" $ Why $ ")", 'GalaxyMapNormandy');
}

// A dive cuts a zoom the game started at galaxy level (a pick of the Normandy's own cluster, a jump with the cinematic
// off). The game's zoom fired its ZoomTransition event, whose Matinee blurs the picture for 1.09 s and would peak over
// the zoom into system view. The event's Kismet may run later in the frame than the director, so a Matinee not playing
// yet is tried again on each tick of the trip (RetryBlurSkip).
public function StartBlurSkip()
{
    local SeqAct_Interp Matinee;

    Matinee = FindZoomMatinee();
    if (Matinee == None)
    {
        LogInternal("Dive: no zoom Matinee to skip", 'GalaxyMapNormandy');
        return;
    }
    if (Matinee.bIsPlaying)
    {
        Matinee.SetPosition(1000.0, FALSE);
        LogInternal("Dive: the zoom's blur skipped at the cut", 'GalaxyMapNormandy');
        return;
    }
    SetBlurSkipDue(TRUE, "the zoom's Matinee is not playing yet");
}

// Each active tick of the dive's trips while a blur skip is due (UpdateTrip). SetTrip ends it with the trip.
public function RetryBlurSkip()
{
    local SeqAct_Interp Matinee;

    BlurSkipTicks++;
    Matinee = FindZoomMatinee();
    if (Matinee == None)
    {
        SetBlurSkipDue(FALSE, "the zoom Matinee is gone");
        return;
    }
    if (Matinee.bIsPlaying)
    {
        Matinee.SetPosition(1000.0, FALSE);
        SetBlurSkipDue(FALSE, "the zoom's blur skipped " $ BlurSkipTicks $ " ticks after the cut");
    }
}

public function SetDiveStep(EDiveStep NewStep)
{
    if (NewStep == DiveStep)
    {
        return;
    }
    LogInternal("Trip: dive " $ GetEnum(Enum'EDiveStep', DiveStep) $ " -> " $ GetEnum(Enum'EDiveStep', NewStep), 'GalaxyMapNormandy');
    DiveStep = NewStep;
    DiveWait = 0.0;
}

// The map is not active (a Kismet pause or closed). The jump's travel paused it: RT_Sent becomes RT_Away and the zoom's
// blur is skipped. A dive goes on after the pause (DS_WaitResume). The map closed: any trip ends (the panel is gone from
// the game's list; checked from the second tick of a travel's pause on, as the travel owns the map until its Resume).
public function TripInactive()
{
    if (Trip == ERelayTrip.RT_None)
    {
        return;
    }
    if (Trip == ERelayTrip.RT_Sent)
    {
        SetTrip(ERelayTrip.RT_Away, "the map paused for the travel");
        SkipZoomBlur();
        return;
    }
    if (Trip == ERelayTrip.RT_Diving)
    {
        bDivePaused = TRUE;
    }
    if (!PanelLive(TripPanel))
    {
        SetTrip(ERelayTrip.RT_None, "the map closed");
    }
}

// What the cursor and the map show of the relay (GalaxyMapNormandyRelay), each active tick. System view of the relay
// system, settled, no trip (or the parking's last ticks): the relay at RelaySpot, hovered while the cursor is within
// HoverRadius (times RelayScale) of it and nothing else is selected, and its orbit line (UpdateRelayCircle). In the
// landing's zoom into system view, or the entry's aimed zoom (EG_Landing), with bRelayInDive, the relay too, never
// hovered, its tag hidden by the relay class while the zoom runs, and its orbit line only once the zoom ends. Not on the
// tick of the aim: the relay's flare and glow face the view point of the last frame drawn (GetPlayerViewPoint), still
// the galaxy's or the cluster's then; from the next tick it is on the aimed zoom's line. The dive skips its aim's tick
// by AimTick; the entry needs nothing, as UpdateRelay runs before UpdateEdge, which aims it. Cluster view, settled, no
// trip: the banner of the relay system (HostActorAt). Anything else hides it all.
public function UpdateRelay()
{
    local Actor Host;
    local Vector Spot;
    local bool bShown;
    local bool bInSystem;
    local bool bHover;
    local bool bLanding;
    local int HostWorld;

    if (Relay == None)
    {
        DropRelayCircle("no relay");
        return;
    }
    bLanding = bRelayInDive && GalaxyCam != None && GalaxyCam.m_nCurrentState == 3
        && ((Trip == ERelayTrip.RT_Landing && TickCount != AimTick) || Edge == EEdge.EG_Landing);
    // Shown only while the ship holds GalaxyMapNormandy_SFX (SpawnShip): the relay loads its pieces from it by path, and a
    // Show before the ship would load the package on its own (the relay class's contract).
    if (RelayWanted() && GalaxyCam != None && SFXState == ESFXState.ESS_Held
        && (Trip == ERelayTrip.RT_None || Trip == ERelayTrip.RT_Parking || bLanding)
        && (GalaxyCam.m_fZoomTime == 0.0 || bLanding) && !GalaxyCam.m_bPaused && Ring != None)
    {
        if (GalaxyCam.m_nCurrentState == 3 && InRelaySystem() && RelaySpot(Spot))
        {
            bHover = !bLanding && Trip == ERelayTrip.RT_None && GalaxyCam.m_pSelectedObject == None
                && VSize(Ring.Location - Spot) <= HoverRadius * RelayScale();
            SetRelayHovered(bHover);
            SyncRelay();
            Relay.ShowInSystem(Spot, bHover);
            bShown = TRUE;
            bInSystem = TRUE;
        }
        else if (GalaxyCam.m_nCurrentState == 2 && Trip == ERelayTrip.RT_None)
        {
            Host = HostActorAt();
            if (Host != None)
            {
                SetRelayHovered(FALSE);
                HostWorld = HostWorldOf(ViewedCluster());
                SyncRelay();
                Relay.ShowInCluster(Host, SystemNameRef(HostWorld), HostWorld);
                bShown = TRUE;
            }
        }
    }
    if (!bShown)
    {
        SetRelayHovered(FALSE);
        SyncRelay();
        Relay.HideAll();
    }
    UpdateRelayCircle(bInSystem && GalaxyCam.m_fZoomTime == 0.0, Spot);
}

// The relay's orbit line, each active tick: while the relay shows in system view (bWanted, at Spot), a copy of the map's
// own orbit line round the star through the relay, in the map's own colour and width, as Mass Effect 2 draws its own.
// Drawn again only when the star, the system or the relay's distance from the star changes; anything else takes it down
// (DropRelayCircle). None in a system whose table row sets ShowNebula (Widow), unless bRelayCircleInNebula. The distance
// is measured flat, as WorkOutShownOrbit measures the planets' orbits: the copy lies flat at the star, as the map's own
// lines do. Lit while the cursor is on the relay (SetRelayCircleLit). When no line can be made (no template actor), the
// system is not tried again until the relay leaves system view.
public function UpdateRelayCircle(bool bWanted, Vector Spot)
{
    local Actor Centre;
    local Vector Delta;
    local float Radius;
    local int World;

    Centre = None;
    if (bWanted && bRelayCircle && GalaxyCam != None)
    {
        Centre = GalaxyCam.m_pCenterObject;
    }
    if (Centre == None)
    {
        DropRelayCircle("the relay left system view");
        RelayCircleFailWorld = 0;
        return;
    }
    World = GalaxyCam.m_nActiveWorld / 100;
    if (RelayCircleSkipRead != World)
    {
        RelayCircleSkipRead = World;
        bRelayCircleSkip = ViewedSystemShowsNebula();
        if (bRelayCircleSkip)
        {
            LogInternal("Relay: no orbit line in Active_World " $ World $ "xx, its system shows a nebula"
                $ (bRelayCircleInNebula ? " (drawn anyway: bRelayCircleInNebula)" : ""), 'GalaxyMapNormandy');
        }
    }
    if ((bRelayCircleSkip && !bRelayCircleInNebula) || RelayCircleFailWorld == World)
    {
        DropRelayCircle("no line in this system");
        return;
    }
    Delta = Spot - Centre.Location;
    Delta.Z = 0.0;
    Radius = VSize(Delta);
    if (RelayCircle != None && !RelayCircle.bDeleteMe && RelayCircleCentre == Centre && RelayCircleWorld == World
        && Abs(Radius - RelayCircleRadius) < 0.01)
    {
        return;
    }
    DropRelayCircle("");
    RelayCircle = OrbitLine(Centre.Location, Radius, RelayCircleWidthShare,
        bRelayHovered ? RelayCircleLitIntensity : RelayCircleIntensity, FALSE, EdgeColour, RelayCircleLine);
    if (RelayCircle == None)
    {
        RelayCircleFailWorld = World;
        LogInternal("Relay: no orbit line: no actor tagged " $ CircleTemplateTag $ " with a mesh, or the spawn failed",
            'GalaxyMapNormandy');
        return;
    }
    RelayCircleCentre = Centre;
    RelayCircleRadius = Radius;
    RelayCircleWorld = World;
    LogInternal("Relay: orbit line " $ Radius $ " from the star in Active_World " $ World $ "xx", 'GalaxyMapNormandy');
}

// The only place the relay's orbit line is destroyed. Why is logged when a line was up ("" logs nothing).
public function DropRelayCircle(string Why)
{
    if (RelayCircle != None && !RelayCircle.bDeleteMe)
    {
        RelayCircle.Destroy();
        if (Why != "")
        {
            LogInternal("Relay: orbit line down (" $ Why $ ")", 'GalaxyMapNormandy');
        }
    }
    RelayCircle = None;
    RelayCircleLine = None;
    RelayCircleCentre = None;
    RelayCircleRadius = 0.0;
    RelayCircleWorld = 0;
}

// The relay's orbit line lit (the cursor on the relay) or not, as LE1 lights the line of the planet it selects.
public function SetRelayCircleLit(bool bLit)
{
    if (RelayCircleLine != None && RelayCircle != None && !RelayCircle.bDeleteMe)
    {
        RelayCircleLine.SetScalarParameterValue('Intensity', bLit ? RelayCircleLitIntensity : RelayCircleIntensity);
    }
}

public function SetRelayHovered(bool bNewHovered)
{
    if (bNewHovered == bRelayHovered)
    {
        return;
    }
    bRelayHovered = bNewHovered;
    SetRelayCircleLit(bNewHovered);
    LogInternal("Relay: cursor " $ (bNewHovered ? "on" : "off") $ " the relay", 'GalaxyMapNormandy');
}

// The relay's size: the Mass relay size setting as a factor, 1 before the settings are read. The relay's model, flare,
// core light and fades, the hover radius and the parking all scale by it.
public function float RelayScale()
{
    if (RelaySizeScale <= 0.0)
    {
        return 1.0;
    }
    return RelaySizeScale;
}

// Relays are on (setting bClusterJump) and this opening of the map is not a vanilla one (NoteOpening).
public function bool RelayWanted()
{
    return bClusterJump && !bVanillaOpening && Relay != None;
}

// System view of the Normandy's system, which is its cluster's relay system.
public function bool InRelaySystem()
{
    local int World;

    if (PlanOn())
    {
        return Live.bPreviewRelay;
    }
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) / 100 * 100;
    return World % 10000 != 0 && HostWorldOf(World / 10000) == World && GalaxyCam.m_nActiveWorld / 100 * 100 == World;
}

// The relay's point: from the system's star, the cluster's bearing (RelayBearings, turned by RelayClearBearing when a
// planet is in the way) out its share (RelayOrbitShares, else RelayOrbitShare) of the widest orbit the map can show
// (ShownOrbit), on the cursor's plane through the cursor, so the hover test and the parking measure in that plane. Runs
// every frame: the bearing is worked out again only when one of its inputs changes (RelayKey*; RelayKeyOrbit is that
// shown orbit), and ShownOrbit only when one of its own does.
public function bool RelaySpot(out Vector Spot)
{
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Vector Direction;
    local float Orbit;
    local float Share;
    local float Clearance;
    local float Bearing;
    local int Cluster;
    local int TableBearing;

    if (PlanOn() && Live.bPreviewRelay && GalaxyCam.m_pCenterObject != None && Ring != None)
    {
        Spot = GalaxyCam.m_pCenterObject.Location + Live.PreviewOffset;
        PlaneAxes(X, Y, Z);
        Spot -= Z * ((Spot - Ring.Location) Dot Z);
        return TRUE;
    }
    Orbit = ShownOrbit();
    if (GalaxyCam.m_pCenterObject == None || Orbit <= 0.0 || Ring == None)
    {
        return FALSE;
    }
    Cluster = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) / 10000;
    TableBearing = 0;
    if (Cluster >= 0 && Cluster < RelayBearings.Length)
    {
        TableBearing = RelayBearings[Cluster];
    }
    Share = RelayOrbitShare;
    if (Cluster >= 0 && Cluster < RelayOrbitShares.Length && RelayOrbitShares[Cluster] > 0.0)
    {
        Share = RelayOrbitShares[Cluster];
    }
    Clearance = HoverRadius * RelayScale() + Sqrt(float(GalaxyCam.m_nScanRange)) + RelayClearMargin;
    if (RelayKeyWorld != GalaxyCam.m_nActiveWorld / 100 || RelayKeyCentre != GalaxyCam.m_pCenterObject
        || RelayKeyObjects != GalaxyCam.m_pDynamicObjects.Length || RelayKeyOrbit != Orbit
        || RelayKeyBearing != TableBearing || RelayKeyShare != Share || RelayKeyClearance != Clearance
        || RelayKeyTurnLimit != RelayTurnLimit)
    {
        RelayKeyWorld = GalaxyCam.m_nActiveWorld / 100;
        RelayKeyCentre = GalaxyCam.m_pCenterObject;
        RelayKeyObjects = GalaxyCam.m_pDynamicObjects.Length;
        RelayKeyOrbit = Orbit;
        RelayKeyBearing = TableBearing;
        RelayKeyShare = Share;
        RelayKeyClearance = Clearance;
        RelayKeyTurnLimit = RelayTurnLimit;
        RelayBearingNow = RelayClearBearing(Cluster, TableBearing, Share * Orbit, Clearance);
    }
    Bearing = float(RelayBearingNow) * 3.14159265 / 180.0;
    Direction.X = Cos(Bearing);
    Direction.Y = Sin(Bearing);
    Spot = GalaxyCam.m_pCenterObject.Location + Direction * (Share * Orbit);
    PlaneAxes(X, Y, Z);
    Spot -= Z * ((Spot - Ring.Location) Dot Z);
    return TRUE;
}

// The relay's bearing, in degrees: the table's Bearing, unless an actor tagged Planet in the map's list (hidden ones
// too, as a planet hidden until scanned shows later) is closer than Clearance to the spot Distance out from the star
// there: then the first bearing that is clear of them all, turned a degree at a time, one way then the other, up to
// RelayTurnLimit degrees. The orbit lines (Planet-tagged actors at the star) do not count, nor would an entry whose name
// holds a space (a guard copied from the study's dump tool: no actor's name holds one). None clear: the table's
// bearing. Measured on the orbits' plane. Logs one line each time: the spot and its nearest planet, the turn, or that
// nothing is clear. RelaySpot calls it only when its inputs change.
public function int RelayClearBearing(int Cluster, int Bearing, float Distance, float Clearance)
{
    local Actor Item;
    local array<Vector> Planets;
    local array<string> PlanetNames;
    local Vector Centre;
    local Vector Spot;
    local Vector Delta;
    local float Nearest;
    local float TableNearest;
    local string Closest;
    local string TableClosest;
    local int Try;
    local int Turned;
    local int Index;

    Centre = GalaxyCam.m_pCenterObject.Location;
    foreach GalaxyCam.m_pDynamicObjects(Item)
    {
        if (Item == None || Item.bDeleteMe || !(Left(string(Item.Tag), 6) ~= "Planet")
            || InStr(string(Item.Name), " ") != -1)
        {
            continue;
        }
        Delta = Item.Location - Centre;
        Delta.Z = 0.0;
        if (VSize(Delta) < 1.0)
        {
            continue;
        }
        Planets.AddItem(Item.Location);
        PlanetNames.AddItem(string(Item.Tag) $ " (" $ string(Item.Name) $ ")");
    }
    for (Try = 0; Try <= 2 * RelayTurnLimit; Try++)
    {
        Turned = Bearing + ((Try + 1) / 2) * (Try % 2 == 1 ? 1 : -1);
        Spot = Centre;
        Spot.X += Cos(float(Turned) * 3.14159265 / 180.0) * Distance;
        Spot.Y += Sin(float(Turned) * 3.14159265 / 180.0) * Distance;
        Nearest = 1000000.0;
        Closest = "none";
        for (Index = 0; Index < Planets.Length; Index++)
        {
            Delta = Planets[Index] - Spot;
            Delta.Z = 0.0;
            if (VSize(Delta) < Nearest)
            {
                Nearest = VSize(Delta);
                Closest = PlanetNames[Index];
            }
        }
        if (Try == 0)
        {
            TableNearest = Nearest;
            TableClosest = Closest;
        }
        if (Nearest >= Clearance)
        {
            if (Try == 0)
            {
                LogInternal("Relay: cluster " $ Cluster $ ", Active_World " $ GalaxyCam.m_nActiveWorld $ ": at "
                    $ Bearing $ " deg, " $ Distance $ " from the star, " $ Nearest $ " from the nearest planet, "
                    $ Closest $ " (clearance " $ Clearance $ ")", 'GalaxyMapNormandy');
            }
            else
            {
                LogInternal("Relay: cluster " $ Cluster $ ", Active_World " $ GalaxyCam.m_nActiveWorld $ ": "
                    $ TableClosest $ " is " $ TableNearest $ " from the relay at " $ Bearing $ " deg (clearance "
                    $ Clearance $ "), turned to " $ WrapDegrees(Turned) $ " deg, " $ Nearest $ " from " $ Closest,
                    'GalaxyMapNormandy');
            }
            return WrapDegrees(Turned);
        }
    }
    LogInternal("Relay: cluster " $ Cluster $ ", Active_World " $ GalaxyCam.m_nActiveWorld $ ": " $ TableClosest $ " is "
        $ TableNearest $ " from the relay at " $ Bearing $ " deg (clearance " $ Clearance $ ") and no bearing within "
        $ RelayTurnLimit $ " deg is clear: the relay stays there", 'GalaxyMapNormandy');
    return Bearing;
}

// Degrees into 0 to 359.
public function int WrapDegrees(int Degrees)
{
    Degrees = Degrees % 360;
    if (Degrees < 0)
    {
        Degrees += 360;
    }
    return Degrees;
}

// The Active_World of the relay system of cluster Number (cc ss 00), 0 for none: ClusterHosts, else the cluster's first
// system in the map's tables (FirstSystemOf), or the one HostActorAt found in its place. A negative entry means none.
public function int HostWorldOf(int Number)
{
    local int Host;

    if (Number <= 0)
    {
        return 0;
    }
    if (Number < ClusterHosts.Length)
    {
        Host = ClusterHosts[Number];
    }
    if (Host == 0 && FallbackHostCluster == Number)
    {
        Host = FallbackHostSystem;
    }
    if (Host == 0)
    {
        Host = FirstSystemOf(Number);
    }
    if (Host <= 0)
    {
        return 0;
    }
    return Number * 10000 + Host * 100;
}

// The live actor of the viewed cluster's relay system at cluster level, None when there is none (the cluster has no
// relay then: no gate, no banner). Found in the map's own list of selectable objects (m_pDynamicObjects), by its tag and
// the Name of its table row, as FindSystemActor does, so a hidden system of another cluster with the same tag never
// counts. A cluster with no ClusterHosts entry (another mod's) takes its lowest visible, selectable system. Once a tick
// at cluster level: a call at any other level answers None before it touches the tick's answer, so a call at galaxy
// level early in the tick never hides the relay system from the dive's look right after its step into cluster level.
public function Actor HostActorAt()
{
    local Actor Item;
    local Actor Lowest;
    local string Wanted;
    local string ActorName;
    local int Cluster;
    local int HostWorld;
    local int NameRef;
    local int Number;
    local int LowestNumber;

    if (!RelayWanted() || GalaxyCam.m_nCurrentState != 2)
    {
        return None;
    }
    if (HostTick == TickCount)
    {
        return HostActor;
    }
    HostTick = TickCount;
    HostActor = None;
    Cluster = ViewedCluster();
    HostWorld = HostWorldOf(Cluster);
    NameRef = SystemNameRef(HostWorld);
    if (HostWorld != 0 && NameRef != 0)
    {
        Wanted = "System" $ TwoDigits((HostWorld / 100) % 100);
        foreach GalaxyCam.m_pDynamicObjects(Item)
        {
            if (Item == None || !SelectableActor(Item) || !(string(Item.Tag) ~= Wanted))
            {
                continue;
            }
            ActorName = string(Item.Name);
            if (ActorName == string(NameRef) || Left(ActorName, Len(string(NameRef)) + 1) == (string(NameRef) $ "_"))
            {
                HostActor = Item;
                return HostActor;
            }
        }
    }
    if (Cluster < ClusterHosts.Length && ClusterHosts[Cluster] != 0)
    {
        if (LoggedHostMiss != Cluster)
        {
            LoggedHostMiss = Cluster;
            LogInternal("Relay: no live actor of cluster " $ Cluster $ "'s relay system (Active_World " $ HostWorld
                $ ", name " $ NameRef $ "): no relay there", 'GalaxyMapNormandy');
        }
        return None;
    }
    foreach GalaxyCam.m_pDynamicObjects(Item)
    {
        if (Item != None && SelectableActor(Item) && Left(string(Item.Tag), 6) ~= "System")
        {
            Number = int(Mid(string(Item.Tag), 6));
            if (Number > 0 && (Lowest == None || Number < LowestNumber))
            {
                Lowest = Item;
                LowestNumber = Number;
            }
        }
    }
    if (Lowest != None && (FallbackHostCluster != Cluster || FallbackHostSystem != LowestNumber))
    {
        FallbackHostCluster = Cluster;
        FallbackHostSystem = LowestNumber;
        LogInternal("Relay: cluster " $ Cluster $ " has no ClusterHosts entry: its relay system is " $ Lowest $ " (System"
            $ TwoDigits(LowestNumber) $ ")", 'GalaxyMapNormandy');
    }
    HostActor = Lowest;
    return HostActor;
}

// An actor the map can select and enter: live, shown, not an asteroid belt (bStatic or bTickIsDisabled, the Enter
// button's test).
public function bool SelectableActor(Actor Item)
{
    return Item != None && !Item.bDeleteMe && !Item.bHidden && !Item.bStatic && !Item.bTickIsDisabled;
}

// The number of the cluster the map shows (the 08 of Cluster08): the camera's cluster, else Current_Galaxy_Viewing.
public function int ViewedCluster()
{
    local Actor Cluster;

    Cluster = GalaxyCam.m_pSelectedCluster;
    if (Cluster != None && !Cluster.bDeleteMe && Left(string(Cluster.Tag), 7) ~= "Cluster")
    {
        return int(Mid(string(Cluster.Tag), 7));
    }
    return BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(105) / 10000;
}

// The map's live actor of the Normandy's cluster, at galaxy level or in system view (the map keeps the galaxy's clusters
// in m_pDynamicObjects there), None when it is not in that list.
public function Actor OwnClusterActor()
{
    local Actor Item;
    local string Wanted;

    Wanted = "Cluster" $ TwoDigits(BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) / 10000);
    foreach GalaxyCam.m_pDynamicObjects(Item)
    {
        if (Item != None && !Item.bDeleteMe && string(Item.Tag) ~= Wanted)
        {
            return Item;
        }
    }
    return None;
}

// At cluster level, the selected system when it is another one of the Normandy's cluster than the Normandy's (a pick
// of it is a travel), else None.
public function Actor OtherSystemSelected()
{
    local Actor Item;
    local int Number;
    local int World;

    Item = GalaxyCam.m_pSelectedObject;
    if (GalaxyCam.m_nCurrentState != 2 || !SelectableActor(Item) || !(Left(string(Item.Tag), 6) ~= "System"))
    {
        return None;
    }
    Number = int(Mid(string(Item.Tag), 6));
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (Number <= 0 || Number == (World / 100) % 100)
    {
        return None;
    }
    return Item;
}

// The edge, on each active tick of the open map, before the gate (UpdateGate reads it). TRUE when it moved the map to
// another level in this tick (the way out cut to cluster level).
// Off: a settled system view, once the ship holds GalaxyMapNormandy_SFX (the arrows' mesh is in it), builds the edge
// (BuildEdge); a zoom from cluster view into a system the player picked is an entry (BeginEntry).
// Armed: each settled tick the edge's cursor reach is written again (the map writes its own on every level change) and
// the banners are shown; the ship past the circle with nothing selected leaves (LeaveSystem); a zoom, a pause, a trip,
// another system or a change of the widest orbit shown (ShownOrbit against the circle's EdgeOrbit) takes the edge down,
// and the next settled system view builds it again. Waiting: the same writes, but no way out; Armed once the ship or
// the cursor is inside the circle (ShipPastCircle).
// Leaving: until cluster view settles. Entering: on the first tick of the zoom's half at system level, before the camera
// draws any of it, the zoom is aimed at the entry spot and the edge is built (AimEntry, Landing); else at the first
// settled tick of system view the ship goes in at the edge with one cut of the camera (PlaceEntry), then the edge is
// built. Landing: until the zoom ends, then LandEntry; it holds the edge as Armed does, with no banners and no way out.
// Fail open: with no edge, Back keeps the map's own way up to cluster view (UpdateGate).
public function bool UpdateEdge(float DeltaTime)
{
    local bool bSettled;
    local string Why;

    if (GalaxyCam.m_nCurrentState != 3)
    {
        EdgeFailedWorld = 0;
    }
    if (!bSystemEdge || !RelayWanted() || Trip != ERelayTrip.RT_None)
    {
        SetEdge(EEdge.EG_Off, "no relays in this opening, or a relay trip runs");
        return FALSE;
    }
    if (Edge == EEdge.EG_Entering && Handler.oPanel != EdgePanel)
    {
        SetEdge(EEdge.EG_Off, "the map opened again");
    }
    bSettled = GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0 && !GalaxyCam.m_bPaused;
    if (Edge == EEdge.EG_Armed || Edge == EEdge.EG_Waiting)
    {
        if (!bSettled)
        {
            SetEdge(EEdge.EG_Off, "the map left settled system view (level " $ GalaxyCam.m_nCurrentState $ ", zoom "
                $ GalaxyCam.m_fZoomTime $ ")");
        }
        else if (GalaxyCam.m_nActiveWorld / 100 != EdgeWorld || EdgeCircle == None || EdgeCircle.bDeleteMe)
        {
            SetEdge(EEdge.EG_Off, "another system, or the circle is gone");
        }
        else if (ShownOrbit() != EdgeOrbit)
        {
            // ShownOrbit is cached and measures from the map's value (TrueOrbit) while the reach is written, so this
            // holds still unless one of its inputs changed.
            SetEdge(EEdge.EG_Off, "the widest orbit shown changed: " $ ShownOrbit() $ ", the circle's " $ EdgeOrbit);
        }
        else
        {
            GalaxyCam.m_fMaxOrbitDistance = EdgeRaised;
            SyncRelay();
            Relay.ShowEdge(EdgeSpots, EdgeNames, EdgeWorlds, EdgeRelayArrow);
            if (Edge == EEdge.EG_Waiting)
            {
                if (!ShipPastCircle())
                {
                    SetEdge(EEdge.EG_Armed, "the ship or the cursor is inside the circle at " $ EdgeShare * EdgeOrbit
                        $ ": the way out is open");
                }
                return FALSE;
            }
            if (ShipOutside())
            {
                return LeaveSystem(DeltaTime);
            }
            return FALSE;
        }
    }
    if (Edge == EEdge.EG_Landing)
    {
        EdgeTime += DeltaTime;
        if (GalaxyCam.m_nCurrentState != 3)
        {
            SetEdge(EEdge.EG_Off, "the map left system level during the entry's zoom (level "
                $ GalaxyCam.m_nCurrentState $ ")");
        }
        else if (EdgeTime > EntryTimeout)
        {
            SetEdge(EEdge.EG_Off, "the watchdog: " $ EntryTimeout
                $ " s of the entry's zoom without a settled system view");
        }
        else if (EntryLandingDue())
        {
            LandEntry();
        }
        return FALSE;
    }
    if (Edge == EEdge.EG_Leaving)
    {
        EdgeTime += DeltaTime;
        if (GalaxyCam.m_nCurrentState == 2 && GalaxyCam.m_fZoomTime == 0.0)
        {
            SetEdge(EEdge.EG_Off, "at cluster view");
        }
        else if (EdgeTime > EdgeLeaveTimeout)
        {
            SetEdge(EEdge.EG_Off, "the watchdog: " $ EdgeLeaveTimeout $ " s of open map without cluster view");
        }
        else if (bSettled)
        {
            SetEdge(EEdge.EG_Off, "the zoom out of system view did not run");
        }
        return FALSE;
    }
    if (Edge == EEdge.EG_Entering)
    {
        EdgeTime += DeltaTime;
        if (GalaxyCam.m_nCurrentState == 1 || GalaxyCam.m_nCurrentState == 4)
        {
            SetEdge(EEdge.EG_Off, "the map went to level " $ GalaxyCam.m_nCurrentState $ ", not into the system");
            return FALSE;
        }
        if (EdgeTime > EntryTimeout)
        {
            SetEdge(EEdge.EG_Off, "the watchdog: " $ EntryTimeout $ " s of open map without system view");
            return FALSE;
        }
        if (bEntryAim && GalaxyCam.m_nCurrentState == 3 && !GalaxyCam.m_bFirstStage && GalaxyCam.m_bTransitionDown
            && GalaxyCam.m_fZoomTime >= 0.4999 && !GalaxyCam.m_bPaused)
        {
            // StartTransition writes 0.5 when the half at system level starts, and the camera's first tick of that half,
            // after this one in the frame, lowers it: so this is aimed once, before any frame of it is drawn, and never
            // in the middle of the zoom (a pause holds the zoom at 0.5 until the first tick it runs again).
            if (!AimEntry(Why))
            {
                LogInternal("Edge: the zoom into system view is not aimed (" $ Why
                    $ "): the ship goes in once system view settles", 'GalaxyMapNormandy');
            }
            return FALSE;
        }
        if (!bSettled || !PlaceEntry())
        {
            return FALSE;
        }
        BuildEdge();
        return FALSE;
    }
    if (GalaxyCam.m_nCurrentState == 2 && GalaxyCam.m_fZoomTime != 0.0 && GalaxyCam.m_bTransitionDown
        && GalaxyCam.m_bFirstStage)
    {
        BeginEntry("zoom from cluster view into a system");
        return FALSE;
    }
    if (bSettled && EdgeMayBuild())
    {
        BuildEdge();
    }
    return FALSE;
}

// What the edge needs before a settled system view builds it (UpdateEdge), read by the landing's gate too: the ship
// holds GalaxyMapNormandy_SFX (the arrows' mesh is in it), and no build has failed in this system since the map came to
// system level. A build that fails at the landing itself (BuildEdge: no orbit, no circle template) cannot be told
// beforehand.
public function bool EdgeMayBuild()
{
    return SFXState == ESFXState.ESS_Held && EdgeFailedWorld != GalaxyCam.m_nActiveWorld / 100;
}

// The only writer of Edge. Each change logs one line and restarts the state's timer. Leaving the edge up (Building,
// Waiting, Armed or Landing, to anything but Waiting, Armed or Landing) takes down all it wrote (DropEdge): Landing
// holds the edge as Waiting and Armed do. Waiting, Armed and Landing write the edge's cursor reach at once, before the
// camera's tick of this frame would pull a cursor past the map's own reach back in: EdgeReach widest orbits the map can
// show, so in Widow less than the map's own reach (1.6 times 55.91 against 1.2 times 117.09), and the camera's tick then
// pulls a cursor out there in to the edge's reach. The camera's clamp runs only in its settled code, so the reach
// written at the entry's aim (Landing) is there for the zoom's first settled frame. EntryPlace is cleared on every change
// to anything but Landing.
public function SetEdge(EEdge NewEdge, string Why)
{
    local EEdge OldEdge;

    if (NewEdge == Edge)
    {
        return;
    }
    OldEdge = Edge;
    Edge = NewEdge;
    EdgeTime = 0.0;
    LogInternal("Edge: " $ GetEnum(Enum'EEdge', OldEdge) $ " -> " $ GetEnum(Enum'EEdge', NewEdge) $ " (" $ Why $ ")",
        'GalaxyMapNormandy');
    if ((OldEdge == EEdge.EG_Building || OldEdge == EEdge.EG_Waiting || OldEdge == EEdge.EG_Armed
            || OldEdge == EEdge.EG_Landing)
        && NewEdge != EEdge.EG_Waiting && NewEdge != EEdge.EG_Armed && NewEdge != EEdge.EG_Landing)
    {
        DropEdge();
    }
    if ((NewEdge == EEdge.EG_Waiting || NewEdge == EEdge.EG_Armed || NewEdge == EEdge.EG_Landing) && GalaxyCam != None)
    {
        EdgeRaised = EdgeReach * EdgeOrbit / 1.2;
        GalaxyCam.m_fMaxOrbitDistance = EdgeRaised;
    }
    if (NewEdge != EEdge.EG_Landing)
    {
        EntryPlace = vect(0.0, 0.0, 0.0);
    }
    EdgePanel = None;
    if (NewEdge == EEdge.EG_Entering && Handler != None)
    {
        EdgePanel = Handler.oPanel;
    }
}

// What the edge wrote, undone: the circle and the arrows destroyed, their banners hidden, the camera's reach back to the
// map's own, EdgeMapOrbit (only while it still holds ours: the map writes its own at each level change).
public function DropEdge()
{
    local DynamicSMActor_Spawnable Arrow;

    if (EdgeCircle != None && !EdgeCircle.bDeleteMe)
    {
        EdgeCircle.Destroy();
    }
    EdgeCircle = None;
    foreach EdgeArrows(Arrow)
    {
        if (Arrow != None && !Arrow.bDeleteMe)
        {
            Arrow.Destroy();
        }
    }
    EdgeArrows.Length = 0;
    EdgeSpots.Length = 0;
    EdgeNames.Length = 0;
    EdgeWorlds.Length = 0;
    EdgeRelayArrow = -1;
    if (Relay != None)
    {
        SyncRelay();
        Relay.HideEdge();
    }
    if (EdgeRaised > 0.0 && GalaxyCam != None && GalaxyCam.m_fMaxOrbitDistance == EdgeRaised)
    {
        GalaxyCam.m_fMaxOrbitDistance = EdgeMapOrbit;
    }
    EdgeRaised = 0.0;
}

// The map is not active (a Kismet pause, or closed): a system picked at cluster view waits through the pause of its
// travel for its system view, while its panel is still open; anything else of the edge comes down.
public function EdgeInactive()
{
    if (Edge == EEdge.EG_Entering && PanelLive(EdgePanel))
    {
        return;
    }
    SetEdge(EEdge.EG_Off, "the map paused or closed");
}

// The system's widest orbit as the map set it: the camera's m_fMaxOrbitDistance, or, while that holds the edge's
// reach, the value it held before (EdgeMapOrbit). The map's own cursor reach is 1.2 times it: the parking stays within
// that, DropEdge puts it back, and ShownOrbit starts from it.
public function float TrueOrbit()
{
    if (EdgeRaised > 0.0 && GalaxyCam.m_fMaxOrbitDistance == EdgeRaised)
    {
        return EdgeMapOrbit;
    }
    return GalaxyCam.m_fMaxOrbitDistance;
}

// The widest orbit the map can show: TrueOrbit without the Planet rows the map never shows (WorkOutShownOrbit). The
// relay's spot, the circle, the arrows, the entry, the edge's reach and the way out measure from it, and an armed edge
// whose circle no longer matches it is built again (UpdateEdge). Anything but a system view with a star and an orbit
// gives TrueOrbit itself. Worked out again only when one of its inputs changes (ShownKey*), so it is cheap to call every
// frame.
public function float ShownOrbit()
{
    local Actor Farthest;
    local float Orbit;
    local int FarthestAt;

    Orbit = TrueOrbit();
    if (GalaxyCam.m_nCurrentState != 3 || GalaxyCam.m_pCenterObject == None || Orbit <= 0.0)
    {
        return Orbit;
    }
    if (ShownKeyWorld != GalaxyCam.m_nActiveWorld / 100 || ShownKeyCentre != GalaxyCam.m_pCenterObject
        || ShownKeyObjects != GalaxyCam.m_pDynamicObjects.Length || ShownKeyOrbit != Orbit
        || ShownKeyTable != GalaxyCam.m_pPlanetTable || ShownKeySystems != GalaxyCam.m_pSystemTable
        || ShownKeyClusters != GalaxyCam.m_pClusterTable || ShownKeyFarthest != DynamicObjectAt(ShownKeyFarthestAt)
        || (ShownKeyFarthest != None
            && (ShownKeyFarthest.bDeleteMe || ShownKeyFarthest.bHidden != ShownKeyFarthestHidden)))
    {
        ShownKeyWorld = GalaxyCam.m_nActiveWorld / 100;
        ShownKeyCentre = GalaxyCam.m_pCenterObject;
        ShownKeyObjects = GalaxyCam.m_pDynamicObjects.Length;
        ShownKeyOrbit = Orbit;
        ShownKeyTable = GalaxyCam.m_pPlanetTable;
        ShownKeySystems = GalaxyCam.m_pSystemTable;
        ShownKeyClusters = GalaxyCam.m_pClusterTable;
        ShownOrbitNow = WorkOutShownOrbit(Orbit, Farthest, FarthestAt);
        ShownKeyFarthest = Farthest;
        ShownKeyFarthestAt = FarthestAt;
        ShownKeyFarthestHidden = Farthest != None && Farthest.bHidden;
    }
    return ShownOrbitNow;
}

// The map's list entry at Index, None when Index is not in the list.
public function Actor DynamicObjectAt(int Index)
{
    if (Index < 0 || Index >= GalaxyCam.m_pDynamicObjects.Length)
    {
        return None;
    }
    return GalaxyCam.m_pDynamicObjects[Index];
}

// The distance from the star to the farthest Planet row's actor, measured flat, over the rows the map can show: only a
// hidden actor can be a row it never shows (NeverShownRow), and a shown one always counts. Orbit (the map's own widest
// orbit) when no row is left out, when a left-out row is not the farthest, when every row is left out, or when the rows'
// farthest is not the map's own widest orbit (the list is not the one the map measured): fail open. Farthest and
// FarthestAt give the farthest row's actor and its index in the list (None and -1 for none), for ShownOrbit's key. Logs
// one line each time it runs, which ShownOrbit makes once per change of its inputs.
public function float WorkOutShownOrbit(float Orbit, out Actor Farthest, out int FarthestAt)
{
    local Actor Item;
    local Bio2DA Planets;
    local Vector Delta;
    local float Distance;
    local float Widest;
    local float FarthestDistance;
    local float LeftOut;
    local string Prefix;
    local string WidestNote;
    local string LeftNote;
    local int SystemRow;
    local int RowId;
    local int Rows;
    local int Index;

    Farthest = None;
    FarthestAt = -1;
    Planets = GalaxyCam.m_pPlanetTable;
    SystemRow = ViewedSystemRow();
    Prefix = "Orbit: Active_World " $ GalaxyCam.m_nActiveWorld $ ": ";
    for (Index = 0; Index < GalaxyCam.m_pDynamicObjects.Length; Index++)
    {
        Item = GalaxyCam.m_pDynamicObjects[Index];
        // The map's own test of a Planet row's actor: "Planet" and two characters ("PlanetNN Circle" and "PlanetNN
        // Ring" fail it).
        if (Item == None || Item.bDeleteMe || Len(string(Item.Tag)) != 8 || !(Left(string(Item.Tag), 6) ~= "Planet"))
        {
            continue;
        }
        Delta = Item.Location - GalaxyCam.m_pCenterObject.Location;
        Delta.Z = 0.0;
        Distance = VSize(Delta);
        Rows++;
        if (Farthest == None || Distance > FarthestDistance)
        {
            Farthest = Item;
            FarthestAt = Index;
            FarthestDistance = Distance;
        }
        if (Item.bHidden && NeverShownRow(Item, Planets, SystemRow, RowId))
        {
            if (Distance > LeftOut)
            {
                LeftOut = Distance;
                LeftNote = string(Item.Tag) $ " " $ string(Item.Name) $ " (row " $ RowId $ ") at " $ Distance;
            }
            continue;
        }
        if (Distance > Widest)
        {
            Widest = Distance;
            WidestNote = string(Item.Tag) $ " " $ string(Item.Name);
        }
    }
    if (Rows == 0 || Abs(FarthestDistance - Orbit) > 0.5)
    {
        LogInternal(Prefix $ "the map's widest orbit " $ Orbit $ " is not the farthest of its " $ Rows
            $ " Planet rows (" $ FarthestDistance $ "): the edge measures from the map's", 'GalaxyMapNormandy');
        return Orbit;
    }
    if (LeftOut <= Widest + 0.5 || Widest <= 0.0)
    {
        if (LeftOut > 0.0)
        {
            LogInternal(Prefix $ "widest orbit " $ Orbit $ " (" $ WidestNote $ "); " $ LeftNote
                $ " is a row the map never shows, but not the farthest (or every row is one): the edge measures"
                $ " from the map's", 'GalaxyMapNormandy');
        }
        else
        {
            LogInternal(Prefix $ "widest orbit " $ Orbit $ " (" $ WidestNote $ "), every row can show",
                'GalaxyMapNormandy');
        }
        return Orbit;
    }
    LogInternal(Prefix $ "the widest orbit the map can show is " $ Widest $ " (" $ WidestNote $ "); the map's own "
        $ Orbit $ " comes from " $ LeftNote $ ", a row it never shows", 'GalaxyMapNormandy');
    return Widest;
}

// A Planet row the map never shows: not an asteroid belt (OrbitRing 2 draws its ring), and both its Visible and its
// Usable tests "never": a conditional (its ...Conditional column not 0) whose function is -1 or 975 (the plot manager's
// F975 returns FALSE). The scan cannot show such a row either, as it needs a usable one. The row is the one the actor's
// name gives ("<Name string id>_<row index>", as the map names the actors it makes), checked against the table, else the
// viewed system's row with the actor's tag (the map's own lookup when it scans). FALSE when anything cannot be read: the
// row then counts. RowId is the row's number, for the log.
public function bool NeverShownRow(Actor Item, Bio2DA Planets, int SystemRow, out int RowId)
{
    local string Text;
    local int Under;
    local int Index;
    local int Ring;
    local int VisibleCond;
    local int VisibleFunc;
    local int UsableCond;
    local int UsableFunc;

    if (Planets == None || SystemRow < 0)
    {
        return FALSE;
    }
    Index = -1;
    Text = string(Item.Name);
    Under = InStr(Text, "_");
    if (Under > 0 && PlanetRowIs(Planets, int(Mid(Text, Under + 1)), int(Left(Text, Under)), Item.Tag, SystemRow))
    {
        Index = int(Mid(Text, Under + 1));
    }
    if (Index < 0)
    {
        Index = PlanetRowOf(Planets, Item.Tag, SystemRow);
    }
    if (Index < 0 || !Planets.GetIntEntryIN(Index, 'OrbitRing', Ring)
        || !Planets.GetIntEntryIN(Index, 'VisibleConditional', VisibleCond)
        || !Planets.GetIntEntryIN(Index, 'VisibleFunction', VisibleFunc)
        || !Planets.GetIntEntryIN(Index, 'UsableConditional', UsableCond)
        || !Planets.GetIntEntryIN(Index, 'UsableFunction', UsableFunc))
    {
        return FALSE;
    }
    RowId = Planets.GetRowNumber(Index);
    return Ring != 2 && VisibleCond != 0 && (VisibleFunc == 975 || VisibleFunc == -1) && UsableCond != 0
        && (UsableFunc == 975 || UsableFunc == -1);
}

// Index Index of the planet table is this actor's row: its Name string id, its Label (the actor's tag) and its system.
public function bool PlanetRowIs(Bio2DA Planets, int Index, int NameRef, Name Tag, int SystemRow)
{
    local name Label;
    local int Value;

    if (Index < 0 || Index >= Planets.GetNumRows())
    {
        return FALSE;
    }
    return Planets.GetIntEntryIN(Index, 'Name', Value) && Value == NameRef
        && Planets.GetNameEntryIN(Index, 'Label', Label) && string(Label) ~= string(Tag)
        && Planets.GetIntEntryIN(Index, 'System', Value) && Value == SystemRow;
}

// The planet table's index of the row with this Label in system SystemRow, -1 for none: the map's own lookup when it
// scans (System and Label together are unique in every row LE1 loads).
public function int PlanetRowOf(Bio2DA Planets, Name Tag, int SystemRow)
{
    local name Label;
    local int Row;
    local int Value;

    for (Row = 0; Row < Planets.GetNumRows(); Row++)
    {
        if (Planets.GetIntEntryIN(Row, 'System', Value) && Value == SystemRow
            && Planets.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= string(Tag))
        {
            return Row;
        }
    }
    return -1;
}

// The row number, in the map's system table, of the system the camera shows (its Planet rows name it in their System
// column), -1 for none.
public function int ViewedSystemRow()
{
    local int Index;

    Index = ViewedSystemIndex();
    if (Index < 0)
    {
        return -1;
    }
    return GalaxyCam.m_pSystemTable.GetRowNumber(Index);
}

// The index, in the map's system table, of the system the camera shows, -1 for none: SystemNameRef's loop.
public function int ViewedSystemIndex()
{
    local Bio2DA Systems;
    local string Wanted;
    local name Label;
    local int ClusterRow;
    local int Row;
    local int Cluster;

    Systems = GalaxyCam.m_pSystemTable;
    if (Systems == None || (GalaxyCam.m_nActiveWorld / 100) % 100 == 0)
    {
        return -1;
    }
    ClusterRow = ClusterRowOf(GalaxyCam.m_nActiveWorld / 10000);
    Wanted = "System" $ TwoDigits((GalaxyCam.m_nActiveWorld / 100) % 100);
    for (Row = 0; ClusterRow >= 0 && Row < Systems.GetNumRows(); Row++)
    {
        if (Systems.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= Wanted
            && Systems.GetIntEntryIN(Row, 'Cluster', Cluster) && Cluster == ClusterRow)
        {
            return Row;
        }
    }
    return -1;
}

// The system the camera shows has ShowNebula set in the map's system table (the map then draws its nebula: in LE1 only
// Widow). FALSE when it cannot be read.
public function bool ViewedSystemShowsNebula()
{
    local int Index;
    local int Nebula;

    Index = ViewedSystemIndex();
    return Index >= 0 && GalaxyCam.m_pSystemTable.GetIntEntryIN(Index, 'ShowNebula', Nebula) && Nebula == 1;
}

// The circle, then the arrows, round the system the camera shows, EdgeShare widest orbits the map can show out. Armed
// with the circle, even with no arrow (a system alone in its cluster); Waiting when the ship is already past the circle.
// bLanding (AimEntry, on the first tick of the entry's zoom): Landing instead, until the zoom ends (LandEntry). No
// circle: Off, and no new try in this system view (fail open).
public function BuildEdge(optional bool bLanding)
{
    local string Note;
    local string Why;

    SetEdge(EEdge.EG_Building, "system view of Active_World " $ GalaxyCam.m_nActiveWorld);
    EdgeMapOrbit = TrueOrbit();
    EdgeOrbit = ShownOrbit();
    EdgeWorld = GalaxyCam.m_nActiveWorld / 100;
    if (GalaxyCam.m_pCenterObject == None || EdgeOrbit <= 0.0 || EdgeMapOrbit <= 0.0)
    {
        FailEdge("no centre object or no orbit (" $ EdgeOrbit $ ", the map's " $ EdgeMapOrbit $ ")");
        return;
    }
    if (!MakeCircle(GalaxyCam.m_pCenterObject.Location))
    {
        FailEdge("no circle: no actor tagged " $ CircleTemplateTag $ " with a mesh, or the spawn failed");
        return;
    }
    Note = MakeArrows(GalaxyCam.m_pCenterObject.Location);
    Why = "circle " $ EdgeShare * EdgeOrbit $ " out (widest orbit shown " $ EdgeOrbit $ ", the map's " $ EdgeMapOrbit
        $ "), " $ EdgeArrows.Length $ " arrows" $ Note;
    if (bLanding)
    {
        SetEdge(EEdge.EG_Landing,
            Why $ "; the entry's zoom ends on the ship: the banners and the way out wait for its end");
        return;
    }
    if (ShipPastCircle())
    {
        SetEdge(EEdge.EG_Waiting, Why
            $ "; the ship is already past the circle: the way out opens once the ship or the cursor has been inside");
        return;
    }
    SetEdge(EEdge.EG_Armed, Why);
}

public function FailEdge(string Why)
{
    EdgeFailedWorld = GalaxyCam.m_nActiveWorld / 100;
    SetEdge(EEdge.EG_Off, "fail open, " $ Why);
}

// The edge's circle: an orbit line (OrbitLine) round the star at EdgeShare times the widest orbit the map can show
// (EdgeOrbit), in EdgeColour, its Width EdgeWidthShare times its scale.
public function bool MakeCircle(Vector Centre)
{
    local MaterialInstanceConstant Line;

    EdgeCircle = OrbitLine(Centre, EdgeShare * EdgeOrbit, EdgeWidthShare, 1.0, TRUE, EdgeColour, Line);
    return EdgeCircle != None;
}

// A copy of the map's own orbit line (the level's template actor, found by its tag as the map's own code finds it; no
// reference to the level's assets), round Centre at Radius: the map scales the ring mesh by a tenth of an orbit's radius
// and gives its line a Width of three times that and an Intensity of 1, in a new instance of the template's material.
// Ours has a Width of WidthShare times its scale, the given Intensity, Tint as its Colour when bTint (else the template's
// own colour, as the map's own lines), and is drawn in the template's depth group. Line is the new material instance
// (None if none was made). None when there is no template or the spawn failed.
public function DynamicSMActor_Spawnable OrbitLine(Vector Centre, float Radius, float WidthShare, float Intensity,
    bool bTint, LinearColor Tint, out MaterialInstanceConstant Line)
{
    local DynamicSMActor_Spawnable Copy;
    local InterpActor Template;
    local InterpActor Item;
    local float Scale;

    Line = None;

    foreach DynamicActors(Class'InterpActor', Item)
    {
        if (Item.Tag == CircleTemplateTag && Item.StaticMeshComponent != None && Item.StaticMeshComponent.StaticMesh != None)
        {
            Template = Item;
            break;
        }
    }
    if (Template == None)
    {
        return None;
    }
    Copy = Spawn(Class'DynamicSMActor_Spawnable', , , Centre, Template.Rotation, , , TRUE);
    if (Copy == None)
    {
        return None;
    }
    Copy.SetCollision(FALSE, FALSE, FALSE);
    Copy.SetStaticMesh(Template.StaticMeshComponent.StaticMesh);
    Scale = 0.1 * Radius;
    Copy.SetDrawScale3D(vect(1.0, 1.0, 1.0) * Scale);
    Copy.StaticMeshComponent.SetDepthPriorityGroup(Template.StaticMeshComponent.DepthPriorityGroup);
    Copy.StaticMeshComponent.SetMaterial(0, Template.StaticMeshComponent.GetMaterial(0));
    Line = Copy.StaticMeshComponent.CreateAndSetMaterialInstanceConstant(0);
    if (Line != None)
    {
        if (bTint)
        {
            Line.SetVectorParameterValue('Colour', Tint);
        }
        Line.SetScalarParameterValue('Width', WidthShare * Scale);
        Line.SetScalarParameterValue('Intensity', Intensity);
    }
    return Copy;
}

// One arrow on the circle toward each other system of the cluster that the map shows at cluster view: the table rows of
// the camera's cluster, each one's live actor found among the map's objects by its tag and the Name of its row (as
// HostActorAt finds the relay system), shown and selectable (a hidden system gets no arrow, as in ME2). The bearing is
// the one the two systems have at cluster view: from the systems' actors, which stay where the cluster laid them out,
// else from the table's X and Y (the layout places a system at X * 630, Y * 630). The arrow's tip points out (ME2: yaw
// 90 degrees less than the bearing). Returns a note for the log, one entry per row.
public function string MakeArrows(Vector Centre)
{
    local Bio2DA Systems;
    local DynamicSMActor_Spawnable Arrow;
    local Actor Here;
    local Actor There;
    local Name Label;
    local Vector Spot;
    local Rotator Facing;
    local string Note;
    local float HereX;
    local float HereY;
    local float ThereX;
    local float ThereY;
    local float Bearing;
    local float TableBearing;
    local int ClusterNumber;
    local int ClusterRow;
    local int Current;
    local int HostNumber;
    local int Row;
    local int Cluster;
    local int Number;
    local int NameRef;
    local int HereName;

    EdgeRelayArrow = -1;
    Systems = GalaxyCam.m_pSystemTable;
    ClusterNumber = GalaxyCam.m_nActiveWorld / 10000;
    ClusterRow = ClusterRowOf(ClusterNumber);
    Current = (GalaxyCam.m_nActiveWorld / 100) % 100;
    if (Systems == None || ClusterRow < 0 || Current <= 0
        || !EdgeTableRow(Systems, ClusterRow, Current, HereX, HereY, HereName))
    {
        return ", no table row for Active_World " $ GalaxyCam.m_nActiveWorld;
    }
    if (ArrowMesh == None)
    {
        ArrowMesh = StaticMesh(DynamicLoadObject(ArrowMeshPath, Class'StaticMesh'));
    }
    if (ArrowMesh == None)
    {
        return ", no arrow mesh at " $ ArrowMeshPath;
    }
    HostNumber = (HostWorldOf(ClusterNumber) / 100) % 100;
    Here = EdgeSystemActor(Current, HereName, FALSE);
    for (Row = 0; Row < Systems.GetNumRows(); Row++)
    {
        if (!Systems.GetIntEntryIN(Row, 'Cluster', Cluster) || Cluster != ClusterRow || !Systems.GetNameEntryIN(Row, 'Label', Label)
            || !(Left(string(Label), 6) ~= "System"))
        {
            continue;
        }
        Number = int(Mid(string(Label), 6));
        if (Number <= 0 || Number == Current || !Systems.GetIntEntryIN(Row, 'Name', NameRef))
        {
            continue;
        }
        There = EdgeSystemActor(Number, NameRef, TRUE);
        if (There == None)
        {
            Note = Note $ "; " $ string(Label) $ " not shown";
            continue;
        }
        TableBearing = 0.0;
        if (Systems.GetFloatEntryIN(Row, 'X', ThereX) && Systems.GetFloatEntryIN(Row, 'Y', ThereY))
        {
            TableBearing = Atan2(ThereY - HereY, ThereX - HereX);
        }
        Bearing = TableBearing;
        if (Here != None)
        {
            Bearing = Atan2(There.Location.Y - Here.Location.Y, There.Location.X - Here.Location.X);
        }
        Spot = Centre;
        Spot.X += Cos(Bearing) * EdgeShare * EdgeOrbit;
        Spot.Y += Sin(Bearing) * EdgeShare * EdgeOrbit;
        Facing.Yaw = int(Bearing * 32768.0 / 3.14159265) - 16384;
        Arrow = Spawn(Class'DynamicSMActor_Spawnable', , , Spot, Facing, , , TRUE);
        if (Arrow == None)
        {
            Note = Note $ "; " $ string(Label) $ " arrow spawn failed";
            continue;
        }
        Arrow.SetCollision(FALSE, FALSE, FALSE);
        Arrow.SetStaticMesh(ArrowMesh);
        Arrow.SetDrawScale(ArrowScale);
        EdgeArrows.AddItem(Arrow);
        EdgeSpots.AddItem(Spot);
        EdgeNames.AddItem(NameRef);
        EdgeWorlds.AddItem(ClusterNumber * 10000 + Number * 100);
        if (Number == HostNumber)
        {
            EdgeRelayArrow = EdgeArrows.Length - 1;
        }
        Note = Note $ "; " $ string(Label) $ " (" $ NameRef $ (Number == HostNumber ? ", relay" : "") $ ") at "
            $ int(Bearing * 180.0 / 3.14159265) $ " deg (table " $ int(TableBearing * 180.0 / 3.14159265) $ ")";
    }
    return Note;
}

// The X, Y and Name of the system table's row for system Number of the cluster table's row ClusterRow.
public function bool EdgeTableRow(Bio2DA Systems, int ClusterRow, int Number, out float X, out float Y, out int NameRef)
{
    local Name Label;
    local int Row;
    local int Cluster;

    for (Row = 0; Row < Systems.GetNumRows(); Row++)
    {
        if (Systems.GetIntEntryIN(Row, 'Cluster', Cluster) && Cluster == ClusterRow && Systems.GetNameEntryIN(Row, 'Label', Label)
            && string(Label) ~= ("System" $ TwoDigits(Number)))
        {
            return Systems.GetFloatEntryIN(Row, 'X', X) && Systems.GetFloatEntryIN(Row, 'Y', Y)
                && Systems.GetIntEntryIN(Row, 'Name', NameRef);
        }
    }
    return FALSE;
}

// The live actor of system Number among the map's objects, by its tag and its row's Name string id; with bShown, only
// one the map shows at cluster view (EdgeSystemShown).
public function Actor EdgeSystemActor(int Number, int NameRef, bool bShown)
{
    local Actor Item;
    local string Wanted;
    local string ActorName;

    Wanted = "System" $ TwoDigits(Number);
    foreach GalaxyCam.m_pDynamicObjects(Item)
    {
        if (Item == None || Item.bDeleteMe || !(string(Item.Tag) ~= Wanted) || (bShown && !EdgeSystemShown(Item)))
        {
            continue;
        }
        ActorName = string(Item.Name);
        if (ActorName == string(NameRef) || Left(ActorName, Len(string(NameRef)) + 1) == (string(NameRef) $ "_"))
        {
            return Item;
        }
    }
    return None;
}

// A system the map shows at cluster view and lets the player pick (SelectableActor).
public function bool EdgeSystemShown(Actor Item)
{
    return SelectableActor(Item);
}

// The way out (Armed): the ship is past the circle (ShipPastCircle), nothing is selected and the cursor is off the relay.
public function bool ShipOutside()
{
    if (GalaxyCam.m_pSelectedObject != None || bRelayHovered)
    {
        return FALSE;
    }
    return ShipPastCircle();
}

// Both the cursor and the ship (when it is shown) are past the circle, measured flat from the star. Going out the cursor
// leads, so this waits for the ship; coming in, the cursor inside is enough. Waiting turns to Armed once it is FALSE.
public function bool ShipPastCircle()
{
    local Vector Offset;

    if (Ring == None || GalaxyCam.m_pCenterObject == None)
    {
        return FALSE;
    }
    Offset = Ring.Location - GalaxyCam.m_pCenterObject.Location;
    Offset.Z = 0.0;
    if (VSize(Offset) <= EdgeShare * EdgeOrbit)
    {
        return FALSE;
    }
    if (Ship == None || Ship.bHidden)
    {
        return TRUE;
    }
    Offset = Ship.Location - GalaxyCam.m_pCenterObject.Location;
    Offset.Z = 0.0;
    return VSize(Offset) > EdgeShare * EdgeOrbit;
}

// Out of the system to cluster view, the ship on the system it left (the map's own way up puts the cursor there): the
// map's own Back, sent as the movie sends it (its zoom out with its blur), or with EdgeExitMode 0, or when the map did
// not start its zoom, a cut to cluster level (CamStep). TRUE when the level changed in this tick.
public function bool LeaveSystem(float DeltaTime)
{
    local Vector Offset;

    Offset = (Ship != None ? Ship.Location : Ring.Location) - GalaxyCam.m_pCenterObject.Location;
    Offset.Z = 0.0;
    SetEdge(EEdge.EG_Leaving, "the ship is " $ VSize(Offset) $ " from the star, past the edge at " $ EdgeShare * EdgeOrbit);
    SetGate(EGate.G_Vanilla, FALSE);
    if (EdgeExitMode == 1 && SendMovieCommand(Handler.oPanel, VanillaBack()) && GalaxyCam.m_nCurrentState == 3
        && GalaxyCam.m_fZoomTime != 0.0 && !GalaxyCam.m_bTransitionDown)
    {
        LogInternal("Edge: out by the map's own zoom", 'GalaxyMapNormandy');
        return FALSE;
    }
    if (GalaxyCam.m_nCurrentState != 3 || GalaxyCam.m_fZoomTime != 0.0)
    {
        LogInternal("Edge: after Back, level " $ GalaxyCam.m_nCurrentState $ ", zoom " $ GalaxyCam.m_fZoomTime
            $ (GalaxyCam.m_bTransitionDown ? " down" : " up"), 'GalaxyMapNormandy');
        return GalaxyCam.m_nCurrentState != 3;
    }
    CamStep(TRUE, FALSE, DeltaTime);
    LogInternal("Edge: out by a cut to level " $ GalaxyCam.m_nCurrentState $ ", zoom " $ GalaxyCam.m_fZoomTime,
        'GalaxyMapNormandy');
    return TRUE;
}

// A system picked at cluster view (the travel prompt answered, or the map's zoom into a system seen): its system view
// starts with the ship at the edge on the side it came from, so the ship's heading now is kept (EntryYaw).
public function BeginEntry(string Why)
{
    if ((Edge != EEdge.EG_Off && Edge != EEdge.EG_Leaving) || !bSystemEdge || !RelayWanted() || Trip != ERelayTrip.RT_None)
    {
        return;
    }
    if (Ship == None || Ship.bHidden)
    {
        LogInternal("Edge: no ship heading for the entry (" $ Why $ "): the system starts where the map puts the cursor",
            'GalaxyMapNormandy');
        return;
    }
    EntryYaw = Ship.Rotation.Yaw - YawOffset;
    EntryFromWorld = GalaxyCam.m_nActiveWorld / 100;
    SetEdge(EEdge.EG_Entering, Why $ ", heading " $ int(float(EntryYaw) * 360.0 / 65536.0) $ " deg, from Active_World "
        $ GalaxyCam.m_nActiveWorld);
}

// The first tick of the zoom's half at system level into a system picked at cluster view (UpdateEdge, Entering), before
// the camera draws any frame of it: the cursor and the ship go to the entry spot now (EntrySpot, PutEntry), and the
// zoom is aimed to end on the framing the settled camera keeps for that cursor, on the line through the ship (AimZoom,
// with EntrySystemReach and the game's own 0.5 s): the ship holds its place on the screen while the system grows round
// it, as in Mass Effect 2, and nothing moves once the zoom ends. The edge is built at once (BuildEdge, Landing), so the
// circle and the arrows are there from the zoom's first frame, as Mass Effect 2 draws them, and the edge's reach is
// written before the camera's first settled clamp would pull the cursor in from the entry spot. The ship is hidden and
// LastState set to system level, as AimDive does, so this tick's snap shows it on the cursor at system level's size.
// When the edge cannot be built (FailEdge), the spot is pulled in to 0.99 of the map's own reach (1.2 times its widest
// orbit), on the same bearing and plane, and the zoom aimed again in this tick: the camera has not run its half yet, so
// the second aim simply replaces the first, and its clamp then moves nothing when the zoom ends. The cursor's plane
// (PlaneAxes) reads the last frame's yaw: it does not matter at LE1's planar pitch of 0 (logged). Why: what was missing,
// when FALSE; nothing is written then.
public function bool AimEntry(out string Why)
{
    local Vector Spot;
    local Vector Centre;
    local Vector EndAt;
    local Vector StartAt;
    local Vector GameEnd;
    local float Time;
    local float Reach;
    local float Far;
    local float Inside;
    local int FacingYaw;

    if (Ring == None || GalaxyCam.m_pCenterObject == None || GalaxyCam.m_pCameraObject == None)
    {
        Why = "no cursor, centre or camera object";
        return FALSE;
    }
    if (ShownOrbit() <= 0.0)
    {
        Why = "no orbit shown";
        return FALSE;
    }
    if (Ship == None && !SpawnShip())
    {
        Why = "no ship";
        return FALSE;
    }
    if (!EntrySpot(Spot, FacingYaw))
    {
        Why = "no entry spot";
        return FALSE;
    }
    AimZoom(Spot, Spot, EntrySystemReach > 0.0 ? EntrySystemReach : 2.0, 0.0, TRUE, StartAt, EndAt, GameEnd, Time,
        Reach);
    PutEntry(Spot, FacingYaw);
    Ship.SetHidden(TRUE);
    LastState = 3;
    bCheckZoomEnd = FALSE;
    LogInternal("Edge: entry aimed: start " $ StartAt $ ", end " $ EndAt $ ", through the ship at " $ Spot $ ", " $ Time
        $ " s, reach " $ Reach $ ", delta " $ GalaxyCam.m_vZoomDelta $ ", rotation " $ GalaxyCam.m_rZoomRotation
        $ "; the game's aim was " $ GameEnd $ "; planar pitch " $ GalaxyCam.m_fPlanarPitch, 'GalaxyMapNormandy');
    BuildEdge(TRUE);
    if (Edge == EEdge.EG_Landing)
    {
        EntryPlace = Spot;
        return TRUE;
    }
    // No edge, so no edge's reach: inside the map's own, the camera's clamp at the zoom's end leaves the cursor alone.
    Centre = GalaxyCam.m_pCenterObject.Location;
    Far = VSize(Spot - Centre);
    Inside = 0.99 * 1.2 * TrueOrbit();
    if (Inside > 0.0 && Far > Inside)
    {
        Spot = Centre + (Spot - Centre) * (Inside / Far);
        AimZoom(Spot, Spot, EntrySystemReach > 0.0 ? EntrySystemReach : 2.0, 0.0, TRUE, StartAt, EndAt, GameEnd, Time,
            Reach);
        PutEntry(Spot, FacingYaw);
        LogInternal("Edge: no edge, so the entry comes in from " $ Far $ " to " $ Inside
            $ " from the star, inside the map's own reach; aimed again: start " $ StartAt $ ", end " $ EndAt $ ", reach "
            $ Reach $ ", delta " $ GalaxyCam.m_vZoomDelta $ ", rotation " $ GalaxyCam.m_rZoomRotation,
            'GalaxyMapNormandy');
    }
    return TRUE;
}

// The entry spot of the picked system's view: EntryShare times the widest orbit the map can show (ShownOrbit) out from
// the star, on the side it came from, on the cursor's plane through the star; FacingYaw faces the star (YawOffset in).
// The side is toward the system the ship came from, as the two lie at cluster view (EntrySide): the ship's own heading
// at the pick can point anywhere once it has flown past the system it picked. With no such system (a system picked
// again, or the cluster's first), the side is opposite the ship's heading. A spot within EntryRelayShare hover radii of
// the relay or within a planet's selection radius turns by EntryTurnStep, either way in turn, until clear (as Park
// steps). The hover radius is a flat disc, but the relay's model reaches about one hover radius toward the camera below
// its hub on the screen: a spot just outside the disc can put the ship on the relay's foot. One log line. FALSE when
// there is no star or orbit; nothing is written.
public function bool EntrySpot(out Vector Spot, out int FacingYaw)
{
    local Actor Item;
    local Vector Centre;
    local Vector RelayAt;
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Rotator Side;
    local float Orbit;
    local float Nearest;
    local string Why;
    local int SideYaw;
    local int Try;
    local bool bRelay;
    local bool bClear;

    Orbit = ShownOrbit();
    if (GalaxyCam.m_pCenterObject == None || Orbit <= 0.0)
    {
        return FALSE;
    }
    Centre = GalaxyCam.m_pCenterObject.Location;
    bRelay = RelayWanted() && InRelaySystem() && RelaySpot(RelayAt);
    PlaneAxes(X, Y, Z);
    if (EntrySide(SideYaw))
    {
        Why = "toward Active_World " $ EntryFromWorld $ "xx";
    }
    else
    {
        SideYaw = EntryYaw + 32768;
        Why = "opposite the heading " $ int(float(EntryYaw & 65535) * 360.0 / 65536.0) $ " deg";
    }
    for (Try = 0; Try < 18; Try++)
    {
        Side.Yaw = SideYaw + EntryTurnStep * ((Try + 1) / 2) * (Try % 2 == 1 ? 1 : -1);
        // On the orbits' plane through the star: at the aim, or at the first settled tick, the map's cursor can still be
        // off it.
        Spot = Centre + Vector(Side) * (EntryShare * Orbit);
        Spot -= Z * ((Spot - Centre) Dot Z);
        bClear = !bRelay || VSize(Spot - RelayAt) > EntryRelayShare * HoverRadius * RelayScale();
        Nearest = 1000000.0;
        foreach GalaxyCam.m_pDynamicObjects(Item)
        {
            if (Item != None && !Item.bDeleteMe && Left(string(Item.Tag), 6) ~= "Planet")
            {
                Nearest = FMin(Nearest, VSize(Spot - Item.Location));
            }
        }
        if (Nearest * Nearest < float(GalaxyCam.m_nScanRange))
        {
            bClear = FALSE;
        }
        if (bClear)
        {
            break;
        }
    }
    LogInternal("Edge: entry " $ EntryShare * Orbit $ " from the star at " $ int(float(Side.Yaw & 65535) * 360.0 / 65536.0)
        $ " deg (" $ Why $ "), " $ Nearest
        $ " from the nearest planet, try " $ Try $ (bClear ? "" : ", NOT CLEAR"), 'GalaxyMapNormandy');
    FacingYaw = SideYaw + 32768 + YawOffset;
    return TRUE;
}

// The cursor and the ship on the entry spot, the ship at FacingYaw, nothing selected; the mouse arrow, the flight
// heading and the speed start again there (AimEntry, PlaceEntry).
public function PutEntry(Vector Spot, int FacingYaw)
{
    local Rotator Facing;

    GalaxyCam.m_pSelectedObject = None;
    Ring.SetLocation(Spot);
    Ship.SetLocation(Spot);
    LastShipLocation = Spot;
    Facing.Yaw = FacingYaw;
    Ship.SetRotation(Facing);
    bPointerPlaced = FALSE;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
}

// The ship goes in at the edge in a settled system view: at the first settled tick of a picked system's view whose zoom
// was not aimed (bEntryAim off, or AimEntry could not run), and when the widest orbit shown changed during the aimed
// zoom (LandEntry). The cursor and the ship go to the entry spot (EntrySpot, PutEntry), and the camera's eased place is
// put where it settles for that cursor, as Park and PlaceKept do: one cut of the view to the entry framing, logged,
// instead of easing there for two seconds with its rotation jumping at once (the camera recomputes its rotation every
// settled tick, with no easing). FALSE when there is no cursor, star, orbit or ship yet.
public function bool PlaceEntry()
{
    local Vector Spot;
    local Vector Settled;
    local int FacingYaw;

    if (Ring == None || GalaxyCam.m_pCenterObject == None || ShownOrbit() <= 0.0)
    {
        return FALSE;
    }
    if (Ship == None && !SpawnShip())
    {
        return FALSE;
    }
    if (!EntrySpot(Spot, FacingYaw))
    {
        return FALSE;
    }
    PutEntry(Spot, FacingYaw);
    if (GalaxyCam.m_pCameraObject != None)
    {
        Settled = GalaxyCam.m_pCameraObject.Location + 0.5 * (Spot - GalaxyCam.m_pCenterObject.Location);
        LogInternal("Edge: the camera cuts " $ VSize(GalaxyCam.m_vLastCameraLocation - Settled) $ " to the entry framing",
            'GalaxyMapNormandy');
        GalaxyCam.m_vLastCameraLocation = Settled;
    }
    return TRUE;
}

// The yaw, from the star of the system now shown, toward the system the ship came from (EntryFromWorld), as the two lie
// at cluster view: from their actors, else from the table's X and Y (as MakeArrows). FALSE when the ship came from no
// other system of this cluster.
public function bool EntrySide(out int Yaw)
{
    local Bio2DA Systems;
    local Actor Here;
    local Actor There;
    local float HereX;
    local float HereY;
    local float ThereX;
    local float ThereY;
    local int ClusterRow;
    local int Current;
    local int From;
    local int HereName;
    local int FromName;

    Systems = GalaxyCam.m_pSystemTable;
    Current = (GalaxyCam.m_nActiveWorld / 100) % 100;
    From = EntryFromWorld % 100;
    if (Systems == None || EntryFromWorld / 100 != GalaxyCam.m_nActiveWorld / 10000 || From <= 0 || From == Current)
    {
        return FALSE;
    }
    ClusterRow = ClusterRowOf(GalaxyCam.m_nActiveWorld / 10000);
    if (ClusterRow < 0 || !EdgeTableRow(Systems, ClusterRow, Current, HereX, HereY, HereName)
        || !EdgeTableRow(Systems, ClusterRow, From, ThereX, ThereY, FromName))
    {
        return FALSE;
    }
    Here = EdgeSystemActor(Current, HereName, FALSE);
    There = EdgeSystemActor(From, FromName, FALSE);
    if (Here != None && There != None)
    {
        HereX = Here.Location.X;
        HereY = Here.Location.Y;
        ThereX = There.Location.X;
        ThereY = There.Location.Y;
    }
    Yaw = int(Atan2(ThereY - HereY, ThereX - HereX) * 32768.0 / 3.14159265);
    return TRUE;
}

// The only writer of KeptSpot. Each change logs one line that starts with "Spot:" and restarts the wait's timer. None
// clears the spot's values. The memory changes nothing in the game: its only effect is the ship kept hidden while
// Waiting (Tick returns before its snap branch), and the next tick that reaches the ship after Waiting shows it on the
// cursor, so no state needs more to undo.
public function SetKeptSpot(EKeptSpot NewSpot, string Why)
{
    local EKeptSpot OldSpot;

    if (NewSpot == KeptSpot)
    {
        return;
    }
    OldSpot = KeptSpot;
    KeptSpot = NewSpot;
    KeptTime = 0.0;
    LogInternal("Spot: " $ GetEnum(Enum'EKeptSpot', OldSpot) $ " -> " $ GetEnum(Enum'EKeptSpot', NewSpot) $ " (" $ Why
        $ ")", 'GalaxyMapNormandy');
    if (NewSpot == EKeptSpot.KS_None)
    {
        KeptLevel = 0;
        KeptOffset = vect(0.0, 0.0, 0.0);
        KeptYaw = 0;
        KeptWorld = 0;
    }
}

// "level 3, 41.2 from the centre at bearing 130 deg, facing 85 deg, Active_World 80101"
public function string KeptText()
{
    local Rotator Bearing;

    Bearing = Rotator(KeptOffset);
    return "level " $ KeptLevel $ ", " $ VSize(KeptOffset) $ " from the centre at bearing "
        $ int(float(Bearing.Yaw & 65535) * 360.0 / 65536.0) $ " deg, facing "
        $ int(float((KeptYaw - YawOffset) & 65535) * 360.0 / 65536.0) $ " deg, Active_World " $ KeptWorld;
}

// Any change of int 13, open or closed (a travel to another system, a jump, a plot change), drops the spot. A pick of a
// planet leaves int 13 as it was (tested 2026-11-25: 80200 before a pick of Yunthorl, after it and after the close).
// The save's copy goes at once (StoreKeptSpot), but not while int 13 reads 0 (a load clears the plot table first) or
// while the copy names the new int 13: that one is not this spot's (a director from before a load, whose table now
// holds the loaded save's spot); the next write point brings it in line.
public function DropStaleSpot()
{
    local BioGlobalVariableTable Globals;
    local int World;

    if (KeptSpot == EKeptSpot.KS_None)
    {
        return;
    }
    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    if (Globals == None)
    {
        return;
    }
    World = Globals.GetInt(13);
    if (World != KeptWorld)
    {
        SetKeptSpot(EKeptSpot.KS_None, "Active_World " $ KeptWorld $ " -> " $ World $ ": the Normandy travelled");
        if (World != 0 && Globals.GetInt(753) != World)
        {
            StoreKeptSpot("int 13 changed");
        }
    }
}

// The last line of a normal flying tick at cluster or system level (the snap, level-change and state-gate returns all
// leave Tick earlier): a settled map (no zoom, no pause, no message box, no relay trip, the edge not being built, left
// or entered, no entry's aimed zoom, the ship shown) at the Normandy's own place (its system in system view, its cluster
// at cluster view) notes the ship's spot. A close by Back, X or the gate's close comes within a frame of the last noted
// tick (with the sink proven, an Esc in the first settled frame of the landing or of the entry's aimed zoom lands and
// notes first, TakeBackClose).
// The controller's X also closes the map in planet view, where nothing can be noted: no cursor or ship, another centre, and
// the close destroys the map's planets before the director's next tick. So the first half of the zoom into it, still at
// level 3 with the planet selected, notes the cursor's place: the ship may still be on its way there, and from that place
// the game selects the same planet again. Not the planet's centre: from Luna's the game selects Earth (tested 2026-12-02),
// and a planet's sphere hides the ship. If one long frame hides that half, the ship's last spot stays.
// A live trip that parked while the map did not show it (Live.bParkAway) keeps its park: the ship on the map's own cursor
// at cluster view, or back from a planet's, is not where the Normandy is, so nothing is noted until GoToPark.
// One line when a spot is first noted, one on each level change and one for a planet.
public function NoteKeptSpot()
{
    local Vector Offset;
    local int World;
    local int Level;
    local bool bToPlanet;
    local bool bNew;

    if (KeptSpot == EKeptSpot.KS_Waiting || KeptSpot == EKeptSpot.KS_Placed || (Live != None && Live.bParkAway))
    {
        return;
    }
    if (!bRememberSpot || bVanillaOpening)
    {
        SetKeptSpot(EKeptSpot.KS_None, !bRememberSpot ? "bRememberSpot is off" : "vanilla map in this opening");
        return;
    }
    bToPlanet = GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime != 0.0 && GalaxyCam.m_bTransitionDown
        && GalaxyCam.m_bFirstStage;
    if ((GalaxyCam.m_fZoomTime != 0.0 && !bToPlanet) || GalaxyCam.m_bPaused || Handler.m_bWaitingForMsgBox
        || Trip != ERelayTrip.RT_None || Edge == EEdge.EG_Building || Edge == EEdge.EG_Leaving
        || Edge == EEdge.EG_Entering || Edge == EEdge.EG_Landing || bCheckZoomEnd || Ship == None || Ship.bHidden
        || Ring == None || GalaxyCam.m_pCenterObject == None)
    {
        return;
    }
    Level = GalaxyCam.m_nCurrentState;
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    // Docked (a docked system view comes only after a refused undock): no spot, so the next opening is the dock
    // planet's view, where Zoom Out can try again.
    if (DockToLeave(World))
    {
        return;
    }
    // Only the Normandy's own place: its system in system view, its cluster at cluster view.
    if ((Level != 2 && Level != 3) || (Level == 3 && GalaxyCam.m_nActiveWorld / 100 != World / 100)
        || (Level == 2 && ViewedCluster() != World / 10000))
    {
        return;
    }
    if (Level == 2)
    {
        LiveNoteShip(0, "the map went up to cluster view");
    }
    Offset = (bToPlanet ? Ring.Location : Ship.Location) - GalaxyCam.m_pCenterObject.Location;
    bNew = KeptLevel != Level || (bToPlanet && KeptOffset != Offset);
    KeptLevel = Level;
    KeptOffset = Offset;
    KeptYaw = Ship.Rotation.Yaw;
    KeptWorld = World;
    if (KeptSpot == EKeptSpot.KS_None)
    {
        SetKeptSpot(EKeptSpot.KS_Noted, KeptText());
    }
    else if (bNew)
    {
        LogInternal("Spot: now noting " $ (bToPlanet ? "the way into " $ GalaxyCam.m_pSelectedObject $ ", " : "") $ KeptText(),
            'GalaxyMapNormandy');
    }
}

// The map paused or closed. A restore not ended: a close (the opening's panel is gone from the game's list) goes back to
// the noted spot; a Kismet pause keeps KS_Waiting, and the first settled tick after its Resume puts the spot back (the
// same panel, so no new opening arms it again; SpotTimeout still bounds the wait). In planet view the spot stays too: the
// one noted on the way in (NoteKeptSpot), or, in a planet view the game opened itself, the one from before, if any.
// One line on the first inactive tick (GalaxyCam is still set only then: Cleanup clears it), so once per close or pause.
public function KeptSpotInactive()
{
    if (KeptSpot == EKeptSpot.KS_Placed)
    {
        SetKeptSpot(EKeptSpot.KS_Noted, "the map paused or closed in the tick of the restore");
    }
    else if (KeptSpot == EKeptSpot.KS_Waiting && !PanelLive(OpenPanel))
    {
        SetKeptSpot(EKeptSpot.KS_Noted, "the map closed before the spot was put back; kept " $ KeptText());
        return;
    }
    if (GalaxyCam == None)
    {
        return;
    }
    if (KeptSpot == EKeptSpot.KS_Waiting)
    {
        LogInternal("Spot: the map paused before the spot was put back; it waits for the Resume", 'GalaxyMapNormandy');
    }
    else if (KeptSpot == EKeptSpot.KS_Noted)
    {
        LogInternal("Spot: kept " $ KeptText(), 'GalaxyMapNormandy');
    }
}

// The kept spot into the save, the only writer of plot ints 752-756 (the mod's own block, beside live travel's contract
// 768-779): 752 the level (0 none, 2 cluster view, 3 system view; any other value reads as none), 753 int 13 when the
// spot was noted, 754 and 755 the offset from the level's centre object in tenths of map units, signed, 756 the nose yaw
// in map yaw units with YawOffset out (live travel's units: contract 776, 777 and 772). The game saves only with the map
// closed, but for the mod's own autosaves (FireAutoSave calls this first), so the first inactive tick of a close or a
// Kismet pause is enough, and a drop (DropStaleSpot) clears it at once. Never per frame (each plot write runs the plot's
// listeners) and never from Destroyed (whether that runs during a load, before or after the save's plot table is in, is
// not known). Nothing while int 13 reads 0: a load clears the plot table first. Writes only what changed, 752 last on a
// set and first on a clear, and logs one "Spot:" line.
public function StoreKeptSpot(string Why)
{
    local BioGlobalVariableTable G;
    local int Level;
    local int X;
    local int Y;
    local int Yaw;

    G = BioWorldInfo(WorldInfo).GetGlobalVariables();
    if (G == None || G.GetInt(13) == 0)
    {
        return;
    }
    if (KeptSpot != EKeptSpot.KS_None && (KeptLevel == 2 || KeptLevel == 3))
    {
        Level = KeptLevel;
        X = Round(KeptOffset.X * 10.0);
        Y = Round(KeptOffset.Y * 10.0);
        Yaw = (KeptYaw - YawOffset) & 65535;
    }
    if (G.GetInt(752) == Level && (Level == 0 || (G.GetInt(753) == KeptWorld && G.GetInt(754) == X
        && G.GetInt(755) == Y && G.GetInt(756) == Yaw)))
    {
        return;
    }
    if (Level == 0)
    {
        G.SetInt(752, 0);
        G.SetInt(753, 0);
        G.SetInt(754, 0);
        G.SetInt(755, 0);
        G.SetInt(756, 0);
        LogInternal("Spot: none in the save (" $ Why $ ")", 'GalaxyMapNormandy');
        return;
    }
    G.SetInt(753, KeptWorld);
    G.SetInt(754, X);
    G.SetInt(755, Y);
    G.SetInt(756, Yaw);
    G.SetInt(752, Level);
    LogInternal("Spot: in the save (" $ Why $ "): " $ KeptText(), 'GalaxyMapNormandy');
}

// The spot from the save (TakeSavedState), taken only while int 13 is what it was when the spot was noted: a travel
// since (a landing, a dock, a jump, a story move) leaves the map where the game puts it, and the block is cleared. From
// here on it is this session's kept spot: DropStaleSpot guards it, the next opening arms it (ArmKeptSpot keeps every
// rule of an opening) and the first settled tick puts it back (UpdateKeptSpot). A spot already in memory (a test made
// the director read again) wins, and the next write point brings the block in line. Saves from v1.5 and before hold 0.
public function TakeStoredSpot(BioGlobalVariableTable G)
{
    local int Level;
    local int World;

    Level = G.GetInt(752);
    if (Level == 0 || KeptSpot != EKeptSpot.KS_None)
    {
        return;
    }
    World = G.GetInt(13);
    if ((Level != 2 && Level != 3) || G.GetInt(753) != World || !bRememberSpot)
    {
        LogInternal("Spot: the save's spot (level " $ Level $ ", Active_World " $ G.GetInt(753) $ ") is not kept: int 13 is "
            $ World $ (bRememberSpot ? "" : ", bRememberSpot is off"), 'GalaxyMapNormandy');
        StoreKeptSpot("the save's spot is not kept");
        return;
    }
    KeptLevel = Level;
    KeptOffset.X = float(G.GetInt(754)) / 10.0;
    KeptOffset.Y = float(G.GetInt(755)) / 10.0;
    KeptOffset.Z = 0.0;
    KeptYaw = (G.GetInt(756) & 65535) + YawOffset;
    KeptWorld = World;
    SetKeptSpot(EKeptSpot.KS_Noted, "from the save: " $ KeptText());
}

// What the save holds, read once per director (bSaveRead): a new director comes with a load, a game start, a return
// from a landing or a dock, or a stream-in of its level. A load clears the plot table first, so the pass waits for
// int 13, for the pawn, and up to 10 s for the end of cinematic mode. With the map closed (no active galaxy mode and no
// map panel, paused or not: a departure keeps its panel), what a save made with the map open (the open and arrival
// autosaves) holds is put back as the map's close does:
// - Music: int 74 (CurrentMusicState) at 8 is the galaxy map's music. The close sets 0 ("Restore default music",
//   SeqAct_SetInt #5698), and the deck's BioMusicVolume reads int 74 on a 1 s timer, so the ship's music comes back.
// - Streaming: stream_GalaxyMap on keeps the map's deck in and the comm room's deck out. The map's own close step
//   (CloseStreamOpPath) runs, never a copy: it also retouches the level's streaming trigger and runs LE1CP's Sideloader.
//   A missing or changed step is logged and left alone. Its loads can show LE1's Loading box for a moment.
// Then the kept spot (TakeStoredSpot). A save from an older build put itself right at the first open and close of the map.
public function TakeSavedState(SFXGameModeGalaxy Mode)
{
    local BioWorldInfo WI;
    local BioGlobalVariableTable G;
    local BioPlayerController PC;
    local BioSeqAct_SetStreamingState Op;
    local string Skip;
    local int I;
    local bool bMapStream;

    if (bSaveRead)
    {
        return;
    }
    SaveReadTicks++;
    WI = BioWorldInfo(WorldInfo);
    G = WI.GetGlobalVariables();
    PC = BioPlayerController(GetALocalPlayerController());
    if (G == None || G.GetInt(13) == 0 || PC == None || PC.Pawn == None)
    {
        return;
    }
    if (PC.bCinematicMode && SaveReadWait < 10.0)
    {
        SaveReadWait += TickDelta;
        return;
    }
    LogInternal("Save state: read after " $ SaveReadTicks $ " ticks, Active_World " $ G.GetInt(13), 'GalaxyMapNormandy');
    if ((Mode != None && Mode.bIsActive) || FindGalaxyHandler(PC) != None)
    {
        Skip = "the galaxy map is open or paused";
    }
    else if (PC.bCinematicMode)
    {
        Skip = "cinematic mode still on after " $ SaveReadWait $ " s";
    }
    if (Skip != "")
    {
        LogInternal("Save state: music and streaming left as they are, " $ Skip, 'GalaxyMapNormandy');
    }
    else
    {
        if (G.GetInt(74) == 8)
        {
            G.SetInt(74, 0);
            LogInternal("Music: int 74 was 8 (the galaxy map's music) with the map closed; set to 0 as the map's close does",
                'GalaxyMapNormandy');
        }
        for (I = 0; I < WI.m_WorldStreamingStates.Length; I++)
        {
            if (WI.m_WorldStreamingStates[I].Name == 'stream_GalaxyMap' && WI.m_WorldStreamingStates[I].Enabled)
            {
                bMapStream = TRUE;
            }
        }
        if (bMapStream)
        {
            Op = BioSeqAct_SetStreamingState(FindObject(CloseStreamOpPath, Class'BioSeqAct_SetStreamingState'));
            if (Op == None || Op.StateName != 'stream_GalaxyMap' || Op.NewValue)
            {
                LogInternal("Streaming: stream_GalaxyMap is on with the map closed; left on: " $ CloseStreamOpPath
                    $ (Op == None ? " not found" : " sets " $ Op.StateName $ " to " $ Op.NewValue), 'GalaxyMapNormandy');
            }
            else
            {
                Op.Activated();
                LogInternal("Streaming: stream_GalaxyMap was on with the map closed; the map's own close step run",
                    'GalaxyMapNormandy');
            }
        }
    }
    TakeStoredSpot(G);
    SaveReadTicks = 0;
    SaveReadWait = 0.0;
    bSaveRead = TRUE;
}

// The only writer of AutoSave. Each change logs one line that starts with "Autosave:" and restarts AutoSaveTime. With
// bAutoSave off only None is taken.
public function SetAutoSave(EAutoSave NewSave, string Why)
{
    local EAutoSave OldSave;

    if (NewSave == AutoSave || (!bAutoSave && NewSave != EAutoSave.AS_None))
    {
        return;
    }
    OldSave = AutoSave;
    AutoSave = NewSave;
    AutoSaveTime = 0.0;
    LogInternal("Autosave: " $ GetEnum(Enum'EAutoSave', OldSave) $ " -> " $ GetEnum(Enum'EAutoSave', NewSave) $ " (" $ Why
        $ ")", 'GalaxyMapNormandy');
}

// A settled map for a save: no pause (a Kismet pause, the opening's own until the movie's Initialize), no zoom, no
// message box (a travel prompt, the Land box), no relay trip, no departure running, the edge not being built, left,
// entered or landed, no kept spot being put back, the mouse's left button up (LeftButtonDown), and live travel
// holding nothing (AutomationBlocked: no busy trip, plan mode off, the trip view off): an open or arrival save waits
// for those, never dropped for them.
public function bool MapSettled()
{
    return !GalaxyCam.m_bPaused && GalaxyCam.m_fZoomTime == 0.0 && !Handler.m_bWaitingForMsgBox
        && Trip == ERelayTrip.RT_None && Undock != EUndock.UD_Sent && Undock != EUndock.UD_Away
        && Edge != EEdge.EG_Building && Edge != EEdge.EG_Leaving && Edge != EEdge.EG_Entering
        && Edge != EEdge.EG_Landing && KeptSpot != EKeptSpot.KS_Waiting && KeptSpot != EKeptSpot.KS_Placed
        && !LeftButtonDown() && !AutomationBlocked();
}

// The mouse's left button is down this frame: held, it flies the ship (UpdatePointer), and a short press selects. An
// arrival save made while the ship flew with the button held stopped the ship until a new press (2026-12-18, by hand):
// the held press was lost when the saving box came up, most likely as the box took the interface's focus (inferred; the
// pad's stick, read again every frame, kept flying). So a save waits for the release. PressedKeys is read here rather
// than the press UpdatePointer tracks (MousePress): UpdateAutoSave runs before UpdatePointer in MapTick, and the player
// controller has already read this frame's input (TG_PostAsyncWork), so a press in this very frame holds the save back
// too.
public function bool LeftButtonDown()
{
    local PlayerController PC;

    PC = GetALocalPlayerController();
    return PC != None && PC.PlayerInput != None && PC.PlayerInput.PressedKeys.Find('LeftMouseButton') != -1;
}

// Why the game would not take a save now, or "". The AutoSave call checks none of this itself: it wrote during the relay
// movie and 0.35 s after a close while IsAbleToSave said no, and a call while the last save's notice still shows is
// dropped with no sign (its timer, m_fAutoSaveGUITimer).
// A conversation is the interface's (MassEffectGuiManager.IsInConversation), never the controller's m_bInConversation:
// EndConversationMode clears that flag only while the interface still shows the conversation, so it can stay TRUE once
// a conversation is over, and no script of the game reads it. The 2026-12-08 runs: after the sp125 call during a travel
// in the cluster view it stayed TRUE for minutes, with no conversation shown, IsAbleToSave TRUE, and every later
// autosave of the session held back.
public function string SaveBlocked()
{
    local BioWorldInfo WI;
    local BioPlayerController PC;
    local MassEffectGuiManager Gui;
    local string Reason;

    WI = BioWorldInfo(WorldInfo);
    PC = BioPlayerController(GetALocalPlayerController());
    if (WI.CurrentGame == None || PC == None || PC.Pawn == None || WI.GetGlobalVariables() == None
        || WI.GetGlobalVariables().GetInt(13) == 0)
    {
        return "no game, player, pawn or Active_World";
    }
    // A save holds the contract at a leg of the trip, which the trip's own checkpoints keep moving: none while one flies.
    if (Live != None && Live.IsBusy())
    {
        return "a live trip runs";
    }
    Gui = MassEffectGuiManager(PC.GetScaleFormManager());
    if (Gui == None)
    {
        return "no interface manager";
    }
    if (PC.bCinematicMode || Gui.IsInConversation())
    {
        return "cinematic mode or a conversation";
    }
    if (GameSaving())
    {
        return "the game is saving, or its last save notice still shows";
    }
    if (!WI.IsAbleToSave(Reason))
    {
        return "the game allows no save now" $ (Reason != "" ? " (" $ Reason $ ")" : "");
    }
    return "";
}

// The game is saving, or its last save's notice still shows (its timer, m_fAutoSaveGUITimer): the notice is a centre
// box that takes the focus for about 0.25 s (SaveBlocked, PlanBlockWhy).
public function bool GameSaving()
{
    local BioWorldInfo WI;

    WI = BioWorldInfo(WorldInfo);
    return WI.CurrentGame != None && (WI.CurrentGame.m_bSavingGame || WI.CurrentGame.m_fAutoSaveGUITimer != 0.0);
}

// Each active tick that the departure, the trip, the sink and the edge let through (Tick, after UpdatePadPrompt), at any
// level. Only settled ticks count (MapSettled; the first tick after one that left Tick early is not one):
// - SettledWorld takes int 13 when it is a system code or the opening's own place. A landing writes a planet code, so a
//   close after a landing finds int 13 changed (AutoSaveInactive).
// - An arrival is int 13 in another system than AutoSaveWorld: a pick at cluster view, a relay jump, a vanilla travel.
//   Compared on settled ticks only, a jump's arrival comes after its landing, never during the relay movie (a save made
//   then holds the destination too early and loads with no music). The system just left and entered again keeps int
//   13, and so does a departure from a dock (the same system), so neither saves, as in ME2.
// - The open or arrival save goes once the map has stood settled for AutoSaveSettle seconds and the game allows one
//   (SaveBlocked). NoteKeptSpot has then noted the ship there, so the save carries that spot. While the game refuses,
//   the save waits; a close replaces it.
public function UpdateAutoSave(float DeltaTime)
{
    local int World;
    local bool bSettled;

    bSettled = AutoSaveTick == TickCount - 1 && MapSettled();
    AutoSaveTick = TickCount;
    if (!bSettled)
    {
        AutoSaveTime = 0.0;
        return;
    }
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (World % 100 == 0 || World == AutoSaveWorld)
    {
        SettledWorld = World;
    }
    if (World / 100 != AutoSaveWorld / 100)
    {
        if (bAutoSaveOnMap)
        {
            SetAutoSave(EAutoSave.AS_Arrival, "Active_World " $ AutoSaveWorld $ " -> " $ World);
        }
        AutoSaveWorld = World;
    }
    if (AutoSave != EAutoSave.AS_Open && AutoSave != EAutoSave.AS_Arrival)
    {
        return;
    }
    AutoSaveTime += DeltaTime;
    if (AutoSaveTime >= AutoSaveSettle && SaveBlocked() == "")
    {
        FireAutoSave();
    }
}

// Each inactive tick (Tick's inactive branch, after StoreKeptSpot, before Cleanup clears GalaxyCam). The close makes the
// close's save due: the opening's panel gone from the game's list, once per opening (ClosedPanel). The galaxy mode can
// end a frame before the panel leaves (TakeBackClose: either one means the map closed), so the arm is not tied to the
// first inactive tick (the only one with GalaxyCam still set): a panel that leaves within AutoSaveCloseLag seconds of it
// is the close. A Kismet pause keeps the panel, so a landing, a dock, a departure or a call arms nothing, and a panel
// that leaves later left after such a pause: an open or arrival save still due is then dropped, and no close save
// comes. The close's save goes once the game allows one, no sooner than AutoSaveCloseDelay (the close's chain holds
// cinematic mode: IsAbleToSave said no at 0.1 and 0.35 s, yes from about 0.8 s), and only while int 13 names no planet
// the map was not settled at: a landing writes the planet's code and the game autosaves at the planet itself. The close
// owns the deadline (AutoSaveCloseTimeout).
public function AutoSaveInactive(float DeltaTime)
{
    local int World;
    local string Why;

    if (GalaxyCam != None)
    {
        MapEndTime = WorldInfo.RealTimeSeconds;
    }
    if (OpenPanel != None && OpenPanel != ClosedPanel && !PanelLive(OpenPanel))
    {
        ClosedPanel = OpenPanel;
        if (WorldInfo.RealTimeSeconds - MapEndTime <= AutoSaveCloseLag)
        {
            // A close during a live trip (its departure and wait included) has no save: a save later would catch the
            // trip at an arbitrary leg with the map closed. A save still due goes with it.
            if (Live != None && Live.IsBusy())
            {
                LogInternal("Autosave: no close save: the map closed during a live trip", 'GalaxyMapNormandy');
                SetAutoSave(EAutoSave.AS_None, "the close during a live trip");
                return;
            }
            SetAutoSave(EAutoSave.AS_Close, "the map closed at Active_World " $ SettledWorld);
            return;
        }
    }
    if (AutoSave == EAutoSave.AS_None)
    {
        return;
    }
    if (AutoSave != EAutoSave.AS_Close)
    {
        if (!PanelLive(OpenPanel))
        {
            SetAutoSave(EAutoSave.AS_None, "the map closed during a pause: no save");
        }
        return;
    }
    AutoSaveTime += DeltaTime;
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (World != SettledWorld && World % 100 != 0)
    {
        SetAutoSave(EAutoSave.AS_None, "the map closed: no save, Active_World " $ SettledWorld $ " -> " $ World
            $ " (a landing)");
        return;
    }
    if (AutoSaveTime < AutoSaveCloseDelay)
    {
        return;
    }
    Why = SaveBlocked();
    if (Why == "")
    {
        FireAutoSave();
    }
    else if (AutoSaveTime > AutoSaveCloseTimeout)
    {
        SetAutoSave(EAutoSave.AS_None, "the map closed: no save in " $ AutoSaveCloseTimeout $ " s, " $ Why);
    }
}

// The save itself, once SaveBlocked() said "" (UpdateAutoSave, AutoSaveInactive). The kept spot goes into the plot first
// (StoreKeptSpot), so the save carries it. Then, in this order: a game with no career (loaded from a developer slot)
// gets no save, as the game would write a career-less _AutoSave file and its profile save can crash in such a session
// (GalaxyMapNormandySettings.CanSaveProfile); the game's own Autosave option off (eOption 25, OPTION_TYPE_AUTO_SAVE)
// gets none, as the game's own autosaves; a dry run (tests) gets none. Else AutoSave(TRUE, AutoSaveNotice), the call
// BioSeqAct_AutoSave makes, with the game's saving box as AutoSaveNotice says: the write comes on the next frame.
public function FireAutoSave()
{
    local BioWorldInfo WI;
    local int Option;
    local string What;
    local string Result;

    WI = BioWorldInfo(WorldInfo);
    What = AutoSave == EAutoSave.AS_Open ? "the map opened"
        : (AutoSave == EAutoSave.AS_Arrival ? ("arrival at Active_World " $ AutoSaveWorld) : "the map closed");
    StoreKeptSpot("autosave, " $ What);
    Option = 1;
    if (WI.CurrentGame == None || WI.CurrentGame.m_sCharacterID == ""
        || !Class'GalaxyMapNormandySettings'.static.CanSaveProfile(WI))
    {
        Result = "not written: no career in play (a developer save)";
    }
    else
    {
        if (WI.GetBioGamerProfile() != None)
        {
            WI.GetBioGamerProfile().GetOption(25, Option);
        }
        if (Option == 0)
        {
            Result = "not written: the game's Autosave option is off";
        }
        else if (bAutoSaveDryRun)
        {
            Result = "not written: dry run (test)";
        }
        else if (WI.CurrentGame.AutoSave(TRUE, AutoSaveNotice))
        {
            Result = "written";
        }
        else
        {
            Result = "not written: the game's AutoSave call said no";
        }
    }
    SetAutoSave(EAutoSave.AS_None, What $ ": " $ Result $ " after " $ AutoSaveTime $ " s");
}

// A new opening (NoteOpening, new panel). The game always opens the map at Active_World: planet view when it names a
// planet (docked, or after a landing), else system view with the cursor on the shown planet nearest the star. It keeps
// nothing of a planet only picked. A spot noted with the same Active_World waits for the map's first settled tick
// (UpdateKeptSpot); any other opening drops it.
public function ArmKeptSpot()
{
    local int World;

    if (KeptSpot == EKeptSpot.KS_Waiting || KeptSpot == EKeptSpot.KS_Placed)
    {
        SetKeptSpot(EKeptSpot.KS_Noted, "the map opened again before the spot was put back");
    }
    if (KeptSpot != EKeptSpot.KS_Noted)
    {
        return;
    }
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (!bRememberSpot)
    {
        SetKeptSpot(EKeptSpot.KS_None, "bRememberSpot is off");
    }
    else if (bVanillaOpening)
    {
        SetKeptSpot(EKeptSpot.KS_None, "vanilla map in this opening");
    }
    else if (World != KeptWorld)
    {
        SetKeptSpot(EKeptSpot.KS_None, "Active_World " $ World $ ", the spot's " $ KeptWorld);
    }
    else if (DockToLeave(World))
    {
        SetKeptSpot(EKeptSpot.KS_None, "docked at Active_World " $ World $ ": Zoom Out leaves from the planet view");
    }
    else if (GalaxyCam.m_nCurrentState == 4 && !bSpotFromPlanetView)
    {
        SetKeptSpot(EKeptSpot.KS_None, "the map opened in planet view and bSpotFromPlanetView is off");
    }
    else
    {
        SetKeptSpot(EKeptSpot.KS_Waiting, "map opened at level " $ GalaxyCam.m_nCurrentState $ ", Active_World " $ World
            $ ": back to " $ KeptText());
    }
}

// On each active tick, after the trip and before the relay, the edge and the gate. While Waiting: the map's own opening
// runs paused (ActivateGalaxyMap sets m_bPaused; the movie's first frame sends Initialize, which clears it, and in planet
// view also sets the camera's eased place and the handler's planet panel bits, so the restore comes after it). The first
// settled tick takes the spot back: out of planet view (LeavePlanetView), up to cluster view for a cluster spot
// (CutToCluster), then the cursor and the ship on the spot (PlaceKept). No early return after it: the rest of the tick
// (the relay, the edge, ClampKept, the gate, the marker, the ship's snap) works on the new level, and the camera's own
// tick, after the director's in the same frame, draws it. Any failure fails open (KeptFail).
public function UpdateKeptSpot(float DeltaTime)
{
    local int Opened;
    local string Why;

    if (KeptSpot == EKeptSpot.KS_Placed)
    {
        // Only if last tick returned between the placement and ClampKept (cannot happen: the edge was Off).
        SetKeptSpot(EKeptSpot.KS_Noted, "restored, the reach was not checked");
        return;
    }
    if (KeptSpot != EKeptSpot.KS_Waiting)
    {
        return;
    }
    if (GalaxyCam.m_bPaused || GalaxyCam.m_fZoomTime != 0.0)
    {
        KeptTime += DeltaTime;
        if (KeptTime > SpotTimeout)
        {
            KeptFail("the map did not settle in " $ SpotTimeout $ " s");
        }
        return;
    }
    Opened = GalaxyCam.m_nCurrentState;
    Why = KeptBlocked(Opened);
    if (Why != "")
    {
        KeptFail(Why);
        return;
    }
    if (Opened == 4 && !LeavePlanetView(DeltaTime))
    {
        KeptFail("planet view did not end: level " $ GalaxyCam.m_nCurrentState $ ", zoom " $ GalaxyCam.m_fZoomTime);
        return;
    }
    if (KeptLevel == 2 && !CutToCluster(DeltaTime))
    {
        KeptFail("the cut to cluster view did not end: level " $ GalaxyCam.m_nCurrentState $ ", zoom "
            $ GalaxyCam.m_fZoomTime);
        return;
    }
    TakeKeptRing();
    if (Ring == None || GalaxyCam.m_pCenterObject == None || GalaxyCam.m_pCameraObject == None)
    {
        KeptFail("no cursor, centre or camera object at level " $ GalaxyCam.m_nCurrentState);
        return;
    }
    if (Ship == None && !SpawnShip())
    {
        KeptFail("no ship");
        return;
    }
    PlaceKept();
    UpdateLocationMarker(GalaxyCam.m_nCurrentState);
    HostTick = 0;
    HostActor = None;
    SetKeptSpot(EKeptSpot.KS_Placed, KeptText() $ ", from level " $ Opened $ " after " $ KeptTime $ " s");
}

// Why this opening cannot take the spot back, or "" when it can.
public function string KeptBlocked(int Opened)
{
    if (!bRememberSpot)
    {
        return "bRememberSpot is off";
    }
    if (Trip != ERelayTrip.RT_None)
    {
        return "a relay trip runs";
    }
    if (Undock == EUndock.UD_Sent || Undock == EUndock.UD_Away)
    {
        return "a departure from the dock runs";
    }
    if (DockToLeave(BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13)))
    {
        return "docked: the map stays in the dock planet's view";
    }
    if (Edge != EEdge.EG_Off)
    {
        return "the edge is " $ GetEnum(Enum'EEdge', Edge);
    }
    if (Handler.m_bWaitingForMsgBox)
    {
        return "a message box is open";
    }
    if (Opened != 3 && Opened != 4)
    {
        return "the map is at level " $ Opened;
    }
    if (Opened == 4 && !bSpotFromPlanetView)
    {
        return "planet view and bSpotFromPlanetView is off";
    }
    if (GalaxyCam.m_nActiveWorld / 100 != KeptWorld / 100)
    {
        return "the map shows Active_World " $ GalaxyCam.m_nActiveWorld $ ", the spot's is " $ KeptWorld;
    }
    if (KeptLevel != 2 && KeptLevel != 3)
    {
        return "no level kept";
    }
    return "";
}

// The level's cursor, as Tick takes it (the crosshair is the same actor at levels 1 to 3, None in planet view).
public function TakeKeptRing()
{
    if (GalaxyCam.m_pCrossHairObject != Ring)
    {
        ShowRing();
        Ring = GalaxyCam.m_pCrossHairObject;
    }
}

// The cursor and the ship on the kept spot, on the cursor's plane through the centre (PlaneAxes), nothing selected,
// the ship facing as it did. The camera eases its place toward the camera object plus half the cursor's offset from
// the centre (read in the camera's native tick, one path for every level; proven live at cluster level, 2026-11-07),
// and a cut leaves its eased place (m_vLastCameraLocation) where the zoom ended: put it where it would have settled, so
// the view does not pan to the spot. The ship stays hidden, so this tick's snap branch shows it on the spot; and the ship
// code takes this level as its own: LastState may still hold the last opening's level (1 after a close at galaxy
// level), and a change from 1 to 2 would make the check after a zoom in from galaxy level (CheckZoomEnd) move the cursor
// and the ship to the Normandy's system.
public function PlaceKept()
{
    local Vector Centre;
    local Vector Spot;
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Rotator Facing;

    Centre = GalaxyCam.m_pCenterObject.Location;
    PlaneAxes(X, Y, Z);
    Spot = Centre + KeptOffset;
    Spot -= Z * ((Spot - Centre) Dot Z);
    GalaxyCam.m_pSelectedObject = None;
    Ring.SetLocation(Spot);
    Ship.SetLocation(Spot);
    LastShipLocation = Spot;
    Facing.Yaw = KeptYaw;
    Ship.SetRotation(Facing);
    Ship.SetHidden(TRUE);
    LastState = GalaxyCam.m_nCurrentState;
    bCheckZoomEnd = FALSE;
    bPointerPlaced = FALSE;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
    GalaxyCam.m_vLastCameraLocation = GalaxyCam.m_pCameraObject.Location + 0.5 * (Spot - Centre);
}

// The restore tick, after the edge: a spot past the cursor's reach now (1.2 times m_fMaxOrbitDistance, which holds the
// edge's reach while the edge is up) is pulled in to it, as the camera's own clamp would pull the cursor this frame
// while the ship stayed out. Then the spot is noted again.
public function ClampKept()
{
    local Vector Centre;
    local Vector Offset;
    local float Reach;
    local float Far;

    if (KeptSpot != EKeptSpot.KS_Placed)
    {
        return;
    }
    if (Ring != None && Ship != None && GalaxyCam.m_pCenterObject != None && GalaxyCam.m_pCameraObject != None)
    {
        Centre = GalaxyCam.m_pCenterObject.Location;
        Offset = Ring.Location - Centre;
        Far = VSize(Offset);
        Reach = 1.2 * GalaxyCam.m_fMaxOrbitDistance;
        if (Reach > 0.0 && Far > Reach)
        {
            Offset *= Reach / Far;
            Ring.SetLocation(Centre + Offset);
            Ship.SetLocation(Centre + Offset);
            LastShipLocation = Centre + Offset;
            GalaxyCam.m_vLastCameraLocation = GalaxyCam.m_pCameraObject.Location + 0.5 * Offset;
            LogInternal("Spot: pulled in from " $ Far $ " to " $ Reach $ " from the centre, the cursor's reach now",
                'GalaxyMapNormandy');
        }
    }
    SetKeptSpot(EKeptSpot.KS_Noted, "restored");
}

// System view to cluster view in one tick, as RiseChain's first step: the Normandy's cluster and system selected first
// (SetState 3->2 puts the selection and the cursor on m_pSelectedSystem), then both halves of the zoom cut. FALSE when
// the camera did not get to a settled cluster view (a first half that did not change the level leaves no zoom behind).
// Each level a cut crosses plays the map's zoom sound once (StartTransition, native).
public function bool CutToCluster(float DeltaTime)
{
    local Actor Cluster;
    local InterpActor Own;

    Cluster = OwnClusterActor();
    if (Cluster != None)
    {
        GalaxyCam.m_pSelectedCluster = Cluster;
    }
    Own = FindSystemActor(BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13));
    if (Own != None)
    {
        GalaxyCam.m_pSelectedSystem = Own;
    }
    CamStep(TRUE, FALSE, DeltaTime);
    if (GalaxyCam.m_nCurrentState != 2)
    {
        GalaxyCam.m_fZoomTime = 0.0;
        return FALSE;
    }
    CamStep(FALSE, FALSE, DeltaTime);
    return GalaxyCam.m_fZoomTime == 0.0;
}

// Planet view, where the game opens the map when int 13 names a planet (docked), to system view in one tick. The cut
// skips the first half of the map's own zoom, which removes the planet panel, so DropPlanetPanel removes it. The game's own opening has queued a
// display of that panel that the movie can run after the cut, so from the cut on WatchLatePanel watches for it, even
// when a later half or the cut to cluster view fails open: the map is out of planet view then too. FALSE when the
// camera did not get to a settled system view; when even the first half failed, nothing has changed, planet view stays
// as the game opened it with its panel, and nothing is watched.
public function bool LeavePlanetView(float DeltaTime)
{
    CamStep(TRUE, FALSE, DeltaTime);
    if (GalaxyCam.m_nCurrentState != 3)
    {
        GalaxyCam.m_fZoomTime = 0.0;
        return FALSE;
    }
    DropPlanetPanel();
    SetLatePanelWatch(Handler.oPanel, "out of planet view, watching for the game's late planet panel");
    CamStep(FALSE, FALSE, DeltaTime);
    return GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0;
}

// The movie's planet panel goes, with no zoom: it is closed as Back closes it (closePlanetPanel: the movie's level
// (guiLevel) goes back to '', the panel's OUT animation plays, the PC Back button and the survey button fade out), then
// removed at once (hidePlanetPanel, a removeMovieClip): its OUT animation never reaches the frame that sends
// ClosePlanet, which would start a zoom up from the level the map is at. The same removal covers a Back the player
// pressed in planet view before the cut (the handler closed the panel and set m_bClosingPlanet). doneOpenPlanetPanel
// turns the movie's keys on, as a second enable after the movie's first frame (com.Nav.enable removes, then adds the
// listener: harmless); it matters only if the panel's startOpenPlanetPanel turned them off, since its own enable at the
// end of the opening animation never comes once the panel is gone. The PC Back button (backAnim, Zoom Out) is then
// hidden at once, as the movie's initializeGalaxyMap hides it at every level but planet: the game's late display has
// just started its fade in, and the fade out that closePlanetPanel starts showed it for up to 0.2 s (2026-11-25). A
// planet view's own display shows it again (displayPlanetPanel sets _visible). The handler's planet panel bits go back
// to FALSE. Called only on the map's live panel (LeavePlanetView, WatchLatePanel).
public function DropPlanetPanel()
{
    if (Handler.oPanel != None)
    {
        Handler.oPanel.InvokeMethod("_root.closePlanetPanel");
        Handler.oPanel.InvokeMethod("_root.hidePlanetPanel");
        Handler.oPanel.InvokeMethod("_root.doneOpenPlanetPanel");
        Handler.oPanel.SetVariableFloat("_root.backAnim._visible", 0.0);
    }
    Handler.m_bInPlanetPanel = FALSE;
    Handler.m_bClosingPlanet = FALSE;
}

// The only writer of LatePanelWatch. Each change logs one line that starts with "Spot:"; the end of a watch gives the
// seconds since the cut. Nothing to undo: a watch only reads the movie until it removes one late panel.
public function SetLatePanelWatch(BioSFPanel Panel, string Why)
{
    if (Panel == LatePanelWatch)
    {
        return;
    }
    if (Panel == None)
    {
        LogInternal("Spot: " $ Why $ ", " $ (WorldInfo.RealTimeSeconds - LateWatchStart) $ " s after the cut",
            'GalaxyMapNormandy');
    }
    else
    {
        LogInternal("Spot: " $ Why, 'GalaxyMapNormandy');
    }
    LatePanelWatch = Panel;
    LateWatchStart = WorldInfo.RealTimeSeconds;
}

// The late planet panel. A docked opening queues the planet panel (ActivateGalaxyMap calls the camera's
// show-planet-panel, 0xc50180, which appends displayPlanetPanel to the panel's pending calls), and the movie ran it
// about 0.1 s after the cut in the test of 2026-11-25: the panel then stayed over the restored view, with its Travel and
// Zoom Out buttons. That display sets the movie's level (_root.guiLevel) to 'planet', which only planet view has: the
// camera shows the panel only at the end of a zoom into a planet (level 4), and every way out of planet view sets the
// level back. So on each active tick of the watch, before the trip and the restore (never in the tick of the cut), a
// 'planet' level at galaxy, cluster or system level is removed as the cut removed it (DropPlanetPanel), once, and the
// watch ends. A panel that came before the cut was removed by the cut: the watch then waits until the map closes. The
// watch also ends at planet view (the player's own: its panel is the right one), on a new panel (NoteOpening) and when
// the map closes (Tick's inactive branch); a Kismet pause keeps the same panel, and the watch goes on after the Resume.
// A message box waits: doneOpenPlanetPanel turns the movie's keys on. A panel no longer live is never read: Get and Set
// on a closed map's panel crash the game (GalaxyMapNormandyRelay.IsLivePanel).
public function WatchLatePanel()
{
    local int Level;

    if (LatePanelWatch == None)
    {
        return;
    }
    if (LatePanelWatch != Handler.oPanel || !PanelLive(LatePanelWatch))
    {
        SetLatePanelWatch(None, "the map's panel changed, with no late planet panel");
        return;
    }
    Level = GalaxyCam.m_nCurrentState;
    if (Level == 4)
    {
        SetLatePanelWatch(None, "a planet view of the player's own, the watch for a late planet panel ends");
        return;
    }
    if (Level < 1 || Level > 3 || Handler.m_bWaitingForMsgBox
        || LatePanelWatch.GetVariableString("_root.guiLevel") != "planet")
    {
        return;
    }
    DropPlanetPanel();
    SetLatePanelWatch(None, "the game's planet panel came late at level " $ Level $ ", removed");
}

// Fail open: the map stays where it is now (where the game opened it, or the level a cut reached), the ship shows on
// the map's own cursor at the next tick that reaches the ship code (Tick's snap branch), and the spot stays noted
// until the next settled tick notes the new one. LastState is left alone: after a cut to cluster view from a close at
// galaxy level, CheckZoomEnd then moves the cursor to the Normandy's system, which is the map's own place there.
public function KeptFail(string Why)
{
    TakeKeptRing();
    if (Ship != None)
    {
        Ship.SetHidden(TRUE);
    }
    UpdateLocationMarker(GalaxyCam.m_nCurrentState);
    SetKeptSpot(EKeptSpot.KS_Noted, "fail open, " $ Why);
}

// Whether Panel is still one of the game's open panels: a closed map's panel leaves the list (a Kismet pause keeps it).
public function bool PanelLive(BioSFPanel Panel)
{
    local BioPlayerController PC;
    local BioSFManager Manager;

    PC = BioPlayerController(GetALocalPlayerController());
    if (Panel == None || PC == None || Panel.bToBeRemoved)
    {
        return FALSE;
    }
    Manager = PC.GetScaleFormManager();
    return Manager != None && Manager.m_lstPanels.Find(Panel) != -1;
}

// A new movie (each opening of the map loads one) on its first active tick. A map that opens at galaxy level (no
// cluster matched the Normandy's place) stays vanilla for the whole opening: no gate, no relay, no jump.
public function NoteOpening()
{
    if (Handler.oPanel == OpenPanel)
    {
        return;
    }
    OpenPanel = Handler.oPanel;
    SetLatePanelWatch(None, "a new opening, with no late planet panel in the last one");
    bVanillaOpening = GalaxyCam.m_nCurrentState == 1;
    bWasWaitingForBox = FALSE;
    EndLockBox("a new opening");
    bPadPromptSet = FALSE;
    LogInternal("Map opened at level " $ GalaxyCam.m_nCurrentState $ ", Active_World "
        $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) $ (bVanillaOpening ? ": vanilla map in this opening" : ""),
        'GalaxyMapNormandy');
    LiveMapOpened();
    ArmKeptSpot();
    // A new opening of this director never meets a running chain (the chain keeps its own panel paused until its
    // Resume, and no map opens while a departure plays), so an undock still recorded ends here and a link kept for a
    // chain goes back. A director made during a departure can meet one: RepairUndockLinks keeps R2 and R3 for it.
    UndockRefusal = "";
    UndockRetryAt = 0.0;
    UndockLoggedWhy = "";
    UndockTravel = None;
    if (Undock != EUndock.UD_None)
    {
        SetUndock(EUndock.UD_None, "the map opened again");
    }
    RepairUndockLinks();
    SetArrowKeys(0, "a new opening");
    ArmTripReturn();
    // The open save, due once the map has settled (UpdateAutoSave); it replaces a close's save still due. With
    // bAutoSaveOnMap off, that close's save goes: the map is open again. This opening's close is still to come.
    ClosedPanel = None;
    AutoSaveWorld = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    SettledWorld = AutoSaveWorld;
    if (bAutoSaveOnMap)
    {
        SetAutoSave(EAutoSave.AS_Open, "the map opened at Active_World " $ AutoSaveWorld);
    }
    else
    {
        SetAutoSave(EAutoSave.AS_None, "the map opened at Active_World " $ AutoSaveWorld $ ", bAutoSaveOnMap is off");
    }
}

// Which gate the map needs now (EGate): cluster view of the Normandy's cluster with a relay, settled: Esc closes the map
// and a pick of another system travels with no prompt. System view with the cursor on the relay: Esc closes, Select is
// the relay press. Galaxy view reached through the relay: Back (B and Esc) returns to the relay, as a pick of the
// Normandy's own cluster does. System view with the edge up (UpdateEdge): Esc closes the map, as the way out is past the
// edge; a system with no edge keeps the vanilla Back, up to cluster view. The sink distinguishes B from Esc (TakeBackClose). System view with the edge up and no sink keeps
// Back closing the map for both. Every other gate but the vanilla one and a live trip's needs the sink's self-test passed
// (fail open): without it Back at cluster view goes up to galaxy view as in the game, since a pad or keyboard player
// could reach the relay no other way.
// The pick inside the cluster needs no sink and stays prompt-free (Press, ClusterPick, UpdatePrompt).
// Galaxy view is settled for every gate but one: in the pull-out (RT_Rising), Back returns to the relay from the zoom's
// first frame at galaxy level on. Its press is refused while the zoom runs (PressAllowed), as the game refuses its own
// Back then, so the first input after the zoom settles is ours even when the camera settles it in its own tick, after
// the director's (PromoteRise).
public function UpdateGate()
{
    local EGate Wanted;
    local bool bSinkSelect;

    // Live travel (design 4.2, 7.2): plan mode's gate, then a trip's on the map, before any of the director's own. The
    // trip's holds from the moment the map waits for it (TV_Waiting) until it parks or ends, with or without the sink: a
    // Back that went up to cluster view would let the trip park with the map elsewhere.
    if (PlanOn() && bSinkProven)
    {
        SetGate(EGate.G_Plan, FALSE);
        return;
    }
    if (Live != None && Live.TripViewState() != 0)
    {
        SetGate(EGate.G_Trip, FALSE);
        return;
    }
    Wanted = EGate.G_Vanilla;
    if (RelayWanted() && !Handler.m_bWaitingForMsgBox && !GalaxyCam.m_bPaused)
    {
        if (bSinkProven && Trip == ERelayTrip.RT_None && GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0
            && bRelayHovered)
        {
            Wanted = EGate.G_RelayHover;
        }
        else if (bSystemEdge && GalaxyCam.m_nCurrentState == 3
            && ((Trip == ERelayTrip.RT_Landing && EdgeMayBuild()) || Edge == EEdge.EG_Landing))
        {
            // The landing's zoom, and the entry's (EG_Landing: its edge is already built): Back already does what it
            // does once landed, where the edge comes up (Esc closes, B stays hidden). The
            // movie takes a press of the first settled frame before the director's next tick sets the gate, so a
            // vanilla Back there would zoom out to cluster view; with the sink proven, TakeBackClose lands before it
            // closes. With no sink this Back is the movie's own Close (CloseBack), which closes the map in that frame,
            // before the director's tick: neither landing runs and no spot is noted, so the next opening goes to the
            // last spot noted, or where the game puts it. While the zoom runs the game refuses the close, as it
            // refuses its own Back. Where the edge cannot come up (EdgeMayBuild) the landed gate is vanilla, and so is
            // this one.
            Wanted = EGate.G_SystemClose;
        }
        else if ((Edge == EEdge.EG_Armed || Edge == EEdge.EG_Waiting) && Trip == ERelayTrip.RT_None
            && GalaxyCam.m_nCurrentState == 3 && GalaxyCam.m_fZoomTime == 0.0)
        {
            // Esc closes the map, as in ME2. The sink keeps B from closing the map.
            Wanted = EGate.G_SystemClose;
        }
        else if (bSinkProven && AtOwnCluster())
        {
            Wanted = EGate.G_ClusterClose;
            bSinkSelect = OtherSystemSelected() != None;
        }
        else if (bSinkProven && GalaxyCam.m_nCurrentState == 1
            && ((Trip == ERelayTrip.RT_Galaxy && GalaxyCam.m_fZoomTime == 0.0) || Trip == ERelayTrip.RT_Rising))
        {
            Wanted = EGate.G_GalaxyReturn;
            bSinkSelect = GalaxyCam.m_pSelectedObject != None && GalaxyCam.m_pSelectedObject == OwnClusterActor();
        }
    }
    SetGate(Wanted, bSinkSelect);
}

// Cluster view of the Normandy's cluster, settled, no trip, no box up, and the cluster has a relay (HostActorAt, which
// also needs relays on): Esc closes the map there once the sink is proven (G_ClusterClose), and a pick of another system
// travels with no prompt whether the sink is proven or not (ClusterPick).
public function bool AtOwnCluster()
{
    return Trip == ERelayTrip.RT_None && GalaxyCam.m_nCurrentState == 2 && GalaxyCam.m_fZoomTime == 0.0
        && !GalaxyCam.m_bPaused && !Handler.m_bWaitingForMsgBox
        && ViewedCluster() == BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) / 10000 && HostActorAt() != None;
}

// The only writer of the movie's BackGalaxy and SelectGalaxy messages and of _root.leftClickAction (the mouse's click at
// galaxy level and the director's click send it; the movie copies SelectGalaxy or ScanGalaxy into it when the selection
// changes). Each is written to the live panel only, and only when it changes from what this panel was last given. With
// bSinkSelect, Select goes to the sink (G_ClusterClose: another system is selected; G_GalaxyReturn: the Normandy's
// cluster is). Back and Select are read by the movie at each press. Leaving a gate, the click is ScanGalaxy when an
// unscanned planet is selected, as the movie would have it; never written in planet view. The close gates send Back to
// the sink (CloseBack), where B does nothing and Esc closes the map; the controller's B prompt follows
// (SetPadB).
public function SetGate(EGate NewGate, bool bSinkSelect)
{
    local BioSFPanel Panel;
    local string Back;
    local string Select;
    local string Click;
    local string Scan;
    local Actor Selected;
    local EPadB WantedPadB;

    if (Handler == None || Handler.oPanel == None)
    {
        return;
    }
    Panel = Handler.oPanel;
    if (Panel != GatePanel)
    {
        // A new movie holds the vanilla messages.
        GatePanel = Panel;
        GateBackNow = VanillaBack();
        GateSelectNow = VanillaSelect();
        GateClickNow = VanillaSelect();
        GateScanNow = VanillaScan();
        Gate = EGate.G_Vanilla;
    }
    Back = VanillaBack();
    Select = VanillaSelect();
    Scan = VanillaScan();
    if (NewGate == EGate.G_ClusterClose)
    {
        Back = CloseBack();
        if (bSinkSelect)
        {
            Select = SinkMessage(SinkClusterPick);
        }
    }
    else if (NewGate == EGate.G_RelayHover)
    {
        Back = CloseBack();
        Select = SinkMessage(SinkRelayPress);
    }
    else if (NewGate == EGate.G_SystemClose)
    {
        Back = CloseBack();
    }
    else if (NewGate == EGate.G_GalaxyReturn)
    {
        Back = SinkMessage(SinkGalaxyBack);
        if (bSinkSelect)
        {
            Select = SinkMessage(SinkGalaxyBack);
        }
    }
    else if (NewGate == EGate.G_Plan)
    {
        // B and Esc, A and Enter, and Y reach the live code through the sink. X stays the
        // game's Close, which the movie sends with its InGameGuiExit sound: X closes the map, and plan mode with it.
        Back = SinkMessage(SinkPlanBack);
        Select = SinkMessage(SinkPlanMark);
        Scan = SinkMessage(SinkPlanToggle);
    }
    else if (NewGate == EGate.G_Trip)
    {
        // B and Esc close the map during a trip.
        Back = CloseMessage();
        if (bSinkProven)
        {
            Select = SinkMessage(SinkPlanMark);
            Scan = SinkMessage(SinkPlanToggle);
        }
    }
    // The movie also uses Scan for a click. PlanToggle keeps native scans separate from P.
    if (Scan == VanillaScan() && DestinationsAvailable())
    {
        Scan = SinkMessage(SinkPlanToggle);
    }
    Click = Select;
    Selected = GalaxyCam != None ? GalaxyCam.m_pSelectedObject : None;
    if (Select == VanillaSelect() && Selected != None && Selected.bHidden && !Selected.bDeleteMe)
    {
        Click = Chr(1) $ Chr(7) $ Chr(5);
    }
    if (NewGate != Gate)
    {
        LogInternal("Gate: " $ GetEnum(Enum'EGate', Gate) $ " -> " $ GetEnum(Enum'EGate', NewGate), 'GalaxyMapNormandy');
        Gate = NewGate;
    }
    if (Back != GateBackNow)
    {
        Panel.SetVariableString("_global.com.UnrealMessages.BackGalaxy", Back);
        GateBackNow = Back;
    }
    if (Select != GateSelectNow)
    {
        Panel.SetVariableString("_global.com.UnrealMessages.SelectGalaxy", Select);
        GateSelectNow = Select;
    }
    if (Click != GateClickNow && GalaxyCam != None && GalaxyCam.m_nCurrentState != 4)
    {
        Panel.SetVariableString("_root.leftClickAction", Click);
        GateClickNow = Click;
    }
    if (Scan != GateScanNow)
    {
        Panel.SetVariableString("_global.com.UnrealMessages.ScanGalaxy", Scan);
        GateScanNow = Scan;
    }
    // The controller's B prompt says what B does here.
    WantedPadB = EPadB.PB_Vanilla;
    if (NewGate == EGate.G_Plan)
    {
        if (Live.PlanState() == 3)
        {
            WantedPadB = EPadB.PB_Exit;
        }
        else
        {
            WantedPadB = GalaxyCam.m_nCurrentState == 1 ? EPadB.PB_Plan : EPadB.PB_Vanilla;
        }
    }
    else if (Back == SinkMessage(SinkBackClose))
    {
        WantedPadB = EPadB.PB_Hidden;
    }
    else if (Back == SinkMessage(SinkGalaxyBack))
    {
        WantedPadB = EPadB.PB_Cancel;
    }
    else if (Back == CloseMessage())
    {
        WantedPadB = EPadB.PB_Exit;
    }
    // While the map moves between spots where B is hidden (a zoom between cluster and system view, the relay's rise or
    // dive, the ship's way out past the edge), B stays hidden: the game refuses B while a zoom runs, so showing it there
    // only makes it blink. Cancel goes to hidden too, so B never reads "Cancel" where it zooms out. At galaxy level the
    // same holds for the game's own zoom into a cluster under a jump or a dive (DiveMode 1): B goes from Cancel straight
    // to hidden. Planet view is outside this, so B comes back there.
    if (WantedPadB == EPadB.PB_Vanilla && Panel == PadBPanel && (PadB == EPadB.PB_Hidden || PadB == EPadB.PB_Cancel)
        && bSinkProven && RelayWanted() && GalaxyCam != None
        && ((GalaxyCam.m_nCurrentState >= 2 && GalaxyCam.m_nCurrentState <= 3
                && (GalaxyCam.m_fZoomTime != 0.0 || Trip == ERelayTrip.RT_Rising || Trip == ERelayTrip.RT_Diving
                    || Trip == ERelayTrip.RT_Parking || Trip == ERelayTrip.RT_Landing || Edge == EEdge.EG_Leaving))
            || (GalaxyCam.m_nCurrentState == 1 && GalaxyCam.m_fZoomTime != 0.0
                && (Trip == ERelayTrip.RT_Diving || Trip == ERelayTrip.RT_Sent))))
    {
        WantedPadB = EPadB.PB_Hidden;
    }
    SetPadB(Panel, WantedPadB, string(GetEnum(Enum'EGate', NewGate)));
}

// Back in a close gate: to the sink while it is proven, which tells the controller's B from Esc (TakeBackClose); else
// the map's own Close, for B and Esc alike (only G_SystemClose is used without the sink).
public function string CloseBack()
{
    return bSinkProven ? SinkMessage(SinkBackClose) : CloseMessage();
}

// The only writer of PadB: the controller's B prompt (EPadB), and the X prompt that goes with Cancel. Panel is the map's
// panel, or None to forget a closed one. A new panel holds the game's own bar (PB_Vanilla), and a closed one is only
// forgotten. Each change is written once, and only after the movie has run its own InitializeGalaxyMapGui, which writes B
// itself (until then the wanted state is tried again at the next call). B is hidden by its clip's _visible, which no code
// of the game's writes (setButtonActive only dims the icon); its label and X go through the movie's own functions. While
// the state stays, KeepPadB puts back what the game writes over it.
public function SetPadB(BioSFPanel Panel, EPadB NewPadB, string Why)
{
    local EPadB OldPadB;
    local string Clip;
    local string ExitWhy;

    if (Panel != PadBPanel)
    {
        if (PadB != EPadB.PB_Vanilla)
        {
            LogInternal("Pad B: " $ GetEnum(Enum'EPadB', PadB) $ " -> PB_Vanilla ("
                $ (Panel == None ? Why : "a new map panel") $ ")", 'GalaxyMapNormandy');
        }
        PadBPanel = Panel;
        PadB = EPadB.PB_Vanilla;
    }
    if (Panel == None)
    {
        return;
    }
    if (NewPadB == PadB)
    {
        KeepPadB(Panel);
        return;
    }
    if (!Panel.GetVariableBool("_root.bInitializeGalaxy"))
    {
        return;
    }
    OldPadB = PadB;
    PadB = NewPadB;
    LogInternal("Pad B: " $ GetEnum(Enum'EPadB', OldPadB) $ " -> " $ GetEnum(Enum'EPadB', NewPadB) $ " (" $ Why $ ")",
        'GalaxyMapNormandy');
    // PB_Exit comes from two gates (SetGate): G_Trip, where B and Esc both close the map by design (7.2), with or without
    // the sink (UpdateGate); and G_SystemClose with no sink, where B cannot be told from Esc.
    if (NewPadB == EPadB.PB_Exit)
    {
        ExitWhy = Gate == EGate.G_Trip ? "a live trip has the map: B and Esc both close it there (design 7.2)"
            : (!bSinkProven ? "the sink's self-test failed in this map, so B cannot be told from Esc"
                : ("Back is the map's own Close in gate " $ GetEnum(Enum'EGate', Gate)));
        if (PadExitLogged != Panel || PadExitWhy != ExitWhy)
        {
            PadExitLogged = Panel;
            PadExitWhy = ExitWhy;
            LogInternal("Pad B: closes the map, as Esc does: " $ ExitWhy, 'GalaxyMapNormandy');
        }
    }
    Clip = PadClip(Panel, "B");
    if (Panel.IsAvailable(Clip))
    {
        Panel.SetClipVisibility(Clip, NewPadB != EPadB.PB_Hidden);
    }
    else
    {
        LogInternal("Pad B: no controller clip " $ Clip $ " in the movie, its prompt left as it is", 'GalaxyMapNormandy');
    }
    if (PadBLabel(NewPadB) != PadBLabel(OldPadB))
    {
        SetPadText(Panel, "B", PadBLabel(NewPadB));
    }
    if (NewPadB == EPadB.PB_Cancel || NewPadB == EPadB.PB_Plan)
    {
        PadXRepairs = 0;
        SetPadX(Panel, TRUE);
    }
    else if (OldPadB == EPadB.PB_Cancel || OldPadB == EPadB.PB_Plan)
    {
        // What the game's own SetState shows: no X at galaxy level, "Exit" at the others.
        SetPadX(Panel, GalaxyCam != None && GalaxyCam.m_nCurrentState != 1);
    }
}

// The game writes X at each change of level, blank at galaxy level (its SetState): in PB_Cancel, X is shown again when
// the bar's X label is off (its Text clip hidden, which is what the game's blank does), up to PadXRepairsMax times. B's
// label is written by the game only in InitializeGalaxyMapGui, which SetPadB waits for, and its clip's _visible by none
// of its code.
public function KeepPadB(BioSFPanel Panel)
{
    local string Text;

    if ((PadB != EPadB.PB_Cancel && PadB != EPadB.PB_Plan) || PadXRepairs >= PadXRepairsMax)
    {
        return;
    }
    Text = PadClip(Panel, "X") $ ".Text";
    if (!Panel.IsAvailable(Text) || Panel.GetVariableBool(Text $ "._visible"))
    {
        return;
    }
    PadXRepairs++;
    LogInternal("Pad B: the game blanked X at galaxy view, \"Exit\" shown again (" $ PadXRepairs $ " of at most "
        $ PadXRepairsMax $ ")", 'GalaxyMapNormandy');
    SetPadX(Panel, TRUE);
}

// The B label of each state: the game's own Zoom Out under a hidden B too, so the bar holds the game's label whenever
// B is not ours.
public function string PadBLabel(EPadB State)
{
    if (State == EPadB.PB_Cancel || State == EPadB.PB_Plan)
    {
        return PadCancelLabel;
    }
    if (State == EPadB.PB_Exit)
    {
        return BackCloseLabel;
    }
    return BackVanillaLabel;
}

// The bar's clip for a button, found as the movie's controller finds it (getButton): its m_ButtonMap first, which swaps
// A and B when the game swaps them (_global.bSwapXandO), then the face button of that name.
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

// The X prompt through the movie's own updateControllerButton, as the game writes it: "Exit", or blank (the button off).
public function SetPadX(BioSFPanel Panel, bool bShow)
{
    local array<ASParams> Args;

    Args.Length = 2;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = "X";
    Args[1].Type = ASParamTypes.ASParam_String;
    Args[1].sVar = bShow ? BackCloseLabel : "";
    Panel.InvokeMethodArgs("_root.updateControllerButton", Args);
}

// The sink notes each input that can send the movie's Back, before the movie gets its key (GalaxyMapNormandySink).
public function NoteBackInput(bool bPad)
{
    if (bPad)
    {
        SetBackSource(EBackSource.BS_Pad);
    }
    else
    {
        SetBackSource(EBackSource.BS_Other);
    }
}

// The only writer of BackSource (EBackSource).
public function SetBackSource(EBackSource NewSource)
{
    BackSource = NewSource;
}

// The only writer of BackPending: the Back waiting for TakeBackClose, and the input it came from (BS_None: none waits).
public function SetBackPending(EBackSource NewPending)
{
    BackPending = NewPending;
}

// One label of the controller's button bar (the movie's own setButtonText, which takes a "$<string id>" as the game's
// labels are).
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

// Cleanup (a pause or a close): a live panel gets the vanilla messages and the game's own button bar back (B shown with
// its Zoom Out, X as the game shows it at this level, A shown); a closed one is only forgotten. The Back source goes too.
public function DropGate()
{
    bPlanSelectHeld = FALSE;
    if (GatePanel != None && PanelLive(GatePanel))
    {
        if (GateBackNow != VanillaBack())
        {
            GatePanel.SetVariableString("_global.com.UnrealMessages.BackGalaxy", VanillaBack());
        }
        if (GateSelectNow != VanillaSelect())
        {
            GatePanel.SetVariableString("_global.com.UnrealMessages.SelectGalaxy", VanillaSelect());
        }
        if (GateClickNow != VanillaSelect())
        {
            GatePanel.SetVariableString("_root.leftClickAction", VanillaSelect());
        }
        if (GateScanNow != VanillaScan())
        {
            GatePanel.SetVariableString("_global.com.UnrealMessages.ScanGalaxy", VanillaScan());
        }
        if (bPadPromptSet)
        {
            SetPadButton(GatePanel, FALSE);
        }
        if (GatePanel == PadBPanel)
        {
            SetPadB(GatePanel, EPadB.PB_Vanilla, "the map paused or closed");
        }
    }
    SetPadB(None, EPadB.PB_Vanilla, "the map paused or closed");
    SetPadAPanel(None, "the map paused or closed");
    SetBackSource(EBackSource.BS_None);
    SetBackPending(EBackSource.BS_None);
    if (Gate != EGate.G_Vanilla)
    {
        LogInternal("Gate: " $ GetEnum(Enum'EGate', Gate) $ " -> G_Vanilla (map paused or closed)", 'GalaxyMapNormandy');
    }
    Gate = EGate.G_Vanilla;
    GatePanel = None;
    bPadPromptSet = FALSE;
}

// The movie's messages: Chr(1), a handler's nHandlerID, the command. The galaxy map's handler is 7 (Back 4, Select 3,
// Scan 5); its Close is 7, 7, 1.
public function string VanillaBack()
{
    return Chr(1) $ Chr(7) $ Chr(4);
}

public function string VanillaSelect()
{
    return Chr(1) $ Chr(7) $ Chr(3);
}

public function string CloseMessage()
{
    return Chr(7) $ Chr(7) $ Chr(1);
}

public function string VanillaScan()
{
    return Chr(1) $ Chr(7) $ Chr(5);
}

public function string SinkMessage(byte Command)
{
    return Chr(1) $ Chr(Class'GalaxyMapNormandySink'.default.nHandlerID) $ Chr(Command);
}

// The pad's A prompt reads "Plot Mass Relay Jump" while the cursor is on the relay and the Normandy may travel
// (TravelLockWhy), through the movie's controller clip, as the movie's own updateControllerButton does, without its
// survey flag. The first write waits for the movie's InitializeGalaxyMapGui, which writes the bar itself (as SetPadB
// waits); KeepPadA then puts A back while the cursor stays. Off again when the cursor leaves with nothing selected; with
// something selected the movie has set A itself.
public function UpdatePadPrompt()
{
    local bool bWanted;

    bWanted = Gate == EGate.G_RelayHover && TravelLockWhy() == "";
    if (bWanted == bPadPromptSet)
    {
        if (bWanted)
        {
            KeepPadA(Handler.oPanel);
        }
        return;
    }
    if (bWanted)
    {
        if (!Handler.oPanel.GetVariableBool("_root.bInitializeGalaxy"))
        {
            return;
        }
        PadARepairs = 0;
        bPadAStale = FALSE;
        SetPadButton(Handler.oPanel, TRUE);
        ReadBackPadA(Handler.oPanel);
    }
    else if (GalaxyCam.m_pSelectedObject == None)
    {
        SetPadButton(Handler.oPanel, FALSE);
    }
    bPadPromptSet = bWanted;
}

// The game hides A again after UpdatePadPrompt's write when the map's selection state changes in the same frame: the
// camera ticks after the director, and the movie's setSelectorState (from the camera's updateSystemSelectors) ends with
// setButtonActive('A', <a name is selected>), FALSE on the relay. A reopen whose kept spot is on the relay does that
// (2 of 2 tries on 2026-11-25: A showed no word until the cursor left the relay and came back). So while the prompt is
// wanted, A is written again when its label clip is hidden, or when the read-back after the last write found another
// word (bPadAStale), up to PadARepairsMax times from the first write, as KeepPadB does for X. While another panel or a
// box has the focus (the game's save notice, a message box) the bar is the game's to fade: nothing is written and
// nothing counted, and the check goes on once the map has the focus again.
public function KeepPadA(BioSFPanel Panel)
{
    local BioPlayerController PC;
    local string Text;
    local bool bHidden;

    if (PadARepairs >= PadARepairsMax)
    {
        return;
    }
    PC = BioPlayerController(GetALocalPlayerController());
    if (PC == None || !GalaxyPanelHasFocus(PC))
    {
        return;
    }
    Text = PadClip(Panel, "A") $ ".Text";
    bHidden = Panel.IsAvailable(Text) && !Panel.GetVariableBool(Text $ "._visible");
    if (!bHidden && !bPadAStale)
    {
        return;
    }
    PadARepairs++;
    if (bHidden)
    {
        LogInternal("Pad A: the game hid A on the relay, shown again (" $ PadARepairs $ " of at most " $ PadARepairsMax
            $ ")", 'GalaxyMapNormandy');
    }
    else
    {
        LogInternal("Pad A: A read '" $ Panel.GetVariableString(Text $ ".TextInput.text") $ "', written again ("
            $ PadARepairs $ " of at most " $ PadARepairsMax $ ")", 'GalaxyMapNormandy');
    }
    bPadAStale = FALSE;
    SetPadButton(Panel, TRUE);
    ReadBackPadA(Panel);
}

// One read of A's label right after a write of it (the movie's getButtonText reads Text.TextInput.text): another word
// than RelayText marks it stale, and KeepPadA writes it again on the next tick.
public function ReadBackPadA(BioSFPanel Panel)
{
    local string Text;

    Text = PadClip(Panel, "A") $ ".Text";
    bPadAStale = Panel.IsAvailable(Text) && Panel.GetVariableString(Text $ ".TextInput.text") != RelayText;
}

public function SetPadButton(BioSFPanel Panel, bool bShow)
{
    local array<ASParams> Args;

    Args.Length = 2;
    Args[0].Type = ASParamTypes.ASParam_String;
    Args[0].sVar = "A";
    Args[1].Type = ASParamTypes.ASParam_Boolean;
    Args[1].bVar = bShow;
    Panel.InvokeMethodArgs("_root.controller.setButtonActive", Args);
    if (bShow)
    {
        Args[1].Type = ASParamTypes.ASParam_String;
        Args[1].sVar = RelayText;
        Panel.InvokeMethodArgs("_root.controller.setButtonText", Args);
    }
}

// The director's own click (UpdatePointer) and the Enter button: what Select would do in the current gate. The pick of
// another system of the Normandy's cluster goes by where the map is (AtOwnCluster), not by the gate: it needs no sink, so
// it stays prompt-free when the sink is not proven and the gate is vanilla. TRUE when it moved the map to another level
// (the relay press).
public function bool Press(string Source)
{
    if (PlanOn())
    {
        Live.TakeCommand(SinkPlanCourse);
        PlanClick();
        return FALSE;
    }
    if (Gate == EGate.G_RelayHover
        || (bRelayHovered && !bSinkProven && (Gate == EGate.G_Vanilla || Gate == EGate.G_SystemClose)))
    {
        return RelayPress(Source);
    }
    if (AtOwnCluster() && OtherSystemSelected() != None)
    {
        ClusterPick(Source);
    }
    else
    {
        // A Scan the click sends (an unscanned planet) is the click's, never plan mode's toggle (SinkCommand).
        bInClick = TRUE;
        Handler.oPanel.InvokeMethod("selectHighlightedGalaxy");
        bInClick = FALSE;
    }
    return FALSE;
}

// Back in a close gate (CloseBack: G_ClusterClose, G_RelayHover, G_SystemClose with the sink proven). The movie sends it
// to the sink for the controller's B and for Esc alike; the sink saw which input came first (NoteBackInput), and
// SinkCommand noted the Back with it (BackPending). Only B can take the shortcut. A late press during a transition
// cannot open planning unless the prompt was up and the same ship and map are still available.
// Anything else (Esc, or no input seen) closes the map as the movie's Back did before: the same Close message, sent
// through the movie (SendMovieCommand), so the game closes the map in this call with its own checks (no box up, no zoom
// running). A Back left from before a level change (the gate is another one now) does nothing; a pause or a close drops
// it (DropGate). Taken before TakeSinkCommand, in the director's tick, so a Select of the same frame runs after it. TRUE
// when the map closed: its panel then has no movie, so nothing in this tick may touch it, and a Select of the same frame
// is dropped with the map. The next tick finds the map closed and cleans up, as after the movie's own Close.
public function bool TakeBackClose()
{
    local EBackSource Source;
    local BioSFPanel Panel;
    local SFXGameModeGalaxy Mode;
    local bool bSent;

    if (BackPending == EBackSource.BS_None)
    {
        return FALSE;
    }
    Source = BackPending;
    SetBackPending(EBackSource.BS_None);
    SetBackSource(EBackSource.BS_None);
    if (Gate != EGate.G_ClusterClose && Gate != EGate.G_RelayHover && Gate != EGate.G_SystemClose)
    {
        LogInternal("Back refused: the gate is " $ GetEnum(Enum'EGate', Gate) $ " now", 'GalaxyMapNormandy');
        return FALSE;
    }
    if (Source == EBackSource.BS_Pad)
    {
        LogInternal("Pad B: does nothing at " $ GetEnum(Enum'EGate', Gate) $ " (Esc closes the map there)",
            'GalaxyMapNormandy');
        return FALSE;
    }
    // The panel is kept here: after the Close, Handler.oPanel may name nothing, and the closed panel has no movie.
    Panel = Handler.oPanel;
    if (!PanelLive(Panel))
    {
        LogInternal("Back (" $ GetEnum(Enum'EBackSource', Source) $ ") at " $ GetEnum(Enum'EGate', Gate)
            $ ": the map's panel is already on its way out, nothing sent", 'GalaxyMapNormandy');
        return BackClosed();
    }
    // The landing's gate closes from the aim on (UpdateGate), so an Esc of the zoom's first settled frame comes here
    // before UpdateTrip lands. The landing runs first and the spot is noted, so the map closes as it does once landed:
    // the highlight put back and the next opening at the parked spot (NoteKeptSpot only notes with no trip running).
    // The same for the entry's aimed zoom, before UpdateEdge lands it: the next opening at the entry spot
    // (NoteKeptSpot does not note while the entry's zoom is landing). With no sink such a press never comes here
    // (UpdateGate).
    if (LandingDue())
    {
        Land();
        NoteKeptSpot();
    }
    else if (EntryLandingDue())
    {
        LandEntry();
        NoteKeptSpot();
    }
    bSent = SendMovieCommand(Panel, CloseMessage());
    if (!bSent)
    {
        LogInternal("Back (" $ GetEnum(Enum'EBackSource', Source) $ ") at " $ GetEnum(Enum'EGate', Gate)
            $ ": the movie did not take the Close", 'GalaxyMapNormandy');
        return FALSE;
    }
    // After the game's Close the panel is on its way out and the galaxy mode has ended: either one means the map closed.
    Mode = FindGalaxyMode();
    if (PanelLive(Panel) && Mode != None && Mode.bIsActive)
    {
        // As after the movie's own Close: the game refused it (a box up, a zoom running). The tick goes on.
        LogInternal("Back (" $ GetEnum(Enum'EBackSource', Source) $ ") at " $ GetEnum(Enum'EGate', Gate)
            $ ": Close sent, the map's panel still live", 'GalaxyMapNormandy');
        return FALSE;
    }
    LogInternal("Back (" $ GetEnum(Enum'EBackSource', Source) $ ") at " $ GetEnum(Enum'EGate', Gate)
        $ ": the map closed", 'GalaxyMapNormandy');
    return BackClosed();
}

// The map closed in this tick (TakeBackClose). A Select of the same frame goes with it, and the map's drawing (the relay's
// banners, the mouse arrow) stops before this frame is drawn, as Cleanup stops it in the frame of the movie's own Close.
// Nothing here touches the panel; Cleanup does the rest at the next tick, which finds the map closed. Always TRUE.
public function bool BackClosed()
{
    SinkLatched = 0;
    UnregisterMapDraw();
    return TRUE;
}

// Tests only (ETestPress): what a test calls to close the map, TP_Exit or TP_PadX. It only notes the press, for the
// director's next tick (TakeTestPress); a press already waiting stays.
public function AskTestPress(ETestPress Press)
{
    if (TestPress == ETestPress.TP_None)
    {
        SetTestPress(Press, "asked by a test");
    }
}

// The only writer of TestPress (ETestPress); each change logs one "Test press:" line.
public function SetTestPress(ETestPress NewPress, string Why)
{
    local ETestPress OldPress;

    if (NewPress == TestPress)
    {
        return;
    }
    OldPress = TestPress;
    TestPress = NewPress;
    LogInternal("Test press: " $ GetEnum(Enum'ETestPress', OldPress) $ " -> " $ GetEnum(Enum'ETestPress', NewPress) $ " ("
        $ Why $ ")", 'GalaxyMapNormandy');
}

// First in each tick while a test's press waits (tests only), so the press comes between two whole ticks: the press a
// test asked for, made on the open map only (a closed or paused map drops it, and the test asks again), or the X
// release a press that closed the map left for this tick (nothing goes to the map in the tick of its close). TRUE when
// the press closed the map, or found its panel already on its way out: the tick stops there, as after Esc
// (TakeBackClose, BackClosed), since nothing in it may touch the panel. Comments stay out of the function bodies here:
// LEC keeps them in the compiled function, and this class loads at boot.
public function bool TakeTestPress()
{
    local BioSFPanel Panel;
    local SFXGameModeGalaxy Mode;

    if (TestPress == ETestPress.TP_PadXRelease)
    {
        SendTestPad(FALSE);
        SetTestPress(ETestPress.TP_None, "X released");
        return FALSE;
    }
    Mode = FindGalaxyMode();
    if (Mode == None || !Mode.bIsActive || Mode.GalaxyCam == None || Handler == None)
    {
        SetTestPress(ETestPress.TP_None, "not made: the map is closed or paused");
        return FALSE;
    }
    Panel = Handler.oPanel;
    if (!PanelLive(Panel))
    {
        SetTestPress(ETestPress.TP_None, "not made: the map's panel is on its way out");
        return BackClosed();
    }
    if (TestPress == ETestPress.TP_Exit)
    {
        SetTestPress(ETestPress.TP_None, SendMovieCommand(Panel, CloseMessage()) ? "Exit sent"
            : "the movie did not take the Exit");
    }
    else
    {
        SendTestPad(TRUE);
        if (PanelLive(Panel))
        {
            SendTestPad(FALSE);
            SetTestPress(ETestPress.TP_None, "X pressed and released");
        }
        else
        {
            SetTestPress(ETestPress.TP_PadXRelease, "X pressed, the map closed");
        }
    }
    if (PanelLive(Panel) && Mode.bIsActive)
    {
        return FALSE;
    }
    return BackClosed();
}

// The controller's X (bPress) or its release, sent to the game's menus as the pad's binding sends it.
public function SendTestPad(bool bPress)
{
    local BioPlayerController PC;

    PC = BioPlayerController(GetALocalPlayerController());
    if (PC != None && PC.GetScaleFormManager() != None)
    {
        PC.GetScaleFormManager().HandleInputEvent(bPress ? BioGuiEvents.BIOGUI_EVENT_BUTTON_X
            : BioGuiEvents.BIOGUI_EVENT_BUTTON_X_RELEASE);
    }
}

// The command the sink noted (GalaxyMapNormandySink), acted on here, in the director's tick. TRUE when it moved the map
// to another level. Back in a close gate (SinkBackClose) never reaches SinkLatched (SinkCommand notes it apart): it is
// taken just before, by TakeBackClose.
public function bool TakeSinkCommand(float DeltaTime)
{
    local int Command;

    Command = SinkLatched;
    if (Command == 0 || Command == SinkSelfTestCommand)
    {
        return FALSE;
    }
    SinkLatched = 0;
    if (Command == SinkRelayPress)
    {
        return RelayPress("movie");
    }
    if (Command == SinkGalaxyBack)
    {
        return GalaxyBack("movie");
    }
    if (Command == SinkClusterPick)
    {
        ClusterPick("movie");
        return FALSE;
    }
    // Y may be a scan. A and Enter sound only when the requested action succeeded.
    if (Command == SinkPlanToggle)
    {
        PlanToggle();
        return FALSE;
    }
    if (Command == SinkPlanKey)
    {
        if (bPlanKeyTaken && (PlanOn() || DestinationsAvailable()))
        {
            PlanButtonClick();
        }
        return FALSE;
    }
    if (Live != None && Live.TakeCommand(Command))
    {
        if (Command == SinkPlanMark)
        {
            PlanClick();
        }
        return FALSE;
    }
    LogInternal("Sink: unknown command " $ Command, 'GalaxyMapNormandy');
    return FALSE;
}

// The one check before any press acts: the map active and settled, no message box, the panel live, the target live
// in the map's list (and selectable, for a system), the trip and the gate where the press expects them. A failure does nothing and logs one line.
public function bool PressAllowed(string What, ERelayTrip WantedTrip, int WantedLevel, Actor Target, bool bSelectable)
{
    local string Why;

    if (GalaxyCam == None || Handler == None || !PanelLive(Handler.oPanel))
    {
        Why = "no live map";
    }
    else if (GalaxyCam.m_fZoomTime != 0.0 || GalaxyCam.m_bPaused)
    {
        Why = "the map is zooming";
    }
    else if (Handler.m_bWaitingForMsgBox)
    {
        Why = "a message box is up";
    }
    else if (GalaxyCam.m_nCurrentState != WantedLevel)
    {
        Why = "level " $ GalaxyCam.m_nCurrentState;
    }
    else if (Trip != WantedTrip)
    {
        Why = "trip " $ GetEnum(Enum'ERelayTrip', Trip);
    }
    else if (AutomationBlocked())
    {
        Why = "live travel (a trip or plan mode) owns the map";
    }
    else if (Target == None || Target.bDeleteMe || (bSelectable && (Target.bStatic || Target.bTickIsDisabled))
        || GalaxyCam.m_pDynamicObjects.Find(Target) == -1)
    {
        Why = "no live target";
    }
    if (Why == "")
    {
        return TRUE;
    }
    LogInternal(What $ " refused: " $ Why, 'GalaxyMapNormandy');
    return FALSE;
}

// The relay pressed (cursor on it): up to galaxy view, the cursor on the Normandy's cluster (UpdateRise, RiseChain).
// Refused with the game's refusal sound while the Normandy is locked down (TravelLockWhy).
public function bool RelayPress(string Source)
{
    local string Why;

    if (!PressAllowed("Relay press (" $ Source $ ")", ERelayTrip.RT_None, 3, OwnClusterActor(), FALSE))
    {
        return FALSE;
    }
    if (!bRelayHovered)
    {
        LogInternal("Relay press (" $ Source $ ") refused: the cursor is not on the relay", 'GalaxyMapNormandy');
        return FALSE;
    }
    // bRelayHovered is the last tick's: the camera may have selected a planet since, in the frame of the press. A
    // selection means the cursor is not on the relay any more (the hover needs none, UpdateRelay).
    if (GalaxyCam.m_pSelectedObject != None)
    {
        LogInternal("Relay press (" $ Source $ ") refused: " $ GalaxyCam.m_pSelectedObject.Name $ " is selected",
            'GalaxyMapNormandy');
        return FALSE;
    }
    // Before anything moves, as the game's map refuses a Select. FALSE as for the other refusals, so Press does not go
    // on to the movie's Select.
    Why = TravelLockWhy();
    if (Why != "")
    {
        RefuseTravel("relay press, " $ Source, Why);
        return FALSE;
    }
    TripPanel = Handler.oPanel;
    // SetTrip takes the edge down (the camera's reach back to the map's own) before the pull-out starts.
    SetTrip(ERelayTrip.RT_Rising, "relay pressed (" $ Source $ ")");
    SetRelayHovered(FALSE);
    if (Relay != None)
    {
        SyncRelay();
        Relay.HideAll();
    }
    DropRelayCircle("relay pressed");
    SetGate(EGate.G_Vanilla, FALSE);
    if (RiseMode == 1 && SendMovieCommand(Handler.oPanel, VanillaBack()) && GalaxyCam.m_nCurrentState == 3
        && GalaxyCam.m_fZoomTime != 0.0 && !GalaxyCam.m_bTransitionDown)
    {
        return FALSE;
    }
    return RiseChain(TickDelta);
}

// Back at galaxy view after the relay press, or a pick of the Normandy's own cluster there: back down to the relay, from
// this tick on (UpdateDive). With DiveMode 1 and the cursor on the Normandy's cluster, the game's own zoom into it runs
// first (its Select, sent through the movie; SendMovieCommand puts the movie's Close back after it), as Mass Effect 2's
// Back dives at the cluster's ring; the dive cuts it near its end. Anywhere else the dive cuts at once.
public function bool GalaxyBack(string Source)
{
    if (!PressAllowed("Back to the relay (" $ Source $ ")", ERelayTrip.RT_Galaxy, 1, OwnClusterActor(), FALSE))
    {
        return FALSE;
    }
    if (DiveMode == 1)
    {
        if (GalaxyCam.m_pSelectedObject != None && GalaxyCam.m_pSelectedObject == OwnClusterActor())
        {
            // The game's zoom clears the highlight when it starts.
            KeepHighlight();
            if (SendMovieCommand(Handler.oPanel, VanillaSelect()) && GalaxyCam.m_nCurrentState == 1
                && GalaxyCam.m_fZoomTime != 0.0 && GalaxyCam.m_bFirstStage && GalaxyCam.m_bTransitionDown)
            {
                SetTrip(ERelayTrip.RT_Diving, "back to the relay (" $ Source $ ", the game's zoom)");
                return FALSE;
            }
            LogInternal("Back to the relay (" $ Source $ "): the game's zoom did not start; the dive cuts",
                'GalaxyMapNormandy');
        }
        else
        {
            LogInternal("Back to the relay (" $ Source $ "): the cursor is not on the Normandy's cluster; the dive cuts",
                'GalaxyMapNormandy');
        }
    }
    SetTrip(ERelayTrip.RT_Diving, "back to the relay (" $ Source $ ")");
    return UpdateDive(TickDelta);
}

// A pick of another system of the Normandy's cluster: the map's own Select, sent through the movie (its handler asks
// with a box, SelectPrompt), and the box answered Yes in the same tick, before it is drawn (AnswerPrompt). The pick of
// the Normandy's own system needs no forward: Select stays vanilla for it (UpdateGate). Only SendMovieCommand, never the
// sink, so it is checked against where the map is (AtOwnCluster), not against the gate. Refused with the game's refusal
// sound, before the Select, while the Normandy is locked down (TravelLockWhy).
public function ClusterPick(string Source)
{
    local Actor Target;
    local string Why;

    Target = OtherSystemSelected();
    if (!PressAllowed("System pick (" $ Source $ ")", ERelayTrip.RT_None, 2, Target, TRUE))
    {
        return;
    }
    if (!AtOwnCluster())
    {
        LogInternal("System pick (" $ Source $ ") refused: not cluster view of the Normandy's cluster with a relay",
            'GalaxyMapNormandy');
        return;
    }
    Why = TravelLockWhy();
    if (Why != "")
    {
        RefuseTravel("system pick, " $ Source, Why);
        return;
    }
    if (!SendMovieCommand(Handler.oPanel, VanillaSelect()))
    {
        LogInternal("System pick (" $ Source $ "): the movie did not take the command", 'GalaxyMapNormandy');
        return;
    }
    if (Handler.m_bWaitingForMsgBox)
    {
        if (AnswerPrompt("pick of " $ Target, TRUE))
        {
            BeginEntry("pick of " $ Target);
        }
        bWasWaitingForBox = FALSE;
    }
    else
    {
        LogInternal("System pick (" $ Source $ "): no box after the select", 'GalaxyMapNormandy');
    }
}

// The backstop for the game's travel box at cluster level, with no trip running. While the Normandy is locked down
// (TravelLockWhy) it is answered No in any cluster, relay or not, so no pick of the movie's own mouse path, and no pick
// in a cluster the game zoomed into after a refused jump, carries the ship away; a vanilla opening (galaxy level) stays
// the game's. That answer is tried on every tick the game waits on a box until one is found (ELockBox): a box missed on
// the frame it came up would stay on screen for the player's Yes. Else, on the frame a box comes up in the Normandy's
// cluster with a relay (a Select the gate did not reach), it is answered Yes, as ClusterPick answers it.
public function UpdatePrompt()
{
    local bool bWaiting;
    local string Why;

    bWaiting = Handler.m_bWaitingForMsgBox;
    if (bWaiting && Trip == ERelayTrip.RT_None && GalaxyCam.m_nCurrentState == 2)
    {
        Why = TravelLockWhy();
    }
    if (Why != "" && !bVanillaOpening)
    {
        RefuseLockedBox(Why);
    }
    else
    {
        EndLockBox("no travel box waits now under the lockdown");
        if (Why == "" && bWaiting && !bWasWaitingForBox && Trip == ERelayTrip.RT_None && GalaxyCam.m_nCurrentState == 2
            && RelayWanted() && ViewedCluster() == BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) / 10000
            && HostActorAt() != None)
        {
            if (AnswerPrompt("backstop", TRUE))
            {
                bWaiting = FALSE;
                BeginEntry("travel prompt answered");
            }
        }
    }
    bWasWaitingForBox = bWaiting;
}

// A tick on which the game waits on a travel box while the Normandy is locked down: the box is answered No as soon as
// one is found, once per wait. The game's box is modal: until it stops waiting (UpdatePrompt then ends LB_Answered),
// a tick that still finds the answered box listed leaves it alone, so it is never answered twice.
public function RefuseLockedBox(string Why)
{
    if (LockBox == ELockBox.LB_Answered)
    {
        return;
    }
    if (FindMessageBox() == None)
    {
        LockBoxTicks++;
        SetLockBox(ELockBox.LB_Searching, "the game waits on a travel box and none is listed yet; looked for again on"
            $ " every tick");
        return;
    }
    if (AnswerPrompt("backstop", FALSE))
    {
        SetLockBox(ELockBox.LB_Answered, LockBoxTicks > 0 ? ("found after " $ LockBoxTicks $ " ticks, answered No")
            : "answered No");
        LockBoxTicks = 0;
        RefuseTravel("travel box, backstop", Why);
    }
}

// The backstop has nothing to answer any more (UpdatePrompt, NoteOpening, Cleanup). A box still searched for was left
// up: the line says so ("no message box found, left up", a failure line of the tests).
public function EndLockBox(string Why)
{
    if (LockBox == ELockBox.LB_Searching)
    {
        Why = "no message box found, left up for " $ LockBoxTicks $ " ticks while the Normandy was locked down; " $ Why;
    }
    SetLockBox(ELockBox.LB_None, Why);
    LockBoxTicks = 0;
}

// The only writer of LockBox. Each change logs one line that starts with "Travel box:".
public function SetLockBox(ELockBox NewBox, string Why)
{
    if (NewBox == LockBox)
    {
        return;
    }
    LogInternal("Travel box: " $ GetEnum(Enum'ELockBox', LockBox) $ " -> " $ GetEnum(Enum'ELockBox', NewBox) $ " (" $ Why
        $ ")", 'GalaxyMapNormandy');
    LockBox = NewBox;
}

// Hides the travel box and answers it (TravelConfirm): Yes, as the old build did, or No, as the box's own No does (a
// travel TravelLockWhy refused; the caller logs that). TRUE when a box was found. A No logs no "Travel prompt" line: the
// tests read that line as a travel (travel_signs in tests/game/_gmn_travel.yaml).
public function bool AnswerPrompt(string Why, bool bYes)
{
    local BioSFHandler_MessageBox Box;

    Box = FindMessageBox();
    if (Box == None)
    {
        LogInternal("Travel prompt (" $ Why $ "): no message box found, left up", 'GalaxyMapNormandy');
        return FALSE;
    }
    Box.HideMessageBox(TRUE);
    Handler.TravelConfirm(bYes, 0);
    if (bYes)
    {
        LogInternal("Travel prompt (" $ Why $ ") answered Yes", 'GalaxyMapNormandy');
    }
    return TRUE;
}

// The first message box among the game's panels, the travel box when one is up. The game's save notice is a message box
// too (BioSaveGame.m_CurrentSaveMessageBox), and it can come first in the list: AnswerPrompt then hid the notice and
// answered a box it never touched. The travel box stayed on screen over a map that still moved, and the notice's timer,
// which only the notice's own end clears, stopped every later autosave of the session, the game's own included, even
// after a load (2026-12-08, 1 run in 4). So the notice is skipped. So is a panel on its way out (bToBeRemoved): a box
// already answered and hidden, which a second answer would write to after its movie went.
public function BioSFHandler_MessageBox FindMessageBox()
{
    local BioPlayerController PC;
    local BioSFManager Manager;
    local BioSFPanel Item;
    local BioSFHandler ItemHandler;
    local BioSFHandler_MessageBox Notice;
    local BioSFHandler_MessageBox Box;

    PC = BioPlayerController(GetALocalPlayerController());
    Manager = PC != None ? PC.GetScaleFormManager() : None;
    if (Manager == None)
    {
        return None;
    }
    if (BioWorldInfo(WorldInfo).CurrentGame != None)
    {
        Notice = BioWorldInfo(WorldInfo).CurrentGame.m_CurrentSaveMessageBox;
    }
    foreach Manager.m_lstPanels(Item)
    {
        if (Item == None || Item.bToBeRemoved)
        {
            continue;
        }
        Box = BioSFHandler_MessageBox(Item.m_DefaultHandler);
        if (Box != None && Box != Notice)
        {
            return Box;
        }
        foreach Item.ScriptHandlers(ItemHandler)
        {
            Box = BioSFHandler_MessageBox(ItemHandler);
            if (Box != None && Box != Notice)
            {
                return Box;
            }
        }
    }
    return None;
}

// Why no travel may start now, "" when it may: conditional LockdownConditional (791, the game's Normandy_Locked_Down,
// !b3214 || (b3214 && b4388 && !b4392): before the Citadel's story is done, and from the grounding after Virmire to the
// escape from the Citadel) is true; 0 turns the check off. The game keeps its lockdown off the map (STA30's airlock and
// the mechanic's line; its map has no such gate), so a map reached anyway must not carry the ship away: the undock
// (UndockWhy), the relay press (RelayPress), the pick inside the cluster (ClusterPick), the travel box's backstop
// (UpdatePrompt) and the jump (FireJump) ask it, and the relay's A prompt (UpdatePadPrompt) and Enter button
// (UpdateEnterButton) hide while it holds. The game's own routes stay the game's: a vanilla opening, Back to galaxy level
// when the sink failed its self-test. Stateless: asked again at each use.
public function string TravelLockWhy()
{
    if (LockdownConditional > 0 && BioWorldInfo(WorldInfo).CheckConditional(LockdownConditional, 0))
    {
        return "conditional " $ LockdownConditional $ " (Normandy_Locked_Down) is true";
    }
    return "";
}

// A travel TravelLockWhy refused: one log line per refusal, and the sound the game's map plays for a Select it refuses
// (RefuseSound). Nothing else changes: the map stays where it is.
public function RefuseTravel(string What, string Why)
{
    LogInternal("Travel refused (" $ What $ "): " $ Why, 'GalaxyMapNormandy');
    if (RefuseSound != "" && Handler != None)
    {
        Handler.PlayGuiSoundString(RefuseSound);
    }
}

// The travel is over and the map is back, at galaxy level with the first half of the zoom still to run. The player has
// seen the travel: the map goes straight to the cluster. A zoom time of almost nothing makes the camera's tick end that
// half: it builds the cluster and starts the half at cluster level (tested live 2026-11-09). That tick is run here, at
// once, so the game's own camera tick of this frame, which comes after the director's, already moves the camera into the
// cluster, and no frame shows the galaxy. TRUE when the map is at cluster level now.
public function bool EndGalaxyZoom(float DeltaTime)
{
    GalaxyCam.m_fZoomTime = 0.0001;
    GalaxyCam.Tick(DeltaTime);
    if (GalaxyCam.m_nCurrentState != 2)
    {
        LogInternal("Jump: the camera did not end the galaxy half of the zoom at once (level " $ GalaxyCam.m_nCurrentState
            $ "); the zoom goes on", 'GalaxyMapNormandy');
        return FALSE;
    }
    UpdateLocationMarker(2);
    HideStaleLabels();
    return TRUE;
}

// The Active_World of the system the Normandy arrives at in Cluster, or 0 for the Normandy's own cluster, a cluster with
// no system, or anything that is not a cluster. Cluster actors are tagged with their table Label, Cluster08. The system
// is the cluster's relay system in ClusterHosts; for a cluster with no entry there, or with 0, as one another mod adds,
// it is the cluster's first system in the map's tables (FirstSystemOf). A negative entry means no jump.
public function int ClusterJumpWorld(Actor Cluster)
{
    local BioWorldInfo BioWorld;
    local string Tag;
    local int Number;
    local int Host;

    BioWorld = BioWorldInfo(WorldInfo);
    if (Cluster == None || BioWorld == None || BioWorld.GetGlobalVariables() == None)
    {
        return 0;
    }
    Tag = string(Cluster.Tag);
    if (!(Left(Tag, 7) ~= "Cluster"))
    {
        return 0;
    }
    Number = int(Mid(Tag, 7));
    if (Number <= 0 || Number == BioWorld.GetGlobalVariables().GetInt(13) / 10000)
    {
        return 0;
    }
    Host = HostWorldOf(Number);
    if (Host <= 0)
    {
        if (Number != LoggedNoHost)
        {
            LoggedNoHost = Number;
            LogInternal("No system to arrive at known for " $ Tag $ ": no jump, the game zooms into the cluster",
                'GalaxyMapNormandy');
        }
        return 0;
    }
    return Host;
}

// The lowest system number (the 02 of System02) among the rows of the map's system table that belong to cluster Number,
// 0 when the tables have no such cluster or it has no system. It is the system the game's own zoom into a cluster puts
// the cursor on.
public function int FirstSystemOf(int Number)
{
    local Bio2DA Systems;
    local name Label;
    local string Text;
    local int ClusterRow;
    local int Row;
    local int Cluster;
    local int SystemNumber;
    local int First;

    Systems = GalaxyCam.m_pSystemTable;
    ClusterRow = ClusterRowOf(Number);
    if (Systems == None || ClusterRow < 0)
    {
        return 0;
    }
    for (Row = 0; Row < Systems.GetNumRows(); Row++)
    {
        if (Systems.GetIntEntryIN(Row, 'Cluster', Cluster) && Cluster == ClusterRow && Systems.GetNameEntryIN(Row, 'Label', Label))
        {
            Text = string(Label);
            if (Left(Text, 6) ~= "System")
            {
                SystemNumber = int(Mid(Text, 6));
                if (SystemNumber > 0 && (First == 0 || SystemNumber < First))
                {
                    First = SystemNumber;
                }
            }
        }
    }
    return First;
}

// The row number, in the map's cluster table, of the cluster with this number (the 08 of Cluster08), -1 for none. The
// system table names a system's cluster by that row number.
public function int ClusterRowOf(int Number)
{
    local Bio2DA Clusters;
    local name Label;
    local int Row;

    Clusters = GalaxyCam.m_pClusterTable;
    if (Clusters == None)
    {
        return -1;
    }
    for (Row = 0; Row < Clusters.GetNumRows(); Row++)
    {
        if (Clusters.GetNameEntryIN(Row, 'Label', Label) && string(Label) ~= ("Cluster" $ TwoDigits(Number)))
        {
            return Clusters.GetRowNumber(Row);
        }
    }
    return -1;
}

// The zoom from galaxy level into the cluster under the cursor (m_pSelectedObject) has just started: when it is another
// cluster with a relay system, sends the map's travel event, as native code does for a system pick (FireEvt):
// Active_World first, then bPlayersOnly cleared, then CheckActivate on the event. The map's rebuild after the travel
// writes Active_World back from the camera's cluster and system when they do not match it. So m_pSelectedCluster, which
// the game sets to the picked cluster only at the end of this half of the zoom, is set to it now, and m_pSelectedSystem
// has to be None, as SelectCurrentSystem leaves it on another cluster. The relay system may have no actor yet (the game
// makes a cluster's systems when it builds the cluster), so only its row in the map's tables is checked.
// The camera ticks after the director, and ends this half of the zoom in the frame where m_fZoomTime is no more than
// its DeltaTime: it then builds the cluster and starts the ClusterTransition event, whose Kismet would run with the
// travel's and resume the map under it. The first tick of the zoom has the whole half (0.5 s) left; with two frames or
// less, no jump. Only at galaxy level reached through a relay (RT_Galaxy, UpdateTrip): a map that opened at galaxy level
// keeps the game's own pick.
public function FireJump(float DeltaTime)
{
    local BioGlobalVariableTable Globals;
    local BioSeqEvt_GalaxyMap Travel;
    local Actor Cluster;
    local Pawn Player;
    local string Missing;
    local int Target;
    local int HostName;
    local string Why;

    Cluster = GalaxyCam.m_pSelectedObject;
    Target = ClusterJumpWorld(Cluster);
    if (Target == 0)
    {
        return;
    }
    // A lockdown that began after the relay press (RelayPress refuses one already there), before anything is written: no
    // jump. UpdateTrip then ends the trip, and the game's own zoom into that cluster goes on, as for a cluster with no
    // jump; a dive back to the relay is not tried. A travel box there is answered No (UpdatePrompt).
    Why = TravelLockWhy();
    if (Why != "")
    {
        RefuseTravel("relay to " $ Target $ ", the game zooms into the cluster", Why);
        return;
    }
    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    Travel = FindMapEvent("SystemTransition");
    HostName = SystemNameRef(Target);
    if (GetALocalPlayerController() != None)
    {
        Player = GetALocalPlayerController().Pawn;
    }
    if (Handler == None || Handler.oPanel == None)
    {
        Missing = "galaxy map movie";
    }
    else if (Travel == None)
    {
        Missing = "SystemTransition event";
    }
    else if (Player == None)
    {
        Missing = "player pawn";
    }
    else if (HostName == 0)
    {
        Missing = "relay system in the map's tables";
    }
    else if (GalaxyCam.m_pSelectedSystem != None)
    {
        Missing = "empty system selection";
    }
    else if (GalaxyCam.m_fZoomTime <= 2.0 * DeltaTime)
    {
        Missing = "time left in the zoom at galaxy level";
    }
    if (Missing != "")
    {
        LogInternal("Jump to Active_World " $ Target $ " not made: no " $ Missing $ "; the game zooms into the cluster",
            'GalaxyMapNormandy');
        return;
    }
    if (bRelayMovie && Live != None && Live.RelayFlight(Target))
    {
        GalaxyCam.m_fZoomTime = 0.0;
        SetTrip(ERelayTrip.RT_None, "the live course takes the relay to " $ Target);
        return;
    }
    JumpWorld = Target;
    JumpCluster = Cluster;
    JumpOldCluster = GalaxyCam.m_pSelectedCluster;
    JumpOldWorld = Globals.GetInt(13);
    JumpOldViewing = Globals.GetInt(105);
    JumpOldPrevious = Globals.GetInt(45);
    GalaxyCam.m_pSelectedCluster = Cluster;
    Globals.SetInt(13, JumpWorld);
    Globals.SetInt(105, JumpWorld / 100 * 100);
    WorldInfo.bPlayersOnly = FALSE;
    SetTrip(ERelayTrip.RT_Sent, "jump to Active_World " $ JumpWorld);
    if (!Travel.CheckActivate(Player, Player))
    {
        SetTrip(ERelayTrip.RT_None, "the SystemTransition event did not start");
        return;
    }
    LogInternal("Jump: Active_World " $ JumpOldWorld $ " to " $ JumpWorld $ " (" $ HostName $ "), relay cinematic "
        $ (bRelayMovie ? "on" : "off"), 'GalaxyMapNormandy');
}

// Whether the travel's Kismet has run to its end: it sets Previous_Active_World (int 45) to Active_World there. Unknown
// (FALSE) when int 45 already held the jump's world before it.
public function bool JumpTravelDone()
{
    local BioGlobalVariableTable Globals;

    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    return Globals != None && JumpOldPrevious != JumpWorld && Globals.GetInt(45) == JumpWorld;
}

// Puts back what FireJump wrote when the travel did not run, unless the Kismet got as far as Previous_Active_World (int
// 45), which it sets at the end. Int 13 always, and with it the camera's copy of it (m_nActiveWorld, which a rebuild of
// the map takes from int 13 and the travel prompt reads). Int 105 while the map is still at galaxy level and holds
// FireJump's value: past it, the game has written it for the cluster it built. The camera's cluster while the jump is
// Sent (the cluster actors are kept until then) and the first half of the zoom still runs: past it, the game has set the
// picked cluster itself.
public function RevertJump(string Why)
{
    local BioGlobalVariableTable Globals;

    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    if (Globals == None || Globals.GetInt(13) != JumpWorld || Globals.GetInt(45) == JumpWorld)
    {
        LogInternal("Jump to Active_World " $ JumpWorld $ ": " $ Why $ "; plot left as it is", 'GalaxyMapNormandy');
        return;
    }
    Globals.SetInt(13, JumpOldWorld);
    if (GalaxyCam != None)
    {
        if (GalaxyCam.m_nActiveWorld == JumpWorld)
        {
            GalaxyCam.m_nActiveWorld = JumpOldWorld;
        }
        if (GalaxyCam.m_nCurrentState == 1 && Globals.GetInt(105) == JumpWorld / 100 * 100)
        {
            Globals.SetInt(105, JumpOldViewing);
        }
        if (JumpCluster != None && GalaxyCam.m_nCurrentState == 1 && GalaxyCam.m_fZoomTime != 0.0 && GalaxyCam.m_bFirstStage
            && GalaxyCam.m_bTransitionDown && GalaxyCam.m_pSelectedCluster == JumpCluster)
        {
            GalaxyCam.m_pSelectedCluster = JumpOldCluster;
        }
    }
    LogInternal("Jump to Active_World " $ JumpWorld $ ": " $ Why $ "; Active_World set back to " $ JumpOldWorld,
        'GalaxyMapNormandy');
}

// The travel is over and the map is back. The zoom then ends at cluster level, where the cursor and the ship go to the
// relay system (CheckZoomEnd).
public function LogJumpBack()
{
    LogInternal("Jump: the map is back at level " $ GalaxyCam.m_nCurrentState $ ", Active_World "
        $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13)
        $ (Handler != None && Handler.oPanel == TripPanel ? "" : ", in another opening of the map"), 'GalaxyMapNormandy');
}

// The game's zoom starts its ZoomTransition event, whose Kismet (BIOA_NOR10_03_GM_LAY) is one Matinee of 1.09 s: it
// blurs the picture up to the middle of the zoom, where the cluster replaces the galaxy, and back. Kismet runs on while
// the map is paused, so with the travel sent on the zoom's first tick the blur lay over the start of the undocking
// cutscene (seen 2026-11-09). None when the event or its Matinee is not there.
public function SeqAct_Interp FindZoomMatinee()
{
    local BioSeqEvt_GalaxyMap Zoom;

    Zoom = FindMapEvent("ZoomTransition");
    if (Zoom == None || Zoom.OutputLinks.Length == 0 || Zoom.OutputLinks[0].Links.Length == 0)
    {
        return None;
    }
    return SeqAct_Interp(Zoom.OutputLinks[0].Links[0].LinkedOp);
}

// The map has paused for the travel: the zoom's Matinee goes to its end, and the keys on the way take the blur off. A
// position past the end is clamped to it (tested live 2026-11-09: no blur on the rest of a zoom).
public function SkipZoomBlur()
{
    local SeqAct_Interp Matinee;

    Matinee = FindZoomMatinee();
    if (Matinee != None && Matinee.bIsPlaying)
    {
        Matinee.SetPosition(1000.0, FALSE);
    }
}

// Leaving a dock, on each active tick before the trip (Tick): watches a docked opening in the dock planet's view,
// fires the departure on the first tick of the player's zoom out of it (or, when no tick saw that zoom, on the first
// settled tick of system view after it), then follows the travel's Kismet to its Resume, and hides the controller's A
// while the map comes back from it and the game's zoom out finishes (SetPadAPanel). TRUE when the rest of the tick must
// be left alone (the fire, the wait for the pause, an active tick before the departure's Resume).
public function bool UpdateUndock(float DeltaTime)
{
    local int World;
    local int Level;
    local bool bZoomUp;
    local bool bSettled;
    local bool bFixed;
    local string Why;

    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    Level = GalaxyCam.m_nCurrentState;
    bZoomUp = Level == 4 && GalaxyCam.m_fZoomTime != 0.0 && !GalaxyCam.m_bTransitionDown && GalaxyCam.m_bFirstStage;
    bSettled = GalaxyCam.m_fZoomTime == 0.0 && !GalaxyCam.m_bPaused;
    if (PadAPanel != None && (PadAPanel != Handler.oPanel || !bZoomUp))
    {
        SetPadAPanel(None, "the zoom out of the planet view is over: level " $ Level);
    }
    if (Undock == EUndock.UD_None)
    {
        if (!bUndockOnZoomOut || bVanillaOpening || DockRowOf(World) == -1)
        {
            return FALSE;
        }
        Why = DockViewWhy(World);
        if (Why != "")
        {
            if (bZoomUp)
            {
                LogUndockRefused(Why);
            }
            return FALSE;
        }
        if (bZoomUp)
        {
            LogUndockRefused(UndockRefusal != "" ? UndockRefusal
                : "the dock planet's view never settled in this opening");
            return FALSE;
        }
        // UndockRetryAt -1: the checks gave a reason that holds for the rest of the opening (UndockWhy's bFixed).
        if (Level != 4 || !bSettled || UndockRetryAt < 0.0 || WorldInfo.RealTimeSeconds < UndockRetryAt)
        {
            return FALSE;
        }
        Why = UndockWhy(bFixed);
        if (Why == "")
        {
            SetUndock(EUndock.UD_Watching, "docked at Active_World " $ World
                $ " in the dock planet's view: Zoom Out leaves the dock");
        }
        else
        {
            UndockRefusal = Why;
            UndockRetryAt = bFixed ? -1.0 : WorldInfo.RealTimeSeconds + UndockRetryInterval;
        }
        return FALSE;
    }
    if (Undock == EUndock.UD_Watching)
    {
        Why = !bUndockOnZoomOut ? "bUndockOnZoomOut is off" : DockViewWhy(World);
        if (Why != "")
        {
            SetUndock(EUndock.UD_None, Why);
            return FALSE;
        }
        if (Level == 4)
        {
            return bZoomUp && FireUndock("the player's zoom out of the dock planet's view", DeltaTime);
        }
        if (Level == 3)
        {
            return bSettled && FireUndock("the zoom out ended before a tick saw it", DeltaTime);
        }
        SetUndock(EUndock.UD_None, "the map left planet view for level " $ Level);
        return FALSE;
    }
    if (Undock == EUndock.UD_Sent)
    {
        if (!UndockRan(0))
        {
            UndockWait += DeltaTime;
            if (UndockWait > UndockSentTimeout)
            {
                SetUndock(EUndock.UD_None, "the map did not pause for the departure within " $ UndockSentTimeout
                    $ " s of open map");
            }
            return TRUE;
        }
        SetUndock(EUndock.UD_Away, "the map paused and came back between two ticks");
    }
    // UD_Away, on an active tick. Before the departure's Resume, an active map is something else (a cinematic-mode
    // toggle in the dock level's Kismet, a guess): wait, hands off, for at most UndockSentTimeout of such ticks.
    if (UndockMark(4) >= 0 && !UndockRan(4))
    {
        UndockWait += DeltaTime;
        if (!bUndockEarlyLogged)
        {
            bUndockEarlyLogged = TRUE;
            LogInternal("Undock: the map is active before the departure's Resume (" $ UndockCounts() $ "); waiting",
                'GalaxyMapNormandy');
        }
        if (UndockWait <= UndockSentTimeout)
        {
            return TRUE;
        }
    }
    if (UndockDone())
    {
        Why = "undocked: Active_World " $ World $ ", Previous_Active_World "
            $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(45) $ ", "
            $ (WorldInfo.RealTimeSeconds - UndockFireTime) $ " s after the fire";
    }
    else if (!DockLeft())
    {
        Why = "the map came back, but the departure did not run";
    }
    else if (UndockWait > UndockSentTimeout)
    {
        Why = "the map stayed active " $ UndockSentTimeout $ " s before the departure's Resume";
    }
    else
    {
        Why = "the map is back before the departure's end";
    }
    SetUndock(EUndock.UD_None, Why);
    if (bZoomUp)
    {
        SetPadAPanel(Handler.oPanel, "back from the departure, the zoom out of the planet view goes on");
    }
    return FALSE;
}

// Starts the dock's departure through the map's own travel chain: every check first, and nothing written on a
// refusal. Then links R1 and R2 (R3 when it can), ints 13 and 105 to the dock's system, bPlayersOnly off and the
// SystemTransition event. Int 45 still holds the dock code, so UndockingScene's conditional is true and its compare
// finds the same system: R1 sends that to the departure. TravelScene then finds the same system too: R2 sends it to
// BlackScreen_2, which takes the departure's black off. SeqAct_SetInt_0 then writes 45 := 13, and R3 skips the dock
// system's arrival events. The camera's Active_World is left to the chain's Resume rebuild, which sets it from int 13,
// except when no zoom runs (a catch-up fire at system view, or a call from outside at a settled view): the game then
// accepts Close while the map is paused for the departure, and Close writes the camera's Active_World into int 13. Left
// at the dock code, that kept the Normandy docked after its departure (seen in game 2026-12-05, 9 of 10 tries), so the
// camera gets the dock's system here, the value the Resume would give it. A running zoom refuses Close. Sets its own
// UndockPanel, so a test can call it from outside. TRUE when UD_Sent.
public function bool FireUndock(string How, float DeltaTime)
{
    local BioGlobalVariableTable Globals;
    local LevelStreaming Departure;
    local Pawn Player;
    local int Mark;
    local string Why;
    local bool bCamera;

    Why = UndockWhy();
    if (Why != "")
    {
        UndockRefusal = Why;
        LogUndockRefused(Why);
        SetUndock(EUndock.UD_None, "not sent: " $ Why);
        return FALSE;
    }
    if (UndockLink(1, 1, How) != 1 || UndockLink(2, 1, How) != 1)
    {
        // Defensive: UndockWhy found both the game's in this same call.
        UndockLink(1, 0, "the departure was not sent");
        UndockLink(2, 0, "the departure was not sent");
        SetUndock(EUndock.UD_None, "not sent: a link of the dock's chain could not be set");
        return FALSE;
    }
    Why = UndockLink(3, 1, How) == 1 ? "" : "; R3 not set, so the dock's system arrival events will run";
    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    Player = GetALocalPlayerController().Pawn;
    UndockPanel = Handler.oPanel;
    UndockOldWorld = Globals.GetInt(13);
    UndockOldViewing = Globals.GetInt(105);
    UndockRow = DockRowOf(UndockOldWorld);
    UndockSystem = UndockOldWorld / 100 * 100;
    // UndockWhy found every marker op, so each count here is 0 or more.
    UndockAt.Length = 5;
    for (Mark = 0; Mark < 5; Mark++)
    {
        UndockAt[Mark] = UndockMark(Mark);
    }
    UndockFireTime = WorldInfo.RealTimeSeconds;
    Departure = FindStreamingLevel(Docks[UndockRow].DepartureLevel);
    Globals.SetInt(13, UndockSystem);
    Globals.SetInt(105, UndockSystem);
    bCamera = GalaxyCam.m_fZoomTime == 0.0;
    if (bCamera)
    {
        GalaxyCam.m_nActiveWorld = UndockSystem;
    }
    // As FireJump and FireClusterEvent: native code clears it before it fires a map event.
    WorldInfo.bPlayersOnly = FALSE;
    SetUndock(EUndock.UD_Sent, How $ ": Active_World " $ UndockOldWorld $ " -> " $ UndockSystem $ ", level "
        $ GalaxyCam.m_nCurrentState $ ", zoom " $ GalaxyCam.m_fZoomTime $ " left, frame " $ DeltaTime
        $ ", departure level loaded " $ Departure.bShouldBeLoaded $ ", visible " $ Departure.bShouldBeVisible
        $ (bCamera ? ", camera's Active_World set (no zoom runs)" : "") $ Why);
    if (!UndockTravel.CheckActivate(Player, Player))
    {
        SetUndock(EUndock.UD_None, "the SystemTransition event did not start");
        return FALSE;
    }
    return TRUE;
}

// The first reason the departure cannot be sent now, or "" when it can. Runs at the arming, at most every
// UndockRetryInterval while it refuses, and at the fire. bFixed: the reason holds for the rest of the opening, so
// UpdateUndock does not ask again before the next one: the persistent map, its streaming levels and the map's Kismet do
// not change while the map is open (only a closed Gate_5 or a disabled event can change). The map's SystemTransition
// event is searched once and kept in UndockTravel while the map is active (UndockInactive drops it), so a refusal never
// walks the game's sequences again. A disabled event still answers CheckActivate TRUE and runs nothing, hence the
// bEnabled test. The docked and the dock's own conditionals are read from the game, not from GMN's table: the first is
// what the airlock reads. The lockdown wins (TravelLockWhy): the game leaves a dock only by a travel pick, which the
// lockdown blocks. Last, the dock's chain must be the game's where the departure goes through it. R1's and R2's outputs
// 2 must be the game's (RepairUndockLinks put back any leftover of ours at the opening, so anything else is another
// mod), and UndockingScene's compare must send outputs 1 and 3 (the systems differ) to the departure, each as one link
// to input 0: a mod that sends them elsewhere removed the departure on purpose. R3 is optional, not checked.
public function string UndockWhy(optional out bool bFixed)
{
    local BioWorldInfo BWI;
    local BioGlobalVariableTable Globals;
    local SeqAct_Gate TravelGate;
    local SequenceOp Compare;
    local SequenceOp Leave;
    local int Row;
    local int Mark;
    local int Output;
    local string Why;

    bFixed = FALSE;
    BWI = BioWorldInfo(WorldInfo);
    Globals = BWI.GetGlobalVariables();
    Row = DockRowOf(Globals.GetInt(13));
    if (Row == -1)
    {
        return "Active_World " $ Globals.GetInt(13) $ " is not a dock the departure knows";
    }
    if (Trip != ERelayTrip.RT_None)
    {
        return "a relay trip runs";
    }
    if (Edge != EEdge.EG_Off)
    {
        return "the edge is " $ GetEnum(Enum'EEdge', Edge);
    }
    if (KeptSpot == EKeptSpot.KS_Waiting || KeptSpot == EKeptSpot.KS_Placed)
    {
        return "the kept spot is being put back";
    }
    if (Handler.m_bWaitingForMsgBox)
    {
        return "a message box is open";
    }
    if (GetALocalPlayerController() == None || GetALocalPlayerController().Pawn == None)
    {
        return "no player pawn";
    }
    if (!BWI.CheckConditional(DockedConditional, 0))
    {
        return "conditional " $ DockedConditional $ " (Normandy_is_docked) is false";
    }
    Why = TravelLockWhy();
    if (Why != "")
    {
        return Why;
    }
    if (!BWI.CheckConditional(Docks[Row].LeaveConditional, 0))
    {
        return "conditional " $ Docks[Row].LeaveConditional $ " is false: UndockingScene would play no scene";
    }
    bFixed = TRUE;
    if (!(PersistentMapName() ~= Docks[Row].MapName))
    {
        return "the persistent map is " $ PersistentMapName() $ ", the dock's is " $ Docks[Row].MapName;
    }
    if (FindStreamingLevel(Docks[Row].DepartureLevel) == None)
    {
        return "the departure level " $ Docks[Row].DepartureLevel $ " is not in the map's streaming levels";
    }
    // No log on a miss here (FindMapEvent logs one): a miss is logged once, as the refusal.
    if (UndockTravel == None)
    {
        UndockTravel = FindMapEventIn(WorldInfo.GetGameSequence(), "SystemTransition", 0);
    }
    if (UndockTravel == None)
    {
        return "no SystemTransition event";
    }
    TravelGate = SeqAct_Gate(MapOp("SeqAct_Gate_5", Class'SeqAct_Gate'));
    if (TravelGate == None || !LinksOnlyTo(UndockTravel, TravelGate, 0))
    {
        return "the SystemTransition event does not lead only to SeqAct_Gate_5";
    }
    bFixed = FALSE;
    if (!UndockTravel.bEnabled)
    {
        return "the SystemTransition event is disabled";
    }
    if (!TravelGate.bOpen)
    {
        return "SeqAct_Gate_5 is closed";
    }
    bFixed = TRUE;
    for (Mark = 0; Mark < 5; Mark++)
    {
        if (UndockMark(Mark) < 0)
        {
            return "an op of the travel chain is missing";
        }
    }
    // Output stays 2 when R1 is not the game's; the loop ends at 5 when outputs 1 and 3 both go to the departure. R1
    // the game's means the compare and the departure were found, in UndockingScene, of their classes.
    Output = 2;
    if (UndockLink(1, -1) == 0)
    {
        Compare = UndockOp(UndockScenePath, "SeqCond_CompareInt_0", 'SeqCond_CompareInt');
        Leave = UndockOp(UndockScenePath, "BioSeqAct_SetStreamingState_4", 'BioSeqAct_SetStreamingState');
        for (Output = 1; Output <= 3; Output += 2)
        {
            if (Compare.OutputLinks.Length <= Output || Compare.OutputLinks[Output].Links.Length != 1
                || Compare.OutputLinks[Output].Links[0].LinkedOp != Leave
                || Compare.OutputLinks[Output].Links[0].InputLinkIdx != 0)
            {
                break;
            }
        }
    }
    if (Output <= 3)
    {
        return "another mod changed the departure (UndockingScene.SeqCond_CompareInt_0 output " $ Output $ ")";
    }
    if (UndockLink(2, -1) != 0)
    {
        return "another mod changed the travel scene (TravelScene.SeqCond_CompareInt_0 output 2)";
    }
    return "";
}

// An op of the map's Kismet by its scene's path (with the trailing dot) and name: None unless it is there, in that
// scene, of that class. Both scenes own an op named SeqCond_CompareInt_0, and GalaxyMap has a BlackScreen_2 of its
// own, so the parent is checked. The class is checked by name, so no class has to be visible to the compiler.
public function SequenceOp UndockOp(string ScenePath, string OpName, name ClassName)
{
    local Sequence Scene;
    local SequenceOp Op;

    Scene = Sequence(FindObject(Left(ScenePath, Len(ScenePath) - 1), Class'Sequence'));
    Op = SequenceOp(FindObject(ScenePath $ OpName, Class'SequenceOp'));
    if (Scene == None || Op == None || Op.ParentSequence != Scene || !Op.IsA(ClassName))
    {
        return None;
    }
    return Op;
}

// Link R1, R2 or R3 (Link), read in LE1CP's NOR10_03_DSG:
//   R1  UndockingScene.SeqCond_CompareInt_0 output 2 (A == B): the game's SeqAct_FinishSequence_0, ours
//       BioSeqAct_SetStreamingState_4 (the departure starts), both input 0.
//   R2  TravelScene.SeqCond_CompareInt_0 output 2 (A == B): the game's SeqAct_FinishSequence_0, ours
//       BioSeqAct_BlackScreen_2 (the departure's black off), both input 0.
//   R3  GalaxyMap.SeqAct_SetInt_0 output 0 (after 45 := 13): the game's TransitionEvents input 1 (System), ours
//       BioSeqAct_BioToggleCinematicMode_7 input 1 (Disable), past the system's arrival events.
// UpdateTravelLinks changes only outputs 1 and 3 of the TravelScene compares; R2 is output 2. ClusterEventIdle checks
// TransitionEvents' outputs into BioToggleCinematicMode_7; R3 adds a second link into it and changes neither.
// Answers 0 when the link is the game's, 1 when it is ours, -1 for anything else (an op missing or out of place, no such
// output, a link count other than one, another target or input). Want 0 or 1 first sets the link so (Want -1 only
// reads): this is the only writer of the three links. A link another mod changed is left alone. One line per change;
// the Kismet links are their own record. It reads and writes only that one output, so a put-back is never refused
// because of another output (UndockWhy checks those, at the fire only).
public function int UndockLink(int Link, int Want, optional string Why)
{
    local string Path;
    local SequenceOp Src;
    local SequenceOp Game;
    local SequenceOp Ours;
    local SequenceOp Linked;
    local int Output;
    local int Input;
    local int State;

    Path = Link == 1 ? UndockScenePath : (Link == 2 ? TravelScenePath : GalaxyMapPath);
    if (Link == 3)
    {
        Src = UndockOp(Path, "SeqAct_SetInt_0", 'SeqAct_SetInt');
        Game = UndockOp(Path, "TransitionEvents", 'Sequence');
        Ours = UndockOp(Path, "BioSeqAct_BioToggleCinematicMode_7", 'BioSeqAct_BioToggleCinematicMode');
        Input = 1;
    }
    else
    {
        Src = UndockOp(Path, "SeqCond_CompareInt_0", 'SeqCond_CompareInt');
        Game = UndockOp(Path, "SeqAct_FinishSequence_0", 'SeqAct_FinishSequence');
        if (Link == 1)
        {
            Ours = UndockOp(Path, "BioSeqAct_SetStreamingState_4", 'BioSeqAct_SetStreamingState');
        }
        else
        {
            Ours = UndockOp(Path, "BioSeqAct_BlackScreen_2", 'BioSeqAct_BlackScreen');
        }
        Output = 2;
    }
    // The game's and our target take the same input on each link.
    State = -1;
    if (Src != None && Game != None && Ours != None && Src.OutputLinks.Length > Output
        && Src.OutputLinks[Output].Links.Length == 1 && Src.OutputLinks[Output].Links[0].InputLinkIdx == Input)
    {
        Linked = Src.OutputLinks[Output].Links[0].LinkedOp;
        if (Linked == Game)
        {
            State = 0;
        }
        else if (Linked == Ours)
        {
            State = 1;
        }
    }
    if (Want < 0 || State == Want)
    {
        return State;
    }
    if (State == -1)
    {
        LogInternal("Undock: link R" $ Link $ " left alone: another mod changed it", 'GalaxyMapNormandy');
        return -1;
    }
    Src.OutputLinks[Output].Links[0].LinkedOp = Want == 1 ? Ours : Game;
    LogInternal("Undock: link R" $ Link $ " " $ Src.ParentSequence.Name $ "." $ Src.Name $ " output " $ Output $ ": "
        $ Linked.Name $ " -> " $ Src.OutputLinks[Output].Links[0].LinkedOp.Name $ " (" $ Why $ ")",
        'GalaxyMapNormandy');
    return Want;
}

// Links of ours left from an earlier departure go back to the game's (NoteOpening, at each new opening). R2 and R3
// stay while a departure waits for its black-off: the departure (marker 1) has run more often than BlackScreen_2
// (marker 2), or a count is unknown. A director made during a departure (its level loaded again with the Normandy's)
// meets that chain at its first active tick, which is an opening for it. A departure only ever runs as the first travel
// of a NOR10_03_DSG instance (it starts docked, and a Land loads the level again), so more departures than black-offs
// means one is under way; BlackScreen_2 runs before SeqAct_SetInt_0, so the same test keeps R3. A kept R2 or R3 is
// harmless (UndockLink's R2 turns off a black that is not on; R3 skips one arrival's events, which stay pending).
public function RepairUndockLinks()
{
    local int Leave;
    local int Clear;
    local int Link;

    Leave = UndockMark(1);
    Clear = UndockMark(2);
    for (Link = 1; Link <= 3; Link++)
    {
        if (UndockLink(Link, -1) == 1)
        {
            if (Link != 1 && (Leave < 0 || Clear < 0 || Leave > Clear))
            {
                LogInternal("Undock: link R" $ Link $ " kept: a departure's black-off has not run (Leave " $ Leave
                    $ ", Clear " $ Clear $ ")", 'GalaxyMapNormandy');
            }
            else
            {
                UndockLink(Link, 0, "left from an earlier departure");
            }
        }
    }
}

// How many times marker op Which has run (the engine's own count, as ResumeCount); -1 when there is no such op. The
// markers: 0 GalaxyMap.BioSeqAct_PauseGalaxyMap_0 (the chain passed Gate_5 and paused the map); 1
// UndockingScene.BioSeqAct_SetStreamingState_4 (the departure started: the plot's point of no return); 2
// TravelScene.BioSeqAct_BlackScreen_2 (the departure's black is off); 3 GalaxyMap.SeqAct_SetInt_0 (45 := 13 has run, R3
// has done its work); 4 the map's Resume (ResumeCount: the chain is over and the map rebuilt).
public function int UndockMark(int Which)
{
    local SequenceOp Op;

    if (Which == 4)
    {
        return ResumeCount();
    }
    if (Which == 1)
    {
        Op = SequenceOp(FindObject(UndockScenePath $ "BioSeqAct_SetStreamingState_4", Class'SequenceOp'));
    }
    else if (Which == 2)
    {
        Op = SequenceOp(FindObject(TravelScenePath $ "BioSeqAct_BlackScreen_2", Class'SequenceOp'));
    }
    else
    {
        Op = MapOp(Which == 0 ? "BioSeqAct_PauseGalaxyMap_0" : "SeqAct_SetInt_0", Class'SequenceOp');
    }
    return Op == None ? -1 : Op.ActivateCount;
}

// Marker op Which has run since the fire (UndockAt). An unreadable count counts as not run: a link waiting for it stays.
public function bool UndockRan(int Which)
{
    return UndockMark(Which) > UndockAt[Which];
}

// The departure has started since the fire. An unreadable count counts as started: nothing is put back blind.
public function bool DockLeft()
{
    return UndockMark(1) < 0 || UndockRan(1);
}

// The travel's Kismet ran to its end: Previous_Active_World is the dock's system and the map's Resume has run since
// the fire (JumpTravelDone's idea).
public function bool UndockDone()
{
    local BioGlobalVariableTable Globals;

    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    return Globals != None && UndockSystem != 0 && Globals.GetInt(45) == UndockSystem && UndockRan(4);
}

// The markers' counts, for the logs.
public function string UndockCounts()
{
    return "Pause " $ UndockMark(0) $ ", Leave " $ UndockMark(1) $ ", Clear " $ UndockMark(2) $ ", SetInt "
        $ UndockMark(3) $ ", Resume " $ UndockMark(4) $ ", Previous_Active_World "
        $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(45);
}

// The only writer of Undock. Each change logs one line that starts with "Undock:" and restarts the wait. Watching
// notes the opening's panel. Every entry to Away skips the zoom's blur, whose Matinee runs on while the map is paused.
// The way to None from Sent or Away ends the departure (EndUndock: the plot while it has not started, the links), then
// clears the fire's values. UndockRefusal, UndockRetryAt and UndockLoggedWhy stay: NoteOpening clears them at a new
// opening.
public function SetUndock(EUndock NewUndock, string Why)
{
    local EUndock OldUndock;

    if (NewUndock == Undock)
    {
        return;
    }
    OldUndock = Undock;
    Undock = NewUndock;
    UndockWait = 0.0;
    LogInternal("Undock: " $ GetEnum(Enum'EUndock', OldUndock) $ " -> " $ GetEnum(Enum'EUndock', NewUndock) $ " ("
        $ Why $ ")", 'GalaxyMapNormandy');
    if (NewUndock == EUndock.UD_Watching)
    {
        UndockPanel = Handler.oPanel;
        UndockRefusal = "";
    }
    if (NewUndock == EUndock.UD_Away)
    {
        SkipZoomBlur();
    }
    if (NewUndock == EUndock.UD_None)
    {
        if (OldUndock == EUndock.UD_Sent || OldUndock == EUndock.UD_Away)
        {
            EndUndock(Why);
        }
        UndockPanel = None;
        UndockRow = -1;
        UndockOldWorld = 0;
        UndockOldViewing = 0;
        UndockSystem = 0;
        UndockAt.Length = 0;
        UndockFireTime = 0.0;
        bUndockEarlyLogged = FALSE;
        bUndockAwayLogged = FALSE;
    }
}

// The only writer of PadAPanel. Back from a departure, the map is in the dock planet's view with the zoom out still
// running, and the camera's refresh of that view, later in the same frame, labels the controller's A "Land", as on the
// zoom out of any planet the ship can land on. The game refuses A while a zoom runs, and the planet panel with its PC
// Land button is gone (the movie's OUT animation), so the bar would offer a Land that does nothing. A is hidden by its
// clip's _visible, which no code of the game's writes (as B in SetPadB), from that tick (UpdateUndock) until the map
// leaves the planet view or the zoom ends there; the game's own A shows again then, as it does in system view. None
// shows A again on a live panel (a Kismet pause, the zoom's end) and forgets the panel (DropGate, a new panel).
public function SetPadAPanel(BioSFPanel Panel, string Why)
{
    local string Clip;

    if (Panel == PadAPanel)
    {
        return;
    }
    if (PadAPanel != None && PanelLive(PadAPanel))
    {
        Clip = PadClip(PadAPanel, "A");
        if (PadAPanel.IsAvailable(Clip))
        {
            PadAPanel.SetClipVisibility(Clip, TRUE);
        }
    }
    PadAPanel = None;
    if (Panel != None)
    {
        Clip = PadClip(Panel, "A");
        if (!Panel.IsAvailable(Clip))
        {
            LogInternal("Pad A: no controller clip " $ Clip $ " in the movie, its prompt left as it is",
                'GalaxyMapNormandy');
            return;
        }
        Panel.SetClipVisibility(Clip, FALSE);
        PadAPanel = Panel;
    }
    LogInternal("Pad A: " $ (Panel == None ? "the game's again" : "hidden") $ " (" $ Why $ ")", 'GalaxyMapNormandy');
}

// Each inactive tick (Tick). It never reads GalaxyCam. It drops the kept SystemTransition event (UndockWhy finds it again
// on the next active tick that needs it). A Kismet pause keeps the panel in the game's list, so PanelLive tells a pause
// from a close. Away has no deadline here: the departure plays on a paused map, and one line after UndockAwayLogTime
// is all; nothing is undone. A close during a departure can only follow a catch-up fire (at system view, no zoom
// running): the game refuses Close while a zoom runs, and the main fire comes on the zoom's first tick. After a
// catch-up fire the game also accepts Close while the map is paused for the departure ("the map closed during the
// departure"). The departure then plays to its end on the closed map. Close writes the camera's Active_World into int
// 13, so FireUndock gives the camera the dock's system at such a fire: before that (2026-12-05, 9 of 10 tries) the
// Normandy stayed docked after its departure.
public function UndockInactive()
{
    UndockTravel = None;
    if (Undock == EUndock.UD_Watching)
    {
        SetUndock(EUndock.UD_None, "the map paused or closed");
    }
    else if (Undock == EUndock.UD_Sent)
    {
        if (UndockRan(0))
        {
            SetUndock(EUndock.UD_Away, PanelLive(UndockPanel) ? "the map paused for the departure"
                : "the departure started as the map closed");
        }
        else if (!PanelLive(UndockPanel))
        {
            SetUndock(EUndock.UD_None, "the map closed before the departure started");
        }
    }
    else if (Undock == EUndock.UD_Away)
    {
        if (!PanelLive(UndockPanel))
        {
            SetUndock(EUndock.UD_None, "the map closed during the departure");
            return;
        }
        if (!bUndockAwayLogged && WorldInfo.RealTimeSeconds - UndockFireTime > UndockAwayLogTime)
        {
            bUndockAwayLogged = TRUE;
            LogInternal("Undock: still away " $ UndockAwayLogTime $ " s after the fire: " $ UndockCounts()
                $ "; nothing undone", 'GalaxyMapNormandy');
        }
    }
}

// The end of a departure that was sent (SetUndock, Sent or Away to None). Not started: the plot goes back
// (RevertUndock), and a chain still running finds the same system with the game's R1 and R2 and finishes the game's
// way, with no departure and no black. Started: the plot stays; the departure's black is on or coming, so R2 stays until
// BlackScreen_2 has run, and R3 until SeqAct_SetInt_0 has run, so the dock's own system plays no arrival events. R1
// always goes back. A kept R2 or R3 with no chain left is harmless (R2 turns off a black that is not on; R3 skips one
// arrival's events, which stay pending), and the next opening puts both back once the black-off has run
// (RepairUndockLinks).
public function EndUndock(string Why)
{
    local bool bLeft;

    bLeft = DockLeft();
    if (!bLeft)
    {
        RevertUndock(Why);
    }
    else if (!UndockDone())
    {
        LogInternal("Undock: Active_World kept at " $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13)
            $ ": the departure had started (" $ Why $ ")", 'GalaxyMapNormandy');
    }
    else if (Live != None)
    {
        Live.LeftDock(UndockOldWorld);
    }
    UndockLink(1, 0, Why);
    if (bLeft && !UndockRan(3))
    {
        LogInternal("Undock: link R3 kept until the chain's SeqAct_SetInt_0 runs", 'GalaxyMapNormandy');
    }
    else
    {
        UndockLink(3, 0, Why);
    }
    if (bLeft && !UndockRan(2))
    {
        LogInternal("Undock: link R2 kept until TravelScene's BlackScreen_2 runs", 'GalaxyMapNormandy');
    }
    else
    {
        UndockLink(2, 0, Why);
    }
}

// Puts back what FireUndock wrote when the departure never started (RevertJump's rule). Only FireUndock writes 105 :=
// the dock's system (the Resume rebuild writes the dock planet, BuildGalaxy 0, the step from level 4 to 3 nothing), so
// 105 there means our write is still there; it goes back on its own, not tied to 13. The camera's Active_World holds
// the dock's system after a Resume rebuild copied 13 into it, or after a fire with no zoom running (FireUndock); it goes
// back only on a live map: a closed map's camera is rebuilt from int 13 at the next opening. Close writes 13 := the
// camera's Active_World when the map closes before the Resume: the dock code after a fire with a zoom running, the
// dock's system after one with none. In that second case (a map closed before the departure started, never seen in
// game) this puts the dock back on the first inactive tick; if the close's airlock check had already read int 13, the
// airlock stays shut until the next close of the map or the next level load.
public function RevertUndock(string Why)
{
    local BioGlobalVariableTable Globals;
    local string Put;

    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    if (Globals == None || UndockSystem == 0 || Globals.GetInt(45) == UndockSystem)
    {
        LogInternal("Undock: " $ Why $ "; plot left as it is", 'GalaxyMapNormandy');
        return;
    }
    if (Globals.GetInt(13) == UndockSystem)
    {
        Globals.SetInt(13, UndockOldWorld);
        Put = "Active_World";
        if (GalaxyCam != None && GalaxyCam.m_nActiveWorld == UndockSystem && PanelLive(UndockPanel))
        {
            GalaxyCam.m_nActiveWorld = UndockOldWorld;
        }
    }
    if (Globals.GetInt(105) == UndockSystem)
    {
        Globals.SetInt(105, UndockOldViewing);
        Put = Put $ (Put == "" ? "" : ", ") $ "Current_Galaxy_Viewing";
    }
    LogInternal("Undock: the departure did not start (" $ Why $ "): Active_World " $ Globals.GetInt(13)
        $ ", put back: " $ (Put == "" ? "nothing" : Put), 'GalaxyMapNormandy');
}

// "" when the map shows the dock planet's view of World: World is a dock, and Previous_Active_World,
// Current_Galaxy_Viewing and the camera's Active_World all name it (so before the fire, and still so at system view
// after a vanilla zoom out). Else what differs, for the log.
public function string DockViewWhy(int World)
{
    local BioGlobalVariableTable Globals;

    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    if (DockRowOf(World) != -1 && Globals.GetInt(45) == World && Globals.GetInt(105) == World
        && GalaxyCam.m_nActiveWorld == World)
    {
        return "";
    }
    return "Previous_Active_World " $ Globals.GetInt(45) $ ", Current_Galaxy_Viewing " $ Globals.GetInt(105)
        $ ", camera " $ GalaxyCam.m_nActiveWorld $ " (each must be " $ World $ ")";
}

// The row of Docks whose World is World, else -1.
public function int DockRowOf(int World)
{
    local int Row;

    for (Row = 0; Row < Docks.Length; Row++)
    {
        if (Docks[Row].World == World)
        {
            return Row;
        }
    }
    return -1;
}

// Docked at a dock the zoom out leaves, with the feature on.
public function bool DockToLeave(int World)
{
    return bUndockOnZoomOut && DockRowOf(World) != -1;
}

// The package of the persistent level: the outermost object above our WorldInfo (LE1's Object has no GetOutermost).
// Copied from Better Normandy Cockpit.
public function string PersistentMapName()
{
    local Object O;

    O = WorldInfo;
    while (O != None && O.Outer != None)
    {
        O = O.Outer;
    }
    return O != None ? string(O.Name) : "";
}

// The world's streaming level of that package, or None. Copied from Better Normandy Cockpit (FindStreaming).
public function LevelStreaming FindStreamingLevel(string PackageName)
{
    local int I;

    for (I = 0; I < WorldInfo.StreamingLevels.Length; I++)
    {
        if (WorldInfo.StreamingLevels[I] != None && string(WorldInfo.StreamingLevels[I].PackageName) ~= PackageName)
        {
            return WorldInfo.StreamingLevels[I];
        }
    }
    return None;
}

// One line per opening and reason when a zoom out of a dock planet's view leaves the Normandy docked. NoteOpening
// clears UndockLoggedWhy, so nothing here holds on to a closed map.
public function LogUndockRefused(string Why)
{
    if (Why == UndockLoggedWhy)
    {
        return;
    }
    UndockLoggedWhy = Why;
    LogInternal("Undock: not made at Active_World " $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) $ ": "
        $ Why $ "; the game zooms out and the Normandy stays docked", 'GalaxyMapNormandy');
}

// The first BioSeqEvt_GalaxyMap of the game's sequences whose sEvent is EventName, searched as native code does (FireEvt):
// the game sequence, the sequences in it, and the streamed levels' sequences (NestedSequences). The galaxy map's are in
// BIOA_NOR10_03_DSG.
public function BioSeqEvt_GalaxyMap FindMapEvent(string EventName)
{
    local BioSeqEvt_GalaxyMap Found;

    Found = FindMapEventIn(WorldInfo.GetGameSequence(), EventName, 0);
    if (Found == None)
    {
        LogInternal("No galaxy map event " $ EventName $ " in the game's sequences", 'GalaxyMapNormandy');
    }
    return Found;
}

public function BioSeqEvt_GalaxyMap FindMapEventIn(Sequence Seq, string EventName, int Depth)
{
    local SequenceObject Item;
    local Sequence Nested;
    local BioSeqEvt_GalaxyMap Found;

    if (Seq == None || Depth > 16)
    {
        return None;
    }
    foreach Seq.SequenceObjects(Item)
    {
        Found = BioSeqEvt_GalaxyMap(Item);
        if (Found != None && Found.sEvent == EventName)
        {
            return Found;
        }
        if (Sequence(Item) != None)
        {
            Found = FindMapEventIn(Sequence(Item), EventName, Depth + 1);
            if (Found != None)
            {
                return Found;
            }
        }
    }
    foreach Seq.NestedSequences(Nested)
    {
        Found = FindMapEventIn(Nested, EventName, Depth + 1);
        if (Found != None)
        {
            return Found;
        }
    }
    return None;
}

// The map's travel cutscene, TravelScene in BIOA_NOR10_03_DSG, as two rows of links, set at each opening of the map and
// put back to vanilla when it closes (bVanilla). The movie row: SeqCond_CompareInt_1 compares the cluster of
// Active_World with the cluster the Normandy left (Previous_Active_World); its outputs 1 and 3 (they differ) start the
// relay cinematic at BioToggleCinematicMode_1, or, with the cinematic off (setting), go to BlackScreen_2, the step after
// it, which turns off the black screen a dock departure leaves on. The flyby row: SeqCond_CompareInt_0 compares the
// systems; outputs 1 and 3 start the flyby movie (BioToggleCinematicMode_4), which relays skip, as a hop inside a cluster
// in ME2 and ME3 plays none. Never to the scene's Finish, which would leave the screen black for good (seen at Feros and
// Noveria). Each output is changed only when it is a single link, to input 0, of the vanilla op or BlackScreen_2:
// anything else is another mod's change of the scene, left alone and logged once. Ops are found by full path and checked
// to be in the scene (UndockingScene has a SeqCond_CompareInt_0 too).
public function UpdateTravelLinks(bool bVanilla)
{
    local Sequence Scene;
    local SeqCond_CompareInt MovieRow;
    local SeqCond_CompareInt FlybyRow;
    local SequenceOp Movie;
    local SequenceOp Flyby;
    local SequenceOp BlackOff;

    bRelayMovie = Class'GalaxyMapNormandySettings'.static.IsRelayMovieOn();
    Scene = Sequence(FindObject(Left(TravelScenePath, Len(TravelScenePath) - 1), Class'Sequence'));
    MovieRow = SeqCond_CompareInt(FindObject(TravelScenePath $ "SeqCond_CompareInt_1", Class'SeqCond_CompareInt'));
    FlybyRow = SeqCond_CompareInt(FindObject(TravelScenePath $ "SeqCond_CompareInt_0", Class'SeqCond_CompareInt'));
    Movie = SequenceOp(FindObject(TravelScenePath $ "BioSeqAct_BioToggleCinematicMode_1", Class'BioSeqAct_BioToggleCinematicMode'));
    Flyby = SequenceOp(FindObject(TravelScenePath $ "BioSeqAct_BioToggleCinematicMode_4", Class'BioSeqAct_BioToggleCinematicMode'));
    BlackOff = SequenceOp(FindObject(TravelScenePath $ "BioSeqAct_BlackScreen_2", Class'BioSeqAct_BlackScreen'));
    if (Scene == None || MovieRow == None || FlybyRow == None || Movie == None || Flyby == None || BlackOff == None
        || MovieRow.ParentSequence != Scene || FlybyRow.ParentSequence != Scene || Movie.ParentSequence != Scene
        || Flyby.ParentSequence != Scene || BlackOff.ParentSequence != Scene)
    {
        if (!bTravelLinksLogged)
        {
            bTravelLinksLogged = TRUE;
            LogInternal("Travel cutscene not found as expected: cinematic setting and flyby skip not applied", 'GalaxyMapNormandy');
        }
        return;
    }
    SetRowLinks(MovieRow, Movie, (bVanilla || (bRelayMovie && (Live == None || !Live.bCockpitJumps)))
        ? Movie : BlackOff, BlackOff, "relay cinematic");
    SetRowLinks(FlybyRow, Flyby, (bVanilla || !RelayWantedAtOpening()) ? Flyby : BlackOff, BlackOff, "flyby");
    if (bVanilla)
    {
        LinksPanel = None;
    }
    else if (Handler != None)
    {
        LinksPanel = Handler.oPanel;
    }
}

// Relays on in this opening and the relay's class found (no Relay object is needed yet, unlike RelayWanted): with no
// class (RL_Missing) the travel links stay the game's, as no relay will ever draw.
public function bool RelayWantedAtOpening()
{
    return bClusterJump && !bVanillaOpening && RelayClass != None;
}

public function SetRowLinks(SeqCond_CompareInt Row, SequenceOp VanillaOp, SequenceOp Wanted, SequenceOp BlackOff, string What)
{
    local SequenceOp Linked;
    local int Output;

    if (Row.OutputLinks.Length < 4)
    {
        if (!bTravelLinksLogged)
        {
            bTravelLinksLogged = TRUE;
            LogInternal("Travel cutscene's " $ What $ " row has " $ Row.OutputLinks.Length $ " outputs: left alone",
                'GalaxyMapNormandy');
        }
        return;
    }
    for (Output = 1; Output <= 3; Output += 2)
    {
        if (Row.OutputLinks[Output].Links.Length != 1 || Row.OutputLinks[Output].Links[0].InputLinkIdx != 0)
        {
            if (!bTravelLinksLogged)
            {
                bTravelLinksLogged = TRUE;
                LogInternal("Travel cutscene's " $ What $ " row, output " $ Output $ ": another mod changed it, left alone",
                    'GalaxyMapNormandy');
            }
            continue;
        }
        Linked = Row.OutputLinks[Output].Links[0].LinkedOp;
        if (Linked != VanillaOp && Linked != BlackOff)
        {
            if (!bTravelLinksLogged)
            {
                bTravelLinksLogged = TRUE;
                LogInternal("Travel cutscene's " $ What $ " row, output " $ Output $ " goes to " $ Linked
                    $ ": another mod changed it, left alone", 'GalaxyMapNormandy');
            }
            continue;
        }
        if (Linked != Wanted)
        {
            Row.OutputLinks[Output].Links[0].LinkedOp = Wanted;
            LogInternal("Travel cutscene's " $ What $ " row, output " $ Output $ ": " $ Linked.Name $ " -> " $ Wanted.Name,
                'GalaxyMapNormandy');
        }
    }
}

// The sink (GalaxyMapNormandySink) goes on each new panel of the map, at the end of its handler list, once (the map's
// camera reads ScriptHandlers[0]). A self-test then sends it one command through the movie (SendMovieCommand); until that
// command has come back, the sink is not proven and the gate stays vanilla (UpdateGate). Proven live 2026-11-12: the
// command comes back inside the movie call. One try per panel: it passed on the first tick of every logged opening.
public function UpdateSink()
{
    local BioSFPanel Panel;
    local BioSFHandler Other;

    Panel = Handler.oPanel;
    if (Panel == SinkPanel)
    {
        return;
    }
    SinkPanel = Panel;
    bSinkProven = FALSE;
    SinkLatched = 0;
    SetBackSource(EBackSource.BS_None);
    SetBackPending(EBackSource.BS_None);
    Sink = None;
    foreach Panel.ScriptHandlers(Other)
    {
        if (Other != None && Other.nHandlerID == Class'GalaxyMapNormandySink'.default.nHandlerID)
        {
            LogInternal("Sink: handler id " $ Other.nHandlerID $ " already used by " $ Other $ ": no sink in this map",
                'GalaxyMapNormandy');
            return;
        }
    }
    Sink = new (self) Class'GalaxyMapNormandySink';
    Sink.Director = self;
    Panel.AddScriptHandler(Sink);
    SendMovieCommand(Panel, SinkMessage(SinkSelfTestCommand));
    bSinkProven = SinkLatched == SinkSelfTestCommand;
    SinkLatched = 0;
    LogInternal("Sink: id " $ Sink.nHandlerID $ " at index " $ Panel.ScriptHandlers.Find(Sink) $ " of "
        $ Panel.ScriptHandlers.Length $ ", self-test " $ (bSinkProven ? "passed" : "FAILED: no sink messages in this map"),
        'GalaxyMapNormandy');
}

// A and Enter both arrive here before the movie. While in Destinations latch
// the first press here. The movie can also send Select on the same press or on
// repeats. Neither gets another action until release. A zoom never queues one.
public function NotePlanSelect(bool bDown)
{
    if (!bDown)
    {
        bPlanSelectHeld = FALSE;
        return;
    }
    if (Gate != EGate.G_Plan || Live == None || bPlanSelectHeld)
    {
        return;
    }
    bPlanSelectHeld = TRUE;
    if (Live.bMapSettled && !Live.IsBusy())
    {
        LogInternal("Plan: select down at level " $ Live.MapLevel, 'GalaxyMapNormandy');
        SinkLatched = SinkPlanMark;
    }
}

// Called by the sink from inside the movie's call: only noted here (TakeSinkCommand acts on it). Back in a close gate
// is noted apart (BackPending), with the input it came from, so the other commands never replace it: the controller's B
// only while every Back waiting came from it; any other input (or none seen) wins, so a press that closes the map is
// never lost. BackSource stays as it is, for a second Back of the same frame.
public function SinkCommand(byte Command)
{
    if (Command == SinkPlanMark && bPlanSelectHeld)
    {
        return;
    }
    if (Command == SinkBackClose)
    {
        SetBackPending((BackSource == EBackSource.BS_Pad && BackPending != EBackSource.BS_Other)
            ? EBackSource.BS_Pad : EBackSource.BS_Other);
        return;
    }
    if (Command == SinkPlanToggle)
    {
        bToggleFromClick = bInClick;
    }
    SinkLatched = Command;
}

// Sends a message as if the movie had: the movie's exitGalaxyMap sends whatever its CloseGalaxyMapGui message holds, so
// that message is swapped for this one around the call, checked before, and put back after (the X button reads it).
// Whatever handler the message names runs inside this call. FALSE when the swap did not take, or when the panel is
// already on its way out.
// The Close itself closes the map inside the call: the game marks the panel to be removed (bToBeRemoved) and lets its
// movie go, and the panel object stays with no movie behind it, where any further write crashes the game (SetVariable*
// has no null check). So nothing is written after the call when the command was the Close (the message already holds
// it), or when the panel went away during the call; the next opening loads a new movie with the game's own Close in it.
public function bool SendMovieCommand(BioSFPanel Panel, string Command)
{
    local bool bListed;
    local bool bSent;

    if (Panel == None || Panel.bToBeRemoved)
    {
        return FALSE;
    }
    bListed = PanelLive(Panel);
    Panel.SetVariableString("_global.com.UnrealMessages.CloseGalaxyMapGui", Command);
    if (Panel.GetVariableString("_global.com.UnrealMessages.CloseGalaxyMapGui") == Command)
    {
        Panel.InvokeMethod("_root.exitGalaxyMap");
        bSent = TRUE;
    }
    if (Command == CloseMessage() || Panel.bToBeRemoved || (bListed && !PanelLive(Panel)))
    {
        return bSent;
    }
    Panel.SetVariableString("_global.com.UnrealMessages.CloseGalaxyMapGui", CloseMessage());
    return bSent;
}

// One step of the camera's zoom, as EndGalaxyZoom does it: the stage bits set, a zoom time of almost nothing, and the
// camera's tick run at once, which ends that half of the zoom (and starts the next, or settles). bFirst: the half before
// the level changes; bDown: zooming in.
public function CamStep(bool bFirst, bool bDown, float DeltaTime)
{
    GalaxyCam.m_bFirstStage = bFirst;
    GalaxyCam.m_bTransitionDown = bDown;
    GalaxyCam.m_fZoomTime = 0.0001;
    GalaxyCam.Tick(FMax(DeltaTime, 0.0001));
}

// For tests: one line per tick while TraceTime lasts (counted in ticks of 1/60 s, so a pause does not stop it).
public function TraceTick(SFXGameModeGalaxy Mode, float DeltaTime)
{
    local BioCameraBehaviorGalaxy Cam;
    local BioGlobalVariableTable Globals;
    local Actor Sel;

    if (TraceTime <= 0.0)
    {
        return;
    }
    TraceTime -= 1.0 / 60.0;
    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    if (Mode == None || Mode.GalaxyCam == None)
    {
        LogInternal("Trace: no mode", 'GalaxyMapNormandy');
        return;
    }
    Cam = Mode.GalaxyCam;
    Sel = Cam.m_pSelectedObject;
    LogInternal("Trace: dt " $ DeltaTime $ " active " $ Mode.bIsActive $ " level " $ Cam.m_nCurrentState $ " zoom "
        $ Cam.m_fZoomTime $ " first " $ Cam.m_bFirstStage $ " down " $ Cam.m_bTransitionDown $ " paused " $ Cam.m_bPaused
        $ " sel " $ Sel $ (Sel != None && Sel.bDeleteMe ? "(deleted)" : "") $ " clu " $ Cam.m_pSelectedCluster $ " sys "
        $ Cam.m_pSelectedSystem $ " camWorld " $ Cam.m_nActiveWorld $ " exit " $ Cam.m_nExitMap $ " hl "
        $ Cam.m_nHighlightWorld $ " 13 " $ Globals.GetInt(13) $ " 45 " $ Globals.GetInt(45) $ " trip " $ Trip $ " dive "
        $ DiveStep $ " gate " $ Gate $ " edge " $ Edge $ " spot " $ KeptSpot $ " undock " $ Undock $ " reach " $ Cam.m_fMaxOrbitDistance $ " hover "
        $ bRelayHovered $ " ring " $ (Cam.m_pCrossHairObject != None ? string(Cam.m_pCrossHairObject.Location) : "none")
        $ " pov " $ Cam.m_pov.Location $ " ship "
        $ (Ship == None ? "none" : ((Ship.bHidden ? "hidden " : "shown ") $ Ship.Location)) $ " centre "
        $ (Cam.m_pCenterObject != None ? string(Cam.m_pCenterObject.Location) : "none") $ " zl " $ Cam.m_vZoomLocation
        $ " zd " $ Cam.m_vZoomDelta $ " zr " $ Cam.m_rZoomRotation $ " last " $ Cam.m_vLastCameraLocation $ " povrot "
        $ Cam.m_pov.Rotation $ " cte "
        $ (ClusterEvent == None ? "none" : (string(ClusterEvent.bEnabled) $ "/" $ ClusterEvent.TriggerCount)) $ " land "
        $ LandPlace $ " eplace " $ EntryPlace $ " rscale "
        $ (Cam.m_pCrossHairObject != None ? string(Cam.m_pCrossHairObject.DrawScale) : "none") $ " dtrip " $ DiveFrom
        $ " pitch " $ Cam.m_fPlanarPitch, 'GalaxyMapNormandy');
}

public function string TwoDigits(int Number)
{
    if (Number < 10)
    {
        return "0" $ string(Number);
    }
    return string(Number);
}

// The galaxy map's handler is a script handler of one of the open Scaleform panels.
public function BioSFHandler_GalaxyMap FindGalaxyHandler(BioPlayerController PC)
{
    local BioSFManager Manager;
    local BioSFPanel Panel;
    local BioSFHandler PanelHandler;

    if (PC == None)
    {
        return None;
    }
    Manager = PC.GetScaleFormManager();
    if (Manager == None)
    {
        return None;
    }
    foreach Manager.m_lstPanels(Panel)
    {
        if (Panel == None)
        {
            continue;
        }
        if (BioSFHandler_GalaxyMap(Panel.m_DefaultHandler) != None)
        {
            return BioSFHandler_GalaxyMap(Panel.m_DefaultHandler);
        }
        foreach Panel.ScriptHandlers(PanelHandler)
        {
            if (BioSFHandler_GalaxyMap(PanelHandler) != None)
            {
                return BioSFHandler_GalaxyMap(PanelHandler);
            }
        }
    }
    return None;
}

// Spawned at runtime (not placed) so the ship gets its own light environment, lit by our sky light and the glow.
public function bool SpawnShip()
{
    local LightingChannelContainer Channels;

    SetSFXState(ESFXState.ESS_Held);
    if (ShipMesh == None)
    {
        ShipMesh = StaticMesh(DynamicLoadObject("GalaxyMapNormandy_SFX.SR1_Normandy", Class'StaticMesh'));
    }
    LoadFlightSound();
    ReadLabels();
    if (ShipMesh == None)
    {
        return FALSE;
    }
    Ship = Spawn(Class'DynamicSMActor_Spawnable', , , Ring.Location, Ring.Rotation, , , TRUE);
    if (Ship == None)
    {
        return FALSE;
    }
    Ship.SetCollision(FALSE, FALSE, FALSE);
    Ship.SetStaticMesh(ShipMesh);
    AttachShipLight();
    Channels = Ship.StaticMeshComponent.LightingChannels;
    Channels.Unnamed_6 = TRUE;
    Ship.StaticMeshComponent.SetLightingChannels(Channels);
    Ship.LightEnvironment.AmbientGlow = ShipGlow;
    Ship.ReattachComponent(Ship.LightEnvironment);
    SetupEngines();
    UpdateEngines(0.0);
    Ship.SetHidden(TRUE);
    return TRUE;
}

// The light sits on this actor and reaches only the Unnamed_6 lighting channel, which only the ship's mesh has.
public function AttachShipLight()
{
    if (ShipLight == None)
    {
        ShipLight = new (self) Class'GalaxyMapNormandyShipLight';
    }
    if (!ShipLight.bAttached)
    {
        AttachComponent(ShipLight);
    }
    ShipLight.SetLightProperties(ShipLightBrightness);
}

// Plays a cue from the start on its own component (made once and kept: the game reuses AudioComponent names).
public function bool PlayCue(out AudioComponent Sound, SoundCue Cue, float Pitch, float Volume)
{
    if (Cue == None)
    {
        return FALSE;
    }
    if (Sound == None)
    {
        Sound = CreateAudioComponent(Cue, FALSE, TRUE);
        if (Sound == None)
        {
            return FALSE;
        }
    }
    Sound.Stop();
    // Play keeps the fade of a FadeOut called while the component was stopped (a whoosh that had ended, faded by
    // PlayWhoosh or Cleanup): the new sound fades from its first frame and stops at the fade's end, which a 0.4 s fade
    // makes silent. Only a Stop that ends a fade clears it, so clear it here (proven live, 2026-11-06).
    Sound.FadeInStartTime = 0.0;
    Sound.FadeInStopTime = -1.0;
    Sound.FadeInTargetVolume = 1.0;
    Sound.FadeOutStartTime = 0.0;
    Sound.FadeOutStopTime = -1.0;
    Sound.FadeOutTargetVolume = 1.0;
    Sound.SoundCue = Cue;
    Sound.PitchMultiplier = Pitch;
    Sound.VolumeMultiplier = Volume;
    Sound.Play();
    return TRUE;
}

// Native code sets the ring actor's bHidden back every frame, so hide its mesh component instead.
public function HideRing()
{
    if (bHideRing && Ring != None && !bRingHiddenByUs)
    {
        SetRingMeshHidden(TRUE);
        bRingHiddenByUs = TRUE;
    }
}

// Only undo our own hiding.
public function ShowRing()
{
    if (Ring != None && bRingHiddenByUs)
    {
        SetRingMeshHidden(FALSE);
    }
    bRingHiddenByUs = FALSE;
}

public function SetRingMeshHidden(bool bNewHidden)
{
    local DynamicSMActor RingMesh;

    RingMesh = DynamicSMActor(Ring);
    if (RingMesh != None && RingMesh.StaticMeshComponent != None)
    {
        RingMesh.StaticMeshComponent.SetHidden(bNewHidden);
    }
}

public function Cleanup()
{
    // The edge comes down (its circle and arrows, the camera's reach); only a system picked at cluster view waits through
    // the pause for its system view (EdgeInactive).
    if (Edge != EEdge.EG_Entering)
    {
        SetEdge(EEdge.EG_Off, "the map paused or closed");
    }
    // The button drops to None, which hides the clip only while its panel is still the map's (LiveButtonPanel): once the
    // map is closed, the movie and the clip are gone and no call is made. Then the panel is forgotten.
    SetEnterButton(EEnterButtonState.EBS_None);
    ButtonPanel = None;
    DropGate();
    SetRelayHovered(FALSE);
    DropRelayCircle("the map paused or closed");
    RelayCircleFailWorld = 0;
    RelayCircleSkipRead = 0;
    if (Relay != None)
    {
        SyncRelay();
        Relay.ReleaseAll();
    }
    DropLines("the map paused or closed");
    bWasWaitingForBox = FALSE;
    EndLockBox("the map paused or closed");
    HostTick = 0;
    HostActor = None;
    ClusterEvent = None;
    ShowRing();
    ReleasePointer();
    RestorePlanKey("the map paused or closed");
    SetArrowKeys(0, "the map paused or closed");
    bToggleFromClick = FALSE;
    UnregisterMapDraw();
    // The loops fade out as when the ship stops (StopFlying fades only what still flies, so it can run every tick). The
    // whoosh fades too, once per play: Cleanup runs every tick while the map is closed, and a FadeOut called again
    // starts over from full volume. The whoosh before it already fades (PlayWhoosh).
    FadeMapFlight();
    RestoreMovementScalar();
    bSettingsRead = FALSE;
    SystemWorld = 0;
    SystemActor = None;
    bCheckZoomEnd = FALSE;
    // Live travel's state (the trip, its markers, ints 768-779) is the live object's, never Cleanup's: a trip goes on with
    // the map closed. Only the watch's own mark goes.
    bLiveWatched = FALSE;
    Ring = None;
    GalaxyCam = None;
    Handler = None;
    if (Ship != None)
    {
        Ship.Destroy();
        Ship = None;
    }
    EngineTrails.Length = 0;
    ShipMaterial = None;
    if (ShipLight != None && ShipLight.bAttached)
    {
        DetachComponent(ShipLight);
    }
    UpdateSFX();
}

// The map is closed (Cleanup, every tick): let go of what SpawnShip loaded from GalaxyMapNormandy_SFX, so the next
// garbage collection frees the package (LE1 collects what nothing references). The audio components keep their cues
// until the fades Cleanup started have ended, then they let go too. The next SpawnShip loads it again.
public function UpdateSFX()
{
    if (SFXState == ESFXState.ESS_Held)
    {
        SetSFXState(ESFXState.ESS_Fading);
    }
    if (SFXState == ESFXState.ESS_Fading && WorldInfo.TimeSeconds >= SFXReleaseTime)
    {
        SetSFXState(ESFXState.ESS_Released);
    }
}

// Held from SpawnShip on; Fading once the map closes, with only the audio components' cues left, until the longest fade
// (LoopFadeOut, or a loop's LoopCrossfade) and half a second more have passed; then Released.
public function SetSFXState(ESFXState NewState)
{
    if (NewState == SFXState)
    {
        return;
    }
    if (NewState == ESFXState.ESS_Fading)
    {
        ShipMesh = None;
        ArrowMesh = None;
        EngineFX = None;
        WhooshCue = None;
        LoopCue = None;
        LoopSystemCue = None;
        Loop2Cue = None;
        Loop2SystemCue = None;
        PlayingLoopCue = None;
        PlayingLoop2Cue = None;
        LoadedFlightSound = -1;
        SFXReleaseTime = WorldInfo.TimeSeconds + FMax(LoopFadeOut, LoopCrossfade) + 0.5;
    }
    else if (NewState == ESFXState.ESS_Released)
    {
        if (Relay != None)
        {
            SyncRelay();
            Relay.ReleaseAll();
        }
        DropLines("the SFX package is let go");
        ReleaseSound(WhooshSound);
        ReleaseSound(OldWhooshSound);
        ReleaseSound(LoopSound);
        ReleaseSound(OldLoopSound);
        ReleaseSound(Loop2Sound);
        ReleaseSound(OldLoop2Sound);
        LogInternal("SFX package let go: the next garbage collection frees it", 'GalaxyMapNormandy');
    }
    SFXState = NewState;
}

// A stopped component still holds its cue, and the cue its waves. PlayCue sets the cue again at the next play.
public function ReleaseSound(AudioComponent Sound)
{
    if (Sound != None)
    {
        Sound.Stop();
        Sound.SoundCue = None;
    }
}

public event function Destroyed()
{
    // First, while the Kismet ops can still be found.
    SetUndock(EUndock.UD_None, "the director is destroyed");
    LiveRelease(ELiveLink.LK_Released, "the director is destroyed");
    if (Trip != ERelayTrip.RT_None)
    {
        SetTrip(ERelayTrip.RT_None, "the director is destroyed");
    }
    SetEdge(EEdge.EG_Off, "the director is destroyed");
    SetKeptSpot(EKeptSpot.KS_None, "the director is destroyed");
    SetTripReturn(FALSE, "the director is destroyed");
    SetTripVeil(FALSE, "the director is destroyed");
    SetArrowKeys(0, "the director is destroyed");
    SetLatePanelWatch(None, "the director is destroyed");
    // The lines' clips off the map while the panel still runs; then nothing holds the lines' object or class.
    DropLines("the director is destroyed");
    Cleanup();
    if (Relay != None)
    {
        Relay.Lines = None;
    }
    Lines = None;
    LinesClass = None;
    Relay = None;
    RelayClass = None;
    SetMissionLink(EMissionLink.ML_None, "the director is destroyed");
    SetRelayLink(ERelayLink.RL_None, "the director is destroyed");
    if (LinksPanel != None)
    {
        UpdateTravelLinks(TRUE);
    }
    if (Sink != None && PanelLive(SinkPanel))
    {
        SinkPanel.RemoveScriptHandler(Sink);
    }
    Sink = None;
    SinkPanel = None;
    // A save still due goes with the director; the kept spot's copy in the save stays as it is (StoreKeptSpot).
    SetAutoSave(EAutoSave.AS_None, "the director is destroyed");
    SetTestPress(ETestPress.TP_None, "the director is destroyed");
    Super.Destroyed();
}

// ---- live travel (ai-docs/60-live-travel, design 7.1-7.7, lead decisions D1-D12) -------------------------------------

// Better Normandy Cockpit's probe (design 8.5): it finds this empty function by its path
// "GalaxyMapNormandy.GalaxyMapNormandyDirector.LiveTripVersion" to know that this mod writes the contract ints 768-779.
public function LiveTripVersion()
{
}

// The only writer of LiveLink; each change logs one "Live:" line.
public function SetLiveLink(ELiveLink NewLink, string Why)
{
    local ELiveLink OldLink;

    if (NewLink == LiveLink)
    {
        return;
    }
    OldLink = LiveLink;
    LiveLink = NewLink;
    LogInternal("Live: link " $ GetEnum(Enum'ELiveLink', OldLink) $ " -> " $ GetEnum(Enum'ELiveLink', NewLink) $ " (" $ Why
        $ ")", 'GalaxyMapNormandy');
}

// The live class by its path, the level route first (D2), then the on-demand package; one object of it, held with the
// class.
public function bool LiveStartup(string Why)
{
    local Object Found;
    local ELiveLink Route;

    Route = ELiveLink.LK_Level;
    Found = FindObject(LiveClassPath, Class'Class');
    if (Found == None)
    {
        Route = ELiveLink.LK_OnDemand;
        Found = DynamicLoadObject(LiveClassFallbackPath, Class'Class', TRUE);
    }
    LiveClass = Class<GalaxyMapNormandyLiveBase>(Found);
    if (LiveClass == None)
    {
        SetLiveLink(ELiveLink.LK_Missing, "no live class at " $ LiveClassPath $ " or " $ LiveClassFallbackPath
            $ (Found != None ? (": " $ PathName(Found) $ " is not a GalaxyMapNormandyLiveBase") : ""));
        return FALSE;
    }
    Live = new (self) LiveClass;
    if (Live == None)
    {
        LiveClass = None;
        SetLiveLink(ELiveLink.LK_Missing, "new made no " $ PathName(Found));
        return FALSE;
    }
    SetLiveLink(Route, Why $ ": " $ PathName(Live));
    Live.HostNumbers = ClusterHosts;
    Live.Bearings = RelayBearings;
    Live.Shares = RelayOrbitShares;
    Live.DefaultShare = RelayOrbitShare;
    Live.TurnLimit = RelayTurnLimit;
    Live.Init(self);
    LiveArrivalsSeen = 0;
    Live.RefuseSound = RefuseSound;
    PaceApplied = -1;
    // A saved flight can resume before the first map opening.
    FlightVolumeScale = float(Class'GalaxyMapNormandySettings'.static.GetShownPercent(
        Class'GalaxyMapNormandySettings'.default.FlightVolumeId)) / 100.0;
    ApplyPace();
    return TRUE;
}

// Every reference to the live code let go (Destroyed, an idle on-demand route); the trip's checkpoint is the live
// object's (DirectorGone).
public function LiveRelease(ELiveLink NewLink, string Why)
{
    SetCabinAudio(ECabinAudio.CAB_Off);
    if (Live != None)
    {
        Live.DirectorGone();
    }
    Live = None;
    LiveClass = None;
    bLivePanel = FALSE;
    bLiveWatched = FALSE;
    PlanSeen = 0;
    SetLiveLink(NewLink, Why);
}

// Design 7.3 (1): the live object made at the first tick (and again for an on-demand route let go, once the map opens
// or a trip is in the contract), told the map's facts, then ticked, map open or closed. A trip in flight that parked in
// this tick (ParkArrivals moved): ME2's arrival save, when the map's panel is up (the map open, or under a Kismet
// pause). It replaces an open save still due, and goes as any arrival save once the trip view has handed the map back
// (MapSettled) and the game allows one; by then the contract holds the park. Fallback 1 holds its package only while
// live travel has work (design 7.1), and never lets it go on a table with no place in int 13 (a load's cleared table):
// the object there has stopped writing for good (LV_TableGone), and one made again by this director would start on the
// loaded game's table.
public function LiveTick(float DeltaTime)
{
    local SFXGameModeGalaxy Mode;
    local BioGlobalVariableTable Globals;
    local bool bPanel;

    Mode = FindGalaxyMode();
    bPanel = (Mode != None && Mode.bIsActive) || PanelLive(OpenPanel);
    if (LiveLink == ELiveLink.LK_None)
    {
        LiveStartup("the director's first tick");
    }
    else if (LiveLink == ELiveLink.LK_Released)
    {
        Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
        if (bPanel || (Globals != None && Globals.GetInt(769) != 0))
        {
            LiveStartup(bPanel ? "the map opened" : "int 769 is set");
        }
    }
    if (Live == None)
    {
        return;
    }
    LiveMailbox(Mode, bPanel);
    Live.TickLive(DeltaTime);
    if (Live.ParkArrivals != LiveArrivalsSeen)
    {
        LiveArrivalsSeen = Live.ParkArrivals;
        if (bPanel && bAutoSaveOnMap)
        {
            SetAutoSave(EAutoSave.AS_Arrival, "a live trip parked, Active_World "
                $ BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13));
        }
    }
    if (LiveLink == ELiveLink.LK_OnDemand && !bPanel && Live.TripState() == 0 && Live.PlannerState() == 0
        && BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13) != 0
        && BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(769) == 0)
    {
        LiveRelease(ELiveLink.LK_Released, "idle with the map closed: the on-demand package is let go");
    }
}

// The map's facts for the live object (GalaxyMapNormandyLiveBase's fields), before its tick. The lockdown (TravelLock)
// is read only where it can matter (the map's panel up, a trip busy, a plan that Set Course could fly: the debug calls
// make one with the map closed) and never on a table with no place in int 13 (a load's cleared table reads conditional
// 791 true): plan mode, Set Course and a busy trip follow it.
public function LiveMailbox(SFXGameModeGalaxy Mode, bool bPanel)
{
    local BioCameraBehaviorGalaxy Cam;
    local BioSFHandler_GalaxyMap H;
    local BioGlobalVariableTable Globals;
    local Vector Spot;
    local bool bActive;
    local int World;

    bActive = Mode != None && Mode.bIsActive && Mode.GalaxyCam != None;
    Cam = bActive ? Mode.GalaxyCam : None;
    H = Handler;
    if (bActive && H == None)
    {
        H = FindGalaxyHandler(BioPlayerController(GetALocalPlayerController()));
    }
    Live.MapCam = Cam;
    Live.bMapActive = bActive;
    Live.bMapPanel = bPanel;
    Live.bMapSettled = bActive && !Cam.m_bPaused && Cam.m_fZoomTime == 0.0 && H != None && H.oPanel != None
        && !H.m_bWaitingForMsgBox;
    Live.MapLevel = bActive ? Cam.m_nCurrentState : 0;
    Live.MapWorld = bActive ? Cam.m_nActiveWorld : 0;
    Live.MapReach = bActive ? 1.2 * Cam.m_fMaxOrbitDistance : 0.0;
    Live.bRelayBusy = Trip != ERelayTrip.RT_None;
    Live.bTripShown = bLiveWatched;
    Globals = BioWorldInfo(WorldInfo).GetGlobalVariables();
    World = Globals != None ? Globals.GetInt(13) : 0;
    Live.bShipSpot = FALSE;
    if (bActive && Cam.m_nCurrentState == 3 && Ship != None && !Ship.bHidden && !bLiveWatched && Cam.m_pCenterObject != None
        && Cam.m_nActiveWorld / 100 == World / 100 && !Live.PlanElsewhere)
    {
        Spot = Ship.Location - Cam.m_pCenterObject.Location;
        Live.bShipSpot = TRUE;
        Live.ShipSpotYaw = (Ship.Rotation.Yaw - YawOffset) & 65535;
    }
    else if (KeptSpot == EKeptSpot.KS_Noted && KeptLevel == 3 && KeptWorld == World)
    {
        Spot = KeptOffset;
        Live.bShipSpot = TRUE;
        Live.ShipSpotYaw = (KeptYaw - YawOffset) & 65535;
    }
    Spot.Z = 0.0;
    Live.ShipSpotOffset = Spot;
    Live.ShipSpotWorld = World;
    Live.TransitScale = 0.0;
    Live.bChartRelays = bClusterJump;
    Live.RelaySize = RelayScale();
    Live.RelayVolume = FlightVolumeScale;
    Live.RelayHover = HoverRadius * Live.RelaySize;
    Live.RelayClearance = Live.RelayHover + Sqrt(bActive ? float(Cam.m_nScanRange) : 120.0) + RelayClearMargin;
    Live.bRelaySpot = FALSE;
    if (bActive && Live.PlanState() == 0 && !Live.IsBusy() && Cam.m_nCurrentState == 3
        && Cam.m_pCenterObject != None && GalaxyCam == Cam && InRelaySystem()
        && RelaySpot(Spot))
    {
        Spot -= Cam.m_pCenterObject.Location;
        Spot.Z = 0.0;
        Live.bRelaySpot = TRUE;
        Live.RelaySpotOffset = Spot;
        Live.RelaySpotWorld = World;
    }
    Live.TravelLock = "";
    if (World != 0 && (bPanel || Live.IsBusy() || Live.PlannerState() != 0))
    {
        Live.TravelLock = TravelLockWhy();
    }
    LivePlanFacts(Cam, H);
}

// While a trip or plan mode owns the map's state (design 7.2): the director's own automations (the kept spot, the edge,
// the relay's presses) do not run; an edge already up goes, and so does a spot once a trip moves the ship
// (LiveQuietAutomation).
public function bool AutomationBlocked()
{
    return Live != None && (Live.IsBusy() || Live.PlanState() != 0 || Live.TripViewState() != 0 || Live.bArrivalBusy);
}

// Plan mode is on (EPlan not off): the plan gate, the ring shown, the ship holding its spot.
public function bool PlanOn()
{
    return Live != None && Live.PlanState() != 0;
}

// Plan mode alone moves only the cursor: the spot noted on the last tick before it is still the ship's, so it stays for a
// close of the map from plan mode (the controller's X).
public function LiveQuietAutomation()
{
    if (KeptSpot != EKeptSpot.KS_None
        && (KeptSpot != EKeptSpot.KS_Noted || Live.IsBusy() || Live.TripViewState() != 0))
    {
        SetKeptSpot(EKeptSpot.KS_None, "live travel (a trip or plan mode) owns the map's spot");
    }
    if (Edge == EEdge.EG_Armed || Edge == EEdge.EG_Building)
    {
        SetEdge(EEdge.EG_Off, "live travel (a trip or plan mode) owns the map");
    }
}

// A new opening (NoteOpening, before ArmKeptSpot): a parked trip's spot becomes the kept spot, so the map opens there
// (design 8.3); then the live object hears of the opening. A spot kept at cluster view stays: a trip drops the kept spot
// (LiveQuietAutomation), so this one is from after the park, when the player flew the ship out of the system.
public function LiveMapOpened()
{
    if (Live == None)
    {
        return;
    }
    bLivePanel = TRUE;
    bShipMoved = FALSE;
    if (KeptSpot != EKeptSpot.KS_Noted || KeptLevel != 2)
    {
        NoteParkedSpot("a parked live trip");
    }
    Live.MapOpened();
}

// A parked trip in int 13's system: its spot becomes the kept spot (KS_Noted), which ArmKeptSpot then makes the place
// the map goes to. TRUE when there was one.
public function bool NoteParkedSpot(string Why)
{
    local Vector Offset;
    local int Yaw;
    local int SystemCode;
    local int World;

    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (Live == None || !Live.ParkedSpot(Offset, Yaw, SystemCode) || World / 100 * 100 != SystemCode)
    {
        return FALSE;
    }
    KeptLevel = 3;
    KeptOffset = Offset;
    KeptOffset.Z = 0.0;
    KeptYaw = Yaw + YawOffset;
    KeptWorld = World;
    if (KeptSpot == EKeptSpot.KS_None)
    {
        SetKeptSpot(EKeptSpot.KS_Noted, Why $ ": " $ KeptText());
    }
    else
    {
        LogInternal("Spot: " $ Why $ ": " $ KeptText(), 'GalaxyMapNormandy');
    }
    return TRUE;
}

// The opening's panel is gone (never a Kismet pause): a parked trip follows the spot the ship was left at, then the live
// object hears of the close. Closed in planet view (LastState: LeaveShipLevels is the last to run there), int 105 names
// the planet: the game writes it on every way into one.
public function LiveMapClosed()
{
    bLivePanel = FALSE;
    PlanSeen = 0;
    WatchPanel = None;
    if (Live == None)
    {
        return;
    }
    LiveNoteShip(LastState == 4 ? BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(105) : 0, "map closed");
    Live.MapClosed();
}

// The kept spot, where the ship is at system view, to the live object: a parked trip follows it (NoteShipSpot). At the
// close; when plan mode opens (TrackPlan), as a parked trip's next course starts from its park; and when the map goes up
// to cluster view (NoteKeptSpot), as the cluster spot then takes this one's place, and goes with the director (an elevator
// ride, a load), while the park stays. Viewed: the planet whose view the map closed in, 0 for none.
public function LiveNoteShip(int Viewed, string Why)
{
    local Vector Offset;

    if (Live == None || KeptSpot != EKeptSpot.KS_Noted || KeptLevel != 3)
    {
        return;
    }
    Offset = KeptOffset;
    Offset.Z = 0.0;
    Live.NoteShipSpot(Offset, (KeptYaw - YawOffset) & 65535, KeptWorld, bShipMoved, Viewed, Why);
}

// The point of the cursor's plane through Centre over Offset (its X and Y kept: the map's units, design 8.4).
public function Vector LivePlanePoint(Vector Centre, Vector Offset, Vector Normal)
{
    local Vector P;

    P = Centre;
    P.X += Offset.X;
    P.Y += Offset.Y;
    if (Abs(Normal.Z) > 0.01)
    {
        P.Z = Centre.Z - (Normal.X * Offset.X + Normal.Y * Offset.Y) / Normal.Z;
    }
    return P;
}

// Watch mode (design 7.5): the ship at the trip's pose, the cursor (hidden) at the framing point, held to the map's
// reach, which the native camera follows at half its offset; the stick and mouse move nothing (the movement scalar at
// 0, restored by the flight's next tick, LeaveShipLevels and Cleanup); the pointer and the Enter button are off. While the
// trip gets under way (TV_Waiting) there is no pose yet: the same, the ship hidden and the cursor left where it is.
public function LiveWatchTick(float DeltaTime, float Scale)
{
    local Vector Offset;
    local Vector Frame;
    local Vector Centre;
    local Vector Spot;
    local Vector RingSpot;
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Rotator Facing;
    local float Speed;
    local float Far;
    local int NoseYaw;

    ReleasePointer();
    ScaleMovementScalar(0.0);
    LastState = GalaxyCam.m_nCurrentState;
    if (GalaxyCam.m_pCenterObject == None || !Live.MapPose(Offset, NoseYaw, Frame, Speed))
    {
        Ship.SetHidden(TRUE);
        StopFlying();
        return;
    }
    if (!bLiveWatched)
    {
        LogInternal("Live: watch mode: the trip places the ship and the cursor", 'GalaxyMapNormandy');
    }
    bLiveWatched = TRUE;
    Centre = GalaxyCam.m_pCenterObject.Location;
    PlaneAxes(X, Y, Z);
    Spot = LivePlanePoint(Centre, Offset, Z);
    Ship.SetDrawScale(Scale * Ring.DrawScale / 1.5 * (GalaxyCam.m_nCurrentState == 1 ? 1.42 : 1.0));
    Ship.SetLocation(Spot);
    Facing.Yaw = NoseYaw + YawOffset;
    Ship.SetRotation(Facing);
    Ship.SetHidden(FALSE);
    if (GalaxyCam.m_nCurrentState < 3)
    {
        Live.TransitAt = Spot;
        Live.TransitScale = ClusterSizeScale;
    }
    Far = VSize(Frame);
    if (Live.MapReach > 0.0 && Far > Live.MapReach)
    {
        Frame *= Live.MapReach / Far;
    }
    RingSpot = LivePlanePoint(Centre, Frame, Z);
    Ring.SetLocation(RingSpot);
    // The map opened mid-trip (design 7.5): its camera starts on the framing point, eased there as PlaceKept does, so
    // the first view is the trip's still frame and not a pan from the game's own opening spot. A course set in this
    // opening (TrackPlan) keeps the camera's own ease back to the ship.
    if (WatchPanel != Handler.oPanel)
    {
        WatchPanel = Handler.oPanel;
        if (GalaxyCam.m_pCameraObject != None)
        {
            GalaxyCam.m_vLastCameraLocation = GalaxyCam.m_pCameraObject.Location + 0.5 * (RingSpot - Centre);
            LogInternal("Live: watch mode in a new opening: the camera starts on the framing point "
                $ int(Frame.X) $ ", " $ int(Frame.Y), 'GalaxyMapNormandy');
        }
    }
    LastShipLocation = Spot;
    LastSpeed = Speed;
    PeakSpeed = FMax(PeakSpeed, LastSpeed);
    UpdateFlightSound(DeltaTime);
    UpdateEngines(DeltaTime);
}

// The trip let go of the open map (parked, ended, or another level): the cursor back on the ship, the flight from rest.
// At another level the cursor stays where the game put it: the ship's place is the level before's. The trip put the ship
// where it is, so nothing the player did before it moves the new park.
public function LiveHandBack()
{
    bLiveWatched = FALSE;
    bShipMoved = FALSE;
    if (Ring != None && Ship != None && GalaxyCam.m_nCurrentState == LastState)
    {
        Ring.SetLocation(Ship.Location);
        LastShipLocation = Ship.Location;
    }
    bPointerPlaced = FALSE;
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
    LogInternal("Live: watch over, the cursor is back on the ship", 'GalaxyMapNormandy');
}

// The only writer of bTripReturn and TripReturnTime. Each change logs one line that starts with "Live: trip return:".
// The wait itself changes nothing in the game but the veil (the cut is one call in UpdateTripReturn): every end of the
// wait (a close, a trip that no longer wants the map, a new opening, the cut, the director's end) lifts the veil.
public function SetTripReturn(bool bDue, string Why)
{
    if (!bDue)
    {
        SetTripVeil(FALSE, Why);
    }
    if (bDue == bTripReturn)
    {
        return;
    }
    bTripReturn = bDue;
    TripReturnTime = 0.0;
    LogInternal("Live: trip return: " $ (bDue ? "due" : "over") $ " (" $ Why $ ")", 'GalaxyMapNormandy');
}

// A new opening (NoteOpening, after LiveMapOpened told the live object): a trip that owns, or will own once it flies
// with a pose, system view of a system (WatchSystem(TRUE): a departure too, such as a resume plan still being built after
// a load or an elevator ride) while the game opened the map in planet view of that system takes the map there at the
// first settled tick it owns it (UpdateTripReturn). Any other opening has no return: at system view the trip owns the
// map at once, and a vanilla opening (galaxy view) stays the game's. The planet is int 13's (where the game opens the
// map) or the camera's, which may not be set yet in this paused first tick; UpdateTripReturn checks the camera's once the
// map has settled.
public function ArmTripReturn()
{
    local int Sys;
    local int World;

    SetTripReturn(FALSE, "a new opening");
    if (Live == None || bVanillaOpening || GalaxyCam.m_nCurrentState != 4)
    {
        return;
    }
    Sys = Live.WatchSystem(TRUE);
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (GalaxyCam.m_nActiveWorld / 100 == Sys / 100)
    {
        World = GalaxyCam.m_nActiveWorld;
    }
    if (Sys == 0 || World / 100 != Sys / 100)
    {
        return;
    }
    SetTripReturn(TRUE, "planet view of " $ World $ " opened during a trip in " $ Sys
        $ (Live.WatchSystem() == 0 ? (", trip state " $ Live.TripState() $ ": the cut once it is under way") : ""));
    if (Live.WatchSystem() != 0)
    {
        // the cut comes at the first settled tick: the frames before it veiled (a departure's wait can be long: none)
        SetTripVeil(TRUE, "planet view until the cut");
    }
}

// The only writer of bTripVeil (see its declaration). On: the local player camera's fade saved, then black at full
// strength with no fade running; not when there is no camera or a fade is already on. Off: the saved fade back while
// the camera still holds the veil.
public function SetTripVeil(bool bOn, string Why)
{
    local PlayerController PC;
    local Camera Cam;

    if (bOn == bTripVeil)
    {
        return;
    }
    if (bOn)
    {
        PC = GetALocalPlayerController();
        Cam = PC != None ? PC.PlayerCamera : None;
        if (Cam == None)
        {
            LogInternal("Live: trip veil: none (no player camera; " $ Why $ ")", 'GalaxyMapNormandy');
            return;
        }
        if (Cam.bEnableFading && Cam.FadeAmount > 0.0)
        {
            LogInternal("Live: trip veil: none (a fade is on, " $ Cam.FadeAmount $ "; " $ Why $ ")", 'GalaxyMapNormandy');
            return;
        }
        bVeilSavedFading = Cam.bEnableFading;
        VeilSavedColor = Cam.FadeColor;
        VeilSavedAmount = Cam.FadeAmount;
        VeilSavedAlpha = Cam.FadeAlpha;
        VeilSavedTime = Cam.FadeTime;
        VeilSavedRemaining = Cam.FadeTimeRemaining;
        Cam.bEnableFading = TRUE;
        Cam.FadeColor.R = 0;
        Cam.FadeColor.G = 0;
        Cam.FadeColor.B = 0;
        Cam.FadeColor.A = 255;
        Cam.FadeAlpha.X = 1.0;
        Cam.FadeAlpha.Y = 1.0;
        Cam.FadeTime = 0.0;
        Cam.FadeTimeRemaining = 0.0;
        Cam.FadeAmount = 1.0;
        VeilCamera = Cam;
        bTripVeil = TRUE;
        TripVeilTime = 0.0;
        LogInternal("Live: trip veil: on (" $ Why $ ")", 'GalaxyMapNormandy');
        return;
    }
    bTripVeil = FALSE;
    Cam = VeilCamera;
    VeilCamera = None;
    if (Cam == None || Cam.bDeleteMe)
    {
        LogInternal("Live: trip veil: off, its camera is gone (" $ Why $ ")", 'GalaxyMapNormandy');
        return;
    }
    if (Cam.bEnableFading && Cam.FadeAmount == 1.0 && Cam.FadeTimeRemaining == 0.0 && Cam.FadeColor.R == 0
        && Cam.FadeColor.G == 0 && Cam.FadeColor.B == 0)
    {
        Cam.bEnableFading = bVeilSavedFading;
        Cam.FadeColor = VeilSavedColor;
        Cam.FadeAmount = VeilSavedAmount;
        Cam.FadeAlpha = VeilSavedAlpha;
        Cam.FadeTime = VeilSavedTime;
        Cam.FadeTimeRemaining = VeilSavedRemaining;
        LogInternal("Live: trip veil: off after " $ TripVeilTime $ " s (" $ Why $ ")", 'GalaxyMapNormandy');
        return;
    }
    LogInternal("Live: trip veil: off after " $ TripVeilTime $ " s, the camera's fade left as the game set it since ("
        $ Why $ ")", 'GalaxyMapNormandy');
}

// Each director tick, first: the veil's bound (TripVeilSeconds), and none without a due return.
public function UpdateTripVeil(float DeltaTime)
{
    if (!bTripVeil)
    {
        return;
    }
    TripVeilTime += DeltaTime;
    if (!bTripReturn)
    {
        SetTripVeil(FALSE, "no trip return is due");
    }
    else if (TripVeilTime > TripVeilSeconds)
    {
        SetTripVeil(FALSE, "fail open: the cut did not come in " $ TripVeilSeconds $ " s");
    }
}

// On each active tick, after the relay trip and the kept spot, before the relay's look, the gate and the ship code. A due
// return waits for the map's own opening to settle, as UpdateKeptSpot does (ActivateGalaxyMap opens it paused; the
// movie's first frame sends Initialize, which unpauses it and, in planet view, sets the camera's eased place and the
// handler's planet panel bits, so the cut comes after it). Then planet view goes to system view in one tick
// (LeavePlanetView: the planet panel removed, its late display watched for), and the trip gets the map in this same tick:
// the level's cursor taken, the live object told the new level (LiveMailbox again, then MapMoved: the trip view), so the
// gate (G_Trip), the pad bar, the watch (LiveWatchTick: the ship on its pose, the hidden cursor and the camera on the
// framing point) and the time left box all come in the frame the camera's own tick draws next. Every failure fails open:
// the map stays where it is, the player's Back goes out of planet view as before, and the trip's view follows once the map
// is at its system view (TV_Waiting while the trip is not under way yet, so Back goes no further up).
// A trip that parked while the map did not show it (Live.bParkAway: the map at another level, or the trip over the moment
// its route was ready) has the ship put on its park instead (GoToPark), at the map's first settled tick at system view
// there, or in planet view while the return is due. Never at another system's view: the travel there changed int 13, which
// ends the park.
public function UpdateTripReturn(SFXGameModeGalaxy Mode, float DeltaTime)
{
    local int Sys;
    local int Opened;
    local string Why;

    if (Live != None && Live.bParkAway)
    {
        if (Live.bMapSettled && Trip == ERelayTrip.RT_None)
        {
            if ((Live.MapLevel == 3 || (bTripReturn && Live.MapLevel == 4))
                && Live.MapWorld / 100 == Live.ShipSpotWorld / 100)
            {
                GoToPark(DeltaTime);
            }
            SetTripReturn(FALSE, "the trip parked");
        }
        return;
    }
    if (!bTripReturn)
    {
        return;
    }
    Sys = Live != None ? Live.WatchSystem(TRUE) : 0;
    if (Sys == 0)
    {
        SetTripReturn(FALSE, Live == None ? "no live object" : ("trip state " $ Live.TripState()
            $ ": no system view to take"));
        return;
    }
    if (GalaxyCam.m_bPaused || GalaxyCam.m_fZoomTime != 0.0)
    {
        TripReturnTime += DeltaTime;
        if (TripReturnTime > SpotTimeout)
        {
            SetTripReturn(FALSE, "fail open: the map did not settle in " $ SpotTimeout $ " s");
        }
        return;
    }
    Opened = GalaxyCam.m_nCurrentState;
    if (Opened == 3 && GalaxyCam.m_nActiveWorld / 100 == Sys / 100)
    {
        SetTripReturn(FALSE, "the map is at system view of " $ Sys $ " already");
        return;
    }
    if (Opened != 4)
    {
        Why = "the map is at level " $ Opened;
    }
    else if (GalaxyCam.m_nActiveWorld / 100 != Sys / 100)
    {
        Why = "the map shows " $ GalaxyCam.m_nActiveWorld $ ", the trip is in " $ Sys;
    }
    else if (Handler.m_bWaitingForMsgBox)
    {
        Why = "a message box is open";
    }
    else if (Trip != ERelayTrip.RT_None)
    {
        Why = "a relay trip runs";
    }
    if (Why != "")
    {
        SetTripReturn(FALSE, "fail open: " $ Why);
        return;
    }
    if (Live.WatchSystem() == 0)
    {
        // Not flying with a pose yet: planet view stays until it does. A departure waits as long as it departs (the
        // settled map lets it get under way, and the planner's end, then DepartTimeout, end it: the trip parks or ends, above); a
        // trip held or with no pose waits SpotTimeout at most, then fails open.
        if (Live.TripState() != 1)
        {
            TripReturnTime += DeltaTime;
            if (TripReturnTime > SpotTimeout)
            {
                SetTripReturn(FALSE, "fail open: trip state " $ Live.TripState() $ ", not under way with a pose in "
                    $ SpotTimeout $ " s");
            }
        }
        return;
    }
    if (!LeavePlanetView(DeltaTime))
    {
        // As KeptFail: the map stays at the level the cut reached, the ship hidden until the code for that level shows it.
        TakeKeptRing();
        if (Ship != None)
        {
            Ship.SetHidden(TRUE);
        }
        UpdateLocationMarker(GalaxyCam.m_nCurrentState);
        SetTripReturn(FALSE, "fail open: planet view did not end: level " $ GalaxyCam.m_nCurrentState $ ", zoom "
            $ GalaxyCam.m_fZoomTime);
        return;
    }
    TakeKeptRing();
    UpdateLocationMarker(GalaxyCam.m_nCurrentState);
    HostTick = 0;
    HostActor = None;
    LiveMailbox(Mode, TRUE);
    Live.MapMoved();
    SetTripReturn(FALSE, "planet view of " $ GalaxyCam.m_nActiveWorld $ " -> system view of " $ Sys $ " after "
        $ TripReturnTime $ " s, the trip " $ (Live.OwnsMap() ? "owns the map" : "does not own the map"));
}

// A live trip parked while the open map did not show it, and the map is settled where it can: the park becomes the kept
// spot, and the kept spot's own return puts the ship there in this tick, before the tick's edge, as at an opening with a
// park. An entry at the system's edge gives way. Nothing the player did before this moves the park (bShipMoved).
public function GoToPark(float DeltaTime)
{
    Live.bParkAway = FALSE;
    if (!NoteParkedSpot("a park the open map did not show"))
    {
        return;
    }
    bShipMoved = FALSE;
    if (Ship != None)
    {
        Ship.SetHidden(TRUE);
    }
    SetEdge(EEdge.EG_Off, "the ship goes to a parked live trip's spot");
    ArmKeptSpot();
    UpdateKeptSpot(DeltaTime);
}

// The map paused or closed. A Kismet pause keeps the return due (the same panel: the first settled tick after its
// Resume cuts, SpotTimeout still bounds the wait); a close drops it.
public function TripReturnInactive()
{
    SetTripVeil(FALSE, "the map is not active");
    if (bTripReturn && !PanelLive(OpenPanel))
    {
        SetTripReturn(FALSE, "the map closed before the return");
    }
}


// ---- live travel, plan mode (design 4, 7.2, 7.6; lead decisions D10-D12) ---------------------------------------------

// Plan mode's facts for the live object (GalaxyMapNormandyLiveBase), at the start of the tick (LiveMailbox) and again
// just before PlanTick, with this tick's camera and handler (None: the map is closed or under a Kismet pause).
public function LivePlanFacts(BioCameraBehaviorGalaxy Cam, BioSFHandler_GalaxyMap H)
{
    local BioSFPanel Panel;

    Panel = None;
    if (Cam != None && H != None && PanelLive(H.oPanel))
    {
        Panel = H.oPanel;
    }
    Live.MapPanel = Panel;
    Live.MapHandler = Panel != None ? H : None;
    Live.bSinkProven = Panel != None && bSinkProven && SinkPanel == Panel && Sink != None;
    // A controller layout change in the movie can precede the panel's device flag.
    // The prompts and both sets of mouse buttons must never share the bottom row.
    Live.bPadInput = Panel != None && (Panel.bUsingGamepad || Panel.GetVariableBool("_root.xControllerMC._visible"));
    Live.bPointerLive = Panel != None && bPointerEngaged;
    Live.PlanBlock = PlanBlockWhy(Cam, H);
}

// Why plan mode cannot open now (Live.PlanBlock), "" when it can: planning starts in the Normandy's own system or cluster, on a settled map with the director's sink, after the normal departure from a dock,
// with nothing of the director's own travel under way. The map's panel must have the focus, but for the game's own
// saving notice, which takes it for a moment while the game saves (GameSaving): plan mode stays offered under it, so
// the Destinations button and the Y label do not blink at each autosave. Any other panel still blocks then: a focus panel that
// is neither the map's nor the notice's (CurrentGame.m_CurrentSaveMessageBox). A moment with no focus panel, or a
// notice the game does not name, counts as the notice's.
public function string PlanBlockWhy(BioCameraBehaviorGalaxy Cam, BioSFHandler_GalaxyMap H)
{
    local BioPlayerController PC;
    local BioSFManager Manager;
    local int World;
    local string Docked;

    if (Cam == None || H == None || H.oPanel == None || !PanelLive(H.oPanel))
    {
        return "no live map";
    }
    if (bVanillaOpening)
    {
        return "vanilla map in this opening";
    }
    if (!bSinkProven || SinkPanel != H.oPanel || Sink == None)
    {
        return "no sink in this map";
    }
    if (Cam.m_nCurrentState != 3 && Cam.m_nCurrentState != 2)
    {
        return "level " $ Cam.m_nCurrentState $ " (start planning in system or cluster view)";
    }
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (Cam.m_nActiveWorld / 100 != World / 100 || (Cam.m_nCurrentState == 2
        && (Cam != GalaxyCam || ViewedCluster() != World / 10000)) || Cam.m_pCenterObject == None)
    {
        return "the map shows " $ Cam.m_nActiveWorld $ ", the Normandy is in " $ World
            $ " (start planning from the ship)";
    }
    Docked = Live != None ? Live.DockedWhy() : "";
    if (Docked != "")
    {
        return Docked;
    }
    if (Live != None && Live.bArrivalBusy)
    {
        return "a system arrival is running";
    }
    if (Live != None && Live.TravelLock != "")
    {
        return "travel locked: " $ Live.TravelLock;
    }
    if (Cam.m_fZoomTime != 0.0 || Cam.m_bPaused)
    {
        return "the map is zooming or paused";
    }
    if (H.m_bWaitingForMsgBox)
    {
        return "a message box is up";
    }
    PC = BioPlayerController(GetALocalPlayerController());
    Manager = PC != None ? PC.GetScaleFormManager() : None;
    if (Manager == None || (Manager.m_FocusPanel != H.oPanel && (!GameSaving() || (Manager.m_FocusPanel != None
        && BioWorldInfo(WorldInfo).CurrentGame.m_CurrentSaveMessageBox != None
        && BioWorldInfo(WorldInfo).CurrentGame.m_CurrentSaveMessageBox.oPanel != None
        && Manager.m_FocusPanel != BioWorldInfo(WorldInfo).CurrentGame.m_CurrentSaveMessageBox.oPanel))))
    {
        return "another panel has the focus";
    }
    if (Trip != ERelayTrip.RT_None)
    {
        return "a relay trip runs";
    }
    if (Edge == EEdge.EG_Building || Edge == EEdge.EG_Leaving || Edge == EEdge.EG_Entering || Edge == EEdge.EG_Landing)
    {
        return "the edge is " $ GetEnum(Enum'EEdge', Edge);
    }
    if (KeptSpot == EKeptSpot.KS_Waiting || KeptSpot == EKeptSpot.KS_Placed)
    {
        return "the kept spot is being put back";
    }
    if (Ship == None || Ship.bHidden)
    {
        return "the ship is not shown";
    }
    if (Cam.m_nCurrentState == 3 && !Live.bShipSpot)
    {
        return "waiting for the ship position";
    }
    if (bLiveWatched)
    {
        return "a live trip shows on the map";
    }
    return "";
}

public function bool DestinationsAvailable()
{
    return Live != None && Live.PlanBlock == "" && !AutomationBlocked() && GalaxyCam != None
        && (GalaxyCam.m_nCurrentState == 2 || GalaxyCam.m_nCurrentState == 3) && GalaxyCam.m_fZoomTime == 0.0;
}

// The director's own part of each way into and out of plan mode (design 7.2): a parked trip follows the ship on the way
// in, so the route starts where the ship is (a tick takes one sink command, so the first mark comes later); the ring goes
// back on the ship, so the ship's flight starts from rest when plan mode ends, and the camera eases back to the ship. The
// ring's look, the cursor's speed, the edge and the kept spot follow PlanOn and AutomationBlocked in the same tick; the
// gate follows in UpdateGate, right after.
public function TrackPlan()
{
    local int State;

    State = Live != None ? Live.PlanState() : 0;
    if (State == PlanSeen)
    {
        return;
    }
    if (PlanSeen == 0 || State == 0)
    {
        bPlanSelectHeld = FALSE;
    }
    if (Live != None && GalaxyCam != None && Ship != None && GalaxyCam.m_pCenterObject != None)
    {
        if (PlanSeen == 0 && GalaxyCam.m_nCurrentState == 2)
        {
            PlanClusterPoint = Ship.Location - GalaxyCam.m_pCenterObject.Location;
            PlanClusterFacing = Ship.Rotation;
        }
        else if (State == 0 && !Live.IsBusy())
        {
            if (GalaxyCam.m_nCurrentState == 3)
            {
                ReturnToPlanOrigin();
            }
            else if (GalaxyCam.m_nCurrentState == 2 && Live.PlanOriginLevel == 2)
            {
                Ship.SetLocation(GalaxyCam.m_pCenterObject.Location + PlanClusterPoint);
                Ship.SetRotation(PlanClusterFacing);
                Ship.SetHidden(FALSE);
            }
        }
    }
    if (PlanSeen == 0)
    {
        LiveNoteShip(0, "plan mode opened");
        PlanHandBack("plan mode is on: the game's ring shown on the ship at the game's cursor speed, the ship holds its "
            $ "spot with its engines idle, no edge, the kept spot stays as it is, gate G_Plan");
    }
    else if (State == 0)
    {
        PlanHandBack("plan mode is off: the ring back on the ship and hidden, the flight's cursor speed, the gate, the "
            $ "edge and the kept spot as before");
    }
    else if (State == 3)
    {
        // The trip's watch (LiveWatchTick) then eases the framing point from the ship's spot, in this opening.
        WatchPanel = Handler != None ? Handler.oPanel : None;
        PlanHandBack("a course is set: the ring back on the ship, the camera eases there while the trip departs");
    }
    PlanSeen = State;
}

public function ReturnToPlanOrigin()
{
    local Vector X;
    local Vector Y;
    local Vector Z;
    local Rotator Facing;

    if (Ring == None)
    {
        return;
    }
    PlaneAxes(X, Y, Z);
    Ship.SetLocation(LivePlanePoint(GalaxyCam.m_pCenterObject.Location, Live.PlanOriginPoint, Z));
    Facing.Yaw = Live.PlanOriginYaw + YawOffset;
    Ship.SetRotation(Facing);
    Ship.SetHidden(FALSE);
}

public function PlanHandBack(string Why)
{
    if (Ring != None && Ship != None && !Ship.bHidden)
    {
        Ring.SetLocation(Ship.Location);
        LastShipLocation = Ship.Location;
    }
    bHeadingSet = FALSE;
    FlySpeed = 0.0;
    LogInternal("Plan: " $ Why, 'GalaxyMapNormandy');
}

// Plan mode at all three map levels (design 4.3): the ring shown and moved by the stick at the game's own speed, or by
// dragging with the left mouse button. A short click positions the ring or zooms in.
// The centre button shares the controller's action. The ship holds its spot, its engines idle, no flight sound.
public function PlanFlightTick(float DeltaTime, float Scale)
{
    if (bMousePointer)
    {
        UpdatePointer(DeltaTime);
    }
    else
    {
        HideEnterButton(TRUE);
        LimitMouse(DeltaTime);
    }
    // After the pointer and LimitMouse, which write or clear the handler's m_fCursorDelta: the arrows' stick wins.
    PlanArrowTick();
    Ship.SetDrawScale(Scale * Ring.DrawScale / 1.5);
    if (Live.PlanElsewhere || GalaxyCam.m_nCurrentState != 3)
    {
        Ship.SetHidden(TRUE);
    }
    else if (Ship.bHidden)
    {
        ReturnToPlanOrigin();
    }
    LastState = GalaxyCam.m_nCurrentState;
    LastSpeed = 0.0;
    StopFlying();
    UpdateEngines(DeltaTime);
}

// The arrows' stick in plan mode (design 4: "Move the ring: arrows"): each held direction a full deflection, a diagonal
// no faster than one (Normal), ArrowStick times it, written into the handler's m_fCursorDelta as the mouse's virtual
// stick is (UpdatePointer), so the game's own control moves the ring at its own speed (the movement scalar is the
// game's in plan mode). The handler clears m_fCursorDelta once the camera has moved the cursor by it, so nothing stays
// after a release. Opposite keys cancel.
public function PlanArrowTick()
{
    local Vector Stick;

    if (ArrowKeys == 0 || Handler == None)
    {
        return;
    }
    if ((ArrowKeys & 1) != 0)
    {
        Stick.Y += 1.0;
    }
    if ((ArrowKeys & 2) != 0)
    {
        Stick.Y -= 1.0;
    }
    if ((ArrowKeys & 4) != 0)
    {
        Stick.X -= 1.0;
    }
    if ((ArrowKeys & 8) != 0)
    {
        Stick.X += 1.0;
    }
    if (VSize(Stick) <= 0.0)
    {
        return;
    }
    Stick = Normal(Stick) * ArrowStick;
    Handler.m_fCursorDeltaX = Stick.X;
    Handler.m_fCursorDeltaY = Stick.Y;
}

// A press (bDown) or release of one arrow direction (Bit 1 up, 2 down, 4 left, 8 right), from the sink's
// HandleInputEvent, before the movie gets the key. The GUI repeats a held key's press, which changes nothing here.
public function NoteArrowKey(int Bit, bool bDown)
{
    if (bDown)
    {
        SetArrowKeys(ArrowKeys | Bit, "");
    }
    else
    {
        SetArrowKeys(ArrowKeys & (15 - Bit), "");
    }
}

// The only writer of ArrowKeys. A change from none held or to none held logs one line ("Plan: arrow keys ...") in plan
// mode, and on a way out that drops them (Why), so arrows used outside plan mode, where they move nothing, stay quiet.
public function SetArrowKeys(int NewKeys, string Why)
{
    local int OldKeys;

    NewKeys = NewKeys & 15;
    if (NewKeys == ArrowKeys)
    {
        return;
    }
    OldKeys = ArrowKeys;
    ArrowKeys = NewKeys;
    if ((OldKeys == 0 || NewKeys == 0) && (Why != "" || PlanOn()))
    {
        LogInternal("Plan: arrow keys " $ OldKeys $ " -> " $ NewKeys $ (Why != "" ? (" (" $ Why $ ")") : "")
            $ (PlanOn() ? ", plan mode on" : ", plan mode off"), 'GalaxyMapNormandy');
    }
}

// Each active tick with the map's panel up (MapTick, after NoteOpening): another panel or a message box on top takes the
// keys, and their releases with them, so the keys held go.
public function TrackArrowKeys()
{
    local BioPlayerController PC;

    if (ArrowKeys == 0 && !bPlanSelectHeld)
    {
        return;
    }
    PC = BioPlayerController(GetALocalPlayerController());
    if (PC == None || !GalaxyPanelHasFocus(PC))
    {
        SetArrowKeys(0, "the map's panel lost the focus");
        bPlanSelectHeld = FALSE;
    }
}

// Y and the movie's copy of Scan for a click on an unscanned planet.
public function PlanToggle()
{
    local Actor Selected;
    local bool bClick;

    bClick = bToggleFromClick;
    bToggleFromClick = FALSE;
    // A trip on the map (gate G_Trip): the selection is wherever the framing point passes, never the player's, so Y
    // scans nothing; the trip view consumes it.
    if (Live != None && Live.TripViewState() != 0)
    {
        Live.TakeCommand(SinkPlanToggle);
        return;
    }
    Selected = GalaxyCam != None ? GalaxyCam.m_pSelectedObject : None;
    if (!PlanOn() && GalaxyCam != None && GalaxyCam.m_nCurrentState == 3 && Selected != None
        && Selected.bHidden && !Selected.bDeleteMe && Handler != None)
    {
        SendMovieCommand(Handler.oPanel, VanillaScan());
        LogInternal("Plan: " $ (bClick ? "a click" : "Y") $ " on an unscanned object with plan mode off: the game's "
            $ "own Scan sent", 'GalaxyMapNormandy');
        return;
    }
    if (bClick)
    {
        LogInternal("Plan: a click sent Scan with no unscanned object selected: nothing done", 'GalaxyMapNormandy');
        return;
    }
    if (Live == None)
    {
        LogInternal("Plan: Y with no live object: nothing done", 'GalaxyMapNormandy');
        return;
    }
    Live.TakeCommand(SinkPlanToggle);
    PlanClick();
}

// The left button in the action row always switches modes, even over something
// unscanned. Click only when the mode actually changed.
public function PlanButtonClick()
{
    if (Live == None)
    {
        return;
    }
    Live.TakeCommand(SinkPlanToggle);
    PlanClick();
}

// The click of a plan mode command that did what the player asked (Live.bCommandActed, set by the live code's
// TakeCommand just before); nothing for a refusal.
public function PlanClick()
{
    if (Live != None && Live.bCommandActed && Handler != None)
    {
        Handler.PlayGuiSoundString(ButtonClickSound);
    }
}

// The arrow tip in screen pixels against one of the side buttons in stage units.
public function bool PointerOnPlanButton(int I, Canvas C, float PointerX, float PointerY)
{
    local float Scale;
    local float StageX;
    local float StageY;
    local float Left;
    local float Top;
    local float Width;
    local float Height;

    if (Live == None || !Live.PlanButtonRect(I, Left, Top, Width, Height))
    {
        return FALSE;
    }
    Scale = FMin(float(C.SizeX) / StageWidth, float(C.SizeY) / StageHeight);
    if (Scale <= 0.0)
    {
        return FALSE;
    }
    StageX = (PointerX - (float(C.SizeX) - StageWidth * Scale) / 2.0) / Scale;
    StageY = (PointerY - (float(C.SizeY) - StageHeight * Scale) / 2.0) / Scale;
    return StageX >= Left && StageX <= Left + Width && StageY >= Top && StageY <= Top + Height;
}

// P opens planning in the ship's system or cluster, then follows the preview through all three
// levels so the same key can cancel it. Cleanup and Destroyed restore the binding.
public function UpdatePlanKey()
{
    local BioPlayerController PC;
    local int World;

    PC = BioPlayerController(GetALocalPlayerController());
    World = BioWorldInfo(WorldInfo).GetGlobalVariables().GetInt(13);
    if (!(Live != None && PC != None && bSinkProven && Sink != None && SinkPanel == Handler.oPanel && !bVanillaOpening
        && GalaxyPanelHasFocus(PC) && GalaxyCam.m_nActiveWorld / 100 == World / 100
        && (GalaxyCam.m_nCurrentState == 3 || GalaxyCam.m_nCurrentState == 2 || (PlanOn() && GalaxyCam.m_nCurrentState == 1))))
    {
        RestorePlanKey("plan mode cannot be used here");
    }
    else if (!PlanOn() && Live.IsBusy())
    {
        RestorePlanKey("a live trip runs");
    }
    else if (!PlanOn() && !DestinationsAvailable())
    {
        RestorePlanKey(Live.PlanBlock == "" ? "Destinations is unavailable" : ("plan mode cannot open: " $ Live.PlanBlock));
    }
    else
    {
        TakePlanKey(PC);
    }
}

// The sink recognizes P without sending a Scan press to the movie.
public function TakePlanKey(BioPlayerController PC)
{
    local BioPlayerInput Input;
    local int Idx;

    Input = BioPlayerInput(PC.PlayerInput);
    if (bPlanKeyTaken && PlanKeyInput != Input)
    {
        RestorePlanKey("the input object changed");
    }
    if (Input == None)
    {
        return;
    }
    Idx = Input.StaticPCBinds.Find('Name', PlanKeyName);
    if (bPlanKeyTaken && Idx >= 0 && Input.StaticPCBinds[Idx].Command == PlanKeyCommand)
    {
        return;
    }
    bPlanKeyTaken = FALSE;
    if (Idx != -1)
    {
        if (PlanKeyInput != Input)
        {
            PlanKeyInput = Input;
            LogInternal("Plan: the key " $ PlanKeyName $ " already has a GUI row ('" $ Input.StaticPCBinds[Idx].Command
                $ "'): use Y or the Destinations button", 'GalaxyMapNormandy');
        }
        return;
    }
    Idx = Input.StaticPCBinds.Length;
    Input.StaticPCBinds.Length = Idx + 1;
    Input.StaticPCBinds[Idx].Name = PlanKeyName;
    Input.StaticPCBinds[Idx].Command = PlanKeyCommand;
    PlanKeyInput = Input;
    bPlanKeyTaken = TRUE;
    LogInternal("Plan: key " $ PlanKeyName $ " row added at StaticPCBinds[" $ Idx $ "]", 'GalaxyMapNormandy');
}

// Our row goes (only ours: the name and the command both match).
public function RestorePlanKey(string Why)
{
    local int Idx;

    if (bPlanKeyTaken && PlanKeyInput != None)
    {
        for (Idx = 0; Idx < PlanKeyInput.StaticPCBinds.Length; Idx++)
        {
            if (PlanKeyInput.StaticPCBinds[Idx].Name == PlanKeyName
                && PlanKeyInput.StaticPCBinds[Idx].Command == PlanKeyCommand)
            {
                PlanKeyInput.StaticPCBinds.Remove(Idx, 1);
                break;
            }
        }
        LogInternal("Plan: key " $ PlanKeyName $ " row removed (" $ Why $ ")", 'GalaxyMapNormandy');
    }
    PlanKeyInput = None;
    bPlanKeyTaken = FALSE;
}

// The Trip pace setting (IntStat 170, GalaxyMapNormandySettings.GetPacePercent: a step, or 0 for none) to the live
// object, whenever it differs from the last one given: a LiveDebugPace holds until the setting changes.
public function ApplyPace()
{
    local int Stored;

    if (Live == None)
    {
        return;
    }
    Stored = Class'GalaxyMapNormandySettings'.static.GetPacePercent();
    if (Stored == PaceApplied)
    {
        return;
    }
    PaceApplied = Stored;
    // The setting's step, or its default (GalaxyMapNormandySettings.TripPaceDefault, D5's one home) when none is chosen.
    Live.SetPacePercent(Class'GalaxyMapNormandySettings'.static.GetShownPercent(
        Class'GalaxyMapNormandySettings'.default.TripPaceId));
    LogInternal("Live: the Trip pace setting is " $ (Stored > 0 ? (Stored $ " %") : ("not set (the default, "
        $ Class'GalaxyMapNormandySettings'.default.TripPaceDefault $ " %)")) $ ": pace " $ Live.PacePercent()
        $ " % for the next plan", 'GalaxyMapNormandy');
}

// ---- live travel, debug (D11: live_call; every answer is also in the log's "Live:" lines) ----------------------------

public function bool LiveReady()
{
    if (Live == None && (LiveLink == ELiveLink.LK_None || LiveLink == ELiveLink.LK_Released))
    {
        LiveStartup("a debug call");
    }
    return Live != None;
}

public function string LiveNotReady()
{
    return "no live object (link " $ GetEnum(Enum'ELiveLink', LiveLink) $ ")";
}

// A plan from the ship's spot to world code DestCode of the ship's system (its system code: a spot by the star).
public function string LiveDebugPlan(int DestCode)
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.RequestPlan(DestCode);
}

// Set Course on the ready plan.
public function string LiveDebugGo()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.SetCourse("LiveDebugGo");
}

// Stop Here: the trip eases to a stop and parks.
public function string LiveDebugStop()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.StopTrip(FALSE, "LiveDebugStop");
}

// The trip (or a plan) ended at once: int 769 back to 0.
public function string LiveDebugEnd()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.StopTrip(TRUE, "LiveDebugEnd");
}

// Plan mode's hold (LT_Held) on or off, as plan mode will set it.
public function string LiveDebugHold(bool bHold)
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.HoldTrip(bHold, "LiveDebugHold");
}

public function string LiveDebugStatus()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return "link " $ GetEnum(Enum'ELiveLink', LiveLink) $ " " $ PathName(Live) $ ", watched " $ bLiveWatched
        $ ", automation blocked " $ AutomationBlocked() $ "; " $ Live.StatusText();
}

// The pace of the next plan, in % (50 to 200, then steps of 25 to 1200); 0 or less: the Trip pace setting again (its default when none is chosen).
public function string LiveDebugPace(int Percent)
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    if (Percent <= 0)
    {
        Percent = Class'GalaxyMapNormandySettings'.static.GetShownPercent(Class'GalaxyMapNormandySettings'.default.TripPaceId);
    }
    Live.SetPacePercent(Percent);
    return "pace " $ Live.PacePercent() $ " % for the next plan";
}

// Test calls for switching modes, previewing a world (0 takes the current selection), Travel and Zoom Out.
public function string LiveDebugPlanToggle()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.PlanDebug(SinkPlanToggle, 0);
}

public function string LiveDebugMark(int World)
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.PlanDebug(SinkPlanMark, World);
}

public function string LiveDebugConfirm()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.PlanDebug(SinkPlanCourse, 0);
}

public function string LiveDebugPlanBack()
{
    if (!LiveReady())
    {
        return LiveNotReady();
    }
    return Live.PlanDebug(SinkPlanBack, 0);
}

defaultproperties
{
    LiveClassPath = "GalaxyMapNormandy_NOR10.GalaxyMapNormandyLiveTravel.GalaxyMapNormandyLive"
    PaceApplied = -1
    PlanKeyName = 'P'
    PlanKeyCommand = "GuiKey BIOGUI_EVENT_BUTTON_Y_RELEASE | GuiKey BIOGUI_EVENT_BUTTON_Y_RELEASE"
    SinkPlanKey = 19
    SinkPlanToggle = 14
    SinkPlanMark = 15
    SinkPlanBack = 16
    SinkPlanCourse = 18
    ButtonClickSound = "MainMenuChangeOption"
    ArrowStick = 1.0
    LiveClassFallbackPath = "GalaxyMapNormandy_Live.GalaxyMapNormandyLiveTravel.GalaxyMapNormandyLive"
    BackCloseLabel = "$136915"
    BackVanillaLabel = "$136914"
    PadCancelLabel = "$168246"
    PadXRepairsMax = 5
    RelayClassPath = "GalaxyMapNormandy_NOR10.GalaxyMapNormandyMassRelay.GalaxyMapNormandyRelay"
    LinesClassPath = "GalaxyMapNormandy_NOR10.GalaxyMapNormandyMissions.GalaxyMapNormandyMissionLines"
    PadARepairsMax = 5
    ShipScale = 0.06
    SystemShipScale = 0.0375
    ChaseSpeed = 10.0
    TurnSpeed = 6.0
    SystemChaseSpeed = 10.0
    SystemTurnSpeed = 12.0
    ClusterMaxSpeed = 1300.0
    SystemMaxSpeed = 250.0
    ClusterFlightSpeed = 0.5625
    SystemFlightSpeed = 0.75
    YawOffset = -16384
    MoveSpeedStart = 20.0
    MoveSpeedStop = 10.0
    StopDelay = 0.15
    RestBeforeSound = 0.0
    LoopFadeIn = 0.15
    LoopFadeOut = 0.5
    FullSpeed = 550.0
    LoopPitchMin = 0.95
    LoopPitchMax = 1.1
    LoopVolumeMin = 0.75
    LoopVolumeMax = 1.0
    bLoopRestart = TRUE
    LoopRestartTime = 2.2
    LoopCrossfade = 0.3
    LoopCurve = 0
    SystemFullSpeed = 0.0
    FlightSystemFullSpeed = 120.0
    WhooshClusterPitch = 1.0
    WhooshSystemPitch = 1.0
    WhooshClusterVolume = 1.0
    WhooshSystemVolume = 1.0
    FlightVolumeScale = 1.0
    Loop2PitchMin = 1.0
    Loop2PitchMax = 1.0
    Loop2VolumeMin = 1.0
    Loop2VolumeMax = 1.0
    FlightSound = 5
    LoadedFlightSound = -1
    bHideRing = TRUE
    ShipGlow = {R = 1.5, G = 1.5, B = 1.65, A = 1.0}
    ShipLightBrightness = 1.0
    bEngineTrails = TRUE
    EngineNozzles = ({X = 19.3, Y = -166.0, Z = 48.1}, {X = -19.3, Y = -166.0, Z = 48.1}, {X = 38.4, Y = -166.0, Z = 35.9}, {X = -38.4, Y = -166.0, Z = 35.9})
    EngineTrailRotation = {Pitch = 0, Yaw = 16384, Roll = 0}
    EngineTrailScale = 1.5
    EngineTrailLength = 1.0
    EngineGlowRest = 1.0
    EngineGlowFlight = 12.0
    EngineRiseTime = 0.3
    EngineFallTime = 0.6
    bLimitMouse = TRUE
    MouseScale = 0.4
    MouseMaxRate = 480.0
    bMousePointer = TRUE
    bTakeLeftButton = TRUE
    PointerGain = 1.0
    PointerSignX = 1.0
    PointerSignY = -1.0
    PointerSize = 24.0
    PointerMargin = 8.0
    PointerFill = {R = 255, G = 255, B = 255, A = 255}
    PointerOutline = {R = 0, G = 0, B = 0, A = 255}
    FlyClusterSpeed = 150.0
    FlySystemSpeed = 105.0
    FlyAccelTime = 0.35
    FlyDecelTime = 0.5
    FlyTurnRate = 440.0
    FlyTurnSpeedMin = 0.6
    bVirtualStick = TRUE
    StickRadius = 150.0
    MouseStickCluster = 1.75
    MouseStickSystem = 0.85
    ClickTime = 0.25
    bEnterButton = TRUE
    ButtonCentreX = 640.0
    ButtonY = 655.1
    ButtonDepth = 999000
    ButtonLabelRoom = 135.0
    ButtonMaxWiden = 1.25
    ButtonAttachTries = 3
    ButtonAttachDelay = 1.0
    ButtonShrinkTime = 1.0
    ButtonHoverSound = "PCMouseHover"
    RefuseSound = "GuiError"
    OrbitLabel = "Enter Orbit"
    SystemLabel = "Enter System"
    ScanLabel = "Scan"
    ButtonSymbol = "backAnim"
    ButtonName = "gmnEnter"
    ButtonArtLeft = -188.0
    ButtonArtTop = 1.2
    ButtonArtWidth = 187.8
    ButtonArtHeight = 26.9
    ButtonYScale = 103.0
    ButtonFieldMid = 55.75
    ButtonFieldScale = 107.2
    ButtonMouseOffFrame = 20
    ButtonFadeBackFrames = (6, 4, 3, 3, 2, 2, 1, 1)
    StageWidth = 1280.0
    StageHeight = 720.0
    bClusterJump = TRUE
    ClusterHosts = (0, 1, 0, 1, 0, 0, 0, 1, 1, 7, 1, 3, 1, 1, 4, 5, 2, 2, 1, 1, 1, 1)
    JumpSentTimeout = 2.0
    RelayBearings = (0, 0, 0, 20, 0, 0, 0, 18, 0, 0, 0, 359, 0, 0, 0, 8, 0, 0, 0, 358, 330, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 333, 2, 353, 0, 0, 357, 0, 0, 358)
    RelayOrbitShares = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.153, 0.0, 1.139, 0.0, 1.21, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.101, 1.237, 1.099, 1.138, 0.0, 0.0, 1.099, 0.0, 0.0, 1.1)
    RelayOrbitShare = 1.15
    RelayTurnLimit = 45
    RelayClearMargin = 2.0
    bRelayCircle = TRUE
    bRelayCircleInNebula = FALSE
    RelayCircleWidthShare = 3.0
    RelayCircleIntensity = 1.0
    RelayCircleLitIntensity = 10.0
    HoverRadius = 32.0
    ParkDistance = 51.2
    ParkStep = 12.8
    ParkEdgeMargin = 0.25
    ParkSwingStep = 15
    ParkSwingShare = 1.1
    ParkSide = 1.0
    RelayYaw = -12800
    TripTimeout = 6.0
    RiseMode = 0
    RiseChainAt = 0.05
    DiveClusterTime = 0.3
    bHoldClusterEvent = TRUE
    DiveMode = 1
    DiveChainAt = 0.05
    DiveSystemTime = 0.5
    DiveSystemReach = 2.0
    DiveStarClear = 0.11
    DiveReachMin = 0.25
    LandTolerance = 2.0
    bRelayInDive = TRUE
    GalaxyMapPath = "BIOA_NOR10_03_DSG.TheWorld.PersistentLevel.Main_Sequence.GalaxyMap."
    SinkRelayPress = 10
    SinkGalaxyBack = 11
    SinkClusterPick = 12
    SinkBackClose = 13
    SinkSelfTestCommand = 99
    RelayLabel = "Plot Mass Relay Jump"
    bSystemEdge = TRUE
    EdgeShare = 1.5
    EdgeReach = 1.6
    EntryShare = 1.25
    EntryRelayShare = 1.25
    ArrowScale = 0.35
    EdgeWidthShare = 3.0
    EdgeColour = {R = 0.0, G = 1.0, B = 0.0, A = 1.0}
    EdgeLeaveTimeout = 3.0
    EntryTimeout = 6.0
    bRememberSpot = TRUE
    bSpotFromPlanetView = TRUE
    SpotTimeout = 2.0
    bAutoSave = TRUE
    bAutoSaveOnMap = TRUE
    AutoSaveNotice = TRUE
    AutoSaveSettle = 0.5
    AutoSaveCloseDelay = 0.5
    AutoSaveCloseTimeout = 6.0
    AutoSaveCloseLag = 0.5
    CloseStreamOpPath = "BIOA_NOR10_03_DSG.TheWorld.PersistentLevel.Main_Sequence.GalaxyMap.BioSeqAct_SetStreamingState_2"
    bUndockOnZoomOut = TRUE
    Docks = ({World = 10101, MapName = "BIOA_STA00", DepartureLevel = "BIOA_STA30_02_CIN", LeaveConditional = 1187}, {World = 80101, MapName = "BIOA_ICE00", DepartureLevel = "BIOA_ICE20_01leave_DSG", LeaveConditional = 1189}, {World = 110101, MapName = "BIOA_WAR00", DepartureLevel = "BIOA_WAR20_01_CIN", LeaveConditional = 1188})
    DockedConditional = 1042
    LockdownConditional = 791
    UndockSentTimeout = 2.0
    UndockRetryInterval = 0.1
    UndockAwayLogTime = 60.0
    UndockScenePath = "BIOA_NOR10_03_DSG.TheWorld.PersistentLevel.Main_Sequence.GalaxyMap.UndockingScene."
    UndockRow = -1
    TripVeilSeconds = 0.3
    EdgeExitMode = 1
    EntryTurnStep = 1820
    bEntryAim = TRUE
    EntrySystemReach = 2.0
    EntryStarClear = 0.15
    EntryReachMin = 0.25
    ArrowMeshPath = "GalaxyMapNormandy_SFX.GMN_ExitArrow"
    CircleTemplateTag = 'PlanetCircleTemplate'
    EdgeRelayArrow = -1
    ShownKeyFarthestAt = -1
    TravelScenePath = "BIOA_NOR10_03_DSG.TheWorld.PersistentLevel.Main_Sequence.GalaxyMap.TravelScene."
    ButtonWiden = 1.0
    SpeedScale = 1.0
    TickGroup = ETickingGroup.TG_PostAsyncWork
}
