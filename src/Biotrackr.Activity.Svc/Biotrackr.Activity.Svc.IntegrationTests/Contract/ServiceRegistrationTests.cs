using Biotrackr.Activity.Svc.IntegrationTests.Collections;
using Biotrackr.Activity.Svc.IntegrationTests.Fixtures;
using Biotrackr.Activity.Svc.Repositories.Interfaces;
using Biotrackr.Activity.Svc.Services.Interfaces;
using Biotrackr.Activity.Svc.Configuration;
using FluentAssertions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Http.Resilience;
using Microsoft.Extensions.Options;
using Polly;

namespace Biotrackr.Activity.Svc.IntegrationTests.Contract;

/// <summary>
/// Contract tests verifying service lifetime registrations match expected patterns.
/// Tests follow guidelines from docs/decision-records/2025-10-28-service-lifetime-registration.md
/// </summary>
[Collection(nameof(ContractTestCollection))]
public class ServiceRegistrationTests(ContractTestFixture fixture)
{
    private readonly ContractTestFixture _fixture = fixture;

    [Fact]
    public void CosmosClient_Should_BeRegisteredAsSingleton()
    {
        // Arrange
        var serviceProvider = _fixture.ServiceProvider;

        // Act - Resolve service twice
        var instance1 = serviceProvider.GetService<Microsoft.Azure.Cosmos.CosmosClient>();
        var instance2 = serviceProvider.GetService<Microsoft.Azure.Cosmos.CosmosClient>();

        // Assert - Singleton services return same instance
        instance1.Should().NotBeNull("CosmosClient should be registered");
        instance2.Should().NotBeNull("CosmosClient should be registered");
        instance1.Should().BeSameAs(instance2, "CosmosClient should be registered as Singleton");
    }

    [Fact]
    public void SecretClient_Should_BeRegisteredAsSingleton()
    {
        // Arrange
        var serviceProvider = _fixture.ServiceProvider;

        // Act - Resolve service twice
        var instance1 = serviceProvider.GetService<Azure.Security.KeyVault.Secrets.SecretClient>();
        var instance2 = serviceProvider.GetService<Azure.Security.KeyVault.Secrets.SecretClient>();

        // Assert - Singleton services return same instance
        instance1.Should().NotBeNull("SecretClient should be registered");
        instance2.Should().NotBeNull("SecretClient should be registered");
        instance1.Should().BeSameAs(instance2, "SecretClient should be registered as Singleton");
    }

    [Fact]
    public void CosmosRepository_Should_BeRegisteredAsScoped()
    {
        // Arrange
        var serviceProvider = _fixture.ServiceProvider;

        // Act & Assert - Scoped services return same instance within scope
        using (var scope = serviceProvider.CreateScope())
        {
            var instance1 = scope.ServiceProvider.GetService<ICosmosRepository>();
            var instance2 = scope.ServiceProvider.GetService<ICosmosRepository>();

            instance1.Should().NotBeNull("ICosmosRepository should be registered");
            instance2.Should().NotBeNull("ICosmosRepository should be registered");
            instance1.Should().BeSameAs(instance2, "ICosmosRepository should return same instance within scope");
        }

        // Verify different instances across scopes
        ICosmosRepository? scopedInstance1;
        ICosmosRepository? scopedInstance2;

        using (var scope1 = serviceProvider.CreateScope())
        {
            scopedInstance1 = scope1.ServiceProvider.GetService<ICosmosRepository>();
        }

        using (var scope2 = serviceProvider.CreateScope())
        {
            scopedInstance2 = scope2.ServiceProvider.GetService<ICosmosRepository>();
        }

        ReferenceEquals(scopedInstance1, scopedInstance2).Should().BeFalse("ICosmosRepository should return different instances across scopes");
    }

    [Fact]
    public void ActivityService_Should_BeRegisteredAsScoped()
    {
        // Arrange
        var serviceProvider = _fixture.ServiceProvider;

        // Act & Assert - Scoped services return same instance within scope
        using (var scope = serviceProvider.CreateScope())
        {
            var instance1 = scope.ServiceProvider.GetService<IActivityService>();
            var instance2 = scope.ServiceProvider.GetService<IActivityService>();

            instance1.Should().NotBeNull("IActivityService should be registered");
            instance2.Should().NotBeNull("IActivityService should be registered");
            instance1.Should().BeSameAs(instance2, "IActivityService should return same instance within scope");
        }

        // Verify different instances across scopes
        IActivityService? scopedInstance1;
        IActivityService? scopedInstance2;

        using (var scope1 = serviceProvider.CreateScope())
        {
            scopedInstance1 = scope1.ServiceProvider.GetService<IActivityService>();
        }

        using (var scope2 = serviceProvider.CreateScope())
        {
            scopedInstance2 = scope2.ServiceProvider.GetService<IActivityService>();
        }

        ReferenceEquals(scopedInstance1, scopedInstance2).Should().BeFalse("IActivityService should return different instances across scopes");
    }

