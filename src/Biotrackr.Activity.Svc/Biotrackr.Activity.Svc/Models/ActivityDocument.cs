using Biotrackr.Activity.Svc.Models.GarminEntities;
using System.Diagnostics.CodeAnalysis;

namespace Biotrackr.Activity.Svc.Models
{
    [ExcludeFromCodeCoverage]
    public class ActivityDocument
    {
        public string? Id { get; set; }
        public string? Date { get; set; }
        public string? DocumentType { get; set; }
        public string? Provider { get; set; }
        public DailySummary? DailySummary { get; set; }
        public List<Workout>? Workouts { get; set; }
    }
}
