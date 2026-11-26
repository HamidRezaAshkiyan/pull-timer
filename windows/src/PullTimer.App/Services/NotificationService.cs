using System.Runtime.InteropServices;
using Microsoft.Windows.AppNotifications;
using Microsoft.Windows.AppNotifications.Builder;
using PullTimer.Core.Models;

namespace PullTimer.App.Services;

public sealed partial class NotificationService
{
    public void PlaySound(string soundName)
    {
        uint soundType = soundName switch
        {
            "Asterisk" => 0x00000040,
            "Exclamation" => 0x00000030,
            "Hand" => 0x00000010,
            "Beep" => 0xFFFFFFFF,
            _ => 0x00000000
        };
        MessageBeep(soundType);
    }

    public void NotifyCompleted(PullTimerItem item, PullTimerSettings settings)
    {
        if (settings.SoundEnabled)
        {
            PlaySound(settings.AlertSoundName);
        }

        try
        {
            var notification = new AppNotificationBuilder()
                .AddText("PullTimer — Time's Up")
                .AddText(item.DisplayTitle)
                .BuildNotification();
            AppNotificationManager.Default.Show(notification);
        }
        catch
        {
            // Persistent AlertWindow handles notification reliably even if toast registration is unavailable.
        }
    }

    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool MessageBeep(uint uType);
}
