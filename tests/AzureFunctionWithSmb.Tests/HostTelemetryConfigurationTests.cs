using System.Text.Json;

namespace AzureFunctionWithSmb.Tests;

public sealed class HostTelemetryConfigurationTests
{
    [Fact]
    public void HostConfiguration_UsesDefaultApplicationInsightsPipeline()
    {
        var repositoryRoot = Path.GetFullPath(
            Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", ".."));
        var hostConfiguration = File.ReadAllText(
            Path.Combine(repositoryRoot, "src", "host.json"));

        using var document = JsonDocument.Parse(hostConfiguration);

        Assert.Equal(
            "2.0",
            document.RootElement.GetProperty("version").GetString());
        Assert.False(document.RootElement.TryGetProperty("telemetryMode", out _));
    }
}
