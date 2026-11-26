using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Input;
using PullTimer.Core.Engine;
using Windows.Foundation;
using Windows.Graphics;

namespace PullTimer.App.Windows;

/// <summary>
/// Always-on-top compact floating pull handle for Windows.
/// Click-and-drag downward/away from the handle to stretch the elastic duration mapper,
/// then release to create a timer immediately (or click to open the main window).
/// </summary>
public sealed partial class PullHandleWindow : Window
{
    private readonly TimerStore _store;
    private readonly Action _onOpenMain;

    private bool _isTracking;
    private bool _isDragging;
    private Point _pressOrigin;
    private DragReading _latestReading;

    public PullHandleWindow(TimerStore store, Action onOpenMain)
    {
        InitializeComponent();
        _store = store;
        _onOpenMain = onOpenMain;

        ConfigureOverlayWindow();
        RefreshCountdown();
    }

    private void ConfigureOverlayWindow()
    {
        if (AppWindow.Presenter is OverlappedPresenter presenter)
        {
            presenter.IsAlwaysOnTop = true;
            presenter.IsResizable = false;
            presenter.IsMinimizable = false;
            presenter.IsMaximizable = false;
            presenter.SetBorderAndTitleBar(false, false);
        }

        AppWindow.IsShownInSwitchers = false;
        var display = DisplayArea.GetFromWindowId(AppWindow.Id, DisplayAreaFallback.Primary);
        var width = 185;
        var height = 38;
        var x = display.WorkArea.X + display.WorkArea.Width - width - 20;
        var y = display.WorkArea.Y + 14;
        AppWindow.MoveAndResize(new RectInt32(x, y, width, height));
    }

    public void RefreshCountdown()
    {
        if (_isDragging) return;
        var next = _store.NextExpiringTimer();
        if (next is not null && _store.Settings.ShowTrayCountdown)
        {
            var count = _store.ActiveTimers().Count;
            var badge = count > 1 ? $" ({count})" : string.Empty;
            StatusText.Text = $"{DurationFormatter.MenuBarCountdown(next.RemainingSeconds())}{badge}";
        }
        else
        {
            StatusText.Text = "Pull to set timer";
        }
    }

    private void Handle_PointerPressed(object sender, PointerRoutedEventArgs e)
    {
        _isTracking = true;
        _isDragging = false;
        _pressOrigin = e.GetCurrentPoint(RootGrid).Position;
        _latestReading = default;
        RootGrid.CapturePointer(e.Pointer);
    }

    private void Handle_PointerMoved(object sender, PointerRoutedEventArgs e)
    {
        if (!_isTracking) return;
        var current = e.GetCurrentPoint(RootGrid).Position;
        var dx = current.X - _pressOrigin.X;
        var dy = current.Y - _pressOrigin.Y;
        var dist = Math.Sqrt(dx * dx + dy * dy);

        if (dist >= 16.0)
        {
            _isDragging = true;
            _latestReading = DragDurationMapper.Reading(dist, _store.Settings.MaxDragHours);
            StatusText.Text = _latestReading.DurationSeconds is double dur
                ? $"{DurationFormatter.HumanReadable(dur)} • {DurationFormatter.TargetClockTime(dur)}"
                : "Release to cancel";
        }
    }

    private void Handle_PointerReleased(object sender, PointerRoutedEventArgs e)
    {
        if (!_isTracking) return;
        _isTracking = false;
        RootGrid.ReleasePointerCapture(e.Pointer);

        if (_isDragging)
        {
            _isDragging = false;
            if (_latestReading.DurationSeconds is double duration)
            {
                _store.AddTimer(string.Empty, duration);
            }
            RefreshCountdown();
        }
        else
        {
            _onOpenMain();
        }
    }
}
