using System.Net;
using Biotrackr.UI.IntegrationTests.Fixtures;
using FluentAssertions;
using Microsoft.AspNetCore.Mvc.Testing;

namespace Biotrackr.UI.IntegrationTests.Contract;

public class SignInCheckShould : IClassFixture<UIWebApplicationFactory>
{
    private const string InteractiveMarker = "<!--Blazor:{\"type\":\"server\"";
    private const string NegotiatePath = "/_blazor/negotiate?negotiateVersion=1";
    private const string PrincipalHeader = "X-MS-CLIENT-PRINCIPAL";

    private readonly HttpClient _client;

    public SignInCheckShould(UIWebApplicationFactory factory)
    {
        _client = factory.CreateClient(new WebApplicationFactoryClientOptions
        {
            AllowAutoRedirect = false,
            BaseAddress = new Uri("https://localhost")
        });
    }

    [Theory]
    [InlineData("GET", "/")]
    [InlineData("GET", "/activity")]
    [InlineData("GET", "/_blazor")]
    [InlineData("POST", NegotiatePath)]
    public async Task Request_ShouldRedirectToLogin_WhenSignedOut(string method, string path)
    {
        // Arrange
        using var request = new HttpRequestMessage(new HttpMethod(method), path);

        // Act
        using var response = await _client.SendAsync(request);

        // Assert
        response.StatusCode.Should().Be(
            HttpStatusCode.Redirect,
            $"AGENT FIX: {path} must need a sign-in. Do not add it to the public paths in Program.cs.");
        response.Headers.Location?.OriginalString.Should().Be("/login");
    }

    [Fact]
    public async Task Negotiate_ShouldSucceed_WhenSignedIn()
    {
        // Arrange
        using var request = SignedInRequest(HttpMethod.Post, NegotiatePath);

        // Act
        using var response = await _client.SendAsync(request);

        // Assert
        response.StatusCode.Should().Be(
            HttpStatusCode.OK, "signed-in pages need the Blazor connection to work");
    }

    [Fact]
    public async Task LoginPage_ShouldNotBeInteractive_WhenSignedOut()
    {
        // Act
        using var response = await _client.GetAsync("/login");
        var html = await response.Content.ReadAsStringAsync();

        // Assert
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        html.Should().Contain("Sign in with Microsoft");
        html.Contains(InteractiveMarker).Should().BeFalse(
            "AGENT FIX: /login must render without the Blazor connection, which signed-out visitors "
            + "cannot open. Keep [ExcludeFromInteractiveRouting] on Login.razor.");
    }

    [Fact]
    public async Task OtherPages_ShouldBeInteractive_WhenSignedIn()
    {
        // Arrange
        using var request = SignedInRequest(HttpMethod.Get, "/not-found");

        // Act
        using var response = await _client.SendAsync(request);
        var html = await response.Content.ReadAsStringAsync();

        // Assert
        // MainLayout always adds a marker of its own, so check that the page itself starts with one.
        var body = html[(html.IndexOf("<body>", StringComparison.Ordinal) + "<body>".Length)..].TrimStart();
        body.StartsWith(InteractiveMarker, StringComparison.Ordinal).Should().BeTrue(
            "AGENT FIX: signed-in pages must stay interactive. Check PageRenderMode in App.razor.");
    }

    private static HttpRequestMessage SignedInRequest(HttpMethod method, string path)
    {
        var request = new HttpRequestMessage(method, path);
        request.Headers.Add(PrincipalHeader, "e30=");
        return request;
    }
}
