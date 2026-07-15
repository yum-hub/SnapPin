using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

namespace SnapPin.Windows;

internal sealed class PinForm : Form
{
    private const int ResizeBorderThickness = 32;

    private readonly Bitmap _image;
    private readonly ContextMenuStrip _contextMenu;
    private readonly double _minimumScale;
    private readonly double _maximumScale;
    private double _scale;
    private bool _dragging;
    private Point _dragStartCursor;
    private Point _dragStartLocation;
    private ResizeEdges _resizeEdges;
    private Point _resizeStartCursor;
    private Rectangle _resizeStartBounds;

    internal event EventHandler? PinClosed;

    internal PinForm(Bitmap image)
    {
        _image = image;
        if (_image.Width <= 0 || _image.Height <= 0)
        {
            throw new ArgumentException("表示できない画像です。", nameof(image));
        }

        AutoScaleMode = AutoScaleMode.None;
        BackColor = Color.Black;
        DoubleBuffered = true;
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.CenterScreen;
        TopMost = true;

        _maximumScale = Math.Min(1200d / _image.Width, 900d / _image.Height);
        var requestedMinimum = Math.Max(100d / _image.Width, 60d / _image.Height);
        _minimumScale = Math.Min(_maximumScale, requestedMinimum);
        _scale = Math.Clamp(
            Math.Min(1d, Math.Min(520d / _image.Width, 420d / _image.Height)),
            _minimumScale,
            _maximumScale
        );
        ApplyScale(keepCenter: false);

        _contextMenu = BuildContextMenu();
        ContextMenuStrip = _contextMenu;
    }

    protected override bool ShowWithoutActivation => true;

    protected override void OnPaint(PaintEventArgs eventArgs)
    {
        base.OnPaint(eventArgs);
        eventArgs.Graphics.InterpolationMode = InterpolationMode.HighQualityBicubic;
        eventArgs.Graphics.PixelOffsetMode = PixelOffsetMode.HighQuality;
        eventArgs.Graphics.DrawImage(_image, ClientRectangle);

        using var border = new Pen(Color.FromArgb(100, Color.White));
        eventArgs.Graphics.DrawRectangle(border, 0, 0, ClientSize.Width - 1, ClientSize.Height - 1);
    }

    protected override void OnMouseDown(MouseEventArgs eventArgs)
    {
        base.OnMouseDown(eventArgs);
        if (eventArgs.Button != MouseButtons.Left)
        {
            return;
        }

        _resizeEdges = GetResizeEdges(eventArgs.Location);
        if (_resizeEdges != ResizeEdges.None)
        {
            _resizeStartCursor = Control.MousePosition;
            _resizeStartBounds = Bounds;
            Capture = true;
            return;
        }

        _dragging = true;
        _dragStartCursor = Control.MousePosition;
        _dragStartLocation = Location;
        Capture = true;
    }

    protected override void OnMouseMove(MouseEventArgs eventArgs)
    {
        base.OnMouseMove(eventArgs);
        if (_resizeEdges != ResizeEdges.None && eventArgs.Button == MouseButtons.Left)
        {
            ResizeFromCursor(Control.MousePosition);
            return;
        }

        if (_dragging && eventArgs.Button == MouseButtons.Left)
        {
            var cursor = Control.MousePosition;
            Location = new Point(
                _dragStartLocation.X + cursor.X - _dragStartCursor.X,
                _dragStartLocation.Y + cursor.Y - _dragStartCursor.Y
            );
            return;
        }

        if (!_dragging)
        {
            Cursor = GetResizeCursor(GetResizeEdges(eventArgs.Location));
        }
    }

    protected override void OnMouseUp(MouseEventArgs eventArgs)
    {
        base.OnMouseUp(eventArgs);
        if (eventArgs.Button == MouseButtons.Left)
        {
            _dragging = false;
            _resizeEdges = ResizeEdges.None;
            Capture = false;
            Cursor = GetResizeCursor(GetResizeEdges(eventArgs.Location));
        }
    }

    protected override void OnMouseLeave(EventArgs eventArgs)
    {
        base.OnMouseLeave(eventArgs);
        if (!_dragging && _resizeEdges == ResizeEdges.None)
        {
            Cursor = Cursors.Default;
        }
    }

    protected override void OnMouseWheel(MouseEventArgs eventArgs)
    {
        base.OnMouseWheel(eventArgs);
        var wheelSteps = eventArgs.Delta / 120d;
        _scale = Math.Clamp(_scale * Math.Pow(1.1, wheelSteps), _minimumScale, _maximumScale);
        ApplyScale(keepCenter: true);
    }

    protected override void OnFormClosed(FormClosedEventArgs eventArgs)
    {
        base.OnFormClosed(eventArgs);
        PinClosed?.Invoke(this, EventArgs.Empty);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _contextMenu?.Dispose();
            _image.Dispose();
        }

