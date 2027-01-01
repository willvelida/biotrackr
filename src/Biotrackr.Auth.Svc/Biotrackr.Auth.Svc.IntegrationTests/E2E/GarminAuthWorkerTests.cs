using Azure;
using Azure.Security.KeyVault.Secrets;
using Biotrackr.Auth.Svc.IntegrationTests.Collections;
using Biotrackr.Auth.Svc.IntegrationTests.Fixtures;
using FluentAssertions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Moq;
using Moq.Protected;
using System.Buffers.Text;
using System.Net;
using System.Net.Http.Headers;
using System.Text;

namespace Biotrackr.Auth.Svc.IntegrationTests.E2E;

[Collection(nameof(GarminIntegrationTestCollection))]
public class GarminAuthWorkerTests
{
    private readonly GarminIntegrationTestFixture _fixture;
    private readonly string _apiKey = $"garmin_key_{Guid.NewGuid():N}";
    private readonly string _token;

    public GarminAuthWorkerTests(GarminIntegrationTestFixture fixture)
    {
        _fixture = fixture;
        _fixture.MockSecretClient.Reset();
        _fixture.MockHttpMessageHandler.Reset();
        _fixture.Logs.Entries.Clear();

        var expiry = DateTimeOffset.UtcNow.AddHours(24).ToUnixTimeSeconds();
        _token = $"{Encode("""{"alg":"none"}""")}.{Encode($$"""{"exp":{{expiry}}}""")}.{Encode(Guid.NewGuid().ToString())}";

        _fixture.MockSecretClient
            .Setup(x => x.GetSecretAsync("GarminApiKey", null, It.IsAny<CancellationToken>()))
            .ReturnsAsync(Response.FromValue(new KeyVaultSecret("GarminApiKey", _apiKey), Mock.Of<Response>()));
    }

    [Fact]
    public async Task ExecuteAsync_ShouldSaveOnlyGarminAccessToken_WhenGarminAcceptsTheKey()
    {
        // Arrange
        SetupGarmin(HttpStatusCode.OK, _token);

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(0);
        SavedSecrets().Should().Equal([("GarminAccessToken", _token)]);
        AssertNothingSecretWasLogged();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldSaveNothingAndExitWithOne_WhenGarminRefusesTheKey()
    {
        // Arrange
        SetupGarmin(HttpStatusCode.Unauthorized, $"The key {_apiKey} is not valid. {_token}");

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(1);
        SavedSecrets().Should().BeEmpty("the saved token must be left alone");
        AssertNothingSecretWasLogged();
        _fixture.Logs.Entries.Should().Contain(e => e.StartsWith("Error") && e.Contains("401"), "the owner needs Garmin's status to find the cause");
    }

    [Fact]
    public async Task ExecuteAsync_ShouldSaveNothingAndExitWithOne_WhenGarminRedirects()
    {
        // Arrange
        SetupGarmin(HttpStatusCode.Found, _token);

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(1, "a 302 is not a successful token exchange");
        SavedSecrets().Should().BeEmpty("a token returned with a redirect must not replace the saved token");
        AssertNothingSecretWasLogged();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldReport401WithoutReadingTheBody_WhenGarminRefusesTheKey()
    {
        // Arrange
        var body = new UnreadableContent();
        SetupGarmin(HttpStatusCode.Unauthorized, () => body);

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(1);
        SavedSecrets().Should().BeEmpty("the saved token must be left alone");
        body.ReadAttempted.Should().BeFalse("the status is enough to reject a 401");
        _fixture.Logs.Entries.Should().Contain(e => e.StartsWith("Error") && e.Contains("401"), "the owner needs the original status");
        AssertNothingSecretWasLogged();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldSaveNothingAndExitWithOne_WhenTheAnswerIsNotAToken()
    {
        // Arrange
        SetupGarmin(HttpStatusCode.OK, $"<html>{_apiKey} {_token}</html>");

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(1);
        SavedSecrets().Should().BeEmpty("the saved token must be left alone");
        AssertNothingSecretWasLogged();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldSaveTheToken_WhenGarminRecoversAfterFiveFailures()
    {
        // Arrange
        var requests = 0;
        _fixture.MockHttpMessageHandler.Protected()
            .Setup<Task<HttpResponseMessage>>("SendAsync", ItExpr.IsAny<HttpRequestMessage>(), ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(() => ++requests <= 5
                ? new HttpResponseMessage(HttpStatusCode.GatewayTimeout)
                : new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(_token) });

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(0, "a short Garmin outage must not fail the login");
        SavedSecrets().Should().Equal([("GarminAccessToken", _token)]);
        AssertNothingSecretWasLogged();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldBlameGarminsServerAndExitWithOne_WhenTheOutageOutlastsTheRetries()
    {
        // Arrange
        SetupGarmin(HttpStatusCode.GatewayTimeout, "");

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(1);
        SavedSecrets().Should().BeEmpty("the saved token must be left alone");
        _fixture.Logs.Entries.Should().Contain(e => e.StartsWith("Error") && e.Contains("Garmin's server failed. Status: 504"),
            "the owner must see that Garmin is down, and not go looking for a problem with the key");
        AssertNothingSecretWasLogged();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldKeepItsOwnWaits_WhenGarminAsksForALongOne()
    {
        // Arrange
        var requests = 0;
        _fixture.MockHttpMessageHandler.Protected()
            .Setup<Task<HttpResponseMessage>>("SendAsync", ItExpr.IsAny<HttpRequestMessage>(), ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(() =>
            {
                if (++requests > 1)
                {
                    return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(_token) };
                }

                var busy = new HttpResponseMessage(HttpStatusCode.ServiceUnavailable);
                busy.Headers.RetryAfter = new RetryConditionHeaderValue(TimeSpan.FromMinutes(3));
                return busy;
            });

        // Act
        var exitCode = await RunWorkerAsync();

        // Assert
        exitCode.Should().Be(0, "waiting as long as Garmin asks would use up the total limit before the next try");
        SavedSecrets().Should().Equal([("GarminAccessToken", _token)]);
        AssertNothingSecretWasLogged();
    }

    private static string Encode(string text) => Base64Url.EncodeToString(Encoding.UTF8.GetBytes(text));

    private sealed class UnreadableContent : HttpContent
    {
        public bool ReadAttempted { get; private set; }

        protected override Task SerializeToStreamAsync(Stream stream, TransportContext? context)
        {
            ReadAttempted = true;
            throw new IOException("The response body was interrupted");
        }

        protected override bool TryComputeLength(out long length)
        {
            length = 0;
            return false;
        }
    }

    private void SetupGarmin(HttpStatusCode status, string answer) =>
        SetupGarmin(status, () => new StringContent(answer));

    private void SetupGarmin(HttpStatusCode status, Func<HttpContent> createContent) =>
        _fixture.MockHttpMessageHandler.Protected()
            .Setup<Task<HttpResponseMessage>>("SendAsync", ItExpr.IsAny<HttpRequestMessage>(), ItExpr.IsAny<CancellationToken>())
            .ReturnsAsync(() => new HttpResponseMessage(status) { Content = createContent() });

    private async Task<int> RunWorkerAsync()
    {
        // A new worker each time, because the host's own one can only run once.
        var worker = ActivatorUtilities.CreateInstance<GarminAuthWorker>(_fixture.ServiceProvider, Mock.Of<IHostApplicationLifetime>());
        Environment.ExitCode = 0;
        try
        {
            await worker.StartAsync(CancellationToken.None);
            await worker.ExecuteTask!.WaitAsync(TimeSpan.FromSeconds(30));
            return Environment.ExitCode;
        }
        finally
        {
            Environment.ExitCode = 0;
        }
    }

    private IEnumerable<(object Name, object Value)> SavedSecrets() =>
        _fixture.MockSecretClient.Invocations
            .Where(i => i.Method.Name.StartsWith("SetSecret"))
            .Select(i => (i.Arguments[0], i.Arguments[1]));

    private void AssertNothingSecretWasLogged()
    {
        // Without this, the test would also pass if nothing was recorded.
        _fixture.Logs.Entries.Should().Contain(e => e.StartsWith("Trace") && e.Contains("Authorization"),
            "the HTTP client writes the request headers at Trace level, and that is the most likely place for the key to leak");

        foreach (var secret in new[] { _apiKey, _token, _token.Split('.')[1], _token.Split('.')[2] })
        {
            _fixture.Logs.Entries.Should().NotContain(e => e.Contains(secret), "the key and token must never reach the logs");
        }
    }
}
