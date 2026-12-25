# Biotrackr.Chat.Api

* In `ChatAgentProvider`, the first `.Use()` is the outermost middleware and the last is closest to Claude. A Claude error therefore becomes ordinary text before it reaches persistence, and is saved as the reply.
* The tool list is read once per connection to the MCP Server. After a tool changes there, restart this service or it keeps the old list.
* `CachingMcpToolWrapper` also caches errors, because MCP tools return them as normal text. A tool that still fails after a fix may be replaying a cached error for up to an hour.
* A new tool needs its name in `ToolPolicyOptions.AllowedToolNames`. MCP tools are snake_case, and the two built-in report tools are PascalCase.
* `A2AReportTool` is the live report tool. `RequestReportTool` and `GetReportStatusTool` have tests but are not registered, so changing them does nothing.
* The prompts in `scripts/chat-system-prompt/` reach Azure only when the owner uploads them. Merging a prompt change does not release it.
* `dotnet test` here also runs `Biotrackr.Chat.Api.Evaluation.Tests`. Leave `FOUNDRY_PROJECT_ENDPOINT` unset, because setting it starts paid evaluations in Azure.
