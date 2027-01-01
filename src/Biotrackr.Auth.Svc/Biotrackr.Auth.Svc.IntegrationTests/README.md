# Biotrackr.Auth.Svc.IntegrationTests

Integration tests for the Biotrackr Auth Service, following the established Weight Service pattern.

## Project Structure

```
Biotrackr.Auth.Svc.IntegrationTests/
├── Contract/                    # Fast DI/startup validation tests
│   ├── ProgramStartupTests.cs   # Host builder verification
│   ├── ProviderLoginTests.cs    # Each provider starts only its own login
│   └── ServiceRegistrationTests.cs # DI lifetime verification
├── E2E/                         # End-to-end workflow tests
│   ├── GarminAuthWorkerTests.cs # Garmin login, and what reaches the logs
│   └── WithingsRefreshTokenServiceTests.cs # Withings token refresh
├── Fixtures/                    # Test infrastructure
│   ├── ContractTestFixture.cs   # Lightweight fixture (no mocks)
│   ├── GarminIntegrationTestFixture.cs # Mocked services, every log entry recorded
│   └── WithingsIntegrationTestFixture.cs # Mocked services
├── Collections/                 # xUnit test collections, one per fixture
├── Helpers/                     # Test utilities
│   ├── RecordingLoggerProvider.cs # Keeps log entries for a test to read
│   └── TestDataGenerator.cs     # Generate Withings test data
└── appsettings.Test.json       # Test configuration
```

## Test Categories

### Contract Tests
- **Purpose**: Verify dependency injection and service registration
- **Speed**: <5 seconds
- **Dependencies**: None (in-memory configuration only)
- **Run Command**: `dotnet test --filter "FullyQualifiedName~Contract"`

Contract tests validate:
- All services can be resolved from DI container
- Service lifetimes are correct (Singleton, Transient)
- Application host builds successfully
- Configuration values are accessible

### E2E Tests
- **Purpose**: Verify that each login gets a token and saves it
- **Speed**: <10 seconds
- **Dependencies**: Mocked (SecretClient, HttpClient)
- **Run Command**: `dotnet test --filter "FullyQualifiedName~E2E"`

E2E tests validate:
- The Garmin login exchanges the key, and saves only `GarminAccessToken`
- A refused key or a bad answer saves nothing
- The Garmin key and token never reach the logs
- The Withings service refreshes and saves its tokens
- Error scenarios are handled correctly

## Running Tests

```powershell
# Run all integration tests
dotnet test

# Run only contract tests (fast)
dotnet test --filter "FullyQualifiedName~Contract"

# Run only E2E tests
dotnet test --filter "FullyQualifiedName~E2E"

# Run with coverage
dotnet test --collect:"XPlat Code Coverage"

# Generate coverage report
reportgenerator -reports:./TestResults/**/coverage.cobertura.xml -targetdir:./TestResults/CoverageReport -reporttypes:Html
```

## Test Isolation

**Contract Tests**: Use `ContractTestFixture` which provides in-memory configuration without external service initialization.

**E2E Tests**: Use `GarminIntegrationTestFixture` or `WithingsIntegrationTestFixture`, which provide:
- Mocked `SecretClient` for Azure Key Vault operations
- Mocked `HttpMessageHandler` for the provider's API
- Mocks configured per test via Setup calls. The Garmin tests also reset them, and the recorded logs, before each test.

## Test Data

All test data is made up, in `TestDataGenerator` or in the test itself:
- No real Azure Key Vault secrets required
- No real provider credentials needed
- All external dependencies are mocked

## Key Patterns

### Using ContractTestFixture

```csharp
[Collection("ContractTestCollection")]
public class MyContractTests
{
    private readonly ContractTestFixture _fixture;

    public MyContractTests(ContractTestFixture fixture)
    {
        _fixture = fixture;
    }

    [Fact]
    public void MyTest()
    {
        // Use _fixture.ServiceProvider to resolve services
        var service = _fixture.ServiceProvider.GetService<IMyService>();
        service.Should().NotBeNull();
    }
}
```

### Using GarminIntegrationTestFixture

```csharp
[Collection(nameof(GarminIntegrationTestCollection))]
public class MyE2ETests
{
    private readonly GarminIntegrationTestFixture _fixture;

    public MyE2ETests(GarminIntegrationTestFixture fixture)
    {
        _fixture = fixture;
        _fixture.MockSecretClient.Reset();
        _fixture.MockHttpMessageHandler.Reset();
        _fixture.Logs.Entries.Clear();
    }

    [Fact]
    public async Task MyTest()
    {
        _fixture.MockSecretClient
            .Setup(x => x.GetSecretAsync("GarminApiKey", null, It.IsAny<CancellationToken>()))
            .ReturnsAsync(Response.FromValue(new KeyVaultSecret("GarminApiKey", "made-up"), Mock.Of<Response>()));

        // Execute test, then read _fixture.Logs.Entries...
    }
}
```
## Coverage Goals

- **Overall**: ≥70% line coverage for Biotrackr.Auth.Svc
- **Unit Tests**: Primary coverage mechanism
- **Integration Tests**: Validate component interactions

## CI/CD Integration

Integration tests run in GitHub Actions workflow:
- **Contract Tests**: Run in parallel with unit tests (no external dependencies)
- **E2E Tests**: Run after contract tests (with mocked dependencies)
- **No Cosmos DB Emulator required** (Auth Service doesn't use Cosmos DB)

## References

- [Decision Record: Integration Test Project Structure](../../../docs/decision-records/2025-10-28-integration-test-project-structure.md)
- [Decision Record: Service Lifetime Registration](../../../docs/decision-records/2025-10-28-service-lifetime-registration.md)
