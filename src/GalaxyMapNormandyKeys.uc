Class GalaxyMapNormandyKeys extends Object;

// The live tabs' own keys on the open galaxy map: LB and RB (the two tabs), F (the other tab), Page Up and Page Down
// (zoom out and in), R (Arrive Now). Compiled with the live classes into GalaxyMapNormandy_Live.pcc and made by
// GalaxyMapNormandyLive (Init), its only caller.
// How a key gets here: while the map's panel has the focus, the game looks each key up in the player input's GUI rows
// (StaticConsoleBinds for the pad, StaticPCBinds for the keyboard), from the last row to the first, and sends the events
// the row's command names to the panel's handlers and its movie. BIOGUI_EVENT_ON_ENTER and ON_EXIT are used by nothing
// in LE1 and never reach the movie, so rows that send them are silent signals only our sink hears (GalaxyMapNormandySink,
// NoteKey). There are two of them and six keys, so each key has its own count: 1 to 3 ON_ENTER, or 1 to 3 ON_EXIT, all
// sent within one press. Hear adds 1 for the first and 10 for the second; the next tick reads the sum.
// The rows are ours and temporary. Held is the input object that has them (None: no rows). Take is the only code that
// adds them and Drop the only code that takes them out again: the tabs gone (planet view, a dock, the map closed or
// paused), another panel in focus, a new input object, or the director destroyed. LB and RB already have rows of the
// game's (the map only answers them with its refusal sound): ours stand after them, so ours win and the game's come back
// by themselves. A keyboard key somebody else has a row for stays theirs.

struct KeyRow
{
    var Name Key;
    var string Command;
    var bool bPad;
    var bool bIn;
    // No row of somebody else's had this key when ours last went in. Kept while the rows are out for a moment (the game's
    // saving notice takes the focus), so the key named on a button does not blink.
    var bool bFree;
};

var transient GalaxyMapNormandyLive Live;
var transient BioPlayerInput Held;
var transient int Heard;
var array<KeyRow> Rows;
// The game's own sound for a menu option that did something (the director's ButtonClickSound).
var string ClickSound;

public function Hear(int N)
{
    if (Held != None)
    {
        Heard += N;
    }
}

// The command of the key pressed since the last tick, 0 for none, and the rows kept in step with the map.
public function int Tick()
{
    local BioPlayerController PC;
    local BioPlayerInput Input;
    local int Sum;
    local string Why;

    Sum = Heard;
    Heard = 0;
    PC = Live.Director != None ? BioPlayerController(Live.Director.GetALocalPlayerController()) : None;
    Input = PC != None ? BioPlayerInput(PC.PlayerInput) : None;
    Why = WhyNot(PC, Input);
    if (Why != "")
    {
        Drop(Why);
        return 0;
    }
    if (Held != Input || !PadStands())
    {
        Drop(Held != Input ? "a new input object" : "the game took LB or RB out");
        Take(Input);
        return 0;
    }
    switch (Sum)
    {
        case 1:
            return 22;
        case 10:
            return 23;
        case 2:
            return 25;
        case 20:
            // Arrive Now, and nothing else: the button it shares its command with is Zoom Out outside a trip.
            return Live.TripViewState() != 0 ? 21 : 0;
        case 3:
            return 16;
        case 30:
            return 20;
        default:
            break;
    }
    return 0;
}

// This key is ours on the map, so its letter may stand on a button.
public function bool Has(Name Key)
{
    local int I;

    I = Rows.Find('Key', Key);
    return I >= 0 && Rows[I].bFree;
}

// Why the rows must not be there now, "" when they may.
public function string WhyNot(BioPlayerController PC, BioPlayerInput Input)
{
    local BioSFManager Manager;

    if (Input == None)
    {
        return "no player input";
    }
    if (!Live.Tabs.Visible())
    {
        return "the tabs are not on the map";
    }
    Manager = PC.GetScaleFormManager();
    if (Manager == None || Manager.m_FocusPanel != Live.MapPanel)
    {
        return "another panel has the focus";
    }
    return "";
}

