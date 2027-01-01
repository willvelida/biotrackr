using Azure;
using Azure.Security.KeyVault.Secrets;
using Biotrackr.Auth.Svc.Models;
using Biotrackr.Auth.Svc.Services;
using Biotrackr.Auth.Svc.UnitTests.Helpers;
using FluentAssertions;
using Microsoft.Extensions.Logging;
using Moq;
using Moq.Protected;
using System.Net;

namespace Biotrackr.Auth.Svc.UnitTests.ServiceTests
{
    public class GarminTokenServiceShould
    {
        private const string ApiKey = "made-up-garmin-key";
        private const string TokenUrl = "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token";

        private static readonly DateTimeOffset InADay = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.AddHours(24).ToUnixTimeSeconds());

        private readonly Mock<SecretClient> _mockSecretClient = new();
        private readonly Mock<HttpMessageHandler> _mockHttpMessageHandler = new();
        private readonly GarminTokenService _sut;

        public GarminTokenServiceShould()
        {
            _sut = new GarminTokenService(
                _mockSecretClient.Object,
                new HttpClient(_mockHttpMessageHandler.Object),
                TimeProvider.System,
                Mock.Of<ILogger<GarminTokenService>>());

            SetupKey(ApiKey);
        }

        [Fact]
        public async Task RequestToken_ShouldSendTheTrimmedKeyToGarmin_WhenCalled()
        {
            // Arrange
            SetupKey($"  {ApiKey}\r\n");
            HttpRequestMessage? captured = null;
            SetupAnswer(HttpStatusCode.OK, MadeUpToken.Create(InADay), request => captured = request);

            // Act
            await _sut.RequestToken();

            // Assert
            captured.Should().NotBeNull("RequestToken must send a request to Garmin");
            captured!.Method.Should().Be(HttpMethod.Post);
            captured.RequestUri!.AbsoluteUri.Should().Be(TokenUrl);
            captured.Headers.Authorization!.ToString().Should().Be($"ApiKey {ApiKey}", "Garmin expects the key without the spaces around it");
            captured.Headers.Accept.ToString().Should().Be("*/*");
            captured.Content.Should().BeNull("Garmin's token request has no body");
        }

        [Fact]
        public async Task RequestToken_ShouldReturnTheTokenAndItsExpiry_WhenGarminSendsPlainText()
        {
            // Arrange
            var token = MadeUpToken.Create(InADay);
            SetupAnswer(HttpStatusCode.OK, $"{token}\n");

            // Act
            var result = await _sut.RequestToken();

            // Assert
            result.Value.Should().Be(token);
            result.ExpiresAt.Should().Be(InADay);
        }

        [Fact]
        public async Task SaveToken_ShouldWriteOnlyGarminAccessToken_WhenCalled()
        {
            // Arrange
            var token = new GarminToken(MadeUpToken.Create(InADay), InADay);

            // Act
            await _sut.SaveToken(token);

            // Assert
            var written = _mockSecretClient.Invocations
                .Where(i => i.Method.Name.StartsWith("SetSecret"))
                .Select(i => (Name: i.Arguments[0], Value: i.Arguments[1]));
            written.Should().Equal([("GarminAccessToken", token.Value)],
                "the activity, sleep and food jobs still send the secret 'AccessToken' to another provider");
        }

        [Fact]
        public async Task SaveToken_ShouldThrow_WhenKeyVaultRefuses()
        {
            // Arrange
            _mockSecretClient.Setup(x => x.SetSecretAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new RequestFailedException(403, "Refused"));

            // Act
            Func<Task> act = () => _sut.SaveToken(new GarminToken("made-up", InADay));

            // Assert
            await act.Should().ThrowAsync<RequestFailedException>();
        }

        [Theory]
        [InlineData(HttpStatusCode.Unauthorized)]
        [InlineData(HttpStatusCode.Forbidden)]
        [InlineData(HttpStatusCode.InternalServerError)]
        public async Task RequestToken_ShouldThrow_WhenGarminRefusesEvenWithAGoodToken(HttpStatusCode status)
        {
            // Arrange
            SetupAnswer(status, MadeUpToken.Create(InADay));

            // Act
            Func<Task> act = () => _sut.RequestToken();

            // Assert
            var error = await act.Should().ThrowAsync<HttpRequestException>("the status must be checked before the answer is read");
            error.Which.StatusCode.Should().Be(status);
        }

