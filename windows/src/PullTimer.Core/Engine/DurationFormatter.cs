namespace PullTimer.Core.Engine;

public static class DurationFormatter
{
    public static string MenuBarCountdown(double seconds)
    {
        var totalSeconds = Math.Max(0, (int)Math.Ceiling(seconds));
        var hours = totalSeconds / 3600;
        var minutes = (totalSeconds % 3600) / 60;
        var secs = totalSeconds % 60;

        return hours > 0
            ? $"{hours}:{minutes:D2}:{secs:D2}"
            : $"{minutes:D2}:{secs:D2}";
    }

    public static string HumanReadable(double seconds)
    {
        if (seconds < 60)
        {
            var secs = Math.Max(1, (int)Math.Round(seconds));
            return $"{secs} sec";
        }

        var totalMinutes = Math.Max(1, (int)Math.Round(seconds / 60.0));
        var hours = totalMinutes / 60;
        var minutes = totalMinutes % 60;

        if (hours == 0) return $"{minutes} min";
        if (minutes == 0) return hours == 1 ? "1 hr" : $"{hours} hrs";

        var hrLabel = hours == 1 ? "1 hr" : $"{hours} hrs";
        return $"{hrLabel} {minutes} min";
    }

    public static string TargetClockTime(double durationSeconds, DateTimeOffset? from = null)
    {
        var target = (from ?? DateTimeOffset.Now).AddSeconds(durationSeconds).ToLocalTime();
        return target.ToString("t");
    }
}
