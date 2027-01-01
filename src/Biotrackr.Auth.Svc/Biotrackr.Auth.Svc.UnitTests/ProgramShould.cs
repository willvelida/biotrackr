using FluentAssertions;
using System.Diagnostics;

namespace Biotrackr.Auth.Svc.UnitTests
{
    public class ProgramShould
    {
        // Runs the real program, because a test inside this process would miss a returned 0.
        // The Key Vault address leads nowhere. With no address at all, the program would crash
        // and also exit with an error, so the test would pass for the wrong reason.
        [Theory]
        [InlineData(null)]
        [InlineData("garmni")]
        public async Task Main_ShouldExitWithOneAndNameTheSetting_WhenProviderIsMissingOrMisspelled(string? provider)
        {
            // Arrange
            var start = new ProcessStartInfo("dotnet") { RedirectStandardError = true, RedirectStandardOutput = true, WorkingDirectory = AppContext.BaseDirectory };
            start.ArgumentList.Add(Path.Combine(AppContext.BaseDirectory, "Biotrackr.Auth.Svc.dll"));
            start.ArgumentList.Add("--keyvaulturl=https://127.0.0.1:1/");
            if (provider is not null)
            {
                start.ArgumentList.Add($"--provider={provider}");
            }

            foreach (var name in start.Environment.Keys.Where(k => k.Equals("provider", StringComparison.OrdinalIgnoreCase)).ToList())
            {
                start.Environment.Remove(name);
            }

            // Act
            using var process = Process.Start(start)!;
            var output = process.StandardOutput.ReadToEndAsync();
            var error = process.StandardError.ReadToEndAsync();
            using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(30));
            try
            {
                await process.WaitForExitAsync(timeout.Token);
            }
            catch (OperationCanceledException)
            {
                process.Kill(entireProcessTree: true);
                throw new TimeoutException("The program was still running after 30 seconds, so a wrong provider started a login");
            }

            // Assert
            process.ExitCode.Should().Be(1, $"Azure must see a wrong provider as a failed run. The program wrote: {await output}{await error}");
            (await error).Should().Contain("The setting 'provider'", "the owner has to know which setting is wrong");
        }

        [Fact]
        public void Main_ShouldReturnNothing_WhenAWorkerSetsTheExitCode()
        {
            // Arrange
            var program = typeof(GarminAuthWorker).Assembly;

            // Act
            var returnType = program.EntryPoint!.ReturnType;

            // Assert
            returnType.Should().Be(typeof(void),
                "AGENT FIX: Program.cs must not return a number. A returned 0 replaces the exit code of 1 that a worker sets when it fails, so Azure would show the run as succeeded.");
        }
    }
}
