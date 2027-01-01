using Azure;
using Azure.Security.KeyVault.Secrets;
using Biotrackr.Activity.Svc.Configuration;
using Biotrackr.Activity.Svc.Extensions;
using Biotrackr.Activity.Svc.Models;
using Biotrackr.Activity.Svc.Repositories;
using Biotrackr.Activity.Svc.Repositories.Interfaces;
using Biotrackr.Activity.Svc.Services;
using Biotrackr.Activity.Svc.Services.Interfaces;
using Biotrackr.Activity.Svc.Workers;
using Microsoft.Azure.Cosmos;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Http.Resilience;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Moq;
using Newtonsoft.Json.Serialization;
using System.Collections.Concurrent;
using System.Net;
using System.Text;
using System.Text.Json.Nodes;
using System.Web;

namespace Biotrackr.Activity.Svc.UnitTests.Helpers
{
    /// <summary>
    /// Runs the real job with a fake Garmin, a fake Key Vault and a fake database container.
    /// By default it is 01:00 UTC on 2026-01-16, and Garmin has the same made-up data for every day.
    /// The end-to-end tests use this too, with a real database.
    /// </summary>
    public sealed class JobRun
    {
        // The database writes documents with these settings.
        private static readonly Newtonsoft.Json.JsonSerializerSettings DatabaseSettings = new()
        {
            ContractResolver = new DefaultContractResolver { NamingStrategy = new CamelCaseNamingStrategy() }
        };

        public string? FirstDay { get; set; } = "2026-01-01";
        public int LookbackDays { get; set; } = 1;
        public DateTimeOffset Now { get; set; } = new(2026, 1, 16, 1, 0, 0, TimeSpan.Zero);

        /// <summary>The values that Key Vault gives, one for each read. The last one repeats.</summary>
        public Queue<string> Tokens { get; } = new(["made-up-token"]);
        public Func<string, HttpResponseMessage> AnswerDay { get; set; } = date => Json(DayAnswer(date));
        public Func<int, HttpResponseMessage> AnswerWorkouts { get; set; } = _ => Json(new JsonArray());
        public Func<string, bool> DatabaseFailsFor { get; set; } = _ => false;
        public CosmosClient? RealDatabase { get; set; }
        public Settings Settings { get; set; } = new() { DatabaseName = "database", ContainerName = "records" };
        public Func<HttpRequestMessage, HttpResponseMessage?> Intercept { get; set; } = _ => null;

        public List<JsonObject> Saved { get; } = [];
        public List<PartitionKey> PartitionKeys { get; } = [];
        public List<HttpRequestMessage> Requests { get; } = [];
        public List<string> DaysRead { get; } = [];
        public ConcurrentQueue<string> Logs { get; } = new();
        public int ExitCode { get; private set; }
        public bool Stopped { get; private set; }

        public async Task<JobRun> RunAsync()
        {
            var services = new ServiceCollection();
            services.AddLogging(x => x.SetMinimumLevel(LogLevel.Trace).AddProvider(new RecordingLoggerProvider(Logs)));
            services.AddGarminService();
            services.AddHttpClient(nameof(IGarminService)).ConfigurePrimaryHttpMessageHandler(() => new FakeGarmin(this));
            // The retries are the real ones, without the waits between them.
            services.PostConfigure<HttpStandardResilienceOptions>($"{nameof(IGarminService)}-standard", x => x.Retry.Delay = TimeSpan.Zero);
            var clock = new FixedTimeProvider(Now);
            services.AddSingleton<TimeProvider>(clock);
            services.AddSingleton(FakeKeyVault());
            services.AddSingleton(RealDatabase ?? FakeDatabase());
            services.AddSingleton(Options.Create(Settings));
            services.AddSingleton(Options.Create(new GarminSettings { FirstDay = FirstDay, LookbackDays = LookbackDays }));
            services.AddSingleton<ICosmosRepository, CosmosRepository>();
            services.AddSingleton<IActivityService, ActivityService>();
            var lifetime = new Mock<IHostApplicationLifetime>();
            lifetime.Setup(x => x.StopApplication()).Callback(() => Stopped = true);
            services.AddSingleton(lifetime.Object);
            await using var provider = services.BuildServiceProvider();

            Environment.ExitCode = 0;
            try
            {
                using var worker = ActivatorUtilities.CreateInstance<ActivityWorker>(provider);
                await worker.StartAsync(CancellationToken.None);
                await worker.ExecuteTask!.WaitAsync(TimeSpan.FromSeconds(10));
                ExitCode = Environment.ExitCode;
            }
            finally
            {
                Environment.ExitCode = 0;
            }

            return this;
        }

