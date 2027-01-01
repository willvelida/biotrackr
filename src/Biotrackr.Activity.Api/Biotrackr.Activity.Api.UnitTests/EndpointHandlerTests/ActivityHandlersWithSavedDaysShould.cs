using Biotrackr.Activity.Api.EndpointHandlers;
using Biotrackr.Activity.Api.Models;
using Biotrackr.Activity.Api.Repositories.Interfaces;
using FluentAssertions;
using Microsoft.AspNetCore.Http;
using Moq;
using Newtonsoft.Json.Serialization;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Biotrackr.Activity.Api.UnitTests.EndpointHandlerTests
{
    /// <summary>
    /// Reads saved documents and writes the answer with the same serialisers as the real API,
    /// so a field with the wrong name or type fails here.
    /// </summary>
    public class ActivityHandlersWithSavedDaysShould
    {
        private static readonly string[] NewFields = ["provider", "dailySummary", "workouts"];

        private static readonly Newtonsoft.Json.JsonSerializerSettings DatabaseSettings = new()
        {
            ContractResolver = new DefaultContractResolver { NamingStrategy = new CamelCaseNamingStrategy() }
        };

        [Theory]
        [MemberData(nameof(RoutesAndDays))]
        public async Task EveryRoute_ShouldReturnTheNewFieldsAsSaved_WhenTheDayHasThem(string route, string file)
        {
            // Arrange
            var saved = ReadDay(file);

            // Act
            var answer = await Ask(route, saved);

            // Assert
            foreach (var field in NewFields)
            {
                JsonNode.DeepEquals(answer[field], saved[field]).Should().BeTrue(
                    $"{route} must return '{field}' with the names and values that are saved. Saved: {saved[field]}. Returned: {answer[field]}");
            }
        }

        [Theory]
        [MemberData(nameof(Routes))]
        public async Task EveryRoute_ShouldReturnTheOldFieldsUnchanged_WhenTheDayIsFromFitbit(string route)
        {
            // Arrange
            var saved = ReadDay("converted-fitbit-day.json");

            // Act
            var answer = await Ask(route, saved);

            // Assert
            JsonNode.DeepEquals(answer["activity"], saved["activity"]).Should().BeTrue(
                $"a Fitbit day must keep its original values. Saved: {saved["activity"]}. Returned: {answer["activity"]}");
        }

        [Theory]
        [MemberData(nameof(Routes))]
        public async Task EveryRoute_ShouldFillInTheOldFields_WhenTheDayIsFromGarmin(string route)
        {
            // Arrange
            var saved = ReadDay("garmin-day.json");
            var expected = ReadDay("garmin-day-old-fields.json");

            // Act
            var answer = await Ask(route, saved);

            // Assert
            JsonNode.DeepEquals(answer["activity"], expected).Should().BeTrue(
                $"the dashboard, chat and reports still read these fields. Expected: {expected}. Returned: {answer["activity"]}");
        }

        [Fact]
        public async Task GetActivityByDate_ShouldReturnZeroInTheOldFieldsAndNullInTheNewOnes_WhenGarminGaveNoValue()
        {
            // Arrange
            var saved = ReadDay("garmin-day.json");
            SetEveryValueToNull(saved["dailySummary"]!.AsObject());
            SetEveryValueToNull(saved["workouts"]![0]!.AsObject());
            saved["workouts"]!.AsArray().RemoveAt(1);

            // Act
            var answer = await Ask("/{date}", saved);

            // Assert
            JsonNode.DeepEquals(answer["dailySummary"], saved["dailySummary"]).Should().BeTrue("a missing value is null, never 0");
            JsonNode.DeepEquals(answer["workouts"], saved["workouts"]).Should().BeTrue("a missing value is null, never 0");
            var summary = answer["activity"]!["summary"]!.Deserialize<Models.FitbitEntities.Summary>()!;
            summary.steps.Should().Be(0);
            summary.restingHeartRate.Should().Be(0);
            summary.distances.Should().ContainSingle().Which.distance.Should().Be(0);
            var workout = answer["activity"]!["activities"]![0]!;
            workout["name"]!.GetValue<string>().Should().BeEmpty();
            workout["startTime"]!.GetValue<string>().Should().BeEmpty();
            workout["hasStartTime"]!.GetValue<bool>().Should().BeFalse();
            workout["activityId"]!.GetValue<int>().Should().Be(0);
            workout["distance"].Should().BeNull();
        }

        [Theory]
        [InlineData(2147483647, 2147483647)]
        [InlineData(2147483648, 0)]
        [InlineData(4294967297, 0)]
        public async Task GetActivityByDate_ShouldNotTurnAWorkoutTypeIntoAnother_WhenItsIdIsTooBigForTheOldField(long id, int oldId)
        {
            // Arrange
            var saved = ReadDay("garmin-day.json");
            saved["workouts"]![0]!["activityType"]!["typeId"] = id;
            saved["workouts"]![1]!["activityType"]!["parentTypeId"] = id;

            // Act
            var answer = await Ask("/{date}", saved);

            // Assert
            JsonNode.DeepEquals(answer["workouts"], saved["workouts"]).Should().BeTrue("the new fields keep the full ID");
            var old = answer["activity"]!["activities"]!;
            old[0]!["activityId"]!.GetValue<int>().Should().Be(oldId, "0 means unknown. A wrapped ID would name another kind of workout");
            old[0]!["activityParentId"]!.GetValue<int>().Should().Be(17, "the other ID is not affected");
            old[1]!["activityParentId"]!.GetValue<int>().Should().Be(oldId, "0 means unknown. A wrapped ID would name another kind of workout");
            old[0]!["activityParentName"]!.GetValue<string>().Should().Be("running", "the name still says what it was");
        }

        [Fact]
        public async Task GetActivityByDate_ShouldReturnNoWorkouts_WhenGarminHadNone()
        {
            // Arrange
            var saved = ReadDay("garmin-day.json");
            saved["workouts"] = null;

            // Act
            var answer = await Ask("/{date}", saved);

            // Assert
            answer["activity"]!["activities"]!.AsArray().Should().BeEmpty("the Activity page cannot read a null list");
        }

        [Fact]
        public async Task GetActivityByDate_ShouldReturnNullInTheNewFields_WhenTheDayIsNotConverted()
        {
            // Arrange
            var saved = ReadDay("converted-fitbit-day.json");
            foreach (var field in NewFields)
            {
                saved.Remove(field);
            }

            // Act
            var answer = await Ask("/{date}", saved);

            // Assert
            JsonNode.DeepEquals(answer["activity"], saved["activity"]).Should().BeTrue();
            foreach (var field in NewFields)
            {
                answer.ContainsKey(field).Should().BeTrue($"'{field}' is part of every answer");
                answer[field].Should().BeNull($"'{field}' is not saved for this day");
            }
        }

        public static TheoryData<string> Routes => new("/{date}", "/", "/range");

        public static TheoryData<string, string> RoutesAndDays
        {
            get
            {
                var data = new TheoryData<string, string>();
                foreach (var route in new[] { "/{date}", "/", "/range" })
                {
                    data.Add(route, "garmin-day.json");
                    data.Add(route, "converted-fitbit-day.json");
                }

                return data;
            }
        }

        private static async Task<JsonObject> Ask(string route, JsonObject saved)
        {
            var document = Newtonsoft.Json.JsonConvert.DeserializeObject<ActivityDocument>(saved.ToJsonString(), DatabaseSettings)!;
            var page = new PaginationResponse<ActivityDocument> { Items = [document], PageNumber = 1, PageSize = 20, TotalCount = 1 };
            var repository = new Mock<ICosmosRepository>();
            repository.Setup(x => x.GetActivitySummaryByDate(It.IsAny<string>())).ReturnsAsync(document);
            repository.Setup(x => x.GetAllActivitySummaries(It.IsAny<PaginationRequest>())).ReturnsAsync(page);
            repository.Setup(x => x.GetActivitiesByDateRange(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<PaginationRequest>())).ReturnsAsync(page);

            IResult result = route switch
            {
                "/{date}" => (await ActivityHandlers.GetActivityByDate(repository.Object, document.Date)).Result,
                "/" => await ActivityHandlers.GetAllActivities(repository.Object),
                _ => (await ActivityHandlers.GetActivitiesByDateRange(repository.Object, document.Date, document.Date)).Result
            };

            var value = result.Should().BeAssignableTo<IValueHttpResult>().Subject.Value;
            var answer = JsonSerializer.SerializeToNode(value, JsonSerializerOptions.Web)!.AsObject();
            return route == "/{date}" ? answer : answer["items"]![0]!.AsObject();
        }

        private static JsonObject ReadDay(string file) =>
            JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "TestData", file)))!.AsObject();

        private static void SetEveryValueToNull(JsonObject values)
        {
            foreach (var name in values.Select(x => x.Key).ToList())
            {
                values[name] = null;
            }
        }
    }
}
