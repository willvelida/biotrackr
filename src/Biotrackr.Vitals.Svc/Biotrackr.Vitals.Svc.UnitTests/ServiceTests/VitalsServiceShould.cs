using AutoFixture;
using Biotrackr.Vitals.Svc.Models;
using Biotrackr.Vitals.Svc.Repositories.Interfaces;
using Biotrackr.Vitals.Svc.Services;
using FluentAssertions;
using Microsoft.Extensions.Logging;
using Moq;

namespace Biotrackr.Vitals.Svc.UnitTests.ServiceTests
{
    public class VitalsServiceShould
    {
        private readonly Mock<ICosmosRepository> _cosmosRepositoryMock;
        private readonly Mock<ILogger<VitalsService>> _loggerMock;
        private readonly VitalsService _vitalsService;

        public VitalsServiceShould()
        {
            _cosmosRepositoryMock = new Mock<ICosmosRepository>();
            _loggerMock = new Mock<ILogger<VitalsService>>();
            _vitalsService = new VitalsService(_cosmosRepositoryMock.Object, _loggerMock.Object);
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldAssignNewGuid_WhenNoExistingDocument()
        {
            // Arrange
            var vitalsDoc = new VitalsDocument
            {
                Date = "2024-01-15",
                Weight = new WeightMeasurement { WeightKg = 80.25, Date = "2024-01-15", Source = "Withings", LogId = 12345L },
                Provider = "Withings"
            };

            _cosmosRepositoryMock.Setup(x => x.GetVitalsDocumentByDate("2024-01-15"))
                .ReturnsAsync((VitalsDocument?)null);

            VitalsDocument? capturedDocument = null;
            _cosmosRepositoryMock.Setup(x => x.UpsertVitalsDocument(It.IsAny<VitalsDocument>()))
                .Callback<VitalsDocument>(doc => capturedDocument = doc)
                .Returns(Task.CompletedTask);

            // Act
            await _vitalsService.UpsertVitalsDocument(vitalsDoc);

            // Assert
            capturedDocument.Should().NotBeNull();
            capturedDocument!.Id.Should().NotBeNullOrEmpty();
            Guid.TryParse(capturedDocument.Id, out _).Should().BeTrue("Id should be a valid GUID");
            capturedDocument.DocumentType.Should().Be("Vitals");
            _cosmosRepositoryMock.Verify(x => x.UpsertVitalsDocument(It.IsAny<VitalsDocument>()), Times.Once);
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldReuseExistingId_WhenDocumentExists()
        {
            // Arrange
            var existingId = Guid.NewGuid().ToString();
            var existingDoc = new VitalsDocument
            {
                Id = existingId,
                Date = "2024-01-15",
                DocumentType = "Vitals",
                Provider = "Withings"
            };

            var vitalsDoc = new VitalsDocument
            {
                Date = "2024-01-15",
                Weight = new WeightMeasurement { WeightKg = 81.0, Date = "2024-01-15", Source = "Withings", LogId = 99999L },
                Provider = "Withings"
            };

            _cosmosRepositoryMock.Setup(x => x.GetVitalsDocumentByDate("2024-01-15"))
                .ReturnsAsync(existingDoc);

            VitalsDocument? capturedDocument = null;
            _cosmosRepositoryMock.Setup(x => x.UpsertVitalsDocument(It.IsAny<VitalsDocument>()))
                .Callback<VitalsDocument>(doc => capturedDocument = doc)
                .Returns(Task.CompletedTask);

            // Act
            await _vitalsService.UpsertVitalsDocument(vitalsDoc);

            // Assert
            capturedDocument.Should().NotBeNull();
            capturedDocument!.Id.Should().Be(existingId);
            capturedDocument.DocumentType.Should().Be("Vitals");
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldSetDocumentTypeToVitals()
        {
            // Arrange
            var vitalsDoc = new VitalsDocument
            {
                Date = "2024-01-15",
                Weight = new WeightMeasurement { WeightKg = 80.25, Date = "2024-01-15", Source = "Withings", LogId = 12345L },
                Provider = "Withings"
            };

            _cosmosRepositoryMock.Setup(x => x.GetVitalsDocumentByDate("2024-01-15"))
                .ReturnsAsync((VitalsDocument?)null);

            VitalsDocument? capturedDocument = null;
            _cosmosRepositoryMock.Setup(x => x.UpsertVitalsDocument(It.IsAny<VitalsDocument>()))
                .Callback<VitalsDocument>(doc => capturedDocument = doc)
                .Returns(Task.CompletedTask);

            // Act
            await _vitalsService.UpsertVitalsDocument(vitalsDoc);

            // Assert
            capturedDocument.Should().NotBeNull();
            capturedDocument!.DocumentType.Should().Be("Vitals");
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldThrowExceptionWhenFails()
        {
            // Arrange
            var vitalsDoc = new VitalsDocument
            {
                Date = "2024-01-15",
                Provider = "Withings"
            };

            _cosmosRepositoryMock.Setup(x => x.GetVitalsDocumentByDate("2024-01-15"))
                .ThrowsAsync(new Exception("Test exception"));

            // Act
            Func<Task> vitalsServiceAction = async () => await _vitalsService.UpsertVitalsDocument(vitalsDoc);

            // Assert
            await vitalsServiceAction.Should().ThrowAsync<Exception>();
            _loggerMock.VerifyLog(logger => logger.LogError($"Exception thrown in UpsertVitalsDocument: Test exception"));
            _cosmosRepositoryMock.Verify(x => x.UpsertVitalsDocument(It.IsAny<VitalsDocument>()), Times.Never,
                "Nothing may be written for a day that could not be read, or its saved readings are lost");
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldKeepSavedWeight_WhenOnlyBloodPressureIsFetched()
        {
            // Arrange
            var saved = BuildDay(weight: BuildWeight(1, "07:00:00"));
            var fetched = BuildDay(readings: [BuildReading(2, "2024-05-06T20:00:00.0000000+10:00")]);

            // Act
            var result = await SaveOverAsync(saved, fetched);

            // Assert
            result.Weight.Should().BeEquivalentTo(BuildWeight(1, "07:00:00"), "a weight that is already saved must be kept");
            result.BloodPressureReadings.Should().ContainSingle().Which.LogId.Should().Be(2);
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldKeepSavedBloodPressure_WhenOnlyWeightIsFetched()
        {
            // Arrange
            var saved = BuildDay(readings: [BuildReading(1, "2024-05-06T07:00:00.0000000+10:00")]);
            var fetched = BuildDay(weight: BuildWeight(2, "20:00:00"));

            // Act
            var result = await SaveOverAsync(saved, fetched);

            // Assert
            result.BloodPressureReadings.Should().ContainSingle("a blood pressure reading that is already saved must be kept")
                .Which.LogId.Should().Be(1);
            result.Weight!.LogId.Should().Be(2L);
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldKeepBothReadings_WhenAnotherBloodPressureIsFetched()
        {
            // Arrange
            var saved = BuildDay(readings: [BuildReading(1, "2024-05-06T07:00:00.0000000+10:00")]);
            var fetched = BuildDay(readings: [BuildReading(2, "2024-05-06T20:00:00.0000000+10:00")]);

            // Act
            var result = await SaveOverAsync(saved, fetched);

            // Assert
            result.BloodPressureReadings!.Select(r => r.LogId).Should().Equal([1, 2], "both readings must be saved, oldest first");
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldUseFetchedReading_WhenLogIdIsAlreadySaved()
        {
            // Arrange
            const string timestamp = "2024-05-06T07:00:00.0000000+10:00";
            var saved = BuildDay(readings: [BuildReading(1, timestamp, systolic: 120), BuildReading(2, timestamp)]);
            var fetched = BuildDay(readings: [BuildReading(1, timestamp, systolic: 125)]);

            // Act
            var result = await SaveOverAsync(saved, fetched);

            // Assert
            result.BloodPressureReadings.Should().HaveCount(2, "the same logId is the same reading, so it must not be added again");
            result.BloodPressureReadings!.Single(r => r.LogId == 1).Systolic.Should().Be(125, "a corrected reading must replace the saved one");
        }

        [Theory]
        [InlineData("07:00:00", "20:00:00")]
        [InlineData("20:00:00", "07:00:00")]
        public async Task UpsertVitalsDocument_ShouldKeepLatestWeighIn_WhenDayHasTwo(string savedTime, string fetchedTime)
        {
            // Arrange
            var saved = BuildDay(weight: BuildWeight(1, savedTime));
            var fetched = BuildDay(weight: BuildWeight(2, fetchedTime));

            // Act
            var result = await SaveOverAsync(saved, fetched);

            // Assert
            result.Weight!.Time.Should().Be("20:00:00", "the day's weight is its latest weigh-in, whichever was fetched first");
            result.BloodPressureReadings.Should().BeNull("a day with no blood pressure must have null, not an empty list");
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldSortReadingsByInstant_WhenClocksGoBack()
        {
            // Arrange
            var fetched = BuildDay(readings:
            [
                BuildReading(2, "2024-04-07T02:10:00.0000000+10:00"),
                BuildReading(1, "2024-04-07T02:50:00.0000000+11:00")
            ]);

            // Act
            var result = await SaveOverAsync(saved: null, fetched);

            // Assert
            result.BloodPressureReadings!.Select(r => r.LogId).Should().Equal([1, 2],
                "02:50+11:00 is 20 minutes before 02:10+10:00, so readings must be sorted by instant and not as text");
        }

        private async Task<VitalsDocument> SaveOverAsync(VitalsDocument? saved, VitalsDocument fetched)
        {
            VitalsDocument? written = null;
            _cosmosRepositoryMock.Setup(x => x.GetVitalsDocumentByDate(fetched.Date)).ReturnsAsync(saved);
            _cosmosRepositoryMock.Setup(x => x.UpsertVitalsDocument(It.IsAny<VitalsDocument>()))
                .Callback<VitalsDocument>(doc => written = doc)
                .Returns(Task.CompletedTask);

            await _vitalsService.UpsertVitalsDocument(fetched);

            return written!;
        }

        private static VitalsDocument BuildDay(WeightMeasurement? weight = null, List<BloodPressureReading>? readings = null) => new()
        {
            Id = Guid.NewGuid().ToString(),
            Date = "2024-05-06",
            DocumentType = "Vitals",
            Weight = weight,
            BloodPressureReadings = readings
        };

        private static WeightMeasurement BuildWeight(long logId, string time) => new()
        {
            WeightKg = 80.25,
            Date = "2024-05-06",
            Time = time,
            Source = "Withings",
            LogId = logId
        };

        private static BloodPressureReading BuildReading(long logId, string timestamp, int systolic = 120) => new()
        {
            Systolic = systolic,
            Diastolic = 80,
            HeartRate = 72,
            Timestamp = timestamp,
            Time = timestamp.Substring(11, 8),
            LogId = logId
        };
    }
}
