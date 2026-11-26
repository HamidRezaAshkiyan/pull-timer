namespace PullTimer.Core.Engine;

public readonly record struct DragReading(double? DurationSeconds, double Tension)
{
    public bool IsArmed => DurationSeconds.HasValue;
}

/// <summary>
/// Maps physical drag distance (in DIPs) to a snapped timer duration using the same
/// non-linear elastic curve as the macOS PullTimerCore engine.
/// </summary>
public static class DragDurationMapper
{
    public const double DeadZonePoints = 22.0;
    public const double MaxDragPoints = 660.0;

    public static DragReading Reading(double distance, int maxHours = 12)
    {
        var clampedMaxHours = Math.Clamp(maxHours, 1, 24);
        var maxMinutes = clampedMaxHours * 60;

        if (distance < DeadZonePoints)
        {
            var t = Math.Max(0.0, distance / DeadZonePoints) * 0.05;
            return new DragReading(null, t);
        }

        var tension = Math.Clamp((distance - DeadZonePoints) / (MaxDragPoints - DeadZonePoints), 0.0, 1.0);

        int rawMinutes;
        if (distance < 140.0)
        {
            var progress = (distance - DeadZonePoints) / (140.0 - DeadZonePoints);
            rawMinutes = 1 + (int)Math.Round(progress * 14.0);
        }
        else if (distance < 280.0)
        {
            var progress = (distance - 140.0) / (280.0 - 140.0);
            var steps = (int)Math.Round(progress * 9.0);
            rawMinutes = 15 + steps * 5;
        }
        else if (distance < 460.0)
        {
            var progress = (distance - 280.0) / (460.0 - 280.0);
            var steps = (int)Math.Round(progress * 20.0);
            rawMinutes = 60 + steps * 15;
        }
        else
        {
            var upperSpan = Math.Max(0, maxMinutes - 360);
            if (upperSpan == 0)
            {
                rawMinutes = maxMinutes;
            }
            else
            {
                var progress = Math.Min(1.0, (distance - 460.0) / (MaxDragPoints - 460.0));
                var totalSteps = upperSpan / 30.0;
                var steps = (int)Math.Round(progress * totalSteps);
                rawMinutes = 360 + steps * 30;
            }
        }

        var clampedMinutes = Math.Clamp(rawMinutes, 1, maxMinutes);
        return new DragReading(clampedMinutes * 60.0, tension);
    }
}
