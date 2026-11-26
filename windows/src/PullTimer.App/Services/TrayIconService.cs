using System.Runtime.InteropServices;

namespace PullTimer.App.Services;

/// <summary>
/// Minimal Win32 system tray icon (Shell_NotifyIcon) with dynamic countdown tooltip.
/// </summary>
public sealed class TrayIconService : IDisposable
{
    private const uint NimAdd = 0x00000000;
    private const uint NimModify = 0x00000001;
    private const uint NimDelete = 0x00000002;
    private const uint NifMessage = 0x00000001;
    private const uint NifIcon = 0x00000002;
    private const uint NifTip = 0x00000004;
    private const uint WmAppTray = 0x8001;
    private const uint WmLButtonUp = 0x0202;
    private const uint WmRButtonUp = 0x0205;

    private readonly Action _onLeftClick;
    private readonly Action _onExitRequested;
    private NotifyIconData _data;
    private bool _added;

    public TrayIconService(Action onLeftClick, Action onExitRequested)
    {
        _onLeftClick = onLeftClick;
        _onExitRequested = onExitRequested;
    }

    public void Initialize()
    {
        var iconPath = Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.ico");
        var hIcon = File.Exists(iconPath)
            ? LoadImage(nint.Zero, iconPath, 1 /* IMAGE_ICON */, 32, 32, 0x0010 /* LR_LOADFROMFILE */)
            : nint.Zero;
        if (hIcon == nint.Zero)
        {
            hIcon = LoadIcon(nint.Zero, (nint)32512 /* IDI_APPLICATION */);
        }
        _data = new NotifyIconData
        {
            cbSize = (uint)Marshal.SizeOf<NotifyIconData>(),
            hWnd = nint.Zero,
            uID = 1,
            uFlags = NifIcon | NifTip | NifMessage,
            uCallbackMessage = WmAppTray,
            hIcon = hIcon,
            szTip = "PullTimer"
        };
        _added = Shell_NotifyIcon(NimAdd, ref _data);
    }

    public void UpdateTooltip(string tooltip)
    {
        if (!_added) return;
        _data.szTip = tooltip.Length > 120 ? tooltip[..120] : tooltip;
        Shell_NotifyIcon(NimModify, ref _data);
    }

    public void HandleTrayMessage(uint lParam)
    {
        if (lParam == WmLButtonUp) _onLeftClick();
        else if (lParam == WmRButtonUp) _onExitRequested();
    }

    public void Dispose()
    {
        if (_added)
        {
            Shell_NotifyIcon(NimDelete, ref _data);
            _added = false;
        }
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct NotifyIconData
    {
        public uint cbSize;
        public nint hWnd;
        public uint uID;
        public uint uFlags;
        public uint uCallbackMessage;
        public nint hIcon;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string szTip;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern bool Shell_NotifyIcon(uint dwMessage, ref NotifyIconData lpData);

    [DllImport("user32.dll")]
    private static extern nint LoadIcon(nint hInstance, nint lpIconName);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern nint LoadImage(nint hInst, string name, uint type, int cx, int cy, uint fuLoad);
}
