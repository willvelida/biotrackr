using Microsoft.Azure.Cosmos;

namespace Biotrackr.Notes.Api;

public class CosmosNoteRepository(Container container) : INoteRepository
{
    public async Task<IReadOnlyList<Note>> ListByOwnerAsync(string ownerId) =>
        await QueryAsync(new QueryDefinition("SELECT * FROM c WHERE c.ownerId = @value").WithParameter("@value", ownerId));

    public async Task<Note?> FindAsync(string id) =>
        (await QueryAsync(new QueryDefinition("SELECT * FROM c WHERE c.id = @value").WithParameter("@value", id))).FirstOrDefault();

    public Task DeleteAsync(string id) => container.DeleteItemAsync<Note>(id, new PartitionKey(id));

    private async Task<IReadOnlyList<Note>> QueryAsync(QueryDefinition query)
    {
        var notes = new List<Note>();
        using var pages = container.GetItemQueryIterator<Note>(query);
        while (pages.HasMoreResults)
        {
            notes.AddRange(await pages.ReadNextAsync());
        }

        return notes;
    }
}
