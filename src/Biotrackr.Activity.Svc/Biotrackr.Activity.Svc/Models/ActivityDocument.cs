using Biotrackr.Activity.Svc.Models.FitbitEntities;
using Biotrackr.Activity.Svc.Models.GarminEntities;
using Newtonsoft.Json;
using System.Diagnostics.CodeAnalysis;

namespace Biotrackr.Activity.Svc.Models
{
    [ExcludeFromCodeCoverage]
    public class ActivityDocument
    {
        public string? Id { get; set; }

        // The old Fitbit fields. A Garmin day is saved without them, and the API fills them in.
        [JsonProperty(NullValueHandling = NullValueHandling.Ignore)]
        public ActivityResponse? Activity { get; set; }
        public string? Date { get; set; }
        public string? DocumentType { get; set; }
        public string? Provider { get; set; }
        public DailySummary? DailySummary { get; set; }
        public List<Workout>? Workouts { get; set; }
    }
}
