using Biotrackr.Vitals.Svc.Configuration;
using Biotrackr.Vitals.Svc.IntegrationTests.Fixtures;
using Biotrackr.Vitals.Svc.Models;
using Biotrackr.Vitals.Svc.Models.WithingsEntities;
using Biotrackr.Vitals.Svc.Services.Interfaces;
using Biotrackr.Vitals.Svc.Workers;
using FluentAssertions;
using Microsoft.Azure.Cosmos;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Moq;

namespace Biotrackr.Vitals.Svc.IntegrationTests.E2E
{
    [Collection("Integration Tests")]
    public class VitalsWorkerTests
    {
        private const string TimeZoneId = "Australia/Sydney";

        private readonly IntegrationTestFixture _fixture;

        public VitalsWorkerTests(IntegrationTestFixture fixture)
        {
            _fixture = fixture;
        }

        [Fact]
        public async Task ExecuteAsync_ShouldKeepSavedWeight_WhenLaterRunFindsOnlyBloodPressure()
        {
            // Arrange
            const string date = "2024-05-06";
            var weighIn = BuildWeightGroup(1001, date, "07:00");
            var bloodPressure = BuildBloodPressureGroup(1002, date, "20:00");

            // Act
            await RunWorkerAsync(weighIn);
            var afterFirstRun = await ReadDayAsync(date);
            await RunWorkerAsync(bloodPressure);
            var afterSecondRun = await ReadDayAsync(date);

            // Assert
            afterFirstRun.BloodPressureReadings.Should().BeNull("a day with only a weight must have null blood pressure readings, not an empty list");
            afterSecondRun.Weight.Should().NotBeNull("the weight saved by the first run must still be there after the second");
            afterSecondRun.Weight.Should().BeEquivalentTo(afterFirstRun.Weight);
            afterSecondRun.BloodPressureReadings.Should().ContainSingle().Which.LogId.Should().Be(1002);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldKeepSavedBloodPressure_WhenLaterRunFindsOnlyWeight()
        {
            // Arrange
            const string date = "2024-05-07";
            var bloodPressure = BuildBloodPressureGroup(2001, date, "07:00");
            var weighIn = BuildWeightGroup(2002, date, "20:00");

            // Act
            await RunWorkerAsync(bloodPressure);
            var afterFirstRun = await ReadDayAsync(date);
            await RunWorkerAsync(weighIn);
            var afterSecondRun = await ReadDayAsync(date);

            // Assert
            afterFirstRun.Weight.Should().BeNull("a day with only blood pressure must have a null weight");
            afterSecondRun.BloodPressureReadings.Should().NotBeNull("the blood pressure saved by the first run must still be there after the second");
            afterSecondRun.BloodPressureReadings.Should().BeEquivalentTo(afterFirstRun.BloodPressureReadings);
            afterSecondRun.Weight.Should().NotBeNull();
            afterSecondRun.Weight!.LogId.Should().Be(2002L);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldKeepMorningBloodPressure_WhenLaterRunFindsOnlyEveningReading()
        {
            // Arrange
            const string date = "2024-05-08";
            var morning = BuildBloodPressureGroup(3001, date, "07:00");
            var evening = BuildBloodPressureGroup(3002, date, "20:00");

            // Act
            await RunWorkerAsync(morning);
            var afterFirstRun = await ReadDayAsync(date);
            await RunWorkerAsync(evening);
            var afterSecondRun = await ReadDayAsync(date);

            // Assert
            afterSecondRun.BloodPressureReadings!.Select(r => r.LogId).Should().Equal([3001, 3002],
                "both readings must be saved, oldest first");
            afterSecondRun.BloodPressureReadings![0].Should().BeEquivalentTo(afterFirstRun.BloodPressureReadings![0],
                "saving the day again must not change a reading that was already there");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveEachReadingOnce_WhenTheSameFetchRunsTwice()
        {
            // Arrange
            const string date = "2024-05-09";
            var weighIn = BuildWeightGroup(4001, date, "07:00");
            var bloodPressure = BuildBloodPressureGroup(4002, date, "20:00");

            // Act
            await RunWorkerAsync(weighIn, bloodPressure);
            await RunWorkerAsync(weighIn, bloodPressure);
            var day = await ReadDayAsync(date);

            // Assert
            day.Weight!.LogId.Should().Be(4001L);
            day.BloodPressureReadings.Should().ContainSingle("fetching a saved reading again must not add a second copy")
                .Which.LogId.Should().Be(4002);
        }

        private async Task RunWorkerAsync(params MeasureGroup[] fetched)
        {
            var withingsServiceMock = new Mock<IWithingsService>();
            withingsServiceMock
                .Setup(w => w.GetMeasurements(It.IsAny<string>(), It.IsAny<string>()))
                .ReturnsAsync(new WithingsMeasureResponse
                {
                    Status = 0,
                    Body = new WithingsMeasureBody { Timezone = TimeZoneId, MeasureGroups = [.. fetched] }
                });

            using var scope = _fixture.ServiceProvider.CreateScope();
            using var worker = new VitalsWorker(
                withingsServiceMock.Object,
                scope.ServiceProvider.GetRequiredService<IVitalsService>(),
                NullLogger<VitalsWorker>.Instance,
                Mock.Of<IHostApplicationLifetime>(),
                scope.ServiceProvider.GetRequiredService<IOptions<Settings>>());

            await worker.StartAsync(CancellationToken.None);
            await worker.ExecuteTask!;
        }

        private async Task<VitalsDocument> ReadDayAsync(string date)
        {
            var query = new QueryDefinition("SELECT * FROM c WHERE c.documentType = 'Vitals' AND c.date = @date")
                .WithParameter("@date", date);
            using var iterator = _fixture.Container.GetItemQueryIterator<VitalsDocument>(query);
            var documents = new List<VitalsDocument>();

            while (iterator.HasMoreResults)
            {
                documents.AddRange(await iterator.ReadNextAsync());
            }

            return documents.Should().ContainSingle($"{date} must have exactly one document").Subject;
        }

        private static MeasureGroup BuildWeightGroup(long id, string date, string localTime) =>
            BuildGroup(id, date, localTime,
                new Measure { Value = 80250, Type = 1, Unit = -3 },
                new Measure { Value = 2050, Type = 6, Unit = -2 });

        private static MeasureGroup BuildBloodPressureGroup(long id, string date, string localTime) =>
            BuildGroup(id, date, localTime,
                new Measure { Value = 120, Type = 10, Unit = 0 },
                new Measure { Value = 80, Type = 9, Unit = 0 },
                new Measure { Value = 72, Type = 11, Unit = 0 });

        private static MeasureGroup BuildGroup(long id, string date, string localTime, params Measure[] measures)
        {
            var local = DateTime.Parse($"{date}T{localTime}:00");
            var offset = TimeZoneInfo.FindSystemTimeZoneById(TimeZoneId).GetUtcOffset(local);
            var taken = new DateTimeOffset(local, offset).ToUnixTimeSeconds();

            return new MeasureGroup
            {
                GrpId = id,
                Date = taken,
                Created = taken,
                Category = 1,
                DeviceId = "test-device",
                Measures = [.. measures]
            };
        }
    }
}
