using System.Text.Json;
using System.Text.Json.Serialization;
using PullTimer.Core.Models;

namespace PullTimer.Core.Engine;

public sealed class TimerStoreSnapshot
{
    public List<PullTimerItem> Timers { get; set; } = [];
    public PullTimerSettings Settings { get; set; } = new();
}

public sealed class TimerStore
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() }
    };

    private readonly string? _storagePath;
    private readonly List<PullTimerItem> _timers = [];

    public IReadOnlyList<PullTimerItem> Timers => _timers;
    public PullTimerSettings Settings { get; private set; } = new();

    public event Action<PullTimerItem>? TimerCompleted;
    public event Action? StateChanged;

    public TimerStore(string? storagePath = null)
    {
        _storagePath = storagePath;
        Load();
    }

    public static string DefaultStoragePath()
    {
        var appData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        return Path.Combine(appData, "PullTimer", "state.json");
    }

    public IReadOnlyList<PullTimerItem> ActiveTimers(DateTimeOffset? now = null)
    {
        var current = now ?? DateTimeOffset.UtcNow;
        return _timers
            .Where(t => t.Status != TimerStatus.Completed)
            .OrderBy(t => t.Status == TimerStatus.Running ? 0 : 1)
            .ThenBy(t => t.RemainingSeconds(current))
            .ToList();
    }

    public IReadOnlyList<PullTimerItem> CompletedTimers()
    {
        return _timers
            .Where(t => t.Status == TimerStatus.Completed)
            .OrderByDescending(t => t.CompletedAt ?? t.FireDate)
            .ToList();
    }

    public PullTimerItem? NextExpiringTimer(DateTimeOffset? now = null)
    {
        var current = now ?? DateTimeOffset.UtcNow;
        return _timers
            .Where(t => t.Status == TimerStatus.Running)
            .OrderBy(t => t.RemainingSeconds(current))
            .FirstOrDefault();
    }

    public PullTimerItem AddTimer(string title, double durationSeconds, DateTimeOffset? now = null)
    {
        var current = now ?? DateTimeOffset.UtcNow;
        var clamped = Math.Max(1.0, durationSeconds);
        var item = new PullTimerItem
        {
            Title = title,
            TotalDurationSeconds = clamped,
            CreatedAt = current,
            FireDate = current.AddSeconds(clamped),
            Status = TimerStatus.Running
        };
        _timers.Add(item);
        PersistAndNotify();
        return item;
    }

    public void UpdateTitle(Guid id, string title)
    {
        var item = _timers.FirstOrDefault(t => t.Id == id);
        if (item is null) return;
        item.Title = title;
        PersistAndNotify();
    }

    public void TogglePause(Guid id, DateTimeOffset? now = null)
    {
        var item = _timers.FirstOrDefault(t => t.Id == id);
        if (item is null) return;
        var current = now ?? DateTimeOffset.UtcNow;

        if (item.Status == TimerStatus.Running)
        {
            item.PausedRemainingSeconds = Math.Max(1.0, item.RemainingSeconds(current));
            item.Status = TimerStatus.Paused;
        }
        else if (item.Status == TimerStatus.Paused)
        {
            var rem = Math.Max(1.0, item.PausedRemainingSeconds ?? item.TotalDurationSeconds);
            item.FireDate = current.AddSeconds(rem);
            item.PausedRemainingSeconds = null;
            item.Status = TimerStatus.Running;
        }
        else
        {
            return;
        }

        PersistAndNotify();
    }

    public void Snooze(Guid id, double extraSeconds = 300, DateTimeOffset? now = null)
    {
        var item = _timers.FirstOrDefault(t => t.Id == id);
        if (item is null) return;
        var current = now ?? DateTimeOffset.UtcNow;
        var added = Math.Max(1.0, extraSeconds);

        switch (item.Status)
        {
            case TimerStatus.Running:
            {
                var newRem = item.RemainingSeconds(current) + added;
                item.FireDate = current.AddSeconds(newRem);
                item.TotalDurationSeconds = Math.Max(item.TotalDurationSeconds, newRem);
                break;
            }
            case TimerStatus.Paused:
            {
                var newRem = (item.PausedRemainingSeconds ?? 0) + added;
                item.PausedRemainingSeconds = newRem;
                item.TotalDurationSeconds = Math.Max(item.TotalDurationSeconds, newRem);
                break;
            }
            case TimerStatus.Completed:
            {
                item.TotalDurationSeconds = added;
                item.FireDate = current.AddSeconds(added);
                item.PausedRemainingSeconds = null;
                item.CompletedAt = null;
                item.Status = TimerStatus.Running;
                break;
            }
        }

        item.SnoozeCount++;
        PersistAndNotify();
    }

    public void Restart(Guid id, DateTimeOffset? now = null)
    {
        var item = _timers.FirstOrDefault(t => t.Id == id);
        if (item is null) return;
        var current = now ?? DateTimeOffset.UtcNow;
        var dur = Math.Max(1.0, item.TotalDurationSeconds);
        item.FireDate = current.AddSeconds(dur);
        item.PausedRemainingSeconds = null;
        item.CompletedAt = null;
        item.Status = TimerStatus.Running;
        PersistAndNotify();
    }

    public void Delete(Guid id)
    {
        _timers.RemoveAll(t => t.Id == id);
        PersistAndNotify();
    }

    public void ClearCompleted()
    {
        _timers.RemoveAll(t => t.Status == TimerStatus.Completed);
        PersistAndNotify();
    }

    public void UpdateSettings(Action<PullTimerSettings> mutate)
    {
        mutate(Settings);
        Settings.MaxDragHours = Math.Clamp(Settings.MaxDragHours, 1, 24);
        PersistAndNotify();
    }

    public IReadOnlyList<PullTimerItem> Tick(DateTimeOffset? now = null)
    {
        var current = now ?? DateTimeOffset.UtcNow;
        var newlyCompleted = new List<PullTimerItem>();

        foreach (var item in _timers)
        {
            if (item.Status == TimerStatus.Running && item.FireDate <= current)
            {
                item.Status = TimerStatus.Completed;
                item.CompletedAt = current;
                item.PausedRemainingSeconds = null;
                newlyCompleted.Add(item);
            }
        }

        if (newlyCompleted.Count > 0)
        {
            PersistAndNotify();
            foreach (var completed in newlyCompleted)
            {
                TimerCompleted?.Invoke(completed);
            }
        }

        return newlyCompleted;
    }

    private void PersistAndNotify()
    {
        Save();
        StateChanged?.Invoke();
    }

    public void Save()
    {
        if (string.IsNullOrWhiteSpace(_storagePath)) return;
        try
        {
            var dir = Path.GetDirectoryName(_storagePath);
            if (!string.IsNullOrEmpty(dir))
            {
                Directory.CreateDirectory(dir);
            }

            var snapshot = new TimerStoreSnapshot
            {
                Timers = _timers,
                Settings = Settings
            };
            var json = JsonSerializer.Serialize(snapshot, JsonOptions);
            File.WriteAllText(_storagePath, json);
        }
        catch
        {
            // Best-effort persistence
        }
    }

    private void Load()
    {
        if (string.IsNullOrWhiteSpace(_storagePath) || !File.Exists(_storagePath)) return;
        try
        {
            var json = File.ReadAllText(_storagePath);
            var snapshot = JsonSerializer.Deserialize<TimerStoreSnapshot>(json, JsonOptions);
            if (snapshot is null) return;
            _timers.Clear();
            _timers.AddRange(snapshot.Timers);
            Settings = snapshot.Settings ?? new PullTimerSettings();
        }
        catch
        {
            // Start fresh on corrupt state
        }
    }
}
