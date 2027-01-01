using Biotrackr.Activity.Svc.Models;
using Biotrackr.Activity.Svc.Models.GarminEntities;
using Biotrackr.Activity.Svc.Repositories.Interfaces;
using Biotrackr.Activity.Svc.Services.Interfaces;

namespace Biotrackr.Activity.Svc.Services
{
    public class ActivityService : IActivityService
    {
        private readonly ICosmosRepository _cosmosDbRepository;

        public ActivityService(ICosmosRepository cosmosDbRepository)
        {
            _cosmosDbRepository = cosmosDbRepository;
        }

        public Task SaveGarminDay(string date, DailySummary dailySummary, List<Workout> workouts) =>
            _cosmosDbRepository.UpsertActivityDocument(new ActivityDocument
            {
                // A fixed ID for each day is what makes a second save replace the first.
                Id = $"garmin-{date}",
                Date = date,
                DocumentType = "Activity",
                Provider = "Garmin",
                DailySummary = dailySummary,
                Workouts = workouts
            });
    }
}
