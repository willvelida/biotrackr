using Biotrackr.Auth.Svc.Extensions;
using FluentAssertions;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace Biotrackr.Auth.Svc.UnitTests.ExtensionTests
{
    public class ServiceCollectionExtensionsShould
    {
        [Theory]
        [InlineData(null)]
        [InlineData("")]
        [InlineData("garmni")]
        public void AddProviderLogin_ShouldThrowAndRegisterNoLogin_WhenProviderIsMissingOrMisspelled(string? provider)
        {
            // Arrange
            var services = new ServiceCollection();

            // Act
            Action act = () => services.AddProviderLogin(provider);

            // Assert
            act.Should().Throw<InvalidOperationException>().WithMessage("*'provider'*garmin*withings*");
            services.Where(s => s.ServiceType == typeof(IHostedService)).Should().BeEmpty("a wrong provider must not start any login");
        }
    }
}
