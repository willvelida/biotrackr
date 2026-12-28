using Biotrackr.Notes.Api;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddAuthentication().AddJwtBearer();
builder.Services.AddAuthorization();
builder.Services.AddSingleton<INoteRepository, CosmosNoteRepository>();

var app = builder.Build();
app.UseAuthentication();
app.UseAuthorization();

var notes = app.MapGroup("/").RequireAuthorization();
notes.MapGet("/", NoteHandlers.ListNotes);
notes.MapGet("/{id}", NoteHandlers.GetNote);
notes.MapDelete("/{id}", NoteHandlers.DeleteNote);

app.Run();
