using Azure.Security.KeyVault.Secrets;
using Biotrackr.Activity.Svc.Models.GarminEntities;
using Biotrackr.Activity.Svc.Services.Interfaces;
using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace Biotrackr.Activity.Svc.Services
{
    public class GarminService : IGarminService
    {
        private const string AccessTokenSecretName = "GarminAccessToken";
        private const string BaseUrl = "https://personal.connectapi.garmin.com";
        private const int PageSize = 99;

        private readonly SecretClient _secretClient;
        private readonly HttpClient _httpClient;
        private string? _accessToken;

        public GarminService(SecretClient secretClient, HttpClient httpClient)
        {
            _secretClient = secretClient;
            _httpClient = httpClient;
        }

        public async Task<List<Workout>> GetWorkouts(DateOnly firstDay, DateOnly lastDay)
        {
            var workouts = new List<Workout>();
            List<Workout> page;
            do
            {
                using var answer = await Get(
                    $"/activitylist-service/activities/search/activities?startDate={Format(firstDay)}&endDate={Format(lastDay)}&start={workouts.Count}&limit={PageSize}");
                page = answer.Deserialize<List<Workout>>(JsonSerializerOptions.Web)
                    ?? throw new InvalidOperationException("Garmin's answer has no list of workouts");
                workouts.AddRange(page);
            }
            while (page.Count == PageSize);

            return workouts;
        }

        public async Task<DailySummary> GetDailySummary(DateOnly day)
        {
            using var answer = await Get($"/usersummary-service/usersummary/daily?calendarDate={Format(day)}");
            if (answer.RootElement.ValueKind != JsonValueKind.Object
                || !answer.RootElement.TryGetProperty("calendarDate", out var date)
                || date.ValueKind != JsonValueKind.String
                || date.GetString() != Format(day))
            {
                throw new InvalidOperationException("Garmin's answer is not for the day that was asked for");
            }

            return answer.Deserialize<DailySummary>(JsonSerializerOptions.Web)!;
        }

        // Errors name the path and the status, never the token or the answer, because those would end up in the logs.
        private async Task<JsonDocument> Get(string path)
        {
            _accessToken ??= await ReadAccessToken();
            var response = await Send(path);
            if (response.StatusCode == HttpStatusCode.Unauthorized)
            {
                // The login may have replaced the token since it was read.
                response.Dispose();
                _accessToken = await ReadAccessToken();
                response = await Send(path);
            }

            using (response)
            {
                if (!response.IsSuccessStatusCode)
                {
                    throw new HttpRequestException(
                        $"Garmin answered {(int)response.StatusCode} to {path}", null, response.StatusCode);
                }

                return await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync());
            }
        }

        private async Task<HttpResponseMessage> Send(string path)
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, BaseUrl + path);
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _accessToken);
            request.Headers.Accept.ParseAdd("application/json");
            return await _httpClient.SendAsync(request);
        }

        private async Task<string> ReadAccessToken()
        {
            var secret = await _secretClient.GetSecretAsync(AccessTokenSecretName);
            var token = secret.Value.Value?.Trim();
            return string.IsNullOrEmpty(token)
                ? throw new InvalidOperationException($"The secret {AccessTokenSecretName} is empty")
                : token;
        }

        private static string Format(DateOnly day) => day.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
    }
}
