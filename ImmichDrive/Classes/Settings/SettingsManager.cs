using ImmichDrive.Services;
using ImmichDrive.ViewModels;
using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace ImmichDrive.Classes.Settings;

/// <summary>
/// Manages app settings, serialized as JSON to <c>%AppData%\ImmichDrive\settings.json</c>.
/// The out-of-process thumbnail extension reads the same file via <see cref="SettingsFile"/>.
/// </summary>
public static class SettingsManager
{
    private static readonly NLog.Logger Logger = NLog.LogManager.GetCurrentClassLogger();

    private static string SettingsFilePath => SharedPaths.SettingsFilePath;

    internal static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingDefault,
        PropertyNamingPolicy = null, // PascalCase to match property names (and SettingsFile reader)
    };

    private static UserSettings _current = new();

    public static UserSettings Current
    {
        get => _current ??= new UserSettings();
        set => _current = value;
    }

    public static UserSettings RestoreSettings(string? filePath = null)
    {
        filePath ??= SettingsFilePath;
        try
        {
            if (File.Exists(filePath))
            {
                string json = File.ReadAllText(filePath);
                string legacyApiKey = "";
                using (var document = JsonDocument.Parse(json))
                {
                    if (document.RootElement.TryGetProperty("ApiKey", out var key))
                        legacyApiKey = key.GetString() ?? "";
                }
                var deserialized = JsonSerializer.Deserialize<UserSettings>(json, JsonOptions);
                if (deserialized != null)
                {
                    _current = deserialized;
                    bool migratedLegacyKey = string.IsNullOrEmpty(deserialized.ProtectedApiKey) &&
                                             legacyApiKey.Length > 0;
                    _current.ApiKey = migratedLegacyKey
                        ? legacyApiKey
                        : CredentialProtector.Unprotect(deserialized.ProtectedApiKey);
                    _current.CompleteInitialization();
                    if (migratedLegacyKey) SaveSettings(filePath);
                    Logger.Info("Settings restored");
                    return _current;
                }
            }
        }
        catch (Exception ex)
        {
            Logger.Error(ex, "Error restoring settings");
        }

        Logger.Warn("Settings not found or unreadable — loading defaults");
        _current = new UserSettings();
        _current.CompleteInitialization();
        return _current;
    }

    public static void SaveSettings(string? filePath = null)
    {
        filePath ??= SettingsFilePath;
        try
        {
            string? directory = Path.GetDirectoryName(filePath);
            if (directory != null && !Directory.Exists(directory))
                Directory.CreateDirectory(directory);

            _current.ProtectedApiKey = CredentialProtector.Protect(_current.ApiKey);
            string json = JsonSerializer.Serialize(_current, JsonOptions);
            string temporaryPath = filePath + ".tmp";
            File.WriteAllText(temporaryPath, json);
            File.Move(temporaryPath, filePath, true);
        }
        catch (Exception ex)
        {
            Logger.Error(ex, "Error saving settings");
        }
    }
}
