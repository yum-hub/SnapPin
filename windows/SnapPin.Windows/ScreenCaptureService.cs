using System.Drawing.Imaging;

namespace SnapPin.Windows;

internal static class ScreenCaptureService
{
    internal static Bitmap CaptureVirtualScreen()
    {
        var virtualScreen = SystemInformation.VirtualScreen;
        if (virtualScreen.Width <= 0 || virtualScreen.Height <= 0)
        {
            throw new InvalidOperationException("撮影できる画面が見つかりませんでした。");
        }

        var screenshot = new Bitmap(virtualScreen.Width, virtualScreen.Height, PixelFormat.Format32bppArgb);
        try
        {
            using var graphics = Graphics.FromImage(screenshot);
            graphics.CopyFromScreen(
                virtualScreen.Location,
                Point.Empty,
                virtualScreen.Size,
                CopyPixelOperation.SourceCopy
            );
            return screenshot;
        }
        catch
        {
            screenshot.Dispose();
            throw;
        }
    }
}
