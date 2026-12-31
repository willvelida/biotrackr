using System.Buffers.Text;
using System.Text;

namespace Biotrackr.Auth.Svc.UnitTests.Helpers
{
    internal static class MadeUpToken
    {
        public const string Header = """{"alg":"none"}""";

        public static string Create(DateTimeOffset expiresAt) => Create(Header, $$"""{"exp":{{expiresAt.ToUnixTimeSeconds()}}}""");

        public static string Create(string header, string claims) => $"{Encode(header)}.{Encode(claims)}.{Encode("made-up signature")}";

        public static string Encode(string text) => Base64Url.EncodeToString(Encoding.UTF8.GetBytes(text));
    }
}
