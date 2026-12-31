using Biotrackr.Auth.Svc.Models;

namespace Biotrackr.Auth.Svc.Services.Interfaces
{
    public interface IGarminTokenService
    {
        Task<GarminToken> RequestToken();
        Task SaveToken(GarminToken token);
    }
}
