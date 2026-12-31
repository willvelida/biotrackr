using Biotrackr.Auth.Svc.Models;
using Biotrackr.Auth.Svc.Services.Interfaces;
using FluentAssertions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Moq;

namespace Biotrackr.Auth.Svc.UnitTests.WorkerTests
{
    public class GarminAuthWorkerShould
    {
        private readonly Mock<IGarminTokenService> _mockGarminTokenService = new();
        private readonly Mock<IHostApplicationLifetime> _mockAppLifetime = new();
        private readonly GarminToken _token = new("made-up", DateTimeOffset.UtcNow.AddHours(24));
        private readonly GarminAuthWorker _sut;

        public GarminAuthWorkerShould()
        {
            _mockGarminTokenService.Setup(s => s.RequestToken()).ReturnsAsync(_token);
            _sut = new GarminAuthWorker(_mockGarminTokenService.Object, Mock.Of<ILogger<GarminAuthWorker>>(), _mockAppLifetime.Object);
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveTheTokenAndExitWithZero_WhenGarminReturnsOne()
        {
            // Arrange
            Environment.ExitCode = 0;

            try
            {
                // Act
                await RunAsync();

                // Assert
                _mockGarminTokenService.Verify(s => s.SaveToken(_token), Times.Once);
                _mockAppLifetime.Verify(l => l.StopApplication(), Times.Once);
                Environment.ExitCode.Should().Be(0, "a good run must not show as failed in Azure");
            }
            finally
            {
                Environment.ExitCode = 0;
            }
        }

        [Fact]
        public async Task ExecuteAsync_ShouldSaveNothingAndExitWithOne_WhenTheRequestFails()
        {
            // Arrange
            Environment.ExitCode = 0;
            _mockGarminTokenService.Setup(s => s.RequestToken()).ThrowsAsync(new HttpRequestException("Refused"));

            try
            {
                // Act
                await RunAsync();

                // Assert
                _mockGarminTokenService.Verify(s => s.SaveToken(It.IsAny<GarminToken>()), Times.Never);
                _mockAppLifetime.Verify(l => l.StopApplication(), Times.Once);
                Environment.ExitCode.Should().Be(1, "GarminAuthWorker must set Environment.ExitCode to 1, or Azure shows the failed run as succeeded");
            }
            finally
            {
                Environment.ExitCode = 0;
            }
        }

        [Fact]
        public async Task ExecuteAsync_ShouldExitWithOne_WhenTheSaveFails()
        {
            // Arrange
            Environment.ExitCode = 0;
            _mockGarminTokenService.Setup(s => s.SaveToken(_token)).ThrowsAsync(new InvalidOperationException("Refused"));

            try
            {
                // Act
                await RunAsync();

                // Assert
                _mockAppLifetime.Verify(l => l.StopApplication(), Times.Once);
                Environment.ExitCode.Should().Be(1, "GarminAuthWorker must set Environment.ExitCode to 1, or Azure shows the failed run as succeeded");
            }
            finally
            {
                Environment.ExitCode = 0;
            }
        }

        private async Task RunAsync()
        {
            await _sut.StartAsync(CancellationToken.None);
            await _sut.ExecuteTask!.WaitAsync(TimeSpan.FromSeconds(5));
        }
    }
}
