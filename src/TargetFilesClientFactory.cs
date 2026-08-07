using Azure.Core;
using Azure.Identity;
using Azure.Storage.Files.Shares;
using Azure.Storage.Files.Shares.Models;
using Microsoft.Extensions.Hosting;

namespace AzureFunctionWithSmb;

internal static class TargetFilesClientFactory
{
    internal const string ShareUriSettingName = "TargetFilesShareUri";
    internal const string FunctionsEnvironmentSettingName = "AZURE_FUNCTIONS_ENVIRONMENT";
    internal const string WebsiteSiteNameSettingName = "WEBSITE_SITE_NAME";
    internal const ShareClientOptions.ServiceVersion TargetServiceVersion =
        ShareClientOptions.ServiceVersion.V2025_05_05;

    internal static ShareClient CreateFromEnvironment()
    {
        var shareUri = ParseShareUri(
            Environment.GetEnvironmentVariable(ShareUriSettingName));
        var credential = CreateCredential(
            Environment.GetEnvironmentVariable(FunctionsEnvironmentSettingName),
            Environment.GetEnvironmentVariable(WebsiteSiteNameSettingName));

        return CreateShareClient(shareUri, credential);
    }

    internal static Uri ParseShareUri(string? configuredValue)
    {
        if (string.IsNullOrWhiteSpace(configuredValue))
        {
            throw new InvalidOperationException(
                $"Required application setting '{ShareUriSettingName}' is missing or empty.");
        }

        if (!Uri.TryCreate(configuredValue, UriKind.Absolute, out var shareUri)
            || !string.Equals(shareUri.Scheme, Uri.UriSchemeHttps, StringComparison.OrdinalIgnoreCase)
            || !shareUri.IsDefaultPort
            || !string.IsNullOrEmpty(shareUri.UserInfo)
            || !string.IsNullOrEmpty(shareUri.Query)
            || !string.IsNullOrEmpty(shareUri.Fragment)
            || !IsAzureFilesHost(shareUri.Host)
            || !HasSingleSharePathSegment(shareUri))
        {
            throw new InvalidOperationException(
                $"Application setting '{ShareUriSettingName}' must be an absolute HTTPS Azure Files share URI without credentials, query, or fragment.");
        }

        return shareUri;
    }

    internal static TokenCredential CreateCredential(
        string? functionsEnvironment,
        string? websiteSiteName = null)
    {
        var isLocalDevelopment = string.IsNullOrWhiteSpace(websiteSiteName)
            && string.Equals(
                functionsEnvironment,
                Environments.Development,
                StringComparison.OrdinalIgnoreCase);

        if (isLocalDevelopment)
        {
            return new ChainedTokenCredential(
                new VisualStudioCredential(),
                new AzureCliCredential(),
                new AzurePowerShellCredential(),
                new AzureDeveloperCliCredential());
        }

        return new ManagedIdentityCredential(ManagedIdentityId.SystemAssigned);
    }

    internal static ShareClientOptions CreateClientOptions()
    {
        return new ShareClientOptions(TargetServiceVersion)
        {
            ShareTokenIntent = ShareTokenIntent.Backup,
        };
    }

    internal static ShareClient CreateShareClient(
        Uri shareUri,
        TokenCredential credential)
    {
        return new ShareClient(
            shareUri,
            credential,
            CreateClientOptions());
    }

    private static bool IsAzureFilesHost(string host)
    {
        const string suffix = ".file.core.windows.net";

        if (!host.EndsWith(suffix, StringComparison.OrdinalIgnoreCase))
        {
            return false;
        }

        var accountName = host[..^suffix.Length];
        return accountName.Length is >= 3 and <= 24
            && accountName.All(character =>
                character is >= 'a' and <= 'z'
                || character is >= '0' and <= '9');
    }

    private static bool HasSingleSharePathSegment(Uri shareUri)
    {
        if (shareUri.AbsolutePath.EndsWith("/", StringComparison.Ordinal))
        {
            return false;
        }

        var segments = shareUri.AbsolutePath.Split(
            '/',
            StringSplitOptions.RemoveEmptyEntries);

        if (segments.Length != 1)
        {
            return false;
        }

        var shareName = Uri.UnescapeDataString(segments[0]);
        return shareName.Length is >= 3 and <= 63
            && string.Equals(shareName, segments[0], StringComparison.Ordinal)
            && shareName[0] != '-'
            && shareName[^1] != '-'
            && !shareName.Contains("--", StringComparison.Ordinal)
            && shareName.All(character =>
                character is >= 'a' and <= 'z'
                || character is >= '0' and <= '9'
                || character == '-');
    }
}
