Class GalaxyMapNormandySink extends BioSFHandler;

// How the galaxy map's movie reaches the director. The movie sends each command as a string, Chr(1), a handler's
// nHandlerID, then the command's byte. The game hands it to the first handler of the movie's panel, counted from the
// end of its list, whose nHandlerID matches, through the handler's HandleEvent (read in the exe: the FSCommand callback,
// then the panel's handler walk). The director appends this handler to the map's panel (never at index 0: the map's
// camera reads ScriptHandlers[0]) and points some of the movie's strings at it (SetGate). HandleEvent only notes the
// command; the director acts on it in its next tick, so nothing runs inside the movie's callback.
// The rest of BioSFHandler would act on the panel too, every frame or on each input event: the base HandleInputEvent
// sends every mouse event to the movie again (a second click), so these are empty here.

var transient GalaxyMapNormandyDirector Director;

public event function HandleEvent(byte nCommand, const out array<string> lstArguments)
{
    if (Director != None)
    {
        Director.SinkCommand(nCommand);
    }
}

public event function HandleInputEvent(BioGuiEvents Event, optional float fValue = 1.0)
{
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
