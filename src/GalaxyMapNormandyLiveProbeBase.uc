Class GalaxyMapNormandyLiveProbeBase extends Object
    abstract;

// Live travel spike S8 (SP-CLASSPKG, final design section 12): the face the startup director knows of a class compiled
// into another package (the level package GalaxyMapNormandy_NOR10, or the on-demand GalaxyMapNormandy_Live.pcc). The
// director finds that class by its path, checks that it extends this class, makes one with new and calls ProbeHello
// through this class (GalaxyMapNormandyDirector.SpikeProbeRoute). Nothing else uses it; with the spike switch off the
// director never touches it. The real design's GalaxyMapNormandyLiveBase takes this place (section 7.1).

// The subclass answers with its class name, twice Ticket and the sum of its enum values; this one answers nothing.
public function string ProbeHello(Actor Caller, int Ticket)
{
    return "";
}
