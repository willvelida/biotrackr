using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;

namespace Biotrackr.UI.IntegrationTests.Fixtures;

/// <summary>
/// Starts the UI in Production mode, because the sign-in check is skipped in Development.
/// The settings are placeholders, so nothing reaches Azure.
/// </summary>
public class UIWebApplicationFactory : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Production");
        builder.UseSetting("biotrackrapiendpoint", "https://api.invalid");
        builder.UseSetting("biotrackrapisubscriptionkey", "placeholder");
        builder.UseSetting(
            "applicationinsightsconnectionstring",
            "InstrumentationKey=00000000-0000-0000-0000-000000000000;IngestionEndpoint=https://telemetry.invalid/");
    }
}
