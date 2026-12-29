using Biotrackr.Reporting.Svc.Services.Interfaces;
using Biotrackr.Reporting.Svc.Workers;
using FluentAssertions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Moq;

namespace Biotrackr.Reporting.Svc.UnitTests.Workers;

public class ReportingWorkerShould : IDisposable
{
    private readonly Mock<ISummaryService> _summaryServiceMock;
    private readonly Mock<ILogger<ReportingWorker>> _loggerMock;
    private readonly Mock<IHostApplicationLifetime> _appLifetimeMock;

    public ReportingWorkerShould()
    {
        _summaryServiceMock = new Mock<ISummaryService>();
        _loggerMock = new Mock<ILogger<ReportingWorker>>();
        _appLifetimeMock = new Mock<IHostApplicationLifetime>();

        // The exit code belongs to the whole test process, so each test starts and ends with 0.
        Environment.ExitCode = 0;
    }

    public void Dispose()
    {
        Environment.ExitCode = 0;
        GC.SuppressFinalize(this);
    }

    [Fact]
    public async Task ExecuteAsync_ShouldCallGenerateAndSendSummary_WhenInvoked()
    {
        // Arrange
        _summaryServiceMock
            .Setup(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()))
            .Returns(Task.CompletedTask);

        var worker = new ReportingWorker(_summaryServiceMock.Object, _loggerMock.Object, _appLifetimeMock.Object);

        using var cts = new CancellationTokenSource();

        // Act
        await worker.StartAsync(cts.Token);
        await Task.Delay(100);
        await worker.StopAsync(cts.Token);

        // Assert
        _summaryServiceMock.Verify(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()), Times.Once);
    }

    [Fact]
    public async Task ExecuteAsync_ShouldCallStopApplication_WhenCompleted()
    {
        // Arrange
        _summaryServiceMock
            .Setup(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()))
            .Returns(Task.CompletedTask);

        var worker = new ReportingWorker(_summaryServiceMock.Object, _loggerMock.Object, _appLifetimeMock.Object);

        using var cts = new CancellationTokenSource();

        // Act
        await worker.StartAsync(cts.Token);
        await Task.Delay(100);
        await worker.StopAsync(cts.Token);

        // Assert
        _appLifetimeMock.Verify(x => x.StopApplication(), Times.Once);
    }

    [Fact]
    public async Task ExecuteAsync_ShouldCallStopApplication_WhenExceptionThrown()
    {
        // Arrange
        _summaryServiceMock
            .Setup(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()))
            .ThrowsAsync(new InvalidOperationException("Test error"));

        var worker = new ReportingWorker(_summaryServiceMock.Object, _loggerMock.Object, _appLifetimeMock.Object);

        using var cts = new CancellationTokenSource();

        // Act
        await worker.StartAsync(cts.Token);
        await Task.Delay(100);
        await worker.StopAsync(cts.Token);

        // Assert
        _appLifetimeMock.Verify(x => x.StopApplication(), Times.Once);
    }

    [Fact]
    public async Task ExecuteAsync_ShouldNotThrow_WhenSummaryServiceFails()
    {
        // Arrange
        _summaryServiceMock
            .Setup(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()))
            .ThrowsAsync(new InvalidOperationException("Test error"));

        var worker = new ReportingWorker(_summaryServiceMock.Object, _loggerMock.Object, _appLifetimeMock.Object);

        using var cts = new CancellationTokenSource();

        // Act
        var act = async () =>
        {
            await worker.StartAsync(cts.Token);
            await Task.Delay(100);
            await worker.StopAsync(cts.Token);
        };

        // Assert
        await act.Should().NotThrowAsync();
    }

    [Fact]
    public async Task ExecuteAsync_ShouldSetExitCodeToOne_WhenSummaryServiceFails()
    {
        // Arrange
        _summaryServiceMock
            .Setup(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()))
            .ThrowsAsync(new InvalidOperationException("Test error"));

        var worker = new ReportingWorker(_summaryServiceMock.Object, _loggerMock.Object, _appLifetimeMock.Object);

        // Act
        await worker.StartAsync(CancellationToken.None);
        await worker.ExecuteTask!;

        // Assert
        Environment.ExitCode.Should().Be(1,
            "ReportingWorker must set Environment.ExitCode to 1 when it catches an error, or Azure shows the failed run as succeeded");
        _loggerMock.Verify(
            x => x.Log(
                LogLevel.Error,
                It.IsAny<EventId>(),
                It.IsAny<It.IsAnyType>(),
                It.IsAny<Exception>(),
                It.IsAny<Func<It.IsAnyType, Exception?, string>>()),
            Times.Once,
            "a failed run must log exactly one error, because the exit code does not say what went wrong");
    }

    [Fact]
    public async Task ExecuteAsync_ShouldLeaveExitCodeAtZero_WhenSummaryServiceSucceeds()
    {
        // Arrange
        _summaryServiceMock
            .Setup(x => x.GenerateAndSendSummaryAsync(It.IsAny<CancellationToken>()))
            .Returns(Task.CompletedTask);

        var worker = new ReportingWorker(_summaryServiceMock.Object, _loggerMock.Object, _appLifetimeMock.Object);

        // Act
        await worker.StartAsync(CancellationToken.None);
        await worker.ExecuteTask!;

        // Assert
        Environment.ExitCode.Should().Be(0,
            "ReportingWorker must leave Environment.ExitCode at 0 after a successful run, or Azure shows it as failed and sends an alert");
    }
}
