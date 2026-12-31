using Biotrackr.Vitals.Svc.Models;
using Biotrackr.Vitals.Svc.Repositories.Interfaces;
using Biotrackr.Vitals.Svc.Services.Interfaces;
using System.Globalization;

namespace Biotrackr.Vitals.Svc.Services
{
    public class VitalsService : IVitalsService
    {
        private readonly ICosmosRepository _cosmosRepository;
        private readonly ILogger<VitalsService> _logger;

        public VitalsService(ICosmosRepository cosmosRepository, ILogger<VitalsService> logger)
        {
            _cosmosRepository = cosmosRepository;
            _logger = logger;
        }

        public async Task UpsertVitalsDocument(VitalsDocument vitalsDocument)
        {
            try
            {
                var existingDocument = await _cosmosRepository.GetVitalsDocumentByDate(vitalsDocument.Date);

                if (existingDocument is not null)
                {
                    vitalsDocument.Id = existingDocument.Id;
                    KeepSavedReadings(vitalsDocument, existingDocument);
                    _logger.LogInformation($"Updating existing VitalsDocument for date {vitalsDocument.Date} with Id {existingDocument.Id}");
                }
                else
                {
                    vitalsDocument.Id = Guid.NewGuid().ToString();
                    _logger.LogInformation($"Creating new VitalsDocument for date {vitalsDocument.Date} with Id {vitalsDocument.Id}");
                }

                vitalsDocument.DocumentType = "Vitals";
                vitalsDocument.BloodPressureReadings = vitalsDocument.BloodPressureReadings?
                    .OrderBy(r => DateTimeOffset.Parse(r.Timestamp, CultureInfo.InvariantCulture))
                    .ToList();

                await _cosmosRepository.UpsertVitalsDocument(vitalsDocument);
            }
            catch (Exception ex)
            {
                _logger.LogError($"Exception thrown in {nameof(UpsertVitalsDocument)}: {ex.Message}");
                throw;
            }
        }

        // One local day can be fetched in two runs, so a fetch may hold only part of the day.
        private static void KeepSavedReadings(VitalsDocument fetched, VitalsDocument saved)
        {
            if (fetched.Weight is null
                || (saved.Weight is not null && string.CompareOrdinal(saved.Weight.Time, fetched.Weight.Time) > 0))
            {
                fetched.Weight = saved.Weight;
            }

            if (saved.BloodPressureReadings is { Count: > 0 } savedReadings)
            {
                var fetchedReadings = fetched.BloodPressureReadings ?? [];
                var fetchedIds = fetchedReadings.Select(r => r.LogId).ToHashSet();
                fetched.BloodPressureReadings = [.. savedReadings.Where(r => !fetchedIds.Contains(r.LogId)), .. fetchedReadings];
            }
        }
    }
}
