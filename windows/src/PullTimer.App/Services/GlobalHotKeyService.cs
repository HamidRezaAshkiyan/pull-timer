using System.Runtime.InteropServices;

namespace PullTimer.App.Services;

/// <summary>
/// Registers a global Ctrl+Shift+G hotkey using Win32 RegisterHotKey on a dedicated message-only window.
/// </summary>
public sealed partial class GlobalHotKeyService : IDisposable
{
    private const int HotKeyId = 0x5054;
    private const uint ModControl = 0x0002;
    private const uint ModShift = 0x0004;
    private const uint VkG = 0x47;
    private const uint WmHotKey = 0x0312;

    private readonly Action _onTriggered;
    private Thread? _messageThread;
    private uint _threadId;
    private bool _registered;

    public GlobalHotKeyService(Action onTriggered)
    {
        _onTriggered = onTriggered;
    }

    public void RegisterCtrlShiftG()
    {
        if (_registered) return;
        _registered = true;
        _messageThread = new Thread(RunLoop)
        {
            IsBackground = true,
            Name = "PullTimer.HotKeyLoop"
        };
        _messageThread.Start();
    }

    public void Unregister()
    {
        if (!_registered) return;
        _registered = false;
        if (_threadId != 0)
        {
            PostThreadMessage(_threadId, 0x0012 /* WM_QUIT */, nint.Zero, nint.Zero);
        }
    }

    private void RunLoop()
    {
        _threadId = GetCurrentThreadId();
        RegisterHotKey(nint.Zero, HotKeyId, ModControl | ModShift, VkG);
        try
        {
            while (GetMessage(out var msg, nint.Zero, 0, 0) > 0)
            {
                if (msg.message == WmHotKey && msg.wParam == HotKeyId)
                {
                    _onTriggered();
                }
            }
        }
        finally
        {
            UnregisterHotKey(nint.Zero, HotKeyId);
        }
    }

    public void Dispose() => Unregister();

    [StructLayout(LayoutKind.Sequential)]
    private struct Msg
    {
        public nint hwnd;
        public uint message;
        public nint wParam;
        public nint lParam;
        public uint time;
        public int ptX;
        public int ptY;
    }

    [LibraryImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool RegisterHotKey(nint hWnd, int id, uint fsModifiers, uint vk);

    [LibraryImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool UnregisterHotKey(nint hWnd, int id);

    [LibraryImport("user32.dll")]
    private static partial int GetMessage(out Msg lpMsg, nint hWnd, uint wMsgFilterMin, uint wMsgFilterMax);

    [LibraryImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static partial bool PostThreadMessage(uint idThread, uint msg, nint wParam, nint lParam);

    [LibraryImport("kernel32.dll")]
    private static partial uint GetCurrentThreadId();
}
