using Azure.Security.KeyVault.Secrets;
using Biotrackr.Auth.Svc.Extensions;
using Biotrackr.Auth.Svc.Services.Interfaces;
using FluentAssertions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Moq;

namespace Biotrackr.Auth.Svc.IntegrationTests.Contract
{
    /// <summary>
    /// Each provider setting starts its own login and no other.
    /// </summary>
    public class ProviderLoginTests
    {
        [Theory]
        [InlineData("garmin", typeof(GarminAuthWorker))]
        [InlineData("Garmin", typeof(GarminAuthWorker))]
        [InlineData("withings", typeof(WithingsAuthWorker))]
        [InlineData("WITHINGS", typeof(WithingsAuthWorker))]
        public void AddProviderLogin_ShouldRegisterOnlyThatLogin_WhenProviderIsKnown(string provider, Type expectedWorker)
        {
            // Arrange
            using var host = BuildHost(provider);

            // Act
            var workers = host.Services.GetServices<IHostedService>().Select(w => w.GetType());

            // Assert
            workers.Should().Equal([expectedWorker], $"AGENT FIX: AddProviderLogin(\"{provider}\") must register {expectedWorker.Name} and no other worker.");
        }

        [Theory]
        [InlineData("garmin", nameof(IGarminTokenService))]
        [InlineData("withings", nameof(IWithingsRefreshTokenService))]
        public void AddProviderLogin_ShouldRetryFailedRequests_WhenProviderIsKnown(string provider, string clientName)
        {
            // Arrange
            using var host = BuildHost(provider);
            var handlerFactory = host.Services.GetRequiredService<IHttpMessageHandlerFactory>();

            // Act
            var pipeline = new List<string>();
            HttpMessageHandler? handler = handlerFactory.CreateHandler(clientName);
            while (handler is not null)
            {
                pipeline.Add(handler.GetType().FullName!);
                handler = (handler as DelegatingHandler)?.InnerHandler;
            }

            // Assert
            pipeline.Should().Contain("Microsoft.Extensions.Http.Resilience.ResilienceHandler",
                $"AGENT FIX: register the {clientName} client with .AddStandardResilienceHandler(), so that a short outage does not fail the login.");
        }

        [Fact]
        public void AddProviderLogin_ShouldExposeRedirectsToTheTokenService_WhenProviderIsGarmin()
        {
            // Arrange
            using var host = BuildHost("garmin");
            var factory = host.Services.GetRequiredService<IHttpMessageHandlerFactory>();

            // Act
            var handler = factory.CreateHandler(nameof(IGarminTokenService));
            while (handler is DelegatingHandler wrapper)
            {
                handler = wrapper.InnerHandler;
            }

            // Assert
            handler.Should().BeOfType<SocketsHttpHandler>().Which.AllowAutoRedirect.Should().BeFalse(
                "AGENT FIX: disable redirects on the Garmin client so the login rejects the original 3xx status (spec 0004, T1).");
        }

        private static IHost BuildHost(string provider) =>
            Host.CreateDefaultBuilder()
                .ConfigureServices(services =>
                {
                    services.AddProviderLogin(provider);
                    services.AddSingleton(Mock.Of<SecretClient>());
                })
                .Build();
    }
}
