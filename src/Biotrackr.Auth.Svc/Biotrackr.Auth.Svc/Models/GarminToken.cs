namespace Biotrackr.Auth.Svc.Models
{
    // A class, not a record, because a record's ToString() would print the token.
    public class GarminToken(string value, DateTimeOffset expiresAt)
    {
        public string Value { get; } = value;
        public DateTimeOffset ExpiresAt { get; } = expiresAt;
    }
}
