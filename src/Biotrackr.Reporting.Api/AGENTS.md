# Biotrackr.Reporting.Api

Two containers from one folder: `Dockerfile` is the .NET API, and `Dockerfile.sidecar` runs Copilot CLI and Python. They share `/tmp/reports`.

* Do not upgrade Copilot CLI in `Dockerfile.sidecar` past 1.0.24. Later versions listen on localhost only, so Azure's readiness check on port 4321 fails and the new version never becomes ready.
* `skills/` is copied into the sidecar and tells the report generator what to do. It is not guidance for you. A new skill also needs its `/app/skills/...` path in `CopilotService.cs`.
* Every job empties `/tmp/reports` before it starts, so two at once can delete each other's files. Do not raise `MaxConcurrentJobs` until each job has its own folder.
* The banned phrases in `ReportRequestValidator.cs` also match inside words: `act as` rejects "impact assessment". Check new `taskMessage` wording against the list, including the text in `Biotrackr.Reporting.Svc`.
* Take limits from `Configuration/Settings.cs`, not from `README.md`, which is out of date. App Configuration can override them in Azure.
* The reviewer agent is in `Biotrackr.Chat.Api` (`ReportReviewerService.cs`). This service only stores its result.
* `scripts/reporting-api-prompts/` reaches Azure only when the owner uploads it. The sub-agent prompts are in `CopilotService.cs` and ship with the code.
