---
title: Product
description: What Biotrackr is, who it serves, the four health data domains, and the external device integrations it depends on
ms.date: 2027-01-01
ms.topic: overview
---

Biotrackr is a personal health and fitness tracking platform for a single owner. It ingests data from wearable devices, stores it as a queryable history, and exposes that history through both a dashboard and a conversational AI agent.

## Who it serves

One person: the repository owner. Every design decision follows from that. There is no tenancy model, no user table, and no per-user partitioning. Health data is partitioned by document type, not by identity. Anything that looks like it should be multi-user is not, and adding a user dimension is an architecture change, not a feature.

The single-owner assumption is why the platform can afford a serverless Cosmos DB account, a consumption-tier API Management instance, and an agent that is allowed to read the entire dataset without row-level authorisation.

## Data domains

Four domains, each with an ingestion service and a query API:

| Domain   | Captures                                                    | Source   |
|----------|-------------------------------------------------------------|----------|
| Activity | Daily activity summaries, steps, distance, active minutes   | Garmin   |
| Sleep    | Sleep sessions, stages, duration, efficiency                | Fitbit   |
| Food     | Nutrition logs, calories, macronutrients                    | Fitbit   |
| Vitals   | Weight, body composition, blood pressure                    | Withings |

The domains are deliberately parallel. An Activity change usually has a Sleep, Food, and Vitals equivalent, which is why cross-service changes are a named workflow rather than an exception.

## External integrations

Garmin supplies activity, and Withings supplies vitals. Sleep and food came from Fitbit, whose API was turned off in November 2026, so nothing new arrives for them until they move to Garmin as well. Activity from before the change is still from Fitbit. Each saved activity day names its provider.

A single service, `Biotrackr.Auth.Svc`, signs in to the providers on a schedule and writes the tokens to Key Vault. No ingestion service gets its own token.

* **Garmin** has no refresh token. The service exchanges the owner's personal key for a new token every six hours. The owner replaces the key by hand every 180 days.
* **Withings** uses OAuth. The service refreshes its tokens every two hours, and the refresh token can expire.

That centralisation matters: if a domain service starts failing with authorisation errors, the fault is almost always in `Biotrackr.Auth.Svc` or an expired Garmin key, not in the domain service.

## AI capabilities

Two AI surfaces sit on top of the stored history:

* A conversational agent that answers natural language questions about the data by calling MCP tools against the domain APIs.
* A reporting service that generates periodic health summaries and emails them.

Neither surface gives medical advice. Scope boundaries for health advice are recorded in `docs/decision-records/2026-04-08-health-advice-scope-boundary.md`, and reports carry mandatory disclaimers. Treat that boundary as a product constraint rather than a prompt-tuning preference.

## Related documents

* [architecture.md](architecture.md) for the service topology
* [ai-architecture.md](ai-architecture.md) for how the agent and reporting surfaces are built
* [security.md](security.md) for the agentic security controls that constrain them
