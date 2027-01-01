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
                .AddStandardResilienceHandler();
            return services;
        }
    }
}
