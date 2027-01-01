using Biotrackr.Activity.Svc.Configuration;
using Biotrackr.Activity.Svc.IntegrationTests.Collections;
using Biotrackr.Activity.Svc.IntegrationTests.Fixtures;
using Biotrackr.Activity.Svc.UnitTests.Helpers;
using FluentAssertions;
using Microsoft.Azure.Cosmos;
using System.Text.Json.Nodes;

namespace Biotrackr.Activity.Svc.IntegrationTests.E2E;

/// <summary>
/// Runs the real job against a real database, with a fake Garmin.
/// </summary>
[Collection(nameof(IntegrationTestCollection))]
public class GarminDaysTests(IntegrationTestFixture fixture) : IAsyncLifetime
{
    private static readonly PartitionKey Partition = new("Activity");

    public Task InitializeAsync() => ClearContainerAsync();

    public Task DisposeAsync() => ClearContainerAsync();

    [Fact]
    public async Task Job_Should_Save_The_Day_That_The_Api_Was_Tested_With()
    {
        // Arrange
        var run = NewRun();

        // Act
        await run.RunAsync();

        // Assert
        run.ExitCode.Should().Be(0);
        var saved = (await ReadAllAsync()).Should().ContainSingle().Subject;
        foreach (var name in saved.Select(x => x.Key).Where(x => x.StartsWith('_')).ToList())
        {
            saved.Remove(name);
        }

        var expected = JobRun.ReadFile("garmin-day.json");
        JsonNode.DeepEquals(saved, expected).Should().BeTrue($"Expected: {expected}. Saved: {saved}");
    }

    [Fact]
    public async Task Job_Should_Replace_The_Day_When_It_Runs_Again()
    {
        // Arrange
        await NewRun().RunAsync();
        var second = NewRun();
        second.AnswerDay = date =>
        {
            var day = JobRun.DayAnswer(date);
            day["totalSteps"] = 12345;
            return JobRun.Json(day);
        };

        // Act
        await second.RunAsync();

        // Assert
        var saved = (await ReadAllAsync()).Should().ContainSingle("there is one document for each Garmin day").Subject;
        saved["dailySummary"]!["totalSteps"]!.GetValue<int>().Should().Be(12345);
    }

    [Fact]
    public async Task Job_Should_Keep_The_Saved_Day_When_Garmin_Has_No_Data_For_It()
    {
        // Arrange
        await NewRun().RunAsync();
        var second = NewRun();
        second.AnswerDay = date => JobRun.Json(new JsonObject { ["calendarDate"] = date, ["totalSteps"] = null, ["totalKilocalories"] = null });
        second.AnswerWorkouts = _ => JobRun.Json(new JsonArray());

        // Act
        await second.RunAsync();

        // Assert
        var saved = (await ReadAllAsync()).Should().ContainSingle().Subject;
        saved["dailySummary"]!["totalSteps"]!.GetValue<int>().Should().Be(10500);
    }

    private JobRun NewRun() => new()
    {
        RealDatabase = fixture.CosmosClient,
        Settings = new Settings { DatabaseName = fixture.Database!.Id, ContainerName = fixture.Container!.Id },
        AnswerWorkouts = _ => JobRun.Json(JobRun.ReadFile("garmin-workouts.json"))
    };

    private async Task<List<JsonObject>> ReadAllAsync()
    {
        var documents = new List<JsonObject>();
        using var iterator = fixture.Container!.GetItemQueryStreamIterator(
            "SELECT * FROM c", requestOptions: new QueryRequestOptions { PartitionKey = Partition });
        while (iterator.HasMoreResults)
        {
            using var page = await iterator.ReadNextAsync();
            page.EnsureSuccessStatusCode();
            documents.AddRange(JsonNode.Parse(page.Content)!["Documents"]!.AsArray().Select(x => x!.DeepClone().AsObject()));
        }

        return documents;
    }

    private async Task ClearContainerAsync()
    {
        foreach (var document in await ReadAllAsync())
        {
            using var _ = await fixture.Container!.DeleteItemStreamAsync(document["id"]!.GetValue<string>(), Partition);
        }
    }
}
