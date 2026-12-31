using Biotrackr.Auth.Svc.Services.Interfaces;

namespace Biotrackr.Auth.Svc
{
    public class GarminAuthWorker : BackgroundService
    {
        private readonly IGarminTokenService _garminTokenService;
        private readonly ILogger<GarminAuthWorker> _logger;
        private readonly IHostApplicationLifetime _appLifetime;

        public GarminAuthWorker(IGarminTokenService garminTokenService, ILogger<GarminAuthWorker> logger, IHostApplicationLifetime appLifetime)
        {
            _garminTokenService = garminTokenService;
            _logger = logger;
            _appLifetime = appLifetime;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            try
            {
                _logger.LogInformation("Attempting to get a Garmin token");
                var token = await _garminTokenService.RequestToken();
                await _garminTokenService.SaveToken(token);
                _logger.LogInformation("Garmin login succeeded. The token runs out at {ExpiresAt:u}", token.ExpiresAt);
            }
            catch (Exception ex)
            {
                _logger.LogError($"Exception thrown: {ex.Message}");
                // Letting the error escape would still exit with 0.
                Environment.ExitCode = 1;
            }
            finally
            {
                _appLifetime.StopApplication();
            }
        }
    }
}
