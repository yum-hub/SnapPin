namespace SnapPin.Windows;

internal sealed class SnapPinApplicationContext : ApplicationContext
{
    private const int CaptureHotKeyIdentifier = 1;
    private const int HistoryHotKeyIdentifier = 2;

    private readonly HistoryStore _historyStore = new();
    private readonly HashSet<PinForm> _pins = [];
    private readonly HotKeyWindow _hotKeyWindow = new();
    private readonly ContextMenuStrip _trayMenu = new();
    private readonly NotifyIcon _notifyIcon;
    private readonly ToolStripMenuItem _startupMenuItem;
    private bool _captureHotKeyRegistered;
    private bool _historyHotKeyRegistered;
    private bool _isCapturing;
    private bool _isCleanedUp;
    private HistoryForm? _historyForm;

    internal SnapPinApplicationContext()
    {
        var captureMenuItem = new ToolStripMenuItem("範囲を撮影してピン留め");
        captureMenuItem.Click += async (_, _) => await BeginCaptureAsync();

        var historyMenuItem = new ToolStripMenuItem("履歴を表示");
        historyMenuItem.Click += (_, _) => ShowHistory();

        _startupMenuItem = new ToolStripMenuItem("Windowsログイン時に自動起動")
        {
            Checked = StartupRegistration.IsEnabled()
        };
        _startupMenuItem.Click += (_, _) => ToggleStartup();

        var exitMenuItem = new ToolStripMenuItem("SnapPinを終了");
        exitMenuItem.Click += (_, _) => ExitThread();

        _trayMenu.Items.Add(captureMenuItem);
        _trayMenu.Items.Add(historyMenuItem);
        _trayMenu.Items.Add(new ToolStripSeparator());
        _trayMenu.Items.Add(_startupMenuItem);
        _trayMenu.Items.Add(new ToolStripSeparator());
        _trayMenu.Items.Add(exitMenuItem);

        _notifyIcon = new NotifyIcon
        {
            ContextMenuStrip = _trayMenu,
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath) ?? SystemIcons.Application,
            Text = "SnapPin",
            Visible = true
        };
        _notifyIcon.DoubleClick += (_, _) => ShowHistory();

        _hotKeyWindow.HotKeyPressed += HandleHotKey;
        var modifiers = NativeMethods.ModControl | NativeMethods.ModAlt | NativeMethods.ModNoRepeat;
        _captureHotKeyRegistered = NativeMethods.RegisterHotKey(
            _hotKeyWindow.Handle,
            CaptureHotKeyIdentifier,
            modifiers,
            (uint)Keys.D2
        );
        _historyHotKeyRegistered = NativeMethods.RegisterHotKey(
            _hotKeyWindow.Handle,
            HistoryHotKeyIdentifier,
            modifiers,
            (uint)Keys.H
        );

        if (!_captureHotKeyRegistered || !_historyHotKeyRegistered)
        {
            MessageBox.Show(
                "一部のショートカットを登録できませんでした。\n別のアプリが同じキーを使っている可能性があります。\nタスクトレイのSnapPinアイコンから操作できます。",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning
            );
        }
    }

    protected override void ExitThreadCore()
    {
        Cleanup();
        base.ExitThreadCore();
    }

    private void HandleHotKey(object? sender, int identifier)
    {
        if (identifier == CaptureHotKeyIdentifier)
        {
            _ = BeginCaptureAsync();
        }
        else if (identifier == HistoryHotKeyIdentifier)
        {
            ShowHistory();
        }
    }

    private async Task BeginCaptureAsync()
    {
        if (_isCapturing)
        {
            return;
        }

        _isCapturing = true;
        var visiblePins = _pins.Where(pin => pin.Visible && !pin.IsDisposed).ToArray();
        try
        {
            foreach (var pin in visiblePins)
            {
                pin.Hide();
            }

            await Task.Delay(150);
            using var selectionForm = new SelectionForm(ScreenCaptureService.CaptureVirtualScreen());
            if (selectionForm.ShowDialog() != DialogResult.OK)
            {
                return;
            }

            var image = selectionForm.DetachSelectedImage();
            if (image is null)
            {
                return;
            }

            try
            {
                _historyStore.Save(image);
                ShowPin(image);
            }
            catch
            {
                image.Dispose();
                throw;
            }
        }
        catch (Exception exception)
        {
            MessageBox.Show(
                $"画面を撮影できませんでした。\n\n{exception.Message}",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning
            );
        }
        finally
        {
            foreach (var pin in visiblePins)
            {
                if (!pin.IsDisposed)
                {
                    pin.Show();
                }
            }
            _isCapturing = false;
        }
    }

    private void ShowPin(Bitmap image)
    {
        var pin = new PinForm(image);
        pin.PinClosed += (_, _) => _pins.Remove(pin);
        _pins.Add(pin);
        pin.Show();
    }

    private void ShowHistory()
    {
        if (_historyForm is { IsDisposed: false })
        {
            _historyForm.Activate();
            _historyForm.BringToFront();
            return;
        }

        var historyForm = new HistoryForm(_historyStore, ShowPin);
        historyForm.FormClosed += (_, _) =>
        {
            if (ReferenceEquals(_historyForm, historyForm))
            {
                _historyForm = null;
            }
        };
        _historyForm = historyForm;
        historyForm.Show();
        historyForm.Activate();
    }

    private void ToggleStartup()
    {
        var enable = !_startupMenuItem.Checked;
        try
        {
            StartupRegistration.SetEnabled(enable);
            _startupMenuItem.Checked = enable;
        }
        catch (Exception exception)
        {
            MessageBox.Show(
                $"自動起動の設定を変更できませんでした。\n\n{exception.Message}",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning
            );
        }
    }

    private void Cleanup()
    {
        if (_isCleanedUp)
        {
            return;
        }
        _isCleanedUp = true;

        if (_captureHotKeyRegistered)
        {
            NativeMethods.UnregisterHotKey(_hotKeyWindow.Handle, CaptureHotKeyIdentifier);
            _captureHotKeyRegistered = false;
        }
        if (_historyHotKeyRegistered)
        {
            NativeMethods.UnregisterHotKey(_hotKeyWindow.Handle, HistoryHotKeyIdentifier);
            _historyHotKeyRegistered = false;
        }

        _hotKeyWindow.Dispose();
        _historyForm?.Close();
        foreach (var pin in _pins.ToArray())
        {
            pin.Close();
        }
        _pins.Clear();

        _notifyIcon.Visible = false;
        _notifyIcon.Dispose();
        _trayMenu.Dispose();
    }
}
