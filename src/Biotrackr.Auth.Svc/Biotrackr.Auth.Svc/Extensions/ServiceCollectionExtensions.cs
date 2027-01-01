using Biotrackr.Auth.Svc.Services;
using Biotrackr.Auth.Svc.Services.Interfaces;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace Biotrackr.Auth.Svc.Extensions
{
    public static class ServiceCollectionExtensions
    {
        /// <summary>
        /// Registers the login for one provider. Throws when the provider is missing or unknown,
        /// so that a wrong setting stops the job instead of starting another provider's login.
        /// </summary>
        public static IServiceCollection AddProviderLogin(this IServiceCollection services, string? provider)
        {
            switch (provider?.ToLowerInvariant())
            {
                case "garmin":
                    services.TryAddSingleton(TimeProvider.System);
                    services.AddHttpClient<IGarminTokenService, GarminTokenService>()
                        .UseSocketsHttpHandler((handler, _) => handler.AllowAutoRedirect = false)
                        .AddStandardResilienceHandler(options =>
                        {
                            // Six tries over at least 95 seconds, so a short Garmin outage does not fail the login.
                            // The slowest run is 155 seconds. Inside the total, the last try's status reaches the log.
                            options.Retry.MaxRetryAttempts = 5;
                            options.Retry.Delay = TimeSpan.FromSeconds(5);
                            options.Retry.MaxDelay = TimeSpan.FromSeconds(30);
                            options.Retry.UseJitter = false;
                            // MaxDelay does not limit a Retry-After header, so a long one would use up the total.
                            options.Retry.ShouldRetryAfterHeader = false;
                            options.TotalRequestTimeout.Timeout = TimeSpan.FromMinutes(3);
                        });
                    services.AddHostedService<GarminAuthWorker>();
                    break;
                case "withings":
                    services.AddHttpClient<IWithingsRefreshTokenService, WithingsRefreshTokenService>()
                        .AddStandardResilienceHandler();
                    services.AddHostedService<WithingsAuthWorker>();
                    break;
                default:
                    throw new InvalidOperationException(
                        $"The setting 'provider' is '{provider}'. It must be 'garmin' or 'withings'.");
            }

            return services;
        }
    }
}
