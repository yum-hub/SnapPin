namespace SnapPin.Windows;

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        Application.SetHighDpiMode(HighDpiMode.PerMonitorV2);
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);

        using var singleInstance = new Mutex(
            initiallyOwned: true,
            name: @"Local\SnapPin.SingleInstance.v1",
            createdNew: out var createdNew
        );
        if (!createdNew)
        {
            MessageBox.Show(
                "SnapPinはすでに起動しています。\n画面右下の通知領域をご確認ください。",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Information
            );
            return;
        }

        using var context = new SnapPinApplicationContext();
        Application.Run(context);
    }
}
