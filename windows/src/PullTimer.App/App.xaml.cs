using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using PullTimer.App.Services;
using PullTimer.App.Windows;
using PullTimer.Core.Engine;
using PullTimer.Core.Models;

namespace PullTimer.App;

public partial class App : Application
{
    public TimerStore Store { get; }
    public StartupService Startup { get; } = new();
    public NotificationService Notifications { get; } = new();

    private MainWindow? _mainWindow;
    private PullHandleWindow? _pullHandleWindow;
    private TrayIconService? _trayIcon;
    private GlobalHotKeyService? _hotKey;
    private DispatcherQueueTimer? _tickTimer;

    public App()
    {
        InitializeComponent();
        Store = new TimerStore(TimerStore.DefaultStoragePath());
        Store.TimerCompleted += OnTimerCompleted;
    }

    protected override void OnLaunched(LaunchActivatedEventArgs args)
    {
        _mainWindow = new MainWindow(Store, Startup, Notifications, TogglePullHandle, ToggleHotKey);
        _mainWindow.Activate();

        _trayIcon = new TrayIconService(
            onLeftClick: () => ShowMainWindow(),
            onExitRequested: () => ExitApplication()
        );
        _trayIcon.Initialize();

        _hotKey = new GlobalHotKeyService(() =>
        {
            _mainWindow?.DispatcherQueue.TryEnqueue(() => ShowMainWindow(focusQuickAdd: true));
        });
        if (Store.Settings.GlobalShortcutEnabled)
        {
            _hotKey.RegisterCtrlShiftG();
        }

        if (Store.Settings.ShowFloatingPullHandle)
        {
            ShowPullHandle();
        }

        var dispatcher = _mainWindow.DispatcherQueue;
        _tickTimer = dispatcher.CreateTimer();
        _tickTimer.Interval = TimeSpan.FromMilliseconds(500);
        _tickTimer.Tick += (_, _) =>
        {
            Store.Tick();
            UpdateTrayTooltip();
            _mainWindow?.RefreshUI();
            _pullHandleWindow?.RefreshCountdown();
        };
        _tickTimer.Start();

        UpdateTrayTooltip();
    }

    private void OnTimerCompleted(PullTimerItem item)
    {
        _mainWindow?.DispatcherQueue.TryEnqueue(() =>
        {
            Notifications.NotifyCompleted(item, Store.Settings);
            if (Store.Settings.PersistentAlertBanner)
            {
                var alert = new AlertWindow(
                    item,
                    onSnooze: seconds => Store.Snooze(item.Id, seconds),
                    onDismiss: () => { }
                );
                alert.Activate();
            }
        });
    }

    private void ShowMainWindow(bool focusQuickAdd = false)
    {
        if (_mainWindow is null) return;
        _mainWindow.ShowAndBringToFront(focusQuickAdd);
    }

    private void ShowPullHandle()
    {
        if (_pullHandleWindow is null)
        {
            _pullHandleWindow = new PullHandleWindow(Store, () => ShowMainWindow());
        }
        _pullHandleWindow.Activate();
    }

    private void TogglePullHandle(bool enabled)
    {
        if (enabled)
        {
            ShowPullHandle();
        }
        else
        {
            _pullHandleWindow?.Close();
            _pullHandleWindow = null;
        }
    }

    private void ToggleHotKey(bool enabled)
    {
        if (enabled) _hotKey?.RegisterCtrlShiftG();
        else _hotKey?.Unregister();
    }

    private void UpdateTrayTooltip()
    {
        if (_trayIcon is null) return;
        var next = Store.NextExpiringTimer();
        if (Store.Settings.ShowTrayCountdown && next is not null)
        {
            var rem = DurationFormatter.MenuBarCountdown(next.RemainingSeconds());
            _trayIcon.UpdateTooltip($"PullTimer — {rem} ({next.DisplayTitle})");
        }
        else
        {
            _trayIcon.UpdateTooltip("PullTimer — Elastic Drag Timers");
        }
    }

    private void ExitApplication()
    {
        _tickTimer?.Stop();
        _hotKey?.Dispose();
        _trayIcon?.Dispose();
        _pullHandleWindow?.Close();
        _mainWindow?.ForceClose();
        Exit();
    }
}
