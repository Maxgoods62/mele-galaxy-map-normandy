Class NormandyFlightPlanV1 extends Actor
    abstract;

// An optional read-only view of a confirmed course. Each mod carries this
// same small forced class in its on-demand code. A new layout or signature
// needs a new class name. Neither startup package imports the other mod.
// Never retain scenery, cameras or map panels here. The map is the writer.
var transient BioGlobalVariableTable SessionTable;
var transient Actor Marker;
var transient int Serial;
var transient int PlanId;
var transient int OriginWorld;
var transient int TargetWorld;
var transient int SystemCode;
var transient int Section;
var transient int FirstSection;
var transient int LastSection;
var transient int FinalSection;
var transient float BeginTime;
var transient float EndTime;
var transient float NowTime;
var transient float SectionTime;
var transient float SectionLength;
var transient float CaptureTime;
var transient int GoalKind;
var transient int EntryYaw;
var transient int StartYaw;
var transient float StartPhase;
var transient float OrbitTime;
var transient int Orbits;

// Course time in seconds, local coordinates in the current system only.
// Direction is the bow, not necessarily the tangent to the curve. Sample
// nearby points for velocity, especially at the entrance to a relay lane.
public function bool ChartAt(float T, out Vector Point, out Vector Direction, out float Speed)
{
    return FALSE;
}

public function bool InOrbit()
{
    return FALSE;
}

defaultproperties
{
    bHidden = TRUE
    bStatic = FALSE
    bNoDelete = FALSE
    bCollideActors = FALSE
    bBlockActors = FALSE
    TickGroup = ETickingGroup.TG_PreAsyncWork
}
