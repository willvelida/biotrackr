using Biotrackr.Activity.Api.Models;
using Biotrackr.Activity.Api.Models.FitbitEntities;
using Biotrackr.Activity.Api.Models.GarminEntities;
using System.Globalization;
using FitbitActivity = Biotrackr.Activity.Api.Models.FitbitEntities.Activity;

namespace Biotrackr.Activity.Api.Extensions
{
    public static class ActivityDocumentExtensions
    {
        private const string GarminTimeFormat = "yyyy-MM-dd HH:mm:ss";

        /// <summary>
        /// Fills in the old Fitbit fields of a Garmin day, for the services that still read them.
        /// A day that already has them is left alone. Missing values become 0, because those services cannot read null.
        /// </summary>
        public static ActivityDocument FillInFitbitFields(this ActivityDocument document)
        {
            if (document.Activity is null && document.DailySummary is not null)
            {
                document.Activity = new ActivityResponse
                {
                    activities = (document.Workouts ?? []).Select(ToFitbitActivity).ToList(),
                    goals = new Goals
                    {
                        steps = document.DailySummary.DailyStepGoal ?? 0,
                        floors = document.DailySummary.UserFloorsAscendedGoal ?? 0
                    },
                    summary = ToFitbitSummary(document.DailySummary)
                };
            }

            return document;
        }

        private static Summary ToFitbitSummary(DailySummary day) => new()
        {
            steps = day.TotalSteps ?? 0,
            floors = Round(day.FloorsAscended),
            elevation = day.FloorsAscendedInMeters ?? 0,
            distances = [new Distance { activity = "total", distance = (day.TotalDistanceMeters ?? 0) / 1000.0 }],
            caloriesOut = Round(day.TotalKilocalories),
            caloriesBMR = Round(day.BmrKilocalories),
            activityCalories = Round(day.ActiveKilocalories),
            restingHeartRate = day.RestingHeartRate ?? 0,
            sedentaryMinutes = Round(day.SedentarySeconds / 60.0),
            lightlyActiveMinutes = Round(day.ActiveSeconds / 60.0),
            fairlyActiveMinutes = day.ModerateIntensityMinutes ?? 0,
            veryActiveMinutes = day.VigorousIntensityMinutes ?? 0,
            heartRateZones = []
        };

        private static FitbitActivity ToFitbitActivity(Workout workout)
        {
            var hasStart = DateTime.TryParseExact(
                workout.StartTimeLocal, GarminTimeFormat, CultureInfo.InvariantCulture, DateTimeStyles.None, out var start);
            DateTime.TryParseExact(
                workout.StartTimeGMT, GarminTimeFormat, CultureInfo.InvariantCulture,
                DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out var startGmt);

            return new FitbitActivity
            {
                // Fitbit's activityId is the kind of workout. Garmin's identifies one workout, and does not fit in an int.
                activityId = ToInt(workout.ActivityType?.TypeId),
                activityParentId = ToInt(workout.ActivityType?.ParentTypeId),
                activityParentName = workout.ActivityType?.TypeKey ?? string.Empty,
                logId = workout.ActivityId ?? 0,
                name = workout.ActivityName ?? string.Empty,
                description = workout.Description ?? string.Empty,
                calories = Round(workout.Calories),
                duration = Round(workout.Duration * 1000),
                distance = workout.Distance / 1000,
                steps = ToInt(workout.Steps),
                hasStartTime = hasStart,
                startDate = hasStart ? start.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) : string.Empty,
                startTime = hasStart ? start.ToString("HH:mm", CultureInfo.InvariantCulture) : string.Empty,
                lastModified = startGmt
            };
        }

        // A plain cast would wrap a number that is too big into a different one that looks real.
        private static int ToInt(long? value) => value is >= int.MinValue and <= int.MaxValue ? (int)value : 0;

        private static int Round(double? value) => (int)Math.Round(value ?? 0, MidpointRounding.AwayFromZero);
    }
}
