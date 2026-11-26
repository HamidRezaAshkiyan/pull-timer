using Microsoft.UI.Composition.SystemBackdrops;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using PullTimer.App.Services;
using PullTimer.Core.Engine;
using PullTimer.Core.Models;
using Windows.Graphics;

namespace PullTimer.App.Windows;

public sealed partial class MainWindow : Window
{
    private readonly TimerStore _store;
    private readonly StartupService _startup;
    private readonly NotificationService _notifications;
    private readonly Action<bool> _onTogglePullHandle;
    private readonly Action<bool> _onToggleHotKey;
    private bool _allowClose;
    private bool _isLoadingSettings;

    public MainWindow(
        TimerStore store,
        StartupService startup,
        NotificationService notifications,
        Action<bool> onTogglePullHandle,
        Action<bool> onToggleHotKey)
    {
        InitializeComponent();
        _store = store;
        _startup = startup;
        _notifications = notifications;
        _onTogglePullHandle = onTogglePullHandle;
        _onToggleHotKey = onToggleHotKey;

        SystemBackdrop = new MicaBackdrop { Kind = MicaKind.BaseAlt };
        AppWindow.Resize(new SizeInt32(440, 620));
        AppWindow.Closing += (_, args) =>
        {
            if (!_allowClose)
            {
                args.Cancel = true;
                AppWindow.Hide();
            }
        };

        LoadSettingsIntoUI();
        RefreshUI();
    }

    public void ShowAndBringToFront(bool focusQuickAdd)
    {
        AppWindow.Show();
        Activate();
        if (focusQuickAdd)
        {
            TitleInput.Focus(FocusState.Programmatic);
        }
    }

    public void ForceClose()
    {
        _allowClose = true;
        Close();
    }

    private void LoadSettingsIntoUI()
    {
        _isLoadingSettings = true;
        FloatingHandleSwitch.IsOn = _store.Settings.ShowFloatingPullHandle;
        SoundSwitch.IsOn = _store.Settings.SoundEnabled;
        PersistentBannerSwitch.IsOn = _store.Settings.PersistentAlertBanner;
        HotKeySwitch.IsOn = _store.Settings.GlobalShortcutEnabled;
        StartupSwitch.IsOn = _startup.IsEnabled;
        _isLoadingSettings = false;
    }

    public void RefreshUI()
    {
        TimersStack.Children.Clear();

        var active = _store.ActiveTimers();
        var completed = _store.CompletedTimers();

        if (active.Count == 0 && completed.Count == 0)
        {
            TimersStack.Children.Add(new TextBlock
            {
                Text = "No active timers. Pull the floating handle or click a preset above.",
                Opacity = 0.6,
                Margin = new Thickness(0, 16, 0, 16)
            });
            return;
        }

        foreach (var item in active)
        {
            TimersStack.Children.Add(BuildActiveRow(item));
        }

        if (completed.Count > 0)
        {
            var header = new Grid { Margin = new Thickness(0, 8, 0, 2) };
            header.Children.Add(new TextBlock { Text = "Completed", FontWeight = Microsoft.UI.Text.FontWeights.SemiBold, Opacity = 0.7 });
            var clearBtn = new Button { Content = "Clear", HorizontalAlignment = HorizontalAlignment.Right };
            clearBtn.Click += (_, _) => { _store.ClearCompleted(); RefreshUI(); };
            header.Children.Add(clearBtn);
            TimersStack.Children.Add(header);

            foreach (var item in completed)
            {
                TimersStack.Children.Add(BuildCompletedRow(item));
            }
        }
    }

    private Border BuildActiveRow(PullTimerItem item)
    {
        var panel = new StackPanel { Spacing = 6 };
        var top = new Grid();
        top.Children.Add(new TextBlock
        {
            Text = item.DisplayTitle,
            FontWeight = Microsoft.UI.Text.FontWeights.SemiBold,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 0, 80, 0)
        });
        top.Children.Add(new TextBlock
        {
            Text = DurationFormatter.MenuBarCountdown(item.RemainingSeconds()),
            FontFamily = new FontFamily("Consolas"),
            FontWeight = Microsoft.UI.Text.FontWeights.Bold,
            HorizontalAlignment = HorizontalAlignment.Right
        });
        panel.Children.Add(top);

