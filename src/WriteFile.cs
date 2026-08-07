using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Azure;
using Azure.Identity;
using Azure.Storage.Files.Shares;
using Azure.Storage.Files.Shares.Models;
using Azure.Storage.Files.Shares.Specialized;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;
using Microsoft.Extensions.Logging;

namespace AzureFunctionWithSmb;

/// <summary>
/// Writes bounded UTF-8 text to the root of an Azure Files share through FileREST over HTTPS.
/// </summary>
/// <param name="shareClient">The reusable Azure Files share client.</param>
/// <param name="logger">The function logger.</param>
public sealed class WriteFile(ShareClient shareClient, ILogger<WriteFile> logger)
{
    private const string UploadIdMetadataName = "functionuploadid";
    private const int MaximumContentByteCount = 65_536;
    private const int MaximumRequestBodyByteCount = (MaximumContentByteCount * 6) + 4_096;
    private static readonly JsonSerializerOptions RequestSerializerOptions =
        new(JsonSerializerDefaults.Web);

    /// <summary>
    /// Validates an HTTP request and creates a new root-level file without overwriting an existing file.
    /// </summary>
    /// <param name="request">The incoming HTTP request.</param>
    /// <param name="context">The current Functions invocation context.</param>
    /// <returns>The controlled HTTP response for the file-write operation.</returns>
    [Function("WriteFile")]
    public async Task<HttpResponseData> RunAsync(
        [HttpTrigger(AuthorizationLevel.Function, "post", Route = "files")]
        HttpRequestData request,
        FunctionContext context)
    {
        var correlationId = context.InvocationId;
        var cancellationToken = context.CancellationToken;

        using var requestBody = await ReadBoundedRequestBodyAsync(
            request.Body,
            cancellationToken);
        if (requestBody is null)
        {
            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.RequestEntityTooLarge,
                "content_too_large",
                "The request body is too large.",
                correlationId,
                0,
                cancellationToken);
        }

