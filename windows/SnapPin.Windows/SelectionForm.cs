using System.Drawing.Imaging;

namespace SnapPin.Windows;

internal sealed class SelectionForm : Form
{
    private readonly Bitmap _screenshot;
    private Point? _dragStart;
    private Rectangle _selection;
    private Bitmap? _selectedImage;

    internal SelectionForm(Bitmap screenshot)
    {
        _screenshot = screenshot;

        AutoScaleMode = AutoScaleMode.None;
        BackColor = Color.Black;
        Bounds = SystemInformation.VirtualScreen;
        Cursor = Cursors.Cross;
        DoubleBuffered = true;
        FormBorderStyle = FormBorderStyle.None;
        KeyPreview = true;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        TopMost = true;
    }

    internal Bitmap? DetachSelectedImage()
    {
        var image = _selectedImage;
        _selectedImage = null;
        return image;
    }

    protected override void OnShown(EventArgs eventArgs)
    {
        base.OnShown(eventArgs);
        Activate();
        Focus();
    }

    protected override void OnPaint(PaintEventArgs eventArgs)
    {
        base.OnPaint(eventArgs);

        eventArgs.Graphics.DrawImageUnscaled(_screenshot, Point.Empty);

        using (var shade = new SolidBrush(Color.FromArgb(110, Color.Black)))
        {
            eventArgs.Graphics.FillRectangle(shade, ClientRectangle);
        }

        if (_selection.Width <= 0 || _selection.Height <= 0)
        {
            DrawInstructions(eventArgs.Graphics);
            return;
        }

        eventArgs.Graphics.DrawImage(
            _screenshot,
            _selection,
            _selection,
            GraphicsUnit.Pixel
        );

        using var border = new Pen(Color.Gold, 2);
        var borderRectangle = Rectangle.Inflate(_selection, -1, -1);
        eventArgs.Graphics.DrawRectangle(border, borderRectangle);
    }

    protected override void OnMouseDown(MouseEventArgs eventArgs)
    {
        base.OnMouseDown(eventArgs);
        if (eventArgs.Button != MouseButtons.Left)
        {
            return;
        }

        _dragStart = eventArgs.Location;
        _selection = Rectangle.Empty;
        Capture = true;
        Invalidate();
    }

    protected override void OnMouseMove(MouseEventArgs eventArgs)
    {
        base.OnMouseMove(eventArgs);
        if (_dragStart is not Point start || eventArgs.Button != MouseButtons.Left)
        {
            return;
        }

        _selection = NormalizeRectangle(start, eventArgs.Location);
        _selection = Rectangle.Intersect(_selection, ClientRectangle);
        Invalidate();
    }

    protected override void OnMouseUp(MouseEventArgs eventArgs)
    {
        base.OnMouseUp(eventArgs);
        Capture = false;

        if (eventArgs.Button != MouseButtons.Left || _dragStart is null)
        {
            return;
        }

        _dragStart = null;
        var imageBounds = new Rectangle(Point.Empty, _screenshot.Size);
        var clippedSelection = Rectangle.Intersect(_selection, imageBounds);
        if (clippedSelection.Width < 2 || clippedSelection.Height < 2)
        {
            _selection = Rectangle.Empty;
            Invalidate();
            return;
        }

        _selectedImage = _screenshot.Clone(clippedSelection, PixelFormat.Format32bppArgb);
        DialogResult = DialogResult.OK;
        Close();
    }

    protected override void OnKeyDown(KeyEventArgs eventArgs)
    {
        if (eventArgs.KeyCode == Keys.Escape)
        {
            DialogResult = DialogResult.Cancel;
            Close();
            return;
        }

        base.OnKeyDown(eventArgs);
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _selectedImage?.Dispose();
            _screenshot.Dispose();
        }

        base.Dispose(disposing);
    }

    private static Rectangle NormalizeRectangle(Point first, Point second)
    {
        var left = Math.Min(first.X, second.X);
        var top = Math.Min(first.Y, second.Y);
        var right = Math.Max(first.X, second.X);
        var bottom = Math.Max(first.Y, second.Y);
        return Rectangle.FromLTRB(left, top, right, bottom);
    }

    private void DrawInstructions(Graphics graphics)
    {
        const string text = "ドラッグして範囲を選択  •  Escでキャンセル";
        using var font = new Font("Segoe UI", 16, FontStyle.Bold);
        var textSize = graphics.MeasureString(text, font);
        var point = new PointF(
            (ClientSize.Width - textSize.Width) / 2,
            (ClientSize.Height - textSize.Height) / 2
        );

        using var background = new SolidBrush(Color.FromArgb(180, Color.Black));
        graphics.FillRectangle(
            background,
            point.X - 12,
            point.Y - 8,
            textSize.Width + 24,
            textSize.Height + 16
        );
        TextRenderer.DrawText(
            graphics,
            text,
            font,
            Point.Round(point),
            Color.White,
            TextFormatFlags.NoPadding
        );
    }
}
