Class NormandyFlightPlanV2 extends NormandyFlightPlanV1
    abstract;

// All values here belong to the map. A reference time in milliseconds
// keeps a course reproducible after a reload at a fractional leg time.
// The chart at dispatch is still available through ChartAt in V1.
struct SystemOrbit
{
    var int Row;
    var int World;
    var int Turns;
    var Vector Centre;
};

// Optional numerical copy for Stop Here. The map can stop between two
// samples even after the player has left the windows. The point holds
// no reference back to an object in the cockpit or a streamed level.
struct ShipPoint
{
    var Vector P;
    var Vector V;
    // Degrees and degrees/second. X yaw, Y elevation.
    var Vector Aim;
    var Vector Rate;
};

var transient array<SystemOrbit> Paths;
var transient int Epoch;
var transient int SpinStart;
var transient int OriginTurns;
var transient int TargetTurns;
var transient float FrameAngle;
var transient float FrameRate;
var transient float SurfaceSeconds;
var transient bool bCelestial;
var transient bool bFreeSpot;
var transient Vector FreePoint;
var transient float FreePitch;

public function OfferCurve(int Id, int Sys, int First, float Step, const out array<ShipPoint> Points)
{
}

public static function ShipPoint Interpolate(ShipPoint A, ShipPoint EndPoint, float H, float U)
{
    local ShipPoint Q;
    local Vector D;
    local Vector B;
    local Vector C;

    D = (EndPoint.P - A.P) / H;
    B = D * 3.0 - A.V * 2.0 - EndPoint.V;
    C = A.V + EndPoint.V - D * 2.0;
    Q.P = A.P + (A.V + (B + C * U) * U) * (U * H);
    Q.V = A.V + (B * 2.0 + C * (3.0 * U)) * U;
    // Each steering interval has constant angular acceleration.
    Q.Rate = A.Rate + (EndPoint.Rate - A.Rate) * U;
    Q.Aim = A.Aim + (A.Rate + Q.Rate) * (0.5 * U * H);
    return Q;
}

public static function Vector RotateFlat(Vector P, float Degrees)
{
    local Vector Result;
    local float X;
    local float Y;

    X = Cos(Degrees * DegToRad);
    Y = Sin(Degrees * DegToRad);
    Result.X = X * P.X - Y * P.Y;
    Result.Y = Y * P.X + X * P.Y;
    Result.Z = P.Z;
    return Result;
}

// A day contains 120 twelve-minute laps. Calculate absolute positions
// rather than turning a previous position by a tiny amount every frame.
public static function float DegreesAt(int Milliseconds, int Turns)
{
    return float((Milliseconds * Turns) % 86400000) / 240000.0;
}

public function int Calendar()
{
    return 0;
}

// Angles in a plan are relative to its dispatch time. The frame
// follows the original planet at departure and the destination at
// arrival. Both end derivatives match. At a relay the frame is at
// rest again before capture, including during the five-second launch.
public static function float CourseTurn(float T, float Begin, float Finish, int FromRate, int ToRate)
{
    local float U;

    U = FClamp((T - Begin) / FMax(0.0001, Finish - Begin), 0.0, 1.0);
    return T * Lerp(float(FromRate), float(ToRate), U * U * (3.0 - 2.0 * U)) / 240.0;
}

public function float AngleAt(float T)
{
    if (!bCelestial || EndTime <= BeginTime)
    {
        return 0.0;
    }
    return CourseTurn(T, BeginTime, CaptureTime >= BeginTime ? CaptureTime : EndTime, OriginTurns, TargetTurns);
}

public function float RateAt(float T)
{
    local float U;
    local float Span;
    local float Delta;

    if (!bCelestial || EndTime <= BeginTime)
    {
        return 0.0;
    }
    Span = FMax(0.0001, (CaptureTime >= BeginTime ? CaptureTime : EndTime) - BeginTime);
    U = FClamp((T - BeginTime) / Span, 0.0, 1.0);
    Delta = float(TargetTurns - OriginTurns);
    return (float(OriginTurns) + Delta * (U * U * (3.0 - 2.0 * U) + T * 6.0 * U * (1.0 - U) / Span)) / 240.0;
}

public function int RowIndex(int Row)
{
    local int I;

    for (I = 0; I < Paths.Length; I++)
    {
        if (Paths[I].Row == Row)
        {
            return I;
        }
    }
    return -1;
}

public function int TurnsOf(int Code)
{
    local int I;

    for (I = 0; I < Paths.Length; I++)
    {
        if (Paths[I].World == Code)
        {
            return Paths[I].Turns;
        }
    }
    return 0;
}

public function Vector AtTime(int I, int Milliseconds)
{
    return RotateFlat(Paths[I].Centre, DegreesAt(Milliseconds, Paths[I].Turns));
}
