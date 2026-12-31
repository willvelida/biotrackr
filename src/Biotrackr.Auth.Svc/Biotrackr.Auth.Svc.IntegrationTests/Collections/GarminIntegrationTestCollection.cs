using Biotrackr.Auth.Svc.IntegrationTests.Fixtures;

namespace Biotrackr.Auth.Svc.IntegrationTests.Collections
{
    [CollectionDefinition(nameof(GarminIntegrationTestCollection))]
    public class GarminIntegrationTestCollection : ICollectionFixture<GarminIntegrationTestFixture>
    {
    }
}
