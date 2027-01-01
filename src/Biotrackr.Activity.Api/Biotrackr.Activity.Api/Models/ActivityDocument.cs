using Biotrackr.Activity.Api.Models.FitbitEntities;
using Biotrackr.Activity.Api.Models.GarminEntities;

namespace Biotrackr.Activity.Api.Models
{
    // Activity Document
    public class ActivityDocument
    {
        public string Id { get; set; }
        // The old Fitbit fields. A saved Garmin day does not have them, so the API fills them in.
        public ActivityResponse Activity { get; set; }
        public string Date { get; set; }
        public string DocumentType { get; set; }
        public string? Provider { get; set; }
        public DailySummary? DailySummary { get; set; }
        public List<Workout>? Workouts { get; set; }
    }
}
