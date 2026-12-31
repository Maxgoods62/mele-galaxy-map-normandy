Class GalaxyMapNormandySettings extends Object
    abstract;

// The player's choices from the Galaxy Map Normandy page of LE1CP's Mod Settings Menu (pause wheel, Mod Settings). They
// live in the gamer profile's IntStats list (saved in Save\ME1\PROFILE\GamerProfile.pcsav), so one choice holds for
// every career and save. LE1CP keeps its FOV there, in slot 0; this mod uses slots 100 to 112, far from the low slots
// LE1CP would take next. Each value of slots 100 to 107 is a percent of the director's default; 0 or no slot means 100.
// Slot 109, the flight sound volume, holds its percent plus 1 so that 0 % can be stored (the Sound Settings mod stores
// its volumes the same way): read and write it through GetShownPercent and SetShownPercent. Slot 108 turns the mass
// relay cinematic off when it holds 1; 0 or no slot means on (IsRelayMovieOn, SetRelayMovie). Slot 111 turns the
// mission lines under the names on the map on only when it holds exactly 1; 0, no slot or any other value means off,
// the default (IsMissionLinesOn, SetMissionLines). Slot 110 holds the mass relay's size in percent; only 50 to 200 in
// steps of 25 counts, anything else reads as 100 (GetShownPercent), so a value another mod left in that slot cannot
// size the relay. Slot 112 turns the mod's autosaves off only when it holds exactly 1; 0, no slot or any other value
// means on, the default (IsMapAutoSaveOn, SetMapAutoSave). Slot 170 (live travel) holds the Trip pace in percent; only
// its steps (PaceSteps: 75, 100 to 275 by 25, then 400 to 1200 by 200; over 100: GalaxyMapNormandyLive's fast trips)
// count, anything else reads as no choice (GetPacePercent 0) and means TripPaceDefault, which GetShownPercent gives,
// the menu marks "(default)" and the director hands the live code. TripPaceDefault (100) is set here and nowhere else;
// keep it one of PaceSteps, or the menu shows no current step while none is chosen.
// Compiled into the startup package for the director, and copied into the menu package for its pages.

var int ClusterSpeedId;
var int ClusterTurnId;
var int ClusterResponseId;
var int ClusterSizeId;
var int SystemSpeedId;
var int SystemTurnId;
var int SystemResponseId;
var int SystemSizeId;
var int FlightVolumeId;
var int RelayMovieId;
var int MissionLinesId;
var int RelaySizeId;
var int MapAutoSaveId;
var int TripPaceId;
var array<int> PaceSteps;
var int TripPaceDefault;

// Better Normandy Cockpit is installed, in a version that shows live travel's flights: its director's class has this
// empty function. The class loads at boot, so the answer is the same all session. Without it the mod offers nothing of
// live travel, neither on the map nor on the settings page.
public static function bool CockpitThere()
{
    return FindObject("BetterNormandyCockpit.BetterNormandyCockpitDirector.LiveTravelV1", Class'Function') != None;
}

public static function BioGamerProfile GetProfile()
{
    local BioWorldInfo WI;

    WI = BioWorldInfo(Class'WorldInfo'.static.GetWorldInfo());
    if (WI == None)
    {
        return None;
    }
    return WI.GetBioGamerProfile();
}

// The stored percent, or 0. A profile not read from disk yet falls back to the save system's copy of the file.
public static function int GetPercent(int Id)
{
    local BioGamerProfile Profile;
    local SFXEngine Engine;

    Profile = GetProfile();
    if (Profile != None && Profile.IntStats.Length > 0)
    {
        if (Id < Profile.IntStats.Length)
        {
            return Profile.IntStats[Id];
        }
        return 0;
    }
    Engine = Class'SFXEngine'.static.GetEngine();
    if (Engine != None && Engine.CurrentSaveGame != None && Id < Engine.CurrentSaveGame.ProfileRecord.IntStats.Length)
    {
        return Engine.CurrentSaveGame.ProfileRecord.IntStats[Id];
    }
    return 0;
}

public static function float GetMultiplier(int Id)
{
    local int Percent;

    Percent = GetPercent(Id);
    if (Percent <= 0)
    {
        return 1.0;
    }
    return float(Percent) / 100.0;
}