    [Fact]
    public void GarminService_Should_BeRegisteredAsTransient()
    {
        // Arrange
        var serviceProvider = _fixture.ServiceProvider;

        // Act - Resolve service twice within same scope
        using var scope = serviceProvider.CreateScope();
        var instance1 = scope.ServiceProvider.GetService<IGarminService>();
        var instance2 = scope.ServiceProvider.GetService<IGarminService>();

        // Assert - Transient services return different instances every time
        instance1.Should().NotBeNull("IGarminService should be registered");
        instance2.Should().NotBeNull("IGarminService should be registered");
        instance1.Should().NotBeSameAs(instance2, "IGarminService should be registered as Transient (HttpClient-based service)");
    }

    [Fact]
    public void GarminService_Should_Not_Follow_Redirects()
    {
        // Arrange
        var factory = _fixture.ServiceProvider!.GetRequiredService<IHttpMessageHandlerFactory>();

        // Act
        var handler = factory.CreateHandler(nameof(IGarminService));
        while (handler is DelegatingHandler wrapper)
        {
            handler = wrapper.InnerHandler!;
        }

        // Assert
        handler.Should().BeOfType<SocketsHttpHandler>().Which.AllowAutoRedirect.Should().BeFalse(
            "AGENT FIX: disable redirects on the Garmin client, so that an answer from another address is never saved (spec 0005, T2).");
    }

    [Fact]
    public void GarminSettings_Should_Not_Read_The_LookbackDays_That_Vitals_Shares()
    {
        // Act
        var settings = _fixture.ServiceProvider!.GetRequiredService<IOptions<GarminSettings>>().Value;

        // Assert
        settings.LookbackDays.Should().Be(7,
            "AGENT FIX: read LookbackDays from the section 'Garmin'. 'Biotrackr:LookbackDays' belongs to Vitals, and is 1 (spec 0005, T2).");
        settings.FirstDay.Should().Be("2026-01-01");
    }

    [Fact]
    public void GarminService_Should_Outlast_A_Short_Outage_Within_The_Jobs_Limit()
    {
        // Arrange
        var shortOutage = TimeSpan.FromMinutes(1);
        var answerLimit = TimeSpan.FromSeconds(30);
        var jobLimit = TimeSpan.FromMinutes(30);
        const int requestsInARun = 8;

        // Act
        var options = _fixture.ServiceProvider!.GetRequiredService<IOptionsMonitor<HttpStandardResilienceOptions>>()
            .Get($"{nameof(IGarminService)}-standard");

        // Assert
        var retry = options.Retry;
        var total = options.TotalRequestTimeout.Timeout;
        var waits = Enumerable.Range(0, retry.MaxRetryAttempts)
            .Select(i => retry.Delay * Math.Pow(2, i))
            .Select(wait => wait > retry.MaxDelay ? retry.MaxDelay.Value : wait)
            .Aggregate(TimeSpan.Zero, (sum, wait) => sum + wait);
        var slowestRequest = waits + options.AttemptTimeout.Timeout * (retry.MaxRetryAttempts + 1);

        retry.BackoffType.Should().Be(DelayBackoffType.Exponential, "AGENT FIX: this test adds up exponential waits, so update it with the backoff.");
        retry.UseJitter.Should().BeFalse("AGENT FIX: random waits could push the last try past the total limit, which hides Garmin's status.");
        waits.Should().BeGreaterThan(shortOutage, "AGENT FIX: raise Retry.Delay or MaxRetryAttempts so the job outlasts a one-minute Garmin outage.");
        slowestRequest.Should().BeLessThan(total, "AGENT FIX: every try must fit inside TotalRequestTimeout, or the error hides Garmin's status.");
        ((total + answerLimit) * requestsInARun).Should().BeLessThan(jobLimit,
            "AGENT FIX: the workouts and seven days must finish before Azure stops the job (replicaTimeout in infra/apps/activity-service/main.bicep).");
    }
}
