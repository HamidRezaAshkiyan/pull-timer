using PullTimer.Core.Engine;

namespace PullTimer.Core.Models;

public enum TimerStatus
{
    Running,
    Paused,
    Completed
}

public sealed class PullTimerItem
{
    public Guid Id { get; init; } = Guid.NewGuid();
    public string Title { get; set; } = string.Empty;
    public double TotalDurationSeconds { get; set; }
    public DateTimeOffset CreatedAt { get; init; } = DateTimeOffset.UtcNow;
    public DateTimeOffset FireDate { get; set; }
    public double? PausedRemainingSeconds { get; set; }
    public TimerStatus Status { get; set; } = TimerStatus.Running;
    public DateTimeOffset? CompletedAt { get; set; }
    public int SnoozeCount { get; set; }

    public double RemainingSeconds(DateTimeOffset? now = null)
    {
        var current = now ?? DateTimeOffset.UtcNow;
        return Status switch
        {
            TimerStatus.Running => Math.Max(0, (FireDate - current).TotalSeconds),
            TimerStatus.Paused => Math.Max(0, PausedRemainingSeconds ?? 0),
            TimerStatus.Completed => 0,
            _ => 0
        };
    }

    public double Progress(DateTimeOffset? now = null)
    {
        if (TotalDurationSeconds <= 0) return 1.0;
        var rem = RemainingSeconds(now);
        return Math.Clamp(1.0 - (rem / TotalDurationSeconds), 0.0, 1.0);
    }

    public string DisplayTitle
    {
        get
        {
            var trimmed = Title.Trim();
            return string.IsNullOrEmpty(trimmed)
                ? $"{DurationFormatter.HumanReadable(TotalDurationSeconds)} Timer"
                : trimmed;
        }
    }
}
