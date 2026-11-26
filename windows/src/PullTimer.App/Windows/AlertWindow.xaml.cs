using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using PullTimer.Core.Models;
using Windows.Graphics;

namespace PullTimer.App.Windows;

public sealed partial class AlertWindow : Window
{
    private readonly Action<double> _onSnooze;
    private readonly Action _onDismiss;

    public AlertWindow(PullTimerItem item, Action<double> onSnooze, Action onDismiss)
    {
        InitializeComponent();
        _onSnooze = onSnooze;
        _onDismiss = onDismiss;
        TitleText.Text = item.DisplayTitle;

        if (AppWindow.Presenter is OverlappedPresenter presenter)
        {
            presenter.IsAlwaysOnTop = true;
            presenter.IsResizable = false;
            presenter.SetBorderAndTitleBar(false, false);
        }

        var display = DisplayArea.GetFromWindowId(AppWindow.Id, DisplayAreaFallback.Primary);
        const int w = 340;
        const int h = 132;
        AppWindow.MoveAndResize(new RectInt32(
            display.WorkArea.X + display.WorkArea.Width - w - 18,
            display.WorkArea.Y + display.WorkArea.Height - h - 18,
            w,
            h));
    }

    private void Snooze5_Click(object sender, RoutedEventArgs e)
    {
        _onSnooze(300);
        Close();
    }

    private void Snooze10_Click(object sender, RoutedEventArgs e)
    {
        _onSnooze(600);
        Close();
    }

    private void Dismiss_Click(object sender, RoutedEventArgs e)
    {
        _onDismiss();
        Close();
    }
}