        panel.Children.Add(new ProgressBar
        {
            Minimum = 0,
            Maximum = 1,
            Value = item.Progress()
        });

        var actions = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6 };
        var pauseBtn = new Button { Content = item.Status == TimerStatus.Paused ? "Resume" : "Pause" };
        pauseBtn.Click += (_, _) => { _store.TogglePause(item.Id); RefreshUI(); };
        var snoozeBtn = new Button { Content = "+5m" };
        snoozeBtn.Click += (_, _) => { _store.Snooze(item.Id, 300); RefreshUI(); };
        var delBtn = new Button { Content = "Delete" };
        delBtn.Click += (_, _) => { _store.Delete(item.Id); RefreshUI(); };
        actions.Children.Add(pauseBtn);
        actions.Children.Add(snoozeBtn);
        actions.Children.Add(delBtn);
        panel.Children.Add(actions);

        return new Border
        {
            CornerRadius = new CornerRadius(10),
            Padding = new Thickness(12),
            Background = new SolidColorBrush(global::Windows.UI.Color.FromArgb(24, 128, 128, 128)),
            Child = panel
        };
    }

    private Border BuildCompletedRow(PullTimerItem item)
    {
        var grid = new Grid();
        grid.Children.Add(new TextBlock
        {
            Text = item.DisplayTitle,
            Opacity = 0.7,
            VerticalAlignment = VerticalAlignment.Center
        });

        var actions = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 6,
            HorizontalAlignment = HorizontalAlignment.Right
        };
        var restartBtn = new Button { Content = "Restart" };
        restartBtn.Click += (_, _) => { _store.Restart(item.Id); RefreshUI(); };
        var delBtn = new Button { Content = "×" };
        delBtn.Click += (_, _) => { _store.Delete(item.Id); RefreshUI(); };
        actions.Children.Add(restartBtn);
        actions.Children.Add(delBtn);
        grid.Children.Add(actions);

        return new Border
        {
            CornerRadius = new CornerRadius(8),
            Padding = new Thickness(10, 6, 10, 6),
            Background = new SolidColorBrush(global::Windows.UI.Color.FromArgb(14, 128, 128, 128)),
            Child = grid
        };
    }

    private void AddTimer_Click(object sender, RoutedEventArgs e)
    {
        var minutes = double.IsNaN(MinutesInput.Value) ? 5 : Math.Max(1, MinutesInput.Value);
        _store.AddTimer(TitleInput.Text, minutes * 60.0);
        TitleInput.Text = string.Empty;
        RefreshUI();
    }

    private void Preset_Click(object sender, RoutedEventArgs e)
    {
        if (sender is Button btn && btn.Tag is string raw && double.TryParse(raw, out var seconds))
        {
            _store.AddTimer(TitleInput.Text, seconds);
            TitleInput.Text = string.Empty;
            RefreshUI();
        }
    }

    private void FloatingHandleSwitch_Toggled(object sender, RoutedEventArgs e)
    {
        if (_isLoadingSettings) return;
        _store.UpdateSettings(s => s.ShowFloatingPullHandle = FloatingHandleSwitch.IsOn);
        _onTogglePullHandle(FloatingHandleSwitch.IsOn);
    }

    private void SoundSwitch_Toggled(object sender, RoutedEventArgs e)
    {
        if (_isLoadingSettings) return;
        _store.UpdateSettings(s => s.SoundEnabled = SoundSwitch.IsOn);
    }

    private void PersistentBannerSwitch_Toggled(object sender, RoutedEventArgs e)
    {
        if (_isLoadingSettings) return;
        _store.UpdateSettings(s => s.PersistentAlertBanner = PersistentBannerSwitch.IsOn);
    }

    private void HotKeySwitch_Toggled(object sender, RoutedEventArgs e)
    {
        if (_isLoadingSettings) return;
        _store.UpdateSettings(s => s.GlobalShortcutEnabled = HotKeySwitch.IsOn);
        _onToggleHotKey(HotKeySwitch.IsOn);
    }

    private void StartupSwitch_Toggled(object sender, RoutedEventArgs e)
    {
        if (_isLoadingSettings) return;
        _startup.SetEnabled(StartupSwitch.IsOn);
        _store.UpdateSettings(s => s.LaunchAtLogin = StartupSwitch.IsOn);
    }
}
