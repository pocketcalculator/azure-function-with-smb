using Azure;
using Azure.Identity;

namespace AzureFunctionWithSmb.Tests;

public sealed class WriteFileFailureMappingTests
{
    [Fact]
    public void ControlledStorageFailure_IncludesStorageAndIdentityFailures()
    {
        Assert.True(WriteFile.IsControlledStorageFailure(
            new RequestFailedException(403, "denied", "AuthorizationFailure", null)));
        Assert.True(WriteFile.IsControlledStorageFailure(
            new CredentialUnavailableException("credential unavailable")));
        Assert.True(WriteFile.IsControlledStorageFailure(
            new AuthenticationFailedException("authentication failed")));
        Assert.True(WriteFile.IsControlledStorageFailure(
            new HttpRequestException("network unavailable")));
        Assert.True(WriteFile.IsControlledStorageFailure(
            new IOException("connection closed")));
        Assert.True(WriteFile.IsControlledStorageFailure(
            new TimeoutException("request timed out")));
    }

    [Fact]
    public void ControlledStorageFailure_DoesNotConsumeCancellation()
    {
        Assert.False(WriteFile.IsControlledStorageFailure(
            new OperationCanceledException()));
    }

    [Theory]
    [InlineData(409, "ResourceAlreadyExists", true)]
    [InlineData(412, "FileAlreadyExists", true)]
    [InlineData(409, "AuthorizationFailure", false)]
    [InlineData(412, "ConditionNotMet", false)]
    [InlineData(500, "ResourceAlreadyExists", false)]
    public void DestinationConflictMapping_RemainsNarrow(
        int status,
        string errorCode,
        bool expected)
    {
        var exception = new RequestFailedException(
            status,
            "storage failure",
            errorCode,
            null);

        Assert.Equal(expected, WriteFile.IsDestinationAlreadyExists(exception));
    }
}
