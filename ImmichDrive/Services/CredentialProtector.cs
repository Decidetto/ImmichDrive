using System.Security.Cryptography;
using System.Text;

namespace ImmichDrive.Services;

/// <summary>Protects local credentials for the current Windows user with DPAPI.</summary>
public static class CredentialProtector
{
    private static readonly byte[] Entropy = Encoding.UTF8.GetBytes("ImmichDrive.Settings.ApiKey.v1");

    public static string Protect(string value)
    {
        if (string.IsNullOrEmpty(value)) return "";
        byte[] plaintext = Encoding.UTF8.GetBytes(value);
        byte[] ciphertext = ProtectedData.Protect(plaintext, Entropy, DataProtectionScope.CurrentUser);
        CryptographicOperations.ZeroMemory(plaintext);
        return Convert.ToBase64String(ciphertext);
    }

    public static string Unprotect(string value)
    {
        if (string.IsNullOrEmpty(value)) return "";
        try
        {
            byte[] ciphertext = Convert.FromBase64String(value);
            byte[] plaintext = ProtectedData.Unprotect(ciphertext, Entropy, DataProtectionScope.CurrentUser);
            string result = Encoding.UTF8.GetString(plaintext);
            CryptographicOperations.ZeroMemory(plaintext);
            return result;
        }
        catch (Exception ex) when (ex is CryptographicException or FormatException)
        {
            return "";
        }
    }
}