public function Take(BioPlayerInput Input)
{
    local int I;
    local int At;
    local string Had;

    Held = Input;
    Heard = 0;
    for (I = 0; I < Rows.Length; I++)
    {
        Rows[I].bIn = FALSE;
        Rows[I].bFree = FALSE;
        if (Rows[I].bPad)
        {
            At = Input.StaticConsoleBinds.Length;
            Input.StaticConsoleBinds.Length = At + 1;
            Input.StaticConsoleBinds[At].Name = Rows[I].Key;
            Input.StaticConsoleBinds[At].Command = Rows[I].Command;
            Rows[I].bIn = TRUE;
            Rows[I].bFree = TRUE;
            continue;
        }
        if (Input.StaticPCBinds.Find('Name', Rows[I].Key) >= 0)
        {
            Had = Had $ " " $ string(Rows[I].Key);
            continue;
        }
        At = Input.StaticPCBinds.Length;
        Input.StaticPCBinds.Length = At + 1;
        Input.StaticPCBinds[At].Name = Rows[I].Key;
        Input.StaticPCBinds[At].Command = Rows[I].Command;
        Rows[I].bIn = TRUE;
        Rows[I].bFree = TRUE;
    }
    LogInternal("Tabs: key rows added" $ (Had != "" ? (", left alone (they have a row already):" $ Had) : ""),
        'GalaxyMapNormandy');
}

// The game empties our two rows out of its pad table by itself as the tabs leave the map (4 of the 6 were left for Drop,
// 2026-12-30). FALSE when that happens with the tabs still up: LB and RB would do nothing.
public function bool PadStands()
{
    local int I;
    local int J;

    for (I = 0; I < Rows.Length; I++)
    {
        if (!Rows[I].bPad || !Rows[I].bIn)
        {
            continue;
        }
        for (J = Held.StaticConsoleBinds.Length - 1; J >= 0; J--)
        {
            if (Held.StaticConsoleBinds[J].Name == Rows[I].Key && Held.StaticConsoleBinds[J].Command == Rows[I].Command)
            {
                break;
            }
        }
        if (J < 0)
        {
            return FALSE;
        }
    }
    return TRUE;
}

// Our rows go, each found by its name and its command, so only ours.
public function Drop(string Why)
{
    local int I;
    local int J;
    local int Gone;

    if (Held == None)
    {
        return;
    }
    for (I = 0; I < Rows.Length; I++)
    {
        if (!Rows[I].bIn)
        {
            continue;
        }
        Rows[I].bIn = FALSE;
        if (Rows[I].bPad)
        {
            for (J = Held.StaticConsoleBinds.Length - 1; J >= 0; J--)
            {
                if (Held.StaticConsoleBinds[J].Name == Rows[I].Key && Held.StaticConsoleBinds[J].Command == Rows[I].Command)
                {
                    Held.StaticConsoleBinds.Remove(J, 1);
                    Gone++;
                    break;
                }
            }
            continue;
        }
        for (J = Held.StaticPCBinds.Length - 1; J >= 0; J--)
        {
            if (Held.StaticPCBinds[J].Name == Rows[I].Key && Held.StaticPCBinds[J].Command == Rows[I].Command)
            {
                Held.StaticPCBinds.Remove(J, 1);
                Gone++;
                break;
            }
        }
    }
    Held = None;
    Heard = 0;
    LogInternal("Tabs: " $ Gone $ " key rows taken out (" $ Why $ ")", 'GalaxyMapNormandy');
}

public function string StatusText()
{
    local int I;
    local string S;

    S = Held != None ? "keys in:" : "keys out";
    for (I = 0; I < Rows.Length; I++)
    {
        if (Rows[I].bIn)
        {
            S = S $ " " $ string(Rows[I].Key);
        }
    }
    return S;
}

defaultproperties
{
    Rows = ({Key = 'XboxTypeS_LeftShoulder', Command = "GuiKey BIOGUI_EVENT_ON_ENTER", bPad = TRUE}, {Key = 'XboxTypeS_RightShoulder', Command = "GuiKey BIOGUI_EVENT_ON_EXIT", bPad = TRUE}, {Key = 'F', Command = "GuiKey BIOGUI_EVENT_ON_ENTER | GuiKey BIOGUI_EVENT_ON_ENTER"}, {Key = 'R', Command = "GuiKey BIOGUI_EVENT_ON_EXIT | GuiKey BIOGUI_EVENT_ON_EXIT"}, {Key = 'PageUp', Command = "GuiKey BIOGUI_EVENT_ON_ENTER | GuiKey BIOGUI_EVENT_ON_ENTER | GuiKey BIOGUI_EVENT_ON_ENTER"}, {Key = 'PageDown', Command = "GuiKey BIOGUI_EVENT_ON_EXIT | GuiKey BIOGUI_EVENT_ON_EXIT | GuiKey BIOGUI_EVENT_ON_EXIT"})
    ClickSound = "MainMenuChangeOption"
}
