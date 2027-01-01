using Azure.Security.KeyVault.Secrets;
using Biotrackr.Auth.Svc.Extensions;
using Biotrackr.Auth.Svc.IntegrationTests.Helpers;
using Biotrackr.Auth.Svc.Services.Interfaces;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Http.Resilience;
using Microsoft.Extensions.Logging;
using Moq;

namespace Biotrackr.Auth.Svc.IntegrationTests.Fixtures
{
    /// <summary>
    /// The Garmin login as Program.cs registers it, with a fake Key Vault, a fake Garmin and every log entry recorded.
    /// </summary>
    public class GarminIntegrationTestFixture : IDisposable
    {
        private readonly IHost _host;

        public IServiceProvider ServiceProvider => _host.Services;
        public Mock<SecretClient> MockSecretClient { get; } = new();
        public Mock<HttpMessageHandler> MockHttpMessageHandler { get; } = new();
        public RecordingLoggerProvider Logs { get; } = new();

        public GarminIntegrationTestFixture()
        {
            _host = Host.CreateDefaultBuilder()
                .ConfigureServices(services =>
                {
                    services.AddProviderLogin("garmin");
                    services.AddSingleton(MockSecretClient.Object);
                    services.AddHttpClient(nameof(IGarminTokenService))
                        .ConfigurePrimaryHttpMessageHandler(() => MockHttpMessageHandler.Object);

                    // The retries are the real ones, without the waits between them.
                    services.PostConfigure<HttpStandardResilienceOptions>(
                        $"{nameof(IGarminTokenService)}-standard", options => options.Retry.Delay = TimeSpan.Zero);

                    services.AddLogging(logging =>
                    {
                        logging.ClearProviders();
                        logging.AddProvider(Logs);
                    });

                    // The service's appsettings.json would otherwise hide everything below Information.
                    services.PostConfigure<LoggerFilterOptions>(options =>
                    {
                        options.Rules.Clear();
                        options.MinLevel = LogLevel.Trace;
                    });
                })
                .Build();
        }

        public void Dispose() => _host.Dispose();
    }
}
