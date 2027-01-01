using Azure.Security.KeyVault.Secrets;
using Biotrackr.Auth.Svc.Models;
using Biotrackr.Auth.Svc.Services.Interfaces;
using System.Buffers.Text;
using System.Net.Http.Headers;
using System.Text.Json;

namespace Biotrackr.Auth.Svc.Services
{
    public class GarminTokenService : IGarminTokenService
    {
        private readonly SecretClient _secretClient;
        private readonly HttpClient _httpClient;
        private readonly TimeProvider _timeProvider;
        private readonly ILogger<GarminTokenService> _logger;

        private const string GarminApiKeySecretName = "GarminApiKey";
        private const string GarminAccessTokenSecretName = "GarminAccessToken";
        private const string GarminTokenUrl = "https://personal.connectapi.garmin.com/personalapitoken-service/personal-api/personal-api-key/token";
        private static readonly TimeSpan AnswerTimeout = TimeSpan.FromSeconds(30);

        public GarminTokenService(SecretClient secretClient, HttpClient httpClient, TimeProvider timeProvider, ILogger<GarminTokenService> logger)
        {
            _secretClient = secretClient;
            _httpClient = httpClient;
            _timeProvider = timeProvider;
            _logger = logger;
        }

        public async Task<GarminToken> RequestToken()
        {
            try
            {
                var secret = await _secretClient.GetSecretAsync(GarminApiKeySecretName);
                var apiKey = secret.Value.Value?.Trim();
                if (string.IsNullOrEmpty(apiKey))
                {
                    throw new InvalidOperationException($"The secret {GarminApiKeySecretName} is empty");
                }

                using var request = new HttpRequestMessage(HttpMethod.Post, GarminTokenUrl);
                request.Headers.Authorization = new AuthenticationHeaderValue("ApiKey", apiKey);
                request.Headers.Accept.ParseAdd("*/*");

                using var response = await _httpClient.SendAsync(request, HttpCompletionOption.ResponseHeadersRead);
                if (!response.IsSuccessStatusCode)
                {
                    var problem = (int)response.StatusCode >= 500 ? "Garmin's server failed" : "Garmin did not accept the key";
                    throw new HttpRequestException(
                        $"{problem}. Status: {(int)response.StatusCode}", null, response.StatusCode);
                }

                var token = ParseToken(await ReadAnswer(response.Content));
                _logger.LogInformation("Garmin returned a token");
                return token;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, $"Exception thrown in {nameof(RequestToken)}");
                throw;
            }
        }

        public async Task SaveToken(GarminToken token)
        {
            try
            {
                await _secretClient.SetSecretAsync(GarminAccessTokenSecretName, token.Value);
                _logger.LogInformation("Garmin token saved to secret store");
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, $"Exception thrown in {nameof(SaveToken)}");
                throw;
            }
        }

        // The HTTP timeouts stop once the headers arrive, so the body needs its own.
        private async Task<string> ReadAnswer(HttpContent content)
        {
            using var timeout = new CancellationTokenSource(AnswerTimeout, _timeProvider);
            try
            {
                return await content.ReadAsStringAsync(timeout.Token);
            }
            catch (OperationCanceledException) when (timeout.IsCancellationRequested)
            {
                throw new TimeoutException($"Garmin accepted the key, but its answer did not arrive within {AnswerTimeout.TotalSeconds} seconds");
            }
        }

        // Garmin sends the token as plain text, so an error page could look like a success.
        // These errors never repeat the answer, because it could hold a token.
        private GarminToken ParseToken(string answer)
        {
            var value = answer.Trim();
            var parts = value.Split('.');
            if (parts.Length != 3 || !parts.All(IsBase64Url) || !TryReadObject(parts[0], out _) || !TryReadObject(parts[1], out var claims))
            {
                throw new InvalidOperationException("Garmin's answer is not a token");
            }

            if (!claims.TryGetProperty("exp", out var exp) || exp.ValueKind != JsonValueKind.Number || !exp.TryGetDouble(out var seconds)
                || seconds < 0 || seconds > DateTimeOffset.MaxValue.ToUnixTimeSeconds())
            {
                throw new InvalidOperationException("Garmin's token does not say when it runs out");
            }

            var expiresAt = DateTimeOffset.FromUnixTimeSeconds((long)seconds);
            if (expiresAt <= _timeProvider.GetUtcNow())
            {
                throw new InvalidOperationException("Garmin's token has already run out");
            }

            return new GarminToken(value, expiresAt);
        }

        // Base64Url.IsValid also allows spaces and padding, which a token never has.
        private static bool IsBase64Url(string part) =>
            part.Length > 0 && part.All(c => char.IsAsciiLetterOrDigit(c) || c is '-' or '_') && Base64Url.IsValid(part);

        private static bool TryReadObject(string part, out JsonElement element)
        {
            element = default;
            try
            {
                using var document = JsonDocument.Parse(Base64Url.DecodeFromChars(part));
                element = document.RootElement.Clone();
                return element.ValueKind == JsonValueKind.Object;
            }
            catch (Exception ex) when (ex is FormatException or JsonException)
            {
                return false;
            }
        }
    }
}
