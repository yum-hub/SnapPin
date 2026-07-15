using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

namespace SnapPin.Windows;

internal sealed class HistoryForm : Form
{
    private readonly HistoryStore _store;
    private readonly Action<Bitmap> _restoreImage;
    private readonly Label _titleLabel;
    private readonly FlowLayoutPanel _listPanel;
    private readonly List<Bitmap> _loadedImages = [];

    internal HistoryForm(HistoryStore store, Action<Bitmap> restoreImage)
    {
        _store = store;
        _restoreImage = restoreImage;

        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(640, 500);
        MinimumSize = new Size(480, 340);
        StartPosition = FormStartPosition.CenterScreen;
        Text = "スクリーンショット履歴";

        var header = new Panel
        {
            Dock = DockStyle.Top,
            Height = 58,
            Padding = new Padding(16, 12, 16, 8)
        };

        _titleLabel = new Label
        {
            AutoSize = true,
            Font = new Font("Segoe UI", 15, FontStyle.Bold),
            Location = new Point(16, 17),
            Text = "履歴"
        };

        var deleteButton = new Button
        {
            Anchor = AnchorStyles.Top | AnchorStyles.Right,
            Location = new Point(header.ClientSize.Width - 108, 13),
            Size = new Size(92, 32),
            Text = "全削除"
        };
        deleteButton.Click += (_, _) => DeleteAll();
        header.Resize += (_, _) => deleteButton.Left = header.ClientSize.Width - deleteButton.Width - 16;
        header.Controls.Add(_titleLabel);
        header.Controls.Add(deleteButton);

        _listPanel = new FlowLayoutPanel
        {
            AutoScroll = true,
            Dock = DockStyle.Fill,
            FlowDirection = FlowDirection.TopDown,
            Padding = new Padding(12),
            WrapContents = false
        };
        _listPanel.Resize += (_, _) => ResizeRows();

        Controls.Add(_listPanel);
        Controls.Add(header);
        LoadEntries();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            DisposeLoadedImages();
        }

        base.Dispose(disposing);
    }

    private void LoadEntries()
    {
        _listPanel.SuspendLayout();
        ClearRows();

        try
        {
            var entries = _store.LoadEntries();
            _titleLabel.Text = $"履歴（{entries.Count}件）";

            if (entries.Count == 0)
            {
                _listPanel.Controls.Add(new Label
                {
                    AutoSize = false,
                    ForeColor = SystemColors.GrayText,
                    Height = 90,
                    Text = "保存されたスクリーンショットはありません",
                    TextAlign = ContentAlignment.MiddleCenter,
                    Width = RowWidth()
                });
            }
            else
            {
                foreach (var entry in entries)
                {
                    _listPanel.Controls.Add(CreateHistoryRow(entry));
                }
            }
        }
        catch (Exception exception)
        {
            _titleLabel.Text = "履歴";
            MessageBox.Show(
                this,
                $"履歴を読み込めませんでした。\n\n{exception.Message}",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning
            );
        }
        finally
        {
            _listPanel.ResumeLayout();
        }
    }

    private Control CreateHistoryRow(HistoryEntry entry)
    {
        var row = CreateRowPanel();
        try
        {
            using var image = HistoryStore.LoadBitmap(entry.FilePath);
            var thumbnailImage = CreateThumbnail(image, new Size(150, 90));
            _loadedImages.Add(thumbnailImage);

            var thumbnail = new PictureBox
            {
                Image = thumbnailImage,
                Location = new Point(10, 10),
                Size = new Size(150, 90),
                SizeMode = PictureBoxSizeMode.Zoom
            };
            var dateLabel = new Label
            {
                AutoEllipsis = true,
                Location = new Point(176, 20),
                Size = new Size(300, 24),
                Text = entry.ModifiedAt.ToString("yyyy年M月d日 H:mm")
            };
            var restoreButton = new Button
            {
                Location = new Point(176, 57),
                Size = new Size(90, 32),
                Text = "復元"
            };
            restoreButton.Click += (_, _) => RestoreEntry(entry);

            row.Controls.Add(thumbnail);
            row.Controls.Add(dateLabel);
            row.Controls.Add(restoreButton);
        }
        catch
        {
            row.Controls.Add(new Label
            {
                ForeColor = SystemColors.GrayText,
                Location = new Point(16, 42),
                Size = new Size(420, 24),
                Text = "この履歴画像は読み込めません"
            });
        }

        return row;
    }

    private void RestoreEntry(HistoryEntry entry)
    {
        Bitmap? image = null;
        try
        {
            image = HistoryStore.LoadBitmap(entry.FilePath);
            _restoreImage(image);
            image = null;
        }
        catch (Exception exception)
        {
            MessageBox.Show(
                this,
                $"履歴を復元できませんでした。\n\n{exception.Message}",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning
            );
        }
        finally
        {
            image?.Dispose();
        }
    }

    private static Bitmap CreateThumbnail(Bitmap source, Size size)
    {
        var thumbnail = new Bitmap(size.Width, size.Height, PixelFormat.Format32bppPArgb);
        using var graphics = Graphics.FromImage(thumbnail);
        graphics.Clear(Color.Transparent);
        graphics.CompositingQuality = CompositingQuality.HighQuality;
        graphics.InterpolationMode = InterpolationMode.HighQualityBicubic;
        graphics.PixelOffsetMode = PixelOffsetMode.HighQuality;

        var scale = Math.Min((double)size.Width / source.Width, (double)size.Height / source.Height);
        var width = Math.Max(1, (int)Math.Round(source.Width * scale));
        var height = Math.Max(1, (int)Math.Round(source.Height * scale));
        var destination = new Rectangle((size.Width - width) / 2, (size.Height - height) / 2, width, height);
        graphics.DrawImage(source, destination);
        return thumbnail;
    }

    private Panel CreateRowPanel()
    {
        return new Panel
        {
            BorderStyle = BorderStyle.FixedSingle,
            Height = 112,
            Margin = new Padding(0, 0, 0, 10),
            Width = RowWidth()
        };
    }

    private void ResizeRows()
    {
        var width = RowWidth();
        foreach (Control control in _listPanel.Controls)
        {
            control.Width = width;
        }
    }

    private int RowWidth()
    {
        return Math.Max(400, _listPanel.ClientSize.Width - SystemInformation.VerticalScrollBarWidth - 28);
    }

    private void DeleteAll()
    {
        var result = MessageBox.Show(
            this,
            "履歴をすべて削除しますか？\nこの操作は取り消せません。",
            "SnapPin",
            MessageBoxButtons.OKCancel,
            MessageBoxIcon.Warning,
            MessageBoxDefaultButton.Button2
        );
        if (result != DialogResult.OK)
        {
            return;
        }

        try
        {
            _store.DeleteAll();
            LoadEntries();
        }
        catch (Exception exception)
        {
            MessageBox.Show(
                this,
                $"履歴を削除できませんでした。\n\n{exception.Message}",
                "SnapPin",
                MessageBoxButtons.OK,
                MessageBoxIcon.Warning
            );
        }
    }

    private void DisposeLoadedImages()
    {
        foreach (var image in _loadedImages)
        {
            image.Dispose();
        }
        _loadedImages.Clear();
    }

    private void ClearRows()
    {
        foreach (var control in _listPanel.Controls.Cast<Control>().ToArray())
        {
            control.Dispose();
        }
        _listPanel.Controls.Clear();
        DisposeLoadedImages();
    }
}
