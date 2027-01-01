using Biotrackr.Activity.Svc.Models.GarminEntities;

namespace Biotrackr.Activity.Svc.Services.Interfaces
{
    public interface IActivityService
    {
        /// <summary>Saves a Garmin day. Saving the same day again replaces it.</summary>
        Task SaveGarminDay(string date, DailySummary dailySummary, List<Workout> workouts);
    }
}
