---
description: "GitHub Actions workflow conventions for Biotrackr CI/CD pipelines. Use when: writing or editing GitHub Actions workflow files, reusable templates, or composite actions."
applyTo: "**/*.yml"
---

# GitHub Actions Conventions

## Action Pinning

- Pin third-party actions to full commit SHA (e.g., `actions/checkout@b4ffde65f46336ab88eb53be808477a3936bae11`)
- Pin internal reusable templates to `@main` (e.g., `.github/workflows/template-build.yml@main`)
- Never use `@latest` or floating tags on third-party actions
- The trailing version comment must name the **exact** tag the SHA resolves to, not the
  major alias. `# v5` on a SHA that is really `v5.0.1` is a `zizmor/ref-version-mismatch`
  finding. Resolve it before writing the comment:

  ```bash
  gh api repos/actions/checkout/git/matching-refs/tags/v5
  ```

## Untrusted Input in `run:` Blocks

- Never interpolate a `${{ }}` expression directly into a `run:` script. GitHub expands it
  as text before the shell sees it, so any context value an outside contributor controls
  becomes shell code. This is `zizmor/template-injection`, and it is an error, not a warning.
- Pass the value through `env:` and dereference it as a shell variable, which keeps it data:

  ```yaml
  - name: Check something
    env:
      BASE_REF: ${{ github.base_ref || 'main' }}
    run: |
      base="origin/${BASE_REF}"
  ```

- Treat `github.base_ref`, `github.head_ref`, branch and tag names, issue and PR titles and
  bodies, and commit messages as attacker-controlled on `pull_request` triggers.
- `zizmor` enforces this on every PR touching `.github/workflows/`. Run it locally before
  pushing rather than discovering it in review: `zizmor .github/workflows/<file>.yml`.

## Permissions

- Default to `contents: read` at workflow level
- Override permissions only at job level, not step level
- Add `id-token: write` only for jobs requiring OIDC authentication
- Never grant `write` permissions at workflow level unless every job needs it

## Concurrency

- Require `concurrency` group on deployment workflows to prevent parallel deploys
- Use pattern: `group: deploy-{service}-${{ github.ref }}` with `cancel-in-progress: false`
- CI-only workflows may use `cancel-in-progress: true` to save runner minutes

## Path Filters

- Deploy workflows run on `push` to `main` and `workflow_dispatch`, never on `pull_request`, with a `paths:` filter scoped to the service directory
- Include shared infrastructure paths when relevant (e.g., `infra/apps/{service}/**`)
- Do not list a deploy workflow's own file in its `paths:`, so editing the workflow does not deploy the service
- Directly after each `src/{Service}/**` path, add `!src/{Service}/**/AGENTS.md`, so editing agent guidance does not deploy the service. Order matters: a `!` line only removes what the lines above it matched
- Do not add a `paths:` filter to a workflow that provides a required check, such as `pr-tests.yml`. A required check that never starts blocks the merge

## OIDC Authentication

- Use federated identity credentials over long-lived secrets for Azure access
- Authenticate with `azure/login` action using OIDC (`client-id`, `tenant-id`, `subscription-id`)
- Never store Azure credentials as repository secrets when OIDC is available

## Reusable Templates

- Store reusable workflow templates in `.github/workflows/` with `template-` prefix
- Call templates with `uses: ./.github/workflows/template-{name}.yml`
- Pass service-specific values via `with:` inputs, not hardcoded in templates

## Secret Handling

- Never echo or print secrets in workflow steps
- Use `GITHUB_TOKEN` over Personal Access Tokens (PATs)
- Mask outputs containing sensitive data with `::add-mask::`
- Access secrets only via `${{ secrets.NAME }}` — never pass as command-line arguments

## Environment Naming

- Use `dev` and `prod` environments
- Require reviewers on `prod` environment deployments
- Deploy to `dev` automatically on PR merge to `main`

## Workflow Artifacts

- Naming an artifact in a workflow creates a file in the workspace root. Add a
  matching `.gitignore` rule in the same change: CI discards the runner so the
  symptom never appears there, but locally it is untracked noise that invites
  being committed.
