using Biotrackr.Activity.Svc.UnitTests.Helpers;
using System.Net;
using System.Net.Http.Headers;
using System.Text.Json.Nodes;

namespace Biotrackr.Activity.Svc.UnitTests.WorkerTests
{
    public class ActivityWorkerShould
    {
        [Fact]
        public async Task ExecuteAsync_ShouldSaveOnlyOurFields_WhenGarminSendsEverything()
        {
            // Arrange
            var run = new JobRun { AnswerWorkouts = _ => JobRun.Json(JobRun.ReadFile("garmin-workouts.json")) };

            // Act
            await run.RunAsync();

            // Assert
            var expected = JobRun.ReadFile("garmin-day.json");
            var saved = run.Saved.Should().ContainSingle().Subject;
            JsonNode.DeepEquals(saved, expected).Should().BeTrue(
                $"the saved day must be exactly what the API was tested with, and nothing else that Garmin sent. Expected: {expected}. Saved: {saved}");
            run.PartitionKeys.Should().Equal(new PartitionKey("Activity"));
            run.ExitCode.Should().Be(0);
            run.Stopped.Should().BeTrue("the job must end by itself");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldAskGarminForTheDayAndItsWorkouts_WhenItRuns()
        {
            // Arrange
            var run = new JobRun();
            run.Tokens.Clear();
            run.Tokens.Enqueue(" made-up-token\n");

            // Act
            await run.RunAsync();

            // Assert
            run.Requests.Select(x => x.RequestUri!.ToString()).Should().Equal(
                "https://personal.connectapi.garmin.com/activitylist-service/activities/search/activities?startDate=2026-01-15&endDate=2026-01-15&start=0&limit=99",
                "https://personal.connectapi.garmin.com/usersummary-service/usersummary/daily?calendarDate=2026-01-15");
            run.Requests.Should().AllSatisfy(x =>
            {
                x.Method.Should().Be(HttpMethod.Get);
                x.Headers.Authorization!.ToString().Should().Be("Bearer made-up-token", "spaces around the saved token are not part of it");
            });
        }

        [Theory]
        [InlineData("2026-01-01", 7, new[] { "2026-01-09", "2026-01-10", "2026-01-11", "2026-01-12", "2026-01-13", "2026-01-14", "2026-01-15" })]
        [InlineData("2026-01-13", 7, new[] { "2026-01-13", "2026-01-14", "2026-01-15" })]
        [InlineData("2026-01-13", 1000, new[] { "2026-01-13", "2026-01-14", "2026-01-15" })]
        [InlineData("2026-01-15", 7, new[] { "2026-01-15" })]
        [InlineData("2026-01-16", 7, new string[0])]
        public async Task ExecuteAsync_ShouldReadTheLastDaysUpToYesterday_ButNoneBeforeTheFirstDay(string firstDay, int lookbackDays, string[] expected)
        {
            // Arrange
            var run = new JobRun { FirstDay = firstDay, LookbackDays = lookbackDays };

            // Act
            await run.RunAsync();

            // Assert
            run.DaysRead.Should().Equal(expected);
            run.Saved.Select(x => x["date"]!.GetValue<string>()).Should().Equal(expected);
            run.ExitCode.Should().Be(0);
            if (expected.Length > 0)
            {
                run.Requests[0].RequestUri!.Query.Should().Contain($"startDate={expected[0]}&endDate=2026-01-15", "workouts cover the same days");
            }
        }

        [Fact]
        public async Task ExecuteAsync_ShouldUseTheLocalDate_WhenItDiffersFromUtc()
        {
            // Arrange
            var run = new JobRun { Now = new DateTimeOffset(2026, 1, 17, 5, 0, 0, TimeSpan.FromHours(11)) };

            // Act
            await run.RunAsync();

            // Assert
            run.DaysRead.Should().Equal("2026-01-16");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldNotSaveTheDay_WhenGarminHasNoDataForIt()
        {
            // Arrange
            var run = new JobRun { LookbackDays = 2, AnswerDay = date => JobRun.Json(date == "2026-01-14" ? EmptyDay(date) : JobRun.DayAnswer(date)) };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Select(x => x["date"]!.GetValue<string>()).Should().Equal(["2026-01-15"], "an empty answer must not replace a saved day");
            run.ExitCode.Should().Be(0, "a day without the watch is not a fault");
            run.Logs.Should().Contain(x => x.Contains("Garmin has no data for 2026-01-14"));
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveTheDay_WhenItOnlyHasAWorkout()
        {
            // Arrange
            var run = new JobRun
            {
                AnswerDay = date => JobRun.Json(EmptyDay(date)),
                AnswerWorkouts = _ => JobRun.Json(new JsonArray(Workout(1, "2026-01-15 07:00:00")))
            };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().ContainSingle().Which["workouts"]!.AsArray().Should().ContainSingle();
        }

        [Fact]
        public async Task ExecuteAsync_ShouldPutAWorkoutOnItsLocalDay_WhenItIsNearMidnight()
        {
            // Arrange
            var run = new JobRun
            {
                LookbackDays = 2,
                AnswerWorkouts = _ => JobRun.Json(new JsonArray(Workout(2, "2026-01-15 00:01:00"), Workout(1, "2026-01-14 23:59:00")))
            };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Select(x => (x["date"]!.GetValue<string>(), x["workouts"]!.AsArray().Single()!["activityId"]!.GetValue<long>()))
                .Should().Equal(("2026-01-14", 1L), ("2026-01-15", 2L));
        }

        [Fact]
        public async Task ExecuteAsync_ShouldKeepTheSavedDay_WhenAWorkoutLosesItsLocalTime()
        {
            // Arrange
            var workouts = JobRun.ReadFile("garmin-workouts.json");
            var run = new JobRun { AnswerWorkouts = _ => JobRun.Json(workouts) };
            await run.RunAsync();
            workouts[0]!["startTimeLocal"] = null;

            // Act
            await run.RunAsync();

            // Assert
            run.ExitCode.Should().Be(1, "a missing local time makes the workout list incomplete");
            var saved = run.Saved.Should().ContainSingle("only the first run should write the day").Subject;
            saved["workouts"]!.AsArray().Should().HaveCount(2);
        }

        [Theory]
        [InlineData("not-a-local-time")]
        [InlineData("2026-01-13 23:59:59")]
        [InlineData("2026-01-16 00:00:00")]
        public async Task ExecuteAsync_ShouldFailBeforeSavingAnyDay_WhenAWorkoutCannotBePlacedInTheRange(string startTimeLocal)
        {
            // Arrange
            var run = new JobRun
            {
                LookbackDays = 2,
                AnswerWorkouts = _ => JobRun.Json(new JsonArray(Workout(1, "2026-01-14 07:00:00"), Workout(2, startTimeLocal)))
            };

            // Act
            await run.RunAsync();

            // Assert
            run.ExitCode.Should().Be(1);
            run.Saved.Should().BeEmpty("neither day can be replaced with an incomplete workout list");
            run.Logs.Should().NotContain(entry => entry.Contains(startTimeLocal), "workout times must not be logged");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldAskForMoreWorkouts_WhenAPageIsFull()
        {
            // Arrange
            var all = Enumerable.Range(1, 100).Select(x => Workout(x, "2026-01-15 07:00:00")).ToArray();
            var run = new JobRun { AnswerWorkouts = start => JobRun.Json(new JsonArray([.. all.Skip(start).Take(99).Select(x => x.DeepClone())])) };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().ContainSingle().Which["workouts"]!.AsArray().Should().HaveCount(100);
            run.Requests.Count(x => x.RequestUri!.Query.Contains("start=99&")).Should().Be(1);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldReadTheTokenAgain_WhenGarminRefusesIt()
        {
            // Arrange
            var run = new JobRun
            {
                Intercept = x => x.Headers.Authorization!.Parameter == "old-token" ? new HttpResponseMessage(HttpStatusCode.Unauthorized) : null
            };
            run.Tokens.Clear();
            run.Tokens.Enqueue("old-token");
            run.Tokens.Enqueue("new-token");

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().ContainSingle();
            run.ExitCode.Should().Be(0);
            run.Requests.Select(x => x.Headers.Authorization!.Parameter).Should().Equal("old-token", "new-token", "new-token");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldFailOnce_WhenGarminRefusesTheNewTokenToo()
        {
            // Arrange
            var run = new JobRun { Intercept = _ => new HttpResponseMessage(HttpStatusCode.Unauthorized) };

            // Act
            await run.RunAsync();

            // Assert
            run.Requests.Should().HaveCount(2, "the request is tried again once, not for ever");
            run.Saved.Should().BeEmpty();
            run.ExitCode.Should().Be(1);
            run.Logs.Should().Contain(x => x.Contains("Garmin answered 401"), "the owner needs to know why it failed");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveTheOtherDaysAndExitWith1_WhenOneDayFails()
        {
            // Arrange
            var run = new JobRun
            {
                LookbackDays = 3,
                AnswerDay = date => date == "2026-01-14" ? new HttpResponseMessage(HttpStatusCode.Forbidden) : JobRun.Json(JobRun.DayAnswer(date))
            };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Select(x => x["date"]!.GetValue<string>()).Should().Equal("2026-01-13", "2026-01-15");
            run.ExitCode.Should().Be(1, "Azure shows the run as succeeded otherwise, and no email is sent");
            run.Logs.Should().Contain(x => x.Contains("Could not save the activity for 2026-01-14"));
            run.Logs.Should().Contain(x => x.Contains("Activity days saved: 2. Without data: 0. Failed: 1"));
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveTheOtherDaysAndExitWith1_WhenTheDatabaseFailsForOne()
        {
            // Arrange
            var run = new JobRun { LookbackDays = 3, DatabaseFailsFor = date => date == "2026-01-14" };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Select(x => x["date"]!.GetValue<string>()).Should().Equal("2026-01-13", "2026-01-15");
            run.ExitCode.Should().Be(1);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveNothing_WhenTheWorkoutsCannotBeRead()
        {
            // Arrange
            var run = new JobRun { AnswerWorkouts = _ => new HttpResponseMessage(HttpStatusCode.Forbidden) };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().BeEmpty("a day saved without its workouts would look complete");
            run.ExitCode.Should().Be(1);
            run.Stopped.Should().BeTrue();
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveTheDay_WhenGarminRecoversAfterFiveFailures()
        {
            // Arrange
            var failures = 0;
            var run = new JobRun { AnswerDay = date => ++failures <= 5 ? new HttpResponseMessage(HttpStatusCode.GatewayTimeout) : JobRun.Json(JobRun.DayAnswer(date)) };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().ContainSingle("a short Garmin outage must not cost a day");
            run.ExitCode.Should().Be(0);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldLogGarminsStatus_WhenTheOutageOutlastsTheRetries()
        {
            // Arrange
            var run = new JobRun { AnswerDay = _ => new HttpResponseMessage(HttpStatusCode.GatewayTimeout) };

            // Act
            await run.RunAsync();

            // Assert
            run.DaysRead.Should().HaveCount(6);
            run.ExitCode.Should().Be(1);
            run.Logs.Should().Contain(x => x.StartsWith("Error") && x.Contains("Garmin answered 504"), "the owner must see that Garmin is down");
        }

        [Fact]
        public async Task ExecuteAsync_ShouldKeepItsOwnWaits_WhenGarminAsksForALongOne()
        {
            // Arrange
            var requests = 0;
            var run = new JobRun
            {
                AnswerDay = date =>
                {
                    if (++requests > 1)
                    {
                        return JobRun.Json(JobRun.DayAnswer(date));
                    }

                    var busy = new HttpResponseMessage(HttpStatusCode.TooManyRequests);
                    busy.Headers.RetryAfter = new RetryConditionHeaderValue(TimeSpan.FromMinutes(3));
                    return busy;
                }
            };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().ContainSingle("waiting as long as Garmin asks would use up the limit before the next try");
            run.ExitCode.Should().Be(0);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldGiveUpOnThatDayOnly_WhenAnAnswerStalls()
        {
            // Arrange
            var run = new JobRun
            {
                LookbackDays = 2,
                AnswerDay = date => date == "2026-01-14" ? JobRun.Stalled() : JobRun.Json(JobRun.DayAnswer(date))
            };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Select(x => x["date"]!.GetValue<string>()).Should().Equal(["2026-01-15"], "the job must not wait until Azure stops it");
            run.ExitCode.Should().Be(1);
            run.Logs.Should().Contain(x => x.Contains("did not arrive within 30 seconds"));
        }

        [Fact]
        public async Task ExecuteAsync_ShouldNotSaveTheDay_WhenTheAnswerIsForAnotherDay()
        {
            // Arrange
            var run = new JobRun { AnswerDay = _ => JobRun.Json(JobRun.DayAnswer("2026-01-02")) };

            // Act
            await run.RunAsync();

            // Assert
            run.Saved.Should().BeEmpty();
            run.ExitCode.Should().Be(1);
        }

        [Theory]
        [InlineData(null, 7, "Garmin:FirstDay")]
        [InlineData("23/11/2026", 7, "Garmin:FirstDay")]
        [InlineData("2026-01-01", 0, "Garmin:LookbackDays")]
        public async Task ExecuteAsync_ShouldFailAndNameTheSetting_WhenItIsMissingOrWrong(string? firstDay, int lookbackDays, string setting)
        {
            // Arrange
            var run = new JobRun { FirstDay = firstDay, LookbackDays = lookbackDays };

            // Act
            await run.RunAsync();

            // Assert
            run.Requests.Should().BeEmpty();
            run.ExitCode.Should().Be(1);
            run.Logs.Should().Contain(x => x.Contains(setting));
        }

        [Fact]
        public async Task ExecuteAsync_ShouldLogNoTokenOrHealthValue_WhetherItWorksOrFails()
        {
            // Arrange
            const string steps = "7654321";
            const string calories = "8765.4321";
            const string heartRate = "123.45678";
            var workout = Workout(1, "2026-01-15 07:00:00");
            workout["activityName"] = "Secret-Town Running";
            workout["description"] = "secret-description";
            workout["averageHR"] = JsonNode.Parse(heartRate);
            JsonObject Day(string date)
            {
                var day = JobRun.DayAnswer(date);
                day["totalSteps"] = JsonNode.Parse(steps);
                day["totalKilocalories"] = JsonNode.Parse(calories);
                return day;
            }

            HttpResponseMessage Refusal() => new(HttpStatusCode.Forbidden) { Content = new StringContent($"{Day("2026-01-15")} secret-token") };
            var wrongType = Day("2026-01-14");
            wrongType["restingHeartRate"] = "secret-text-56789";
            var good = new JobRun { AnswerDay = x => JobRun.Json(Day(x)), AnswerWorkouts = _ => JobRun.Json(new JsonArray(workout.DeepClone())) };
            var failing = new JobRun
            {
                LookbackDays = 3,
                AnswerDay = x => x == "2026-01-13" ? Refusal() : x == "2026-01-14" ? JobRun.Json(wrongType) : JobRun.Json(Day(x)),
                AnswerWorkouts = _ => JobRun.Json(new JsonArray(workout.DeepClone())),
                DatabaseFailsFor = x => x == "2026-01-15"
            };
            foreach (var run in new[] { good, failing })
            {
                run.Tokens.Clear();
                run.Tokens.Enqueue("secret-token");
            }

            // Act
            await good.RunAsync();
            await failing.RunAsync();

            // Assert
            good.Saved.Should().ContainSingle();
            failing.Logs.Should().Contain(x => x.Contains("Failed: 3"), "all three kinds of failure have to be in the log");
            var logs = string.Join('\n', good.Logs.Concat(failing.Logs));
            foreach (var secret in new[] { "secret-", "Secret-Town", steps, calories, heartRate, "56789" })
            {
                logs.Should().NotContain(secret, "logs go to Application Insights");
            }
        }

        [Fact]
        public void Program_ShouldReturnNothing_SoThatTheExitCodeOfTheJobIsKept()
        {
            // Act
            var entryPoint = typeof(Workers.ActivityWorker).Assembly.EntryPoint!;

            // Assert
            entryPoint.ReturnType.Should().Be(typeof(void), "a program that returns 0 replaces the exit code 1 of a failed run");
        }

        private static JsonObject Workout(long id, string startTimeLocal) =>
            new() { ["activityId"] = id, ["startTimeLocal"] = startTimeLocal, ["ownerFullName"] = "Made-up Owner" };

        private static JsonObject EmptyDay(string date)
        {
            var day = JobRun.DayAnswer(date);
            foreach (var name in day.Select(x => x.Key).Where(x => x is not ("calendarDate" or "source")).ToList())
            {
                day[name] = day[name]?.GetValueKind() is System.Text.Json.JsonValueKind.True or System.Text.Json.JsonValueKind.False ? false : null;
            }

            return day;
        }
    }
}