        /// <summary>An answer whose headers arrive, and whose body never does.</summary>
        public static HttpResponseMessage Stalled() => new(HttpStatusCode.OK) { Content = new StreamContent(new StalledStream()) };

        public static HttpResponseMessage Json(JsonNode body) =>
            new(HttpStatusCode.OK) { Content = new StringContent(body.ToJsonString(), Encoding.UTF8, "application/json") };

        public static JsonObject DayAnswer(string date)
        {
            var day = ReadFile("garmin-daily-summary.json").AsObject();
            day["calendarDate"] = date;
            return day;
        }

        public static JsonNode ReadFile(string file) =>
            JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "TestData", file)))!;

        private SecretClient FakeKeyVault()
        {
            var vault = new Mock<SecretClient>(MockBehavior.Strict);
            vault.Setup(x => x.GetSecretAsync("GarminAccessToken", null, It.IsAny<CancellationToken>()))
                .ReturnsAsync(() => Response.FromValue(
                    new KeyVaultSecret("GarminAccessToken", Tokens.Count > 1 ? Tokens.Dequeue() : Tokens.Peek()), Mock.Of<Response>()));
            return vault.Object;
        }

        private CosmosClient FakeDatabase()
        {
            var container = new Mock<Container>(MockBehavior.Strict);
            container.Setup(x => x.UpsertItemAsync(
                    It.IsAny<ActivityDocument>(), It.IsAny<PartitionKey?>(), It.IsAny<ItemRequestOptions>(), It.IsAny<CancellationToken>()))
                .Returns((ActivityDocument document, PartitionKey? key, ItemRequestOptions _, CancellationToken _) =>
                {
                    if (DatabaseFailsFor(document.Date!))
                    {
                        throw new CosmosException("The made-up database failed", HttpStatusCode.ServiceUnavailable, 0, string.Empty, 0);
                    }

                    Saved.Add(JsonNode.Parse(Newtonsoft.Json.JsonConvert.SerializeObject(document, DatabaseSettings))!.AsObject());
                    PartitionKeys.Add(key!.Value);
                    return Task.FromResult(Mock.Of<ItemResponse<ActivityDocument>>());
                });
            var client = new Mock<CosmosClient>();
            client.Setup(x => x.GetContainer("database", "records")).Returns(container.Object);
            return client.Object;
        }

        private sealed class FakeGarmin(JobRun run) : HttpMessageHandler
        {
            protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
            {
                run.Requests.Add(request);
                var query = HttpUtility.ParseQueryString(request.RequestUri!.Query);
                var answer = run.Intercept(request);
                if (answer is null && query["calendarDate"] is { } date)
                {
                    run.DaysRead.Add(date);
                    answer = run.AnswerDay(date);
                }

                return Task.FromResult(answer ?? run.AnswerWorkouts(int.Parse(query["start"]!)));
            }
        }

        private sealed class FixedTimeProvider(DateTimeOffset now) : TimeProvider
        {
            public override DateTimeOffset GetUtcNow() => now.ToUniversalTime();

            public override TimeZoneInfo LocalTimeZone { get; } = TimeZoneInfo.CreateCustomTimeZone("test", now.Offset, "test", "test");

            // Lets the 30-second limit on a stalled answer pass at once. The other limits stay real.
            public override ITimer CreateTimer(TimerCallback callback, object? state, TimeSpan dueTime, TimeSpan period) =>
                base.CreateTimer(callback, state, dueTime == TimeSpan.FromSeconds(30) ? TimeSpan.FromMilliseconds(50) : dueTime, period);
        }

        private sealed class StalledStream : MemoryStream
        {
            public override bool CanSeek => false;

            public override async ValueTask<int> ReadAsync(Memory<byte> buffer, CancellationToken cancellationToken = default)
            {
                await Task.Delay(Timeout.Infinite, cancellationToken);
                return 0;
            }

            public override Task CopyToAsync(Stream destination, int bufferSize, CancellationToken cancellationToken) =>
                Task.Delay(Timeout.Infinite, cancellationToken);
        }

        private sealed class RecordingLoggerProvider(ConcurrentQueue<string> entries) : ILoggerProvider, ILogger
        {
            public ILogger CreateLogger(string categoryName) => this;

            public IDisposable? BeginScope<TState>(TState state) where TState : notnull
            {
                entries.Enqueue($"{state}");
                return null;
            }

            public bool IsEnabled(LogLevel logLevel) => true;

            public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter)
            {
                var values = state is IEnumerable<KeyValuePair<string, object?>> pairs ? string.Join(", ", pairs) : string.Empty;
                entries.Enqueue($"{logLevel}: {formatter(state, exception)} [{values}] {exception}");
            }

            public void Dispose()
            {
            }
        }
    }
}
