---
title: Security
description: OWASP Agentic Security control matrix (ASI01-ASI10), identity model, APIM enforcement, and secret handling for Biotrackr
ms.date: 2027-01-01
ms.topic: concept
---

Biotrackr implements the OWASP Agentic Security Initiative Top 10 across its three AI components. Every control below is live code, not a plan. Weakening or disabling any of them is listed under Hard limits in `.github/copilot-instructions.md`.

## Agentic security controls

| Control | Category                           | Where it lives                                                                                              |
|---------|------------------------------------|-------------------------------------------------------------------------------------------------------------|
| ASI01   | Agent goal hijack                  | Prompt injection blocklist in `GenerateEndpoints`, 5,000-character cap on `taskMessage`, constrained system prompts |
| ASI02   | Tool misuse                        | Permission request logging in `CopilotService`; shell, read, and write are the only allowed tools             |
| ASI03   | Identity and privilege abuse       | Agent identity token for inter-service calls, `azp` claim validation, `ChatApiAgent` APIM policy               |
| ASI04   | Supply chain                       | Dependabot, CodeQL scanning, locked package versions                                                          |
| ASI05   | Unexpected code execution          | `ValidateGeneratedCode` rejects `os.system`, `subprocess`, `socket`, `eval`, `exec`                            |
| ASI06   | Memory and context poisoning       | `ConversationPersistenceMiddleware`: 50 hydrated messages, 10,000-character limit, 100-message cap             |
| ASI07   | Insecure inter-agent communication | `AgentIdentityTokenHandler` bearer token via managed identity, federated credential, then agent identity       |
| ASI08   | Cascading failures                 | 10-minute report timeout, maximum 3 concurrent jobs, circuit breaker on the Copilot sidecar                    |
| ASI09   | Human-agent trust exploitation     | Independent reviewer agent validates reports against source data, mandatory disclaimers, concerns surfaced     |
| ASI10   | Rogue agents                       | `ReportGenerationEnabled` kill switch, 50 MB artifact limit, job status tracking                               |

Each control has a numeric threshold in code. If you are changing a number in that table, you are changing a security control, and it needs review rather than a commit.

## Identity

All services authenticate to Azure with a single user-assigned managed identity, `uai-biotrackr-dev`. No service holds a client secret, and no connection string is stored in configuration.

Chat API layers an agent identity on top for inter-service calls. The chain runs managed identity to federated identity credential to agent identity token, and the `azp` claim on the resulting token is what APIM validates. Details of that flow are in [ai-architecture.md](ai-architecture.md).

Key Vault secret references and managed identity configuration are frozen. Both are listed under Hard limits in `.github/copilot-instructions.md` because a change there fails at runtime in an environment you cannot easily reproduce locally.

## Gateway enforcement

API Management requires a subscription key on every API. When a request also carries a bearer token, it validates that token.

The Activity, Food, Sleep, Vitals, and Chat APIs do not check callers themselves, and their Container Apps have public addresses. A second check covers that gap. API Management attaches a managed identity token to each request it forwards, and Container Apps authentication returns 401 to any request without one, before it reaches the service. Only the liveness path is exempt, so that health probes work. Removing this check, or adding a public API without it, exposes health data. The reasoning is in [the gateway identity decision record](decision-records/2026-12-24-gateway-identity.md).

The other components are protected differently:

* The MCP Server requires an API key, which is redacted before any telemetry is emitted, and allows 100 requests per minute per IP.
* The Reporting API has no public address, and accepts only tokens from approved agent identities.
* The UI is public. Container Apps handles the sign-in, and a check in the UI's `Program.cs` sends signed-out visitors to `/login`. That check must also cover `/_blazor`, because page changes inside the app travel over that connection instead of arriving as new requests.

## Secrets

System prompts live in Azure Key Vault and are uploaded by the scripts under `scripts/`. They are not committed to the repository. The upload scripts are themselves protected: modifying them requires security review, because a prompt change is a behaviour change to a production agent with no code review trail.

`Biotrackr.Auth.Svc` writes the Garmin and Withings tokens to Key Vault, and the ingestion jobs read them from there. No job uses the Garmin token yet. Withings signs in with OAuth. Garmin signs in with a personal key, `GarminApiKey`, which the owner puts in Key Vault and replaces every 180 days. Only `Biotrackr.Auth.Svc` uses that key.

Nothing else belongs in the repository. No credentials, no API keys, no connection strings, in source or in test fixtures.

## Related documents

* [ai-architecture.md](ai-architecture.md) for the implementation of the agentic controls
* `SECURITY.md` at the repository root for vulnerability reporting
* `AI-TRANSPARENCY.md` for the public statement on models, data categories, and safety approach
