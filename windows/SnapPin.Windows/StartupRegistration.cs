using Microsoft.Win32;

namespace SnapPin.Windows;

internal static class StartupRegistration
{
    private const string RunKeyPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string ValueName = "SnapPin";

    internal static bool IsEnabled()
    {
        using var key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: false);
        var registeredCommand = key?.GetValue(ValueName) as string;
        var executablePath = Environment.ProcessPath;
        return !string.IsNullOrWhiteSpace(executablePath)
            && string.Equals(
                registeredCommand,
                $"\"{executablePath}\"",
                StringComparison.OrdinalIgnoreCase
            );
    }

    internal static void SetEnabled(bool enabled)
    {
        if (!enabled)
        {
            using var key = Registry.CurrentUser.OpenSubKey(RunKeyPath, writable: true);
            key?.DeleteValue(ValueName, throwOnMissingValue: false);
            return;
        }

        var executablePath = Environment.ProcessPath;
        if (string.IsNullOrWhiteSpace(executablePath))
        {
            throw new InvalidOperationException("SnapPin.exeの場所を確認できませんでした。");
        }

        using var writableKey = Registry.CurrentUser.CreateSubKey(RunKeyPath, writable: true);
        writableKey.SetValue(ValueName, $"\"{executablePath}\"", RegistryValueKind.String);
    }
}
