Class GalaxyMapNormandySink extends BioSFHandler;

// How the galaxy map's movie reaches the director. The movie sends each command as a string, Chr(1), a handler's
// nHandlerID, then the command's byte. The game hands it to the first handler of the movie's panel, counted from the
// end of its list, whose nHandlerID matches, through the handler's HandleEvent (read in the exe: the FSCommand callback,
// then the panel's handler walk). The director appends this handler to the map's panel (never at index 0: the map's
// camera reads ScriptHandlers[0]) and points some of the movie's strings at it (SetGate). HandleEvent only notes the
// command; the director acts on it in its next tick, so nothing runs inside the movie's callback.
// The rest of BioSFHandler would act on the panel too, every frame or on each input event: the base HandleInputEvent
// sends every mouse event to the movie again (a second click), so Update and HandleButtonRefresh are empty here, and
// HandleInputEvent notes the device and the press or release of Select. The game calls each handler before sending the key to the
// movie, in the same call (read in the exe), so the director knows which input a Back that reaches the sink came from:
// the controller's B (BUTTON_B), or Esc (BUTTON_START, then KEY_ESCAPE) or the mouse's left click. Stick and other events
// leave it as it is: the sticks send theirs every frame they move. The arrows and the D-pad (CONTROL_UP, _DOWN, _LEFT,
// _RIGHT and their _RELEASE) are noted for plan mode's ring (the director's NoteArrowKey). HandleInputEvent returns
// nothing, so no handler can keep an input from the movie: the controller's X always reaches the movie's Close and its
// InGameGuiExit sound, and plan mode leaves X to the game.

var transient GalaxyMapNormandyDirector Director;
var transient int LastYRelease;

public event function HandleEvent(byte nCommand, const out array<string> lstArguments)
{
    if (Director != None)
    {
        Director.SinkCommand(nCommand);
    }
}

public event function HandleInputEvent(BioGuiEvents Event, optional float fValue = 1.0)
{
    if (Director == None)
    {
        return;
    }
    // P is a pair of adjacent Y releases in one input dispatch. Neither can
    // fire Scan. The GUI handles the binding before PlayerInput can report P
    // as pressed. A real Y tap has one release, and its next press resets us.
    if (Event == BioGuiEvents.BIOGUI_EVENT_BUTTON_Y_RELEASE && Director.bPlanKeyTaken)
    {
        if (LastYRelease == Director.TickCount && LastYRelease != 0)
        {
            Director.SinkCommand(Director.SinkPlanKey);
            LastYRelease = 0;
        }
        else
        {
            LastYRelease = Director.TickCount;
        }
        return;
    }
    LastYRelease = 0;
    if (Event == BioGuiEvents.BIOGUI_EVENT_BUTTON_B)
    {
        Director.NoteBackInput(TRUE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_BUTTON_A || Event == BioGuiEvents.BIOGUI_EVENT_BUTTON_A_RELEASE)
    {
        Director.NotePlanSelect(Event == BioGuiEvents.BIOGUI_EVENT_BUTTON_A);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_BUTTON_START || Event == BioGuiEvents.BIOGUI_EVENT_KEY_ESCAPE
        || Event == BioGuiEvents.BIOGUI_EVENT_MOUSE_BUTTON_LEFT)
    {
        Director.NoteBackInput(FALSE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_UP)
    {
        Director.NoteArrowKey(1, TRUE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_UP_RELEASE)
    {
        Director.NoteArrowKey(1, FALSE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_DOWN)
    {
        Director.NoteArrowKey(2, TRUE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_DOWN_RELEASE)
    {
        Director.NoteArrowKey(2, FALSE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_LEFT)
    {
        Director.NoteArrowKey(4, TRUE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_LEFT_RELEASE)
    {
        Director.NoteArrowKey(4, FALSE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_RIGHT)
    {
        Director.NoteArrowKey(8, TRUE);
    }
    else if (Event == BioGuiEvents.BIOGUI_EVENT_CONTROL_RIGHT_RELEASE)
    {
        Director.NoteArrowKey(8, FALSE);
    }
}

public event function Update(float fDeltaT)
{
}

public event function HandleButtonRefresh(bool usingGamepad)
{
}

defaultproperties
{
    nHandlerID = 90
    bSetGameMode = FALSE
}