        base.Dispose(disposing);
    }

    private ContextMenuStrip BuildContextMenu()
    {
        var menu = new ContextMenuStrip();
        menu.Items.Add("画像をコピー", null, (_, _) => CopyImage());
        menu.Items.Add("PNGで保存…", null, (_, _) => SaveImage());
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("ピンを閉じる", null, (_, _) => Close());
        return menu;
    }

    private void CopyImage()
    {
        try
        {
            using var clipboardImage = new Bitmap(_image);
            Clipboard.SetImage(clipboardImage);
        }
        catch (Exception exception)
        {
            ShowError("画像をコピーできませんでした。", exception);
        }
    }

    private void SaveImage()
    {
        using var dialog = new SaveFileDialog
        {
            AddExtension = true,
            DefaultExt = "png",
            FileName = $"SnapPin-{DateTime.Now:yyyyMMdd-HHmmss}.png",
            Filter = "PNG画像 (*.png)|*.png",
            OverwritePrompt = true,
            Title = "画像を保存"
        };

        if (dialog.ShowDialog(this) != DialogResult.OK)
        {
            return;
        }

        try
        {
            _image.Save(dialog.FileName, ImageFormat.Png);
        }
        catch (Exception exception)
        {
            ShowError("画像を保存できませんでした。", exception);
        }
    }

    private void ApplyScale(bool keepCenter)
    {
        var previousCenter = new Point(Bounds.Left + Bounds.Width / 2, Bounds.Top + Bounds.Height / 2);
        var size = new Size(
            Math.Max(1, (int)Math.Round(_image.Width * _scale)),
            Math.Max(1, (int)Math.Round(_image.Height * _scale))
        );

        ClientSize = size;
        if (keepCenter)
        {
            Location = new Point(previousCenter.X - Width / 2, previousCenter.Y - Height / 2);
        }

        Invalidate();
    }

    private ResizeEdges GetResizeEdges(Point location)
    {
        var scaledThickness = Math.Max(1, (int)Math.Round(ResizeBorderThickness * DeviceDpi / 96d));
        var horizontalThickness = Math.Min(scaledThickness, Math.Max(1, ClientSize.Width / 3));
        var verticalThickness = Math.Min(scaledThickness, Math.Max(1, ClientSize.Height / 3));
        var edges = ResizeEdges.None;

        if (location.X < horizontalThickness)
        {
            edges |= ResizeEdges.Left;
        }
        else if (location.X >= ClientSize.Width - horizontalThickness)
        {
            edges |= ResizeEdges.Right;
        }

        if (location.Y < verticalThickness)
        {
            edges |= ResizeEdges.Top;
        }
        else if (location.Y >= ClientSize.Height - verticalThickness)
        {
            edges |= ResizeEdges.Bottom;
        }

        return edges;
    }

    private static Cursor GetResizeCursor(ResizeEdges edges)
    {
        return edges switch
        {
            ResizeEdges.Top | ResizeEdges.Left => Cursors.SizeNWSE,
            ResizeEdges.Bottom | ResizeEdges.Right => Cursors.SizeNWSE,
            ResizeEdges.Top | ResizeEdges.Right => Cursors.SizeNESW,
            ResizeEdges.Bottom | ResizeEdges.Left => Cursors.SizeNESW,
            ResizeEdges.Left or ResizeEdges.Right => Cursors.SizeWE,
            ResizeEdges.Top or ResizeEdges.Bottom => Cursors.SizeNS,
            _ => Cursors.Default
        };
    }

    private void ResizeFromCursor(Point cursor)
    {
        var deltaX = cursor.X - _resizeStartCursor.X;
        var deltaY = cursor.Y - _resizeStartCursor.Y;
        var horizontal = (_resizeEdges & (ResizeEdges.Left | ResizeEdges.Right)) != 0;
        var vertical = (_resizeEdges & (ResizeEdges.Top | ResizeEdges.Bottom)) != 0;
        double requestedScale;

        if (horizontal && vertical)
        {
            var requestedWidth = _resizeStartBounds.Width
                + ((_resizeEdges & ResizeEdges.Left) != 0 ? -deltaX : deltaX);
            var requestedHeight = _resizeStartBounds.Height
                + ((_resizeEdges & ResizeEdges.Top) != 0 ? -deltaY : deltaY);
            requestedScale = (
                requestedWidth * (double)_image.Width
                + requestedHeight * (double)_image.Height
            ) / (
                _image.Width * (double)_image.Width
                + _image.Height * (double)_image.Height
            );
        }
        else if (horizontal)
        {
            var requestedWidth = _resizeStartBounds.Width
                + ((_resizeEdges & ResizeEdges.Left) != 0 ? -deltaX : deltaX);
            requestedScale = requestedWidth / (double)_image.Width;
        }
        else
        {
            var requestedHeight = _resizeStartBounds.Height
                + ((_resizeEdges & ResizeEdges.Top) != 0 ? -deltaY : deltaY);
            requestedScale = requestedHeight / (double)_image.Height;
        }

        _scale = Math.Clamp(requestedScale, _minimumScale, _maximumScale);
        var width = Math.Max(1, (int)Math.Round(_image.Width * _scale));
        var height = Math.Max(1, (int)Math.Round(_image.Height * _scale));
        var x = _resizeStartBounds.Left;
        var y = _resizeStartBounds.Top;

        if ((_resizeEdges & ResizeEdges.Left) != 0)
        {
            x = _resizeStartBounds.Right - width;
        }
        else if (!horizontal)
        {
            x = _resizeStartBounds.Left + (_resizeStartBounds.Width - width) / 2;
        }

        if ((_resizeEdges & ResizeEdges.Top) != 0)
        {
            y = _resizeStartBounds.Bottom - height;
        }
        else if (!vertical)
        {
            y = _resizeStartBounds.Top + (_resizeStartBounds.Height - height) / 2;
        }

        Bounds = new Rectangle(x, y, width, height);
        Invalidate();
    }

    private void ShowError(string message, Exception exception)
    {
        MessageBox.Show(
            this,
            $"{message}\n\n{exception.Message}",
            "SnapPin",
            MessageBoxButtons.OK,
            MessageBoxIcon.Warning
        );
    }

    [Flags]
    private enum ResizeEdges
    {
        None = 0,
        Left = 1,
        Top = 2,
        Right = 4,
        Bottom = 8
    }
}
