using AzureFunctionWithSmb;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

var shareClient = TargetFilesClientFactory.CreateFromEnvironment();

var host = new HostBuilder()
    .ConfigureFunctionsWorkerDefaults()
    .ConfigureServices(services => services.AddSingleton(shareClient))
    .Build();

host.Run();
