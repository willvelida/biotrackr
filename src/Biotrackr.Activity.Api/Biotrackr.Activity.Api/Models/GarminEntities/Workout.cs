using System.Diagnostics.CodeAnalysis;

namespace Biotrackr.Activity.Api.Models.GarminEntities
{
    /// <summary>
    /// One workout, with Garmin's names and units: metres, seconds and metres per second.
    /// The names become Garmin's own in JSON, so renaming one here changes the saved and returned field.
    /// </summary>
    [ExcludeFromCodeCoverage]
    public class Workout
    {
        public long? ActivityId { get; set; }
        public string? ActivityName { get; set; }
        public string? Description { get; set; }
        public WorkoutType? ActivityType { get; set; }
        public string? StartTimeLocal { get; set; }
        public string? StartTimeGMT { get; set; }
        public double? Duration { get; set; }
        public double? ElapsedDuration { get; set; }
        public double? MovingDuration { get; set; }
        public double? Distance { get; set; }
        public double? Calories { get; set; }
        public double? BmrCalories { get; set; }
        public double? AverageHR { get; set; }
        public double? MaxHR { get; set; }
        public long? Steps { get; set; }
        public double? ElevationGain { get; set; }
        public int? ModerateIntensityMinutes { get; set; }
        public int? VigorousIntensityMinutes { get; set; }
        public double? HrTimeInZone_1 { get; set; }
        public double? HrTimeInZone_2 { get; set; }
        public double? HrTimeInZone_3 { get; set; }
        public double? HrTimeInZone_4 { get; set; }
        public double? HrTimeInZone_5 { get; set; }

        public string? TrainingEffectLabel { get; set; }
        public string? AerobicTrainingEffectMessage { get; set; }
        public string? AnaerobicTrainingEffectMessage { get; set; }
        public double? VO2MaxValue { get; set; }

        public double? AverageSpeed { get; set; }
        public double? MaxSpeed { get; set; }
        public double? ElevationLoss { get; set; }
        public int? LapCount { get; set; }

        public int? DifferenceBodyBattery { get; set; }

        public int? TotalSets { get; set; }
        public int? ActiveSets { get; set; }
        public int? TotalReps { get; set; }

        public double? AverageRunningCadenceInStepsPerMinute { get; set; }
        public double? MaxRunningCadenceInStepsPerMinute { get; set; }
        public double? AvgStrideLength { get; set; }
        public double? AvgGroundContactTime { get; set; }
        public double? AvgVerticalOscillation { get; set; }
        public double? AvgVerticalRatio { get; set; }

        public double? AvgPower { get; set; }
        public double? MaxPower { get; set; }
        public double? NormPower { get; set; }
        public double? PowerTimeInZone_1 { get; set; }
        public double? PowerTimeInZone_2 { get; set; }
        public double? PowerTimeInZone_3 { get; set; }
        public double? PowerTimeInZone_4 { get; set; }
        public double? PowerTimeInZone_5 { get; set; }
    }
}
