using System.Diagnostics.CodeAnalysis;

namespace Biotrackr.Activity.Svc.Models.GarminEntities
{
    [ExcludeFromCodeCoverage]
    public class WorkoutType
    {
        public long? TypeId { get; set; }
        public string? TypeKey { get; set; }
        public long? ParentTypeId { get; set; }
    }
}