// The percent a setting shows and the director uses: 100 for no choice, the flight sound volume decoded from its
// percent + 1, the relay size only from its own steps (a value out of range also gives 100), and the Trip pace only from
// PaceSteps (else TripPaceDefault).
public static function int GetShownPercent(int Id)
{
    local int Stored;

    Stored = GetPercent(Id);
    if (Id == default.FlightVolumeId)
    {
        if (Stored <= 0 || Stored > 201)
        {
            return 100;
        }
        return Stored - 1;
    }
    if (Id == default.RelaySizeId)
    {
        if (Stored < 50 || Stored > 200 || Stored % 25 != 0)
        {
            return 100;
        }
        return Stored;
    }
    if (Id == default.TripPaceId)
    {
        if (default.PaceSteps.Find(Stored) == -1)
        {
            return default.TripPaceDefault;
        }
        return Stored;
    }
    if (Stored <= 0)
    {
        return 100;
    }
    return Stored;
}

// Stores a percent as GetShownPercent reads it back.
public static function bool SetShownPercent(int Id, int Percent)
{
    if (Id == default.FlightVolumeId)
    {
        return SetPercent(Id, Percent + 1);
    }
    return SetPercent(Id, Percent);
}

// The Trip pace the player chose (one of PaceSteps), or 0 for no choice (the pace is then TripPaceDefault).
public static function int GetPacePercent()
{
    local int Stored;

    Stored = GetPercent(default.TripPaceId);
    if (default.PaceSteps.Find(Stored) == -1)
    {
        return 0;
    }
    return Stored;
}

// Whether the mass relay cinematic plays on a jump to another cluster.
public static function bool IsRelayMovieOn()
{
    return GetPercent(default.RelayMovieId) != 1;
}

// Changes the profile in memory and writes it to disk.
public static function SetRelayMovie(bool bOn)
{
    local int Stored;

    Stored = 1;
    if (bOn)
    {
        Stored = 0;
    }
    if (SetPercent(default.RelayMovieId, Stored))
    {
        SaveProfile();
    }
}

// Whether the galaxy map lists the missions waiting under the names of clusters and systems, and on the edge arrows.
// The lines are off by default: only exactly 1 turns them on, and any other value reads as off.
public static function bool IsMissionLinesOn()
{
    return GetPercent(default.MissionLinesId) == 1;
}

// Stores 1 for on and 0 for off. Changes the profile in memory and writes it to disk, as SetRelayMovie does. The
// director reads it at the next map opening (ReadSettings).
public static function SetMissionLines(bool bOn)
{
    local int Stored;

    Stored = 0;
    if (bOn)
    {
        Stored = 1;
    }
    if (SetPercent(default.MissionLinesId, Stored))
    {
        SaveProfile();
    }
}

// Whether the mod makes its autosaves, when the galaxy map opens, on arrival in another system and when the map closes.
// They are on by default: only exactly 1 turns them off, and any other value reads as on. The game's own autosaves never
// ask this.
public static function bool IsMapAutoSaveOn()
{
    return GetPercent(default.MapAutoSaveId) != 1;
}

// Stores 0 for on and 1 for off. Changes the profile in memory and writes it to disk, as SetRelayMovie does. The director
// reads it as each save comes due (FireAutoSave).
public static function SetMapAutoSave(bool bOn)
{
    local int Stored;

    Stored = 1;
    if (bOn)
    {
        Stored = 0;
    }
    if (SetPercent(default.MapAutoSaveId, Stored))
    {
        SaveProfile();
    }
}

// A profile not read from disk yet has an empty IntStats list (LE1CP's LoadIntStats always leaves one slot) or no careers
// while the save system's record has some.
public static function bool LooksUnread(BioGamerProfile Profile, SFXSaveGame Save)
{
    return (Profile.IntStats.Length == 0 && Save.ProfileRecord.IntStats.Length > 0)
        || (Profile.lstCharacterProfiles.Length == 0 && Save.ProfileRecord.lstCharacterProfiles.Length > 0);
}

// Saving a profile that was never read from disk would replace the player's achievements, options and career list.
// LE1CP reads it from the save system's record first when its IntStats list is empty (BioSFHandler_PCOptions_Persistent:
// EnsureProfileInitialized). This does the same when the profile looks unread, so a profile already read is never
// replaced, and says no when it still looks unread. Writing IntStats into an unread profile would also hide it from
// LE1CP's check.
public static function bool EnsureProfileLoaded()
{
    local BioGamerProfile Profile;
    local SFXEngine Engine;

    Profile = GetProfile();
    Engine = Class'SFXEngine'.static.GetEngine();
    if (Profile == None || Engine == None || Engine.CurrentSaveGame == None)
    {
        return FALSE;
    }
    if (LooksUnread(Profile, Engine.CurrentSaveGame))
    {
        Engine.CurrentSaveGame.LoadGamerProfile(Profile);
    }
    return !LooksUnread(Profile, Engine.CurrentSaveGame);
}

