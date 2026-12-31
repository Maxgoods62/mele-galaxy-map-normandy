Class NormandyFlightPlanV3 extends NormandyFlightPlanV2
    abstract;

// The map supplies the chart, identity and time. Only the two Sol
// globes use a second orbit. The local circle starts exactly at the
// installed chart point. Its plane contains the Sun and travels with
// Earth. Sixteen turns per day put both ends of a saved day together.
struct LunarPath
{
    var Vector Earth;
    var Vector Start;
    var Vector Tangent;
    var int ParentTurns;
};

var transient bool bLunar;
var transient LunarPath Moon;
// The map's ship follows the end tangent. The cockpit enters on the
// actual side of the planet, including a bend flown on the other side.
var transient int OrbitYaw;

public static function LunarPath LunarPlane(Vector Host, Vector Satellite, int Turns)
{
    local LunarPath Path;
    local Vector Pole;

    Host.Z = 6.9;
    Satellite.Z = 6.6;
    Path.Earth = Host;
    Path.Start = Satellite - Host;
    Pole = Normal(Path.Start Cross (-Host));
    if (Pole.Z < 0.0)
    {
        Pole = -Pole;
    }
    // A replacement or degenerate table must still have a safe
    // separation and an unambiguous projection on the flat map.
    if (Pole.Z > 0.90 && VSize(Path.Start) > 8.5 && VSize(Path.Start) < 9.5 && Turns > 0)
    {
        Path.ParentTurns = Turns;
        Path.Tangent = Pole Cross Path.Start;
    }
    return Path;
}

public static function Vector LunarCentre(const out LunarPath Path, int Stamp)
{
    local float A;

    A = float(Stamp % 5400000) * (2.0 * Pi / 5400000.0);
    return RotateFlat(Path.Earth + Path.Start * Cos(A) + Path.Tangent * Sin(A),
        DegreesAt(Stamp, Path.ParentTurns));
}

public function Vector AtTime(int I, int Milliseconds)
{
    if (bLunar && Moon.ParentTurns > 0 && Paths[I].World == 30110)
    {
        return LunarCentre(Moon, Milliseconds);
    }
    return Super.AtTime(I, Milliseconds);
}

// Extra travel beyond the old chart prediction, in the system frame.
// T is measured from dispatch even on the last leg of a long trip.
// Evaluate the difference before the outer rotation to avoid subtracting
// two large absolute chart coordinates. Speed includes BOTH rotations.
public static function Vector LunarDelta(const out LunarPath Path, int Stamp, float T, out Vector Speed)
{
    local float Start;
    local float A;
    local float Turn;
    local Vector Diff;
    local Vector Along;

    Start = float(Stamp % 5400000) * (2.0 * Pi / 5400000.0);
    A = Start + T * (2.0 * Pi / 5400.0);
    Turn = DegreesAt(Stamp, Path.ParentTurns) + T * float(Path.ParentTurns) / 240.0;
    Diff = Path.Start * (Cos(A) - Cos(Start)) + Path.Tangent * (Sin(A) - Sin(Start));
    Along = (Path.Tangent * Cos(A) - Path.Start * Sin(A)) * (2.0 * Pi / 5400.0);
    Speed = RotateFlat(Along + (vect(0,0,1) Cross Diff) * (float(Path.ParentTurns) * DegToRad / 240.0), Turn);
    return RotateFlat(Diff, Turn);
}

// Transfer between frames at rest relative to each end. The first
// and second derivatives of the weight vanish at both joins.
public static function float LunarWeight(int Side, float T, float Begin, float Span, out float Slope)
{
    local float U;
    local float W;

    Slope = 0.0;
    if (Side == 0 || Span <= 0.0)
    {
        return 0.0;
    }
    U = FClamp((T - Begin) / Span, 0.0, 1.0);
    W = U * U * U * (10.0 + U * (-15.0 + U * 6.0));
    Slope = float(Side) * 30.0 * U * U * (1.0 - U) * (1.0 - U) / Span;
    return Side > 0 ? W : 1.0 - W;
}

public function int LunarSide()
{
    if (!bLunar || Moon.ParentTurns <= 0)
    {
        return 0;
    }
    if (FirstSection == 0 && OriginWorld == 30110)
    {
        return -1;
    }
    return LastSection == FinalSection && TargetWorld == 30110 && GoalKind == 1 ? 1 : 0;
}

public function Vector Carry(float T, out Vector Speed)
{
    local Vector Diff;
    local float W;
    local float Slope;
    local float Finish;
    local int Side;

    Speed = vect(0,0,0);
    Side = LunarSide();
    if (Side == 0)
    {
        return Speed;
    }
    Finish = CaptureTime > BeginTime ? CaptureTime : EndTime;
    Diff = LunarDelta(Moon, Epoch, T, Speed);
    W = LunarWeight(Side, T, BeginTime, Finish - BeginTime, Slope);
    Speed = Speed * W + Diff * Slope;
    return Diff * W;
}
