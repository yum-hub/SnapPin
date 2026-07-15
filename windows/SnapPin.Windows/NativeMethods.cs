using System.Runtime.InteropServices;

namespace SnapPin.Windows;

internal static partial class NativeMethods
{
    internal const int WmHotKey = 0x0312;
    internal const uint ModAlt = 0x0001;
    internal const uint ModControl = 0x0002;
    internal const uint ModNoRepeat = 0x4000;
    internal static readonly IntPtr HwndMessage = new(-3);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool RegisterHotKey(IntPtr windowHandle, int identifier, uint modifiers, uint virtualKey);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool UnregisterHotKey(IntPtr windowHandle, int identifier);
}

internal sealed class HotKeyWindow : NativeWindow, IDisposable
{
    internal event EventHandler<int>? HotKeyPressed;

    internal HotKeyWindow()
    {
        CreateHandle(new CreateParams
        {
            Caption = "SnapPin HotKey Window",
            Parent = NativeMethods.HwndMessage
        });
    }

    protected override void WndProc(ref Message message)
    {
        if (message.Msg == NativeMethods.WmHotKey)
        {
            HotKeyPressed?.Invoke(this, message.WParam.ToInt32());
        }

        base.WndProc(ref message);
    }

    public void Dispose()
    {
        DestroyHandle();
    }
}
