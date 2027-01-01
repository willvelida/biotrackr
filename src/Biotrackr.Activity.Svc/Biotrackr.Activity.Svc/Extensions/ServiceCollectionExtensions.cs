using Biotrackr.Activity.Svc.Configuration;
using Biotrackr.Activity.Svc.Services;
using Biotrackr.Activity.Svc.Services.Interfaces;

namespace Biotrackr.Activity.Svc.Extensions
{
    public static class ServiceCollectionExtensions
    {
        public static IServiceCollection AddGarminService(this IServiceCollection services)
        {
            services.AddOptions<GarminSettings>().BindConfiguration("Garmin");
            services.AddHttpClient<IGarminService, GarminService>()
                .UseSocketsHttpHandler((handler, _) => handler.AllowAutoRedirect = false)
                .AddStandardResilienceHandler(options =>
                {
                    // The same as the Garmin login in Auth.Svc: six tries over at least 95 seconds, and at most 155.
                    // Inside the total, the last try's status reaches the log.
                    options.Retry.MaxRetryAttempts = 5;
                    options.Retry.Delay = TimeSpan.FromSeconds(5);
                    options.Retry.MaxDelay = TimeSpan.FromSeconds(30);
                    options.Retry.UseJitter = false;
                    // MaxDelay does not limit a Retry-After header, so a long one would use up the total.
                    options.Retry.ShouldRetryAfterHeader = false;
                    options.TotalRequestTimeout.Timeout = TimeSpan.FromMinutes(3);
                });
            return services;
        }
    }
}
