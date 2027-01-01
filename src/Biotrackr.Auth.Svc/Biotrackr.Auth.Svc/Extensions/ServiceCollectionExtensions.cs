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
                        .AddStandardResilienceHandler();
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
