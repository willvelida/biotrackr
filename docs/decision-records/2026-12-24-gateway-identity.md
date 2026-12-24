# Decision Record: Gateway Identity for Public APIs

- **Status**: Accepted
- **Deciders**: Will Velida
- **Date**: 24 December 2026
- **Related Docs**: Implemented in #552 and #554. Builds on [APIM Managed Identity Authentication](2025-11-12-apim-managed-identity-auth.md). Current behaviour: [security.md](../security.md#gateway-enforcement)

## Context

The Activity, Food, Sleep, Vitals, and Chat APIs rely on API Management to check callers. Their Container Apps also have public addresses, and nothing stopped a request to one of those addresses from skipping API Management. The documentation said direct access was not possible, which was wrong.

API Management runs on the Consumption tier. It has no fixed outbound IP address and cannot join a virtual network, which rules out the usual ways to restrict a backend to its gateway.

## Decision

### 1. API Management proves who it is

Both API Management policies for each API attach a managed identity token to every request they forward. The token is issued for one Microsoft Entra app registration, `Biotrackr APIs (Dev)`, shared by all five APIs. The registration has no password or certificate.

### 2. Container Apps checks the token before the service runs

Each API uses `infra/modules/host/container-app-gateway-auth.bicep`. It turns on Container Apps authentication and returns 401 unless the request carries a token from Biotrackr's managed identity. Only `/healthz/liveness` is exempt.

### 3. Existing checks stay

API Management still requires a subscription key, and still validates a JWT when one is sent. Both happen before the new token is attached.

## Consequences

### Positive

- A direct request without that token gets a 401 from any of the five APIs, on every path except the health check.
- There is no shared secret to store or rotate.
- No service code changed, and local development and tests work as before.
- One module covers every API, so a new API needs a few lines of Bicep and one line in each policy.

### Negative

- The new token replaces the caller's `Authorization` header, so these APIs cannot see who called API Management.
- The app registration is created by hand, and each new environment needs its own.
- The protection is opt-in. A new public API without the module is open.

## Alternatives Considered

### Allow only API Management's IP address

Rejected. The Consumption tier has no fixed address to allow.

### Send a shared key that each service checks

Rejected. It adds a secret to store and rotate, and the same check would be repeated in five services. The MCP Server already works this way and is unchanged.

### Give the APIs private addresses

Rejected. The Consumption tier cannot reach a private network. The callers would have to stop using API Management, which would lose its subscription keys and token checks.

### Move API Management to a tier with network support

Rejected. Those tiers have a fixed monthly cost, which is hard to justify for a personal project.

## Follow-up Actions

- When adding a public API, copy the setup from `infra/apps/vitals-api/`. Owner: Will Velida.

## Notes

Tested in `dev` on 24 December 2026. For all five APIs, a direct request returned 401, the same request through API Management with a key returned 200, and health probes kept passing. Chat responses still streamed.
