# Research: Latest vitals

## In short

Vitals.Api has no way to ask for the most recent day. The dashboard asks for yesterday by date, and shows nothing if there was no reading.

## Findings

### Vitals.Api has three routes: all, by date, and by range

* **Status:** Confirmed
* **Proof:** `src/Biotrackr.Vitals.Api/Biotrackr.Vitals.Api/Extensions/EndpointRouteBuilderExtensions.cs`, `RegisterVitalsEndpoints`
* **Why it matters:** a new route is needed

### API Management lists each route in Bicep

* **Status:** Confirmed
* **Proof:** `infra/apps/vitals-api/main.bicep`, `vitals-getbydate`
* **Why it matters:** a route that is not listed there cannot be reached from outside

## What the work would touch

| Service or file | Why |
|---|---|
| `src/Biotrackr.Vitals.Api/` | The new route |
| `infra/apps/vitals-api/main.bicep` | API Management |

## Where the documents are wrong

None found

## Still unknown

Nothing
