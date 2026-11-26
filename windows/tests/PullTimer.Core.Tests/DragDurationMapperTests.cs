using PullTimer.Core.Engine;
using Xunit;

namespace PullTimer.Core.Tests;

public sealed class DragDurationMapperTests
{
    [Fact]
    public void DeadZoneReturnsUnarmedReading()
    {
        var r0 = DragDurationMapper.Reading(0);
        Assert.False(r0.IsArmed);
        Assert.Null(r0.DurationSeconds);

        var r21 = DragDurationMapper.Reading(21.9);
        Assert.False(r21.IsArmed);
        Assert.Null(r21.DurationSeconds);
    }

    [Fact]
    public void FineBandMapsOneToFifteenMinutes()
    {
        var start = DragDurationMapper.Reading(22.0);
        Assert.Equal(60, start.DurationSeconds);

        var end = DragDurationMapper.Reading(139.9);
        Assert.Equal(15 * 60, end.DurationSeconds);
    }

    [Fact]
    public void MediumBandSnapsToFiveMinuteSteps()
    {
        var mid = DragDurationMapper.Reading(210.0);
        Assert.NotNull(mid.DurationSeconds);
        var mins = (int)(mid.DurationSeconds!.Value / 60);
        Assert.Equal(0, mins % 5);
        Assert.InRange(mins, 15, 60);
    }

    [Fact]
    public void LongBandRespectsMaxHours()
    {
        Assert.Equal(12 * 3600, DragDurationMapper.Reading(1000, maxHours: 12).DurationSeconds);
        Assert.Equal(4 * 3600, DragDurationMapper.Reading(1000, maxHours: 4).DurationSeconds);
    }

    [Fact]
    public void DurationFormatterFormatsCorrectly()
    {
        Assert.Equal("01:05", DurationFormatter.MenuBarCountdown(65));
        Assert.Equal("1:01:01", DurationFormatter.MenuBarCountdown(3661));
        Assert.Equal("1 min", DurationFormatter.HumanReadable(60));
        Assert.Equal("1 hr", DurationFormatter.HumanReadable(3600));
        Assert.Equal("1 hr 30 min", DurationFormatter.HumanReadable(5400));
        Assert.Equal("2 hrs", DurationFormatter.HumanReadable(7200));
    }
}
