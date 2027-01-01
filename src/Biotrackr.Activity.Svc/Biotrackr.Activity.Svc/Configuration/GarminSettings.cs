using System.Diagnostics.CodeAnalysis;

namespace Biotrackr.Activity.Svc.Configuration
{
    /// <summary>
    /// The section "Garmin". These are not in <see cref="Settings"/>, because every service shares that section,
    /// and Vitals sets a LookbackDays of its own there.
    /// </summary>
    [ExcludeFromCodeCoverage]
    public class GarminSettings
    {
        /// <summary>The first full day with the Garmin, as yyyy-MM-dd. No earlier day is read.</summary>
        public string? FirstDay { get; set; }

        /// <summary>How many days each run reads, counting back from yesterday.</summary>
        public int LookbackDays { get; set; }
    }
}