        WriteFileRequest? body;
        try
        {
            body = await JsonSerializer.DeserializeAsync<WriteFileRequest>(
                requestBody,
                RequestSerializerOptions,
                cancellationToken);
        }
        catch (JsonException)
        {
            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.BadRequest,
                "invalid_request",
                "The request body must be a valid JSON object with string fields 'fileName' and 'content'.",
                correlationId,
                0,
                cancellationToken);
        }
        catch (NotSupportedException)
        {
            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.BadRequest,
                "invalid_request",
                "The request body must be a valid JSON object with string fields 'fileName' and 'content'.",
                correlationId,
                0,
                cancellationToken);
        }

        if (body?.FileName is null || body.Content is null || !IsSafeRootFileName(body.FileName))
        {
            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.BadRequest,
                "invalid_request",
                "The request must contain a safe root-level 'fileName' and a string 'content' value.",
                correlationId,
                0,
                cancellationToken);
        }

        var contentBytes = Encoding.UTF8.GetBytes(body.Content);
        if (contentBytes.Length > MaximumContentByteCount)
        {
            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.RequestEntityTooLarge,
                "content_too_large",
                $"The UTF-8 encoded content must not exceed {MaximumContentByteCount} bytes.",
                correlationId,
                contentBytes.Length,
                cancellationToken);
        }

        var stagingFileName = $".function-upload-{Guid.NewGuid():N}";
        var stagingFileClient = shareClient
            .GetRootDirectoryClient()
            .GetFileClient(stagingFileName);
        var uploadId = Guid.NewGuid().ToString("N");

        try
        {
            await stagingFileClient.CreateAsync(
                contentBytes.LongLength,
                new ShareFileCreateOptions
                {
                    Metadata = new Dictionary<string, string>
                    {
                        [UploadIdMetadataName] = uploadId,
                    },
                },
                conditions: null,
                cancellationToken: cancellationToken);
        }
        catch (Exception exception) when (IsControlledStorageFailure(exception))
        {
            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.BadGateway,
                "storage_failure",
                "The file could not be stored.",
                correlationId,
                contentBytes.Length,
                cancellationToken);
        }

        if (contentBytes.Length > 0)
        {
            try
            {
                await using var contentStream = new MemoryStream(contentBytes, writable: false);
                await stagingFileClient.UploadRangeAsync(
                    new HttpRange(0, contentBytes.LongLength),
                    contentStream,
                    cancellationToken: cancellationToken);
            }
            catch (Exception exception) when (IsControlledStorageFailure(exception))
            {
                await CleanupIncompleteFileAsync(
                    stagingFileClient,
                    uploadId,
                    correlationId,
                    contentBytes.Length);

                return await CreateErrorResponseAsync(
                    request,
                    HttpStatusCode.BadGateway,
                    "storage_failure",
                    "The file could not be stored.",
                    correlationId,
                    contentBytes.Length,
                    cancellationToken);
            }
        }

        try
        {
            await stagingFileClient.RenameAsync(
                body.FileName,
                new ShareFileRenameOptions
                {
                    ReplaceIfExists = false,
                },
                cancellationToken);
        }
        catch (RequestFailedException exception) when (IsDestinationAlreadyExists(exception))
        {
            await CleanupIncompleteFileAsync(
                stagingFileClient,
                uploadId,
                correlationId,
                contentBytes.Length);

            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.Conflict,
                "file_exists",
                "A file with the requested name already exists.",
                correlationId,
                contentBytes.Length,
                cancellationToken);
        }
        catch (Exception exception) when (IsControlledStorageFailure(exception))
        {
            await CleanupIncompleteFileAsync(
                stagingFileClient,
                uploadId,
                correlationId,
                contentBytes.Length);

            return await CreateErrorResponseAsync(
                request,
                HttpStatusCode.BadGateway,
                "storage_failure",
                "The file could not be stored.",
                correlationId,
                contentBytes.Length,
                cancellationToken);
        }

        logger.LogInformation(
            "FileREST write completed. CorrelationId: {CorrelationId}; ByteCount: {ByteCount}; Outcome: {Outcome}; HttpStatus: {HttpStatus}.",
            correlationId,
            contentBytes.Length,
            "Created",
            (int)HttpStatusCode.Created);

        var response = request.CreateResponse(HttpStatusCode.Created);
        await response.WriteAsJsonAsync(
            new
            {
                fileName = body.FileName,
                byteCount = contentBytes.Length,
                shareName = shareClient.Name,
                correlationId,
            },
            cancellationToken);

        return response;
    }

    internal static bool IsDestinationAlreadyExists(RequestFailedException exception)
    {
        return exception.Status is 409 or 412
            && (string.Equals(
                    exception.ErrorCode,
                    "ResourceAlreadyExists",
                    StringComparison.OrdinalIgnoreCase)
                || string.Equals(
                    exception.ErrorCode,
                    "FileAlreadyExists",
                    StringComparison.OrdinalIgnoreCase));
    }

    internal static bool IsControlledStorageFailure(Exception exception)
    {
        return exception is RequestFailedException
            or AuthenticationFailedException
            or CredentialUnavailableException
            or HttpRequestException
            or IOException
            or TimeoutException;
    }

    private static async Task<MemoryStream?> ReadBoundedRequestBodyAsync(
        Stream requestBody,
        CancellationToken cancellationToken)
    {
        var bufferedBody = new MemoryStream();
        var buffer = new byte[8_192];

        try
        {
            while (true)
            {
                var bytesRead = await requestBody.ReadAsync(
                    buffer.AsMemory(),
                    cancellationToken);
                if (bytesRead == 0)
                {
                    bufferedBody.Position = 0;
                    return bufferedBody;
                }

                if (bufferedBody.Length + bytesRead > MaximumRequestBodyByteCount)
                {
                    bufferedBody.Dispose();
                    return null;
                }

                await bufferedBody.WriteAsync(
                    buffer.AsMemory(0, bytesRead),
                    cancellationToken);
            }
        }
        catch
        {
            bufferedBody.Dispose();
            throw;
        }
    }

    private async Task CleanupIncompleteFileAsync(
        ShareFileClient fileClient,
        string uploadId,
        string correlationId,
        int byteCount)
    {
        var leaseId = Guid.NewGuid().ToString();
        var leaseClient = fileClient.GetShareLeaseClient(leaseId);
        var leaseAcquired = false;

        try
        {
            await leaseClient.AcquireAsync(
                ShareLeaseClient.InfiniteLeaseDuration,
                CancellationToken.None);
            leaseAcquired = true;

            var conditions = new ShareFileRequestConditions
            {
                LeaseId = leaseId,
            };
            var properties = await fileClient.GetPropertiesAsync(
                conditions,
                CancellationToken.None);

            if (!properties.Value.Metadata.TryGetValue(UploadIdMetadataName, out var currentUploadId)
                || !string.Equals(currentUploadId, uploadId, StringComparison.Ordinal))
            {
                logger.LogError(
                    "Incomplete FileREST cleanup skipped because ownership changed. CorrelationId: {CorrelationId}; ByteCount: {ByteCount}; CleanupOutcome: {CleanupOutcome}.",
                    correlationId,
                    byteCount,
                    "OwnershipChanged");
                return;
            }

            await fileClient.DeleteAsync(
                conditions,
                CancellationToken.None);
            leaseAcquired = false;

            logger.LogWarning(
                "Incomplete FileREST file removed. CorrelationId: {CorrelationId}; ByteCount: {ByteCount}; CleanupOutcome: {CleanupOutcome}.",
                correlationId,
                byteCount,
                "Deleted");
        }
        catch (Exception exception) when (IsControlledStorageFailure(exception))
        {
            logger.LogError(
                "Incomplete FileREST cleanup failed. CorrelationId: {CorrelationId}; ByteCount: {ByteCount}; CleanupOutcome: {CleanupOutcome}.",
                correlationId,
                byteCount,
                "Failed");
        }
        finally
        {
            if (leaseAcquired)
            {
                try
                {
                    await leaseClient.ReleaseAsync(CancellationToken.None);
                }
                catch (Exception exception) when (IsControlledStorageFailure(exception))
                {
                    logger.LogError(
                        "Incomplete FileREST cleanup lease release failed. CorrelationId: {CorrelationId}; ByteCount: {ByteCount}; CleanupOutcome: {CleanupOutcome}.",
                        correlationId,
                        byteCount,
                        "LeaseReleaseFailed");
                }
            }
        }
    }

    private static bool IsSafeRootFileName(string fileName)
    {
        if (string.IsNullOrWhiteSpace(fileName)
            || Path.IsPathRooted(fileName)
            || fileName is "." or ".."
            || fileName.Contains(Path.DirectorySeparatorChar)
            || fileName.Contains(Path.AltDirectorySeparatorChar)
            || fileName.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0
            || fileName.EndsWith(".", StringComparison.Ordinal))
        {
            return false;
        }

        return string.Equals(fileName, Path.GetFileName(fileName), StringComparison.Ordinal);
    }

    private async Task<HttpResponseData> CreateErrorResponseAsync(
        HttpRequestData request,
        HttpStatusCode statusCode,
        string errorCode,
        string message,
        string correlationId,
        int byteCount,
        CancellationToken cancellationToken)
    {
        logger.LogWarning(
            "FileREST write rejected. CorrelationId: {CorrelationId}; ByteCount: {ByteCount}; Outcome: {Outcome}; HttpStatus: {HttpStatus}.",
            correlationId,
            byteCount,
            errorCode,
            (int)statusCode);

        var response = request.CreateResponse(statusCode);
        await response.WriteAsJsonAsync(
            new
            {
                error = new
                {
                    code = errorCode,
                    message,
                },
                correlationId,
            },
            cancellationToken);

        return response;
    }

    private sealed record WriteFileRequest(
        [property: JsonPropertyName("fileName")] string? FileName,
        [property: JsonPropertyName("content")] string? Content);
}