        public static TheoryData<string, string> NotTokens()
        {
            // Fixed dates, because these values become part of each test's name.
            var later = new DateTimeOffset(2100, 1, 1, 0, 0, 0, TimeSpan.Zero).ToUnixTimeSeconds();
            var header = MadeUpToken.Encode(MadeUpToken.Header);
            var claims = MadeUpToken.Encode($$"""{"exp":{{later}}}""");
            var signature = MadeUpToken.Encode("made-up signature");

            return new TheoryData<string, string>
            {
                { "nothing", "" },
                { "a web page", "<html><body>Sign in. Please.</body></html>" },
                { "JSON", $$"""{"access_token":"{{header}}.{{claims}}.{{signature}}"}""" },
                { "two parts", $"{header}.{claims}" },
                { "four parts", $"{header}.{claims}.{signature}.{signature}" },
                { "an empty first part", $".{claims}.{signature}" },
                { "an empty last part", $"{header}.{claims}." },
                { "a first part that is not JSON", $"{MadeUpToken.Encode("not JSON")}.{claims}.{signature}" },
                { "a first part that is not an object", $"{MadeUpToken.Encode("[]")}.{claims}.{signature}" },
                { "a second part that is not JSON", $"{header}.{MadeUpToken.Encode("not JSON")}.{signature}" },
                { "a last part that is not base64url", $"{header}.{claims}.not/base64" },
                { "a space inside", $"{header}.{claims}.{signature} {signature}" },
                { "no exp", MadeUpToken.Create(MadeUpToken.Header, """{"sub":"made-up"}""") },
                { "an exp that is text", MadeUpToken.Create(MadeUpToken.Header, $$"""{"exp":"{{later}}"}""") },
                { "an exp that is too large", MadeUpToken.Create(MadeUpToken.Header, """{"exp":1e300}""") },
                { "an exp in the past", MadeUpToken.Create(new DateTimeOffset(2026, 1, 1, 0, 0, 0, TimeSpan.Zero)) },
            };
        }

        [Theory]
        [MemberData(nameof(NotTokens))]
        public async Task RequestToken_ShouldThrow_WhenTheAnswerIsNotAUsableToken(string description, string answer)
        {
            // Arrange
            SetupAnswer(HttpStatusCode.OK, answer);

            // Act
            Func<Task> act = () => _sut.RequestToken();

            // Assert
            await act.Should().ThrowAsync<InvalidOperationException>($"an answer with {description} must never replace a good token");
        }

        [Fact]
        public async Task RequestToken_ShouldThrowWithoutCallingGarmin_WhenTheKeyIsEmpty()
        {
            // Arrange
            SetupKey("  ");

            // Act
            Func<Task> act = () => _sut.RequestToken();

            // Assert
            await act.Should().ThrowAsync<InvalidOperationException>().WithMessage("*GarminApiKey*");
            _mockHttpMessageHandler.Invocations.Should().BeEmpty("there is no key to send");
        }

        [Fact]
        public async Task RequestToken_ShouldGiveUp_WhenGarminAcceptsTheKeyButTheAnswerStalls()
        {
            // Arrange
            var time = new ImpatientTimeProvider();
            var sut = new GarminTokenService(
                _mockSecretClient.Object, new HttpClient(_mockHttpMessageHandler.Object), time, Mock.Of<ILogger<GarminTokenService>>());
            _mockHttpMessageHandler.Protected()
                .Setup<Task<HttpResponseMessage>>("SendAsync", ItExpr.IsAny<HttpRequestMessage>(), ItExpr.IsAny<CancellationToken>())
                .ReturnsAsync(new HttpResponseMessage(HttpStatusCode.OK) { Content = new StalledContent() });

            // Act
            Func<Task> act = () => sut.RequestToken().WaitAsync(TimeSpan.FromSeconds(5));

            // Assert
            await act.Should().ThrowAsync<TimeoutException>().WithMessage("Garmin*30 seconds*",
                "the HTTP timeouts end when the headers arrive, so the body needs its own or the job hangs until Azure stops it");
            time.RequestedWaits.Should().Equal([TimeSpan.FromSeconds(30)]);
        }

        // Lets every timer run out at once, so the test does not wait 30 seconds.
        private sealed class ImpatientTimeProvider : TimeProvider
        {
            public List<TimeSpan> RequestedWaits { get; } = [];

            public override ITimer CreateTimer(TimerCallback callback, object? state, TimeSpan dueTime, TimeSpan period)
            {
                RequestedWaits.Add(dueTime);
                return base.CreateTimer(callback, state, TimeSpan.FromMilliseconds(20), period);
            }
        }

        private sealed class StalledContent : HttpContent
        {
            protected override Task SerializeToStreamAsync(Stream stream, TransportContext? context) =>
                SerializeToStreamAsync(stream, context, CancellationToken.None);

            protected override Task SerializeToStreamAsync(Stream stream, TransportContext? context, CancellationToken cancellationToken) =>
                Task.Delay(Timeout.Infinite, cancellationToken);

            protected override bool TryComputeLength(out long length)
            {
                length = 0;
                return false;
            }
        }

        private void SetupKey(string value) =>
            _mockSecretClient.Setup(x => x.GetSecretAsync("GarminApiKey", null, It.IsAny<CancellationToken>()))
                .ReturnsAsync(Response.FromValue(new KeyVaultSecret("GarminApiKey", value), Mock.Of<Response>()));

        private void SetupAnswer(HttpStatusCode status, string answer, Action<HttpRequestMessage>? onRequest = null) =>
            _mockHttpMessageHandler.Protected()
                .Setup<Task<HttpResponseMessage>>("SendAsync", ItExpr.IsAny<HttpRequestMessage>(), ItExpr.IsAny<CancellationToken>())
                .Callback<HttpRequestMessage, CancellationToken>((request, _) => onRequest?.Invoke(request))
                .ReturnsAsync(new HttpResponseMessage(status) { Content = new StringContent(answer) });
    }
}
