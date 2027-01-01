using Biotrackr.Activity.Svc.Configuration;
using Biotrackr.Activity.Svc.Services.Interfaces;
using Microsoft.Extensions.Options;
using System.Globalization;

namespace Biotrackr.Activity.Svc.Workers
{
    public class ActivityWorker : BackgroundService
    {
        private readonly IGarminService _garminService;
        private readonly IActivityService _activityService;
        private readonly IOptions<GarminSettings> _garminSettings;
        private readonly ILogger<ActivityWorker> _logger;
        private readonly IHostApplicationLifetime _appLifetime;
        private readonly TimeProvider _timeProvider;

        public ActivityWorker(IGarminService garminService, IActivityService activityService, IOptions<GarminSettings> garminSettings, ILogger<ActivityWorker> logger, IHostApplicationLifetime appLifetime, TimeProvider timeProvider)
        {
            _garminService = garminService;
            _activityService = activityService;
            _garminSettings = garminSettings;
            _logger = logger;
            _appLifetime = appLifetime;
            _timeProvider = timeProvider;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            try
            {
                await SaveGarminDays(stoppingToken);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "The activity job failed");
                // Letting the error escape would still exit with 0.
                Environment.ExitCode = 1;
            }
            finally
            {
                _appLifetime.StopApplication();
            }
        }

        private async Task SaveGarminDays(CancellationToken stoppingToken)
        {
            var yesterday = DateOnly.FromDateTime(_timeProvider.GetLocalNow().DateTime).AddDays(-1);
            var firstDay = GetFirstDayToRead(yesterday);

            if (firstDay > yesterday)
            {
                _logger.LogInformation("There is no day to read before {FirstDay} has passed", firstDay);
                return;
            }

            // Read first, because a day saved without its workouts would look complete.
            var workouts = (await _garminService.GetWorkouts(firstDay, yesterday))
                .ToLookup(x => GetWorkoutDay(x?.StartTimeLocal, firstDay, yesterday));

            int saved = 0, empty = 0, failed = 0;
            for (var day = firstDay; day <= yesterday; day = day.AddDays(1))
            {
                stoppingToken.ThrowIfCancellationRequested();
                var date = day.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
                try
                {
                    var summary = await _garminService.GetDailySummary(day);
                    var dayWorkouts = workouts[day].ToList();

                    // Garmin answers 200 with nulls for a day without data. Saving that could replace a good day.
                    if (summary.TotalSteps is null && summary.TotalKilocalories is null && dayWorkouts.Count == 0)
                    {
                        _logger.LogWarning("Garmin has no data for {Date}", date);
                        empty++;
                        continue;
                    }

                    await _activityService.SaveGarminDay(date, summary, dayWorkouts);
                    saved++;
                }
                catch (Exception ex)
                {
                    _logger.LogError(ex, "Could not save the activity for {Date}", date);
                    failed++;
                }
            }

            _logger.LogInformation("Activity days saved: {Saved}. Without data: {Empty}. Failed: {Failed}", saved, empty, failed);
            if (failed > 0)
            {
                Environment.ExitCode = 1;
            }
        }

        private static DateOnly GetWorkoutDay(string? startTimeLocal, DateOnly firstDay, DateOnly lastDay)
        {
            if (!DateTime.TryParseExact(startTimeLocal, "yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture, DateTimeStyles.None, out var start))
            {
                throw new InvalidOperationException("Garmin returned a workout without a valid startTimeLocal");
            }

            var day = DateOnly.FromDateTime(start);
            if (day < firstDay || day > lastDay)
            {
                throw new InvalidOperationException("Garmin returned a workout outside the requested date range");
            }

            return day;
        }

        private DateOnly GetFirstDayToRead(DateOnly yesterday)
        {
            var settings = _garminSettings.Value;
            if (!DateOnly.TryParseExact(settings.FirstDay, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var firstDay))
            {
                throw new InvalidOperationException("The setting 'Garmin:FirstDay' must be a date, as yyyy-MM-dd");
            }

            if (settings.LookbackDays < 1)
            {
                throw new InvalidOperationException("The setting 'Garmin:LookbackDays' must be 1 or more");
            }

            var start = yesterday.AddDays(1 - settings.LookbackDays);
            return start < firstDay ? firstDay : start;
        }
    }
}
