using Azure.Identity;
using Azure.Security.KeyVault.Secrets;
using Biotrackr.Auth.Svc.Extensions;

IHost host;
try
{
    host = Host.CreateDefaultBuilder(args)
        .ConfigureAppConfiguration(config =>
        {
            config.AddEnvironmentVariables();
        })
        .ConfigureServices((context, services) =>
        {
            services.AddProviderLogin(context.Configuration["provider"]);

            var keyVaultUrl = context.Configuration["keyvaulturl"];
            var defaultCredentialOptions = new DefaultAzureCredentialOptions()
            {
                ManagedIdentityClientId = context.Configuration["managedidentityclientid"]
            };

            services.AddSingleton(new SecretClient(new Uri(keyVaultUrl!), new DefaultAzureCredential(defaultCredentialOptions)));

            services.AddApplicationInsightsTelemetryWorkerService(options =>
            {
                options.ConnectionString = context.Configuration["applicationinsightsconnectionstring"];
            });
        })
        .Build();
}
catch (InvalidOperationException ex)
{
    Console.Error.WriteLine(ex.Message);
    Environment.ExitCode = 1;
    return;
}

// Do not return a number from this program. It would replace the exit code that a worker sets when it fails.
host.Run();
