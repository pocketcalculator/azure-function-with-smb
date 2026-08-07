using System.Reflection;
using Azure;
using Azure.Core;
using Azure.Identity;
using Azure.Storage.Files.Shares;
using Azure.Storage.Files.Shares.Models;

var assembly = typeof(AzureFunctionWithSmb.WriteFile).Assembly;
var factory = RequireType("AzureFunctionWithSmb.TargetFilesClientFactory");
var writeFile = typeof(AzureFunctionWithSmb.WriteFile);
var failures = new List<string>();
var passes = new List<string>();

RunUriTests();
RunCredentialTests();
RunClientOptionTests();
RunFileNameTests();
RunConflictTests();
RunControlledFailureTests();

Console.WriteLine($"Contract tests: {passes.Count} passed; {failures.Count} failed.");
foreach (var failure in failures)
{
    Console.Error.WriteLine($"FAIL: {failure}");
}

return failures.Count == 0 ? 0 : 1;

void RunUriTests()
{
    var parse = RequireMethod(factory, "ParseShareUri");
    var accepted = Invoke<Uri>(
        parse,
        new object?[]
        {
            "https://stafsmbdatawus2260806.file.core.windows.net/poc-data",
        });
    Check("valid Azure Files share URI", accepted.AbsolutePath == "/poc-data");

    string?[] rejected =
    [
        null,
        "",
        " ",
        "poc-data",
        "http://account.file.core.windows.net/poc-data",
        "https://account.file.core.windows.net",
        "https://account.file.core.windows.net/",
        "https://account.file.core.windows.net/poc-data/",
        "https://account.file.core.windows.net/poc-data/child",
        "https://account.blob.core.windows.net/poc-data",
        "https://account.privatelink.file.core.windows.net/poc-data",
        "https://user:password@account.file.core.windows.net/poc-data",
        "https://account.file.core.windows.net/poc-data?sig=secret",
        "https://account.file.core.windows.net/poc-data#fragment",
        "https://account.file.core.windows.net:444/poc-data",
        "https://ab.file.core.windows.net/poc-data",
        "https://account.file.core.windows.net/-poc",
        "https://account.file.core.windows.net/poc--data",
    ];

    foreach (var value in rejected)
    {
        CheckThrows<InvalidOperationException>(
            $"reject URI: {value ?? "<null>"}",
            () => parse.Invoke(null, [value]));
    }
}

void RunCredentialTests()
{
    var create = RequireMethod(factory, "CreateCredential");
    var production = Invoke<TokenCredential>(
        create,
        new object?[] { "Production", "func-production" });
    var staging = Invoke<TokenCredential>(
        create,
        new object?[] { "Staging", "func-staging" });
    var missing = Invoke<TokenCredential>(
        create,
        new object?[] { null, "func-production" });
    var development = Invoke<TokenCredential>(
        create,
        new object?[] { "Development", null });
    var azureDevelopment = Invoke<TokenCredential>(
        create,
        new object?[] { "Development", "func-development" });

    Check(
        "production uses ManagedIdentityCredential",
        production is ManagedIdentityCredential);
    Check(
        "staging uses ManagedIdentityCredential",
        staging is ManagedIdentityCredential);
    Check(
        "missing environment uses ManagedIdentityCredential",
        missing is ManagedIdentityCredential);
    Check(
        "development uses an explicit chain",
        development is ChainedTokenCredential);
    Check(
        "production cannot use the developer chain",
        production is not ChainedTokenCredential);
    Check(
        "Azure Development cannot use the developer chain",
        azureDevelopment is ManagedIdentityCredential);
}

void RunClientOptionTests()
{
    var create = RequireMethod(factory, "CreateClientOptions");
    var options = Invoke<ShareClientOptions>(create);

    Check(
        "ShareClient uses backup intent",
        options.ShareTokenIntent == ShareTokenIntent.Backup);
}

void RunFileNameTests()
{
    var validate = RequireMethod(writeFile, "IsSafeRootFileName");
    string[] accepted = ["proof.txt", "a", "file name.txt", "é.txt"];
    string[] rejected =
    [
        "",
        " ",
        ".",
        "..",
        "../proof.txt",
        @"..\proof.txt",
        "/proof.txt",
        @"C:\proof.txt",
        "folder/proof.txt",
        @"folder\proof.txt",
        "proof.txt.",
    ];

    foreach (var value in accepted)
    {
        Check($"accept filename: {value}", Invoke<bool>(validate, value));
    }

    foreach (var value in rejected)
    {
        Check($"reject filename: {value}", !Invoke<bool>(validate, value));
    }
}

void RunConflictTests()
{
    var classify = RequireMethod(writeFile, "IsDestinationAlreadyExists");
    Check(
        "known 409 conflict maps to duplicate",
        Invoke<bool>(
            classify,
            new RequestFailedException(409, "conflict", "ResourceAlreadyExists", null)));
    Check(
        "known 412 conflict maps to duplicate",
        Invoke<bool>(
            classify,
            new RequestFailedException(412, "conflict", "FileAlreadyExists", null)));
    Check(
        "unknown conflict remains storage failure",
        !Invoke<bool>(
            classify,
            new RequestFailedException(409, "conflict", "LeaseAlreadyPresent", null)));
    Check(
        "wrong status remains storage failure",
        !Invoke<bool>(
            classify,
            new RequestFailedException(500, "failure", "FileAlreadyExists", null)));
}

void RunControlledFailureTests()
{
    var classify = RequireMethod(writeFile, "IsControlledStorageFailure");
    Check(
        "RequestFailedException is controlled",
        Invoke<bool>(classify, new RequestFailedException(500, "failure")));
    Check(
        "CredentialUnavailableException is controlled",
        Invoke<bool>(classify, new CredentialUnavailableException("unavailable")));
    Check(
        "AuthenticationFailedException is controlled",
        Invoke<bool>(classify, new AuthenticationFailedException("failed")));
    Check(
        "OperationCanceledException is not converted",
        !Invoke<bool>(classify, new OperationCanceledException()));
    Check(
        "unexpected exception is not converted",
        !Invoke<bool>(classify, new InvalidOperationException()));
}

Type RequireType(string name) =>
    assembly.GetType(name, throwOnError: true)!;

static MethodInfo RequireMethod(Type type, string name) =>
    type.GetMethod(
        name,
        BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
    ?? throw new MissingMethodException(type.FullName, name);

static T Invoke<T>(MethodInfo method, params object?[]? arguments) =>
    (T)(method.Invoke(null, arguments) ?? throw new InvalidOperationException(
        $"{method.Name} returned null."));

void Check(string name, bool condition)
{
    if (condition)
    {
        passes.Add(name);
    }
    else
    {
        failures.Add(name);
    }
}

void CheckThrows<TException>(string name, Action action)
    where TException : Exception
{
    try
    {
        action();
        failures.Add(name);
    }
    catch (TargetInvocationException exception)
        when (exception.InnerException is TException)
    {
        passes.Add(name);
    }
    catch (TException)
    {
        passes.Add(name);
    }
    catch (Exception exception)
    {
        failures.Add($"{name} (threw {exception.GetType().Name})");
    }
}
