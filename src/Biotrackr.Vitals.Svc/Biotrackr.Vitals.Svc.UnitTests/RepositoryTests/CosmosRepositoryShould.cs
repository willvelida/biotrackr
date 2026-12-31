using AutoFixture;
using Biotrackr.Vitals.Svc.Configuration;
using Biotrackr.Vitals.Svc.Models;
using Biotrackr.Vitals.Svc.Repositories;
using FluentAssertions;
using Microsoft.Azure.Cosmos;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Moq;

namespace Biotrackr.Vitals.Svc.UnitTests.RepositoryTests
{
    public class CosmosRepositoryShould
    {
        private readonly Mock<CosmosClient> _cosmosClientMock;
        private readonly Mock<ILogger<CosmosRepository>> _loggerMock;
        private readonly Mock<IOptions<Settings>> _optionsMock;
        private readonly Mock<Container> _containerMock;
        private CosmosRepository _cosmosRepository;

        public CosmosRepositoryShould()
        {
            _cosmosClientMock = new Mock<CosmosClient>();
            _loggerMock = new Mock<ILogger<CosmosRepository>>();
            _optionsMock = new Mock<IOptions<Settings>>();
            _containerMock = new Mock<Container>();

            _optionsMock.Setup(x => x.Value).Returns(new Settings
            {
                DatabaseName = "DatabaseName",
                ContainerName = "ContainerName",
                UserHeight = 1.88
            });

            _cosmosClientMock.Setup(x => x.GetContainer(It.IsAny<string>(), It.IsAny<string>()))
                .Returns(_containerMock.Object);

            _cosmosRepository = new CosmosRepository(_cosmosClientMock.Object, _optionsMock.Object, _loggerMock.Object);
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldSucceed()
        {
            // Arrange
            var fixture = new Fixture();
            var vitalsDocument = fixture.Create<VitalsDocument>();
            var mockedItemResponse = new Mock<ItemResponse<VitalsDocument>>();

            mockedItemResponse.Setup(x => x.StatusCode)
                .Returns(System.Net.HttpStatusCode.OK);

            _containerMock.Setup(x => x.UpsertItemAsync(It.IsAny<VitalsDocument>(), It.IsAny<PartitionKey>(), It.IsAny<ItemRequestOptions>(), It.IsAny<CancellationToken>()))
                .ReturnsAsync(mockedItemResponse.Object);

            // Act
            Func<Task> repositoryAction = async () => await _cosmosRepository.UpsertVitalsDocument(vitalsDocument);

            // Assert
            await repositoryAction.Should().NotThrowAsync<Exception>();
            _containerMock.Verify(x => x.UpsertItemAsync(vitalsDocument, new PartitionKey(vitalsDocument.DocumentType), It.IsAny<ItemRequestOptions>(), It.IsAny<CancellationToken>()), Times.Once);
        }

        [Fact]
        public async Task GetVitalsDocumentByDate_ShouldReturnDocument_WhenFirstPageIsEmpty()
        {
            // Arrange
            var saved = new VitalsDocument { Id = "saved-day", Date = "2024-05-06", DocumentType = "Vitals" };
            var pages = new Queue<FeedResponse<VitalsDocument>>([BuildPage(), BuildPage(saved)]);
            var iteratorMock = new Mock<FeedIterator<VitalsDocument>>();
            iteratorMock.Setup(x => x.HasMoreResults).Returns(() => pages.Count > 0);
            iteratorMock.Setup(x => x.ReadNextAsync(It.IsAny<CancellationToken>())).ReturnsAsync(() => pages.Dequeue());
            _containerMock.Setup(x => x.GetItemQueryIterator<VitalsDocument>(It.IsAny<QueryDefinition>(), It.IsAny<string>(), It.IsAny<QueryRequestOptions>()))
                .Returns(iteratorMock.Object);

            // Act
            var result = await _cosmosRepository.GetVitalsDocumentByDate("2024-05-06");

            // Assert
            result.Should().BeSameAs(saved,
                "Cosmos DB can return an empty page with more to come, and treating the day as new would save a second document for it");
        }

        private static FeedResponse<VitalsDocument> BuildPage(params VitalsDocument[] documents)
        {
            var page = new Mock<FeedResponse<VitalsDocument>>();
            page.Setup(x => x.GetEnumerator()).Returns(() => documents.AsEnumerable().GetEnumerator());
            return page.Object;
        }

        [Fact]
        public async Task UpsertVitalsDocument_ShouldThrowExceptionWhenFails()
        {
            // Arrange
            var fixture = new Fixture();
            var vitalsDocument = fixture.Create<VitalsDocument>();

            _containerMock.Setup(x => x.UpsertItemAsync(It.IsAny<VitalsDocument>(), It.IsAny<PartitionKey>(), It.IsAny<ItemRequestOptions>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new Exception("Mock Failure"));

            // Act
            Func<Task> repositoryAction = async () => await _cosmosRepository.UpsertVitalsDocument(vitalsDocument);

            // Assert
            await repositoryAction.Should().ThrowAsync<Exception>();
            _loggerMock.VerifyLog(logger => logger.LogError($"Exception thrown in UpsertVitalsDocument: Mock Failure"));
        }
    }
}
