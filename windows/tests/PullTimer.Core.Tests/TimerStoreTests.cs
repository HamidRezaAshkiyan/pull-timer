using PullTimer.Core.Engine;
using PullTimer.Core.Models;
using Xunit;

namespace PullTimer.Core.Tests;

public sealed class TimerStoreTests
{
    [Fact]
    public void AddPauseResumeCompleteAndSnooze()
    {
        var store = new TimerStore(storagePath: null);
        var t0 = DateTimeOffset.FromUnixTimeSeconds(1_700_000_000);

        var item = store.AddTimer("Brew tea", 180, t0);
        Assert.Single(store.ActiveTimers(t0));

        store.TogglePause(item.Id, t0.AddSeconds(60));
        Assert.Equal(TimerStatus.Paused, item.Status);
        Assert.Equal(120, item.RemainingSeconds(t0.AddSeconds(1000)), precision: 1);

        store.TogglePause(item.Id, t0.AddSeconds(300));
        Assert.Equal(TimerStatus.Running, item.Status);

        var completedCount = 0;
        store.TimerCompleted += _ => completedCount++;

        Assert.Empty(store.Tick(t0.AddSeconds(419)));
        var done = store.Tick(t0.AddSeconds(420));
        Assert.Single(done);
        Assert.Equal(1, completedCount);
        Assert.Single(store.CompletedTimers());

        store.Snooze(item.Id, 300, t0.AddSeconds(430));
        Assert.Single(store.ActiveTimers(t0.AddSeconds(430)));
        Assert.Equal(1, item.SnoozeCount);
    }

    [Fact]
    public void PersistenceRoundTrip()
    {
        var tempDir = Path.Combine(Path.GetTempPath(), Guid.NewGuid().ToString("N"));
        var file = Path.Combine(tempDir, "state.json");
        try
        {
            var t0 = DateTimeOffset.FromUnixTimeSeconds(1_700_000_000);
            var s1 = new TimerStore(file);
            s1.UpdateSettings(cfg => cfg.MaxDragHours = 8);
            s1.AddTimer("Check oven", 900, t0);

            var s2 = new TimerStore(file);
            Assert.Single(s2.Timers);
            Assert.Equal("Check oven", s2.Timers[0].Title);
            Assert.Equal(8, s2.Settings.MaxDragHours);
        }
        finally
        {
            if (Directory.Exists(tempDir)) Directory.Delete(tempDir, recursive: true);
        }
    }
}