// Changes the profile in memory; SaveProfile writes it to disk.
public static function bool SetPercent(int Id, int Percent)
{
    local BioGamerProfile Profile;

    if (!EnsureProfileLoaded())
    {
        return FALSE;
    }
    Profile = GetProfile();
    if (Profile.IntStats.Length <= Id)
    {
        Profile.IntStats.Length = Id + 1;
    }
    Profile.IntStats[Id] = Percent;
    return TRUE;
}

// Writes the profile file now, as the Options screen does when it applies a change (LE1CP's FOV slider too). A handler
// made here works without the screen (tested live 2026-10-30). The game writes the file on its own only now and then,
// not on every exit, and SFXEngine.QueueSaveGameCommand(SaveGame_SaveGamerProfile) only fills the save system's record.
// No save when the game's own save would crash (CanSaveProfile): the choice then holds until the game closes.
public static function SaveProfile()
{
    local BioSFHandler_PCOptions Handler;
    local BioWorldInfo WI;

    WI = BioWorldInfo(Class'WorldInfo'.static.GetWorldInfo());
    if (WI == None)
    {
        return;
    }
    if (!CanSaveProfile(WI))
    {
        LogInternal("Profile not saved: the game in play has no career in the profile (a developer save); the setting holds until the game closes",
            'GalaxyMapNormandy');
        return;
    }
    Handler = new Class'BioSFHandler_PCOptions';
    Handler.oWorldInfo = WI;
    Handler.SaveProfile();
}

// The game's profile save also writes the launcher's file (Save\ME1\Launcher_Profile) when the profile names a last
// save. For that it looks the character in play (CurrentGame.m_sCharacterID) up in the profile's career list and uses
// the entry without checking that it found one. A game loaded from a developer slot (BioLoadGame) has an empty character
// id and no career: the save then read what lay before the list, and crashed the game (2026-11-09, MassEffect1.exe
// +0xa09574; earlier saves from a developer slot had not crashed). A career's game has its entry.
public static function bool CanSaveProfile(BioWorldInfo WI)
{
    local BioGamerProfile Profile;
    local int I;

    Profile = WI.GetBioGamerProfile();
    if (Profile == None || WI.CurrentGame == None || Profile.m_sLastSaveGame == "")
    {
        return TRUE;
    }
    for (I = 0; I < Profile.lstCharacterProfiles.Length; I++)
    {
        if (Profile.lstCharacterProfiles[I].sCharacterID ~= WI.CurrentGame.m_sCharacterID)
        {
            return TRUE;
        }
    }
    return FALSE;
}

// Restore defaults: 0 in every slot, so each percent reads as 100, the relay cinematic plays, the mission lines are off
// and the mod's autosaves are on, and the Trip pace is TripPaceDefault.
public static function ResetAll()
{
    if (SetPercent(default.ClusterSpeedId, 0) && SetPercent(default.ClusterTurnId, 0)
        && SetPercent(default.ClusterResponseId, 0) && SetPercent(default.ClusterSizeId, 0)
        && SetPercent(default.SystemSpeedId, 0) && SetPercent(default.SystemTurnId, 0)
        && SetPercent(default.SystemResponseId, 0) && SetPercent(default.SystemSizeId, 0)
        && SetPercent(default.MissionLinesId, 0)
        && SetPercent(default.FlightVolumeId, 0) && SetPercent(default.RelayMovieId, 0)
        && SetPercent(default.RelaySizeId, 0) && SetPercent(default.MapAutoSaveId, 0)
        && (GetPercent(default.TripPaceId) == 0 || SetPercent(default.TripPaceId, 0)))
    {
        SaveProfile();
    }
}

defaultproperties
{
    ClusterSpeedId = 100
    ClusterTurnId = 101
    ClusterResponseId = 102
    ClusterSizeId = 103
    SystemSpeedId = 104
    SystemTurnId = 105
    SystemResponseId = 106
    SystemSizeId = 107
    FlightVolumeId = 109
    RelayMovieId = 108
    MissionLinesId = 111
    RelaySizeId = 110
    MapAutoSaveId = 112
    TripPaceId = 170
    PaceSteps = (75, 100, 125, 150, 175, 200, 225, 250, 275, 400, 600, 800, 1000, 1200)
    TripPaceDefault = 100
}
