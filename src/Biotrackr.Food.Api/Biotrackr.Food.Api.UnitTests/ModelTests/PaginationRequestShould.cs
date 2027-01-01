using Biotrackr.Food.Api.Models;
using FluentAssertions;

namespace Biotrackr.Food.Api.UnitTests.ModelTests
{
    public class PaginationRequestShould
    {
        [Fact]
        public void SetDefaultValues_WhenCreated()
        {
            // Act
            var request = new PaginationRequest();

            // Assert
            request.PageNumber.Should().Be(1);
            request.PageSize.Should().Be(20);
        }

        [Theory]
        [InlineData(0, 1)]
        [InlineData(-1, 1)]
        [InlineData(-10, 1)]
        public void SetPageNumberToOne_WhenInvalidValueProvided(int invalidPageNumber, int expectedPageNumber)
        {
            // Act
            var request = new PaginationRequest { PageNumber = invalidPageNumber };

            // Assert
            request.PageNumber.Should().Be(expectedPageNumber);
        }

        [Theory]
        [InlineData(0, 20)]
        [InlineData(-1, 20)]
        [InlineData(101, 100)]
        [InlineData(200, 100)]
        public void ClampPageSize_WhenInvalidValueProvided(int invalidPageSize, int expectedPageSize)
        {
            // Act
            var request = new PaginationRequest { PageSize = invalidPageSize };

            // Assert
            request.PageSize.Should().Be(expectedPageSize);
        }
    }
}
