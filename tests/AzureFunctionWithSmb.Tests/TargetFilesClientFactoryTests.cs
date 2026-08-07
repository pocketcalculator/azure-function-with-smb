using Azure.Core;
using Azure.Identity;
using Azure.Storage.Files.Shares.Models;

namespace AzureFunctionWithSmb.Tests;

public sealed class TargetFilesClientFactoryTests
{
    [Fact]
    public void ParseShareUri_AcceptsValidAzureFilesShareUri()
    {
        var uri = TargetFilesClientFactory.ParseShareUri(
            "https://storage123.file.core.windows.net/poc-data");

        Assert.Equal(
            "https://storage123.file.core.windows.net/poc-data",
            uri.AbsoluteUri);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("poc-data")]
    [InlineData("http://storage123.file.core.windows.net/poc-data")]
    [InlineData("https://user:password@storage123.file.core.windows.net/poc-data")]
    [InlineData("https://storage123.file.core.windows.net/poc-data?sig=secret")]
    [InlineData("https://storage123.file.core.windows.net/poc-data#fragment")]
    [InlineData("https://storage123.privatelink.file.core.windows.net/poc-data")]
    [InlineData("https://storage123.blob.core.windows.net/poc-data")]
    [InlineData("https://storage123.file.core.windows.net")]
    [InlineData("https://storage123.file.core.windows.net/poc-data/child")]
    [InlineData("https://storage123.file.core.windows.net/poc-data/")]
    [InlineData("https://storage123.file.core.windows.net/poc%2Fdata")]
    [InlineData("https://storage123.file.core.windows.net/-invalid")]
    public void ParseShareUri_RejectsInvalidConfiguration(string? configuredValue)
    {
        var exception = Assert.Throws<InvalidOperationException>(
            () => TargetFilesClientFactory.ParseShareUri(configuredValue));

        Assert.Contains(
            TargetFilesClientFactory.ShareUriSettingName,
            exception.Message,
            StringComparison.Ordinal);
        Assert.DoesNotContain("secret", exception.Message, StringComparison.OrdinalIgnoreCase);
    }

    [Fact]
    public void CreateCredential_UsesDeveloperChainOnlyForDevelopment()
    {
        TokenCredential credential =
            TargetFilesClientFactory.CreateCredential("Development");

        Assert.IsType<ChainedTokenCredential>(credential);
    }

    [Fact]
    public void CreateCredential_UsesManagedIdentityWhenRunningInAzure()
    {
        TokenCredential credential =
            TargetFilesClientFactory.CreateCredential(
                "Development",
                "func-azfuncsmb-pcsz-260805");

        Assert.IsType<ManagedIdentityCredential>(credential);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("Production")]
    [InlineData("Staging")]
    public void CreateCredential_UsesSystemAssignedManagedIdentityOutsideDevelopment(
        string? functionsEnvironment)
    {
        TokenCredential credential =
            TargetFilesClientFactory.CreateCredential(functionsEnvironment);

        Assert.IsType<ManagedIdentityCredential>(credential);
    }

    [Fact]
    public void CreateClientOptions_UsesBackupIntentAndPinnedOAuthCompatibleVersion()
    {
        var options = TargetFilesClientFactory.CreateClientOptions();

        Assert.Equal(ShareTokenIntent.Backup, options.ShareTokenIntent);
        Assert.True(
            TargetFilesClientFactory.TargetServiceVersion
                >= Azure.Storage.Files.Shares.ShareClientOptions.ServiceVersion.V2022_11_02);
    }
}
