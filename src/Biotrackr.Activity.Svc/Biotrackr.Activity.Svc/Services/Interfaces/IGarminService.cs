using Biotrackr.Activity.Svc.Models.GarminEntities;

namespace Biotrackr.Activity.Svc.Services.Interfaces
{
    public interface IGarminService
    {
        /// <summary>Returns every workout that started on one of these days, in the owner's local time.</summary>
        Task<List<Workout>> GetWorkouts(DateOnly firstDay, DateOnly lastDay);

        /// <summary>Returns the day's totals. Every value is null when Garmin has no data for the day.</summary>
        Task<DailySummary> GetDailySummary(DateOnly day);
    }
}
