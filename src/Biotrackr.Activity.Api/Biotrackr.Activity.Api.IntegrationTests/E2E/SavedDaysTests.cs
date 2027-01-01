using Biotrackr.Activity.Api.IntegrationTests.Collections;
using Biotrackr.Activity.Api.IntegrationTests.Fixtures;
using Biotrackr.Activity.Api.Models.FitbitEntities;
using FluentAssertions;
using Microsoft.Azure.Cosmos;
using Microsoft.Extensions.DependencyInjection;
using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Xunit;

namespace Biotrackr.Activity.Api.IntegrationTests.E2E;

/// <summary>
/// Saves days as plain JSON, so the names and types are the ones the activity job writes,
/// and reads them back through each route.
/// </summary>
[Collection(nameof(IntegrationTestCollection))]
public class SavedDaysTests : IAsyncLifetime
{
    private static readonly string[] NewFields = ["provider", "dailySummary", "workouts"];
    private static readonly PartitionKey Partition = new("Activity");

    private readonly HttpClient _client;
    private readonly Container _container;

    public SavedDaysTests(IntegrationTestFixture fixture)
    {
        _client = fixture.Client;
        _container = fixture.Factory.Services.GetRequiredService<CosmosClient>().GetContainer("biotrackr-test", "activity-test");
    }

    public Task InitializeAsync() => ClearContainerAsync();

    public Task DisposeAsync() => ClearContainerAsync();

    [Theory]
    [InlineData("garmin-day.json", "/{0}")]
    [InlineData("garmin-day.json", "/?pageNumber=1&pageSize=10")]
    [InlineData("garmin-day.json", "/range/{0}/{0}")]
    [InlineData("converted-fitbit-day.json", "/{0}")]
    [InlineData("converted-fitbit-day.json", "/?pageNumber=1&pageSize=10")]
    [InlineData("converted-fitbit-day.json", "/range/{0}/{0}")]
    public async Task EveryRoute_Should_Return_The_New_Fields_As_Saved(string file, string route)
    {
        // Arrange
        var saved = ReadDay(file);
        await SaveAsync(saved);

        // Act
        var answer = await GetDayAsync(string.Format(route, saved["date"]));

        // Assert
        foreach (var field in NewFields)
        {
            JsonNode.DeepEquals(answer[field], saved[field]).Should().BeTrue(
                $"'{field}' must come back as it was saved. Saved: {saved[field]}. Returned: {answer[field]}");
        }
    }

    [Theory]
    [InlineData("/{0}")]
    [InlineData("/?pageNumber=1&pageSize=10")]
    [InlineData("/range/{0}/{0}")]
    public async Task EveryRoute_Should_Fill_In_The_Old_Fields_Of_A_Garmin_Day(string route)
    {
        // Arrange
        var saved = ReadDay("garmin-day.json");
        await SaveAsync(saved);

        // Act
        var answer = await GetDayAsync(string.Format(route, saved["date"]));

        // Assert
        var expected = ReadDay("garmin-day-old-fields.json");
        JsonNode.DeepEquals(answer["activity"], expected).Should().BeTrue(
            $"the dashboard, chat and reports still read these fields. Expected: {expected}. Returned: {answer["activity"]}");
        answer["activity"].Invoking(x => x.Deserialize<ActivityResponse>()).Should().NotThrow(
            "each old number must still fit its old type, such as a whole number");
    }

    [Theory]
    [InlineData("/{0}")]
    [InlineData("/?pageNumber=1&pageSize=10")]
    [InlineData("/range/{0}/{0}")]
    public async Task EveryRoute_Should_Return_An_Unconverted_Day_As_Before(string route)
    {
        // Arrange
        var saved = ReadDay("converted-fitbit-day.json");
        foreach (var field in NewFields)
        {
            saved.Remove(field);
        }

        await SaveAsync(saved);

        // Act
        var answer = await GetDayAsync(string.Format(route, saved["date"]));

        // Assert
        JsonNode.DeepEquals(answer["activity"], saved["activity"]).Should().BeTrue(
            $"the original values must not change. Saved: {saved["activity"]}. Returned: {answer["activity"]}");
        foreach (var field in NewFields)
        {
            answer.ContainsKey(field).Should().BeTrue($"'{field}' is part of every answer, even when it is not saved");
            answer[field].Should().BeNull($"'{field}' is not saved for this day");
        }
    }

    [Fact]
    public async Task GetAllActivities_Should_Return_The_Newest_Date_First_When_An_Old_Day_Was_Saved_Last()
    {
        // Arrange
        await SaveAsync(ReadDay("garmin-day.json"));
        // The database counts when a document was written in whole seconds.
        await Task.Delay(TimeSpan.FromSeconds(1.1));
        await SaveAsync(ReadDay("converted-fitbit-day.json"));

        // Act
        var response = await _client.GetAsync("/?pageNumber=1&pageSize=10");

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var items = JsonNode.Parse(await response.Content.ReadAsStringAsync())!["items"]!.AsArray();
        items.Select(x => x!["date"]!.GetValue<string>()).Should().Equal("2026-01-15", "2025-06-10");
    }

    private async Task<JsonObject> GetDayAsync(string path)
    {
        var response = await _client.GetAsync(path);
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var answer = JsonNode.Parse(await response.Content.ReadAsStringAsync())!.AsObject();
        return answer.ContainsKey("items") ? answer["items"]!.AsArray().Should().ContainSingle().Subject!.AsObject() : answer;
    }

    private async Task SaveAsync(JsonObject day)
    {
        using var body = new MemoryStream(Encoding.UTF8.GetBytes(day.ToJsonString()));
        using var response = await _container.CreateItemStreamAsync(body, Partition);
        response.EnsureSuccessStatusCode();
    }

    private async Task ClearContainerAsync()
    {
        using var iterator = _container.GetItemQueryIterator<string>(
            new QueryDefinition("SELECT VALUE c.id FROM c"), requestOptions: new QueryRequestOptions { PartitionKey = Partition });
        while (iterator.HasMoreResults)
        {
            foreach (var id in await iterator.ReadNextAsync())
            {
                using var _ = await _container.DeleteItemStreamAsync(id, Partition);
            }
        }
    }

    private static JsonObject ReadDay(string file) =>
        JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "TestData", file)))!.AsObject();
}
