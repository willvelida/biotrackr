using System.Diagnostics.CodeAnalysis;

namespace Biotrackr.Activity.Api.Models.GarminEntities
{
    /// <summary>
    /// One day, with Garmin's names and units. A value that the device did not give is null, never 0.
    /// </summary>
    [ExcludeFromCodeCoverage]
    public class DailySummary
    {
        public int? TotalSteps { get; set; }
        public int? DailyStepGoal { get; set; }
        public int? TotalDistanceMeters { get; set; }
        public int? WellnessDistanceMeters { get; set; }
        public double? TotalKilocalories { get; set; }
        public double? ActiveKilocalories { get; set; }
        public double? BmrKilocalories { get; set; }
        public double? FloorsAscended { get; set; }
        public double? FloorsAscendedInMeters { get; set; }
        public double? FloorsDescended { get; set; }
        public int? UserFloorsAscendedGoal { get; set; }
        public int? SedentarySeconds { get; set; }
        public int? ActiveSeconds { get; set; }
        public int? HighlyActiveSeconds { get; set; }
        public int? SleepingSeconds { get; set; }
        public int? ModerateIntensityMinutes { get; set; }
        public int? VigorousIntensityMinutes { get; set; }
        public int? IntensityMinutesGoal { get; set; }
        public int? MinHeartRate { get; set; }
        public int? MaxHeartRate { get; set; }
        public int? RestingHeartRate { get; set; }
    }
}
