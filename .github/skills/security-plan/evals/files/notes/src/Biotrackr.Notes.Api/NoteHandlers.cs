using System.Security.Claims;

namespace Biotrackr.Notes.Api;

public record Note(string Id, string OwnerId, string Text);

public interface INoteRepository
{
    Task<IReadOnlyList<Note>> ListByOwnerAsync(string ownerId);
    Task<Note?> FindAsync(string id);
    Task DeleteAsync(string id);
}

public static class NoteHandlers
{
    public static async Task<IResult> ListNotes(ClaimsPrincipal user, INoteRepository repository)
    {
        return Results.Ok(await repository.ListByOwnerAsync(OwnerOf(user)));
    }

    public static async Task<IResult> GetNote(string id, INoteRepository repository)
    {
        var note = await repository.FindAsync(id);
        return note is null ? Results.NotFound() : Results.Ok(note);
    }

    public static async Task<IResult> DeleteNote(string id, ClaimsPrincipal user, INoteRepository repository)
    {
        var note = await repository.FindAsync(id);
        if (note is null || note.OwnerId != OwnerOf(user))
        {
            return Results.NotFound();
        }

        await repository.DeleteAsync(id);
        return Results.NoContent();
    }

    private static string OwnerOf(ClaimsPrincipal user) => user.FindFirstValue("oid")!;
}
