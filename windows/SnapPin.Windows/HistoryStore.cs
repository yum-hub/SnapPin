using System.Drawing.Imaging;

namespace SnapPin.Windows;

internal sealed record HistoryEntry(string FilePath, DateTime ModifiedAt);

internal sealed class HistoryStore
{
    private const int MaximumEntryCount = 50;
    private readonly string _historyDirectory = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "SnapPin",
        "history"
    );

    internal void Save(Bitmap image)
    {
        Directory.CreateDirectory(_historyDirectory);

        var fileName = $"{DateTime.Now:yyyyMMdd-HHmmssfff}-{Guid.NewGuid():N}.png";
        var filePath = Path.Combine(_historyDirectory, fileName);
        var temporaryPath = filePath + ".tmp";

        try
        {
            image.Save(temporaryPath, ImageFormat.Png);
            File.Move(temporaryPath, filePath);
        }
        finally
        {
            if (File.Exists(temporaryPath))
            {
                File.Delete(temporaryPath);
            }
        }

        foreach (var oldEntry in LoadEntries().Skip(MaximumEntryCount))
        {
            File.Delete(oldEntry.FilePath);
        }
    }

    internal IReadOnlyList<HistoryEntry> LoadEntries()
    {
        Directory.CreateDirectory(_historyDirectory);

        return Directory
            .EnumerateFiles(_historyDirectory, "*.png", SearchOption.TopDirectoryOnly)
            .Select(path => new FileInfo(path))
            .OrderByDescending(file => file.LastWriteTimeUtc)
            .ThenByDescending(file => file.Name, StringComparer.Ordinal)
            .Select(file => new HistoryEntry(file.FullName, file.LastWriteTime))
            .ToArray();
    }

    internal void DeleteAll()
    {
        foreach (var entry in LoadEntries())
        {
            File.Delete(entry.FilePath);
        }
    }

    internal static Bitmap LoadBitmap(string filePath)
    {
        using var stream = new FileStream(
            filePath,
            FileMode.Open,
            FileAccess.Read,
            FileShare.ReadWrite | FileShare.Delete
        );
        using var source = Image.FromStream(stream, useEmbeddedColorManagement: true, validateImageData: true);
        return new Bitmap(source);
    }
}
