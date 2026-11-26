namespace PullTimer.Core.Models;

public sealed class PullTimerSettings
{
    public bool ShowTrayCountdown { get; set; } = true;
    public bool SoundEnabled { get; set; } = true;
    public string AlertSoundName { get; set; } = "Default";
    public bool PersistentAlertBanner { get; set; } = true;
    public bool LaunchAtLogin { get; set; } = false;
    public int MaxDragHours { get; set; } = 12;
    public bool GlobalShortcutEnabled { get; set; } = true;
    public bool ShowFloatingPullHandle { get; set; } = true;

    public static readonly string[] AvailableSounds =
    [
        "Default",
        "Asterisk",
        "Exclamation",
        "Hand",
        "Beep"
    ];
}
