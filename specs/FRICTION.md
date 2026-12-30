---
title: Friction Log
description: Running list of what slowed work down, used to choose the next check, instruction, or documentation fix
ms.date: 2026-12-26
---

Add a row whenever something wastes time, such as a confusing error, a wrong document, or a problem that a check should have caught. Keep it to one line, and follow the [keep out](README.md#keep-out) rules.

The owner reviews the list, picks what to fix, and fills in the outcome.

| Date | Where | What slowed us down | What would have prevented it | Outcome |
|------|-------|---------------------|------------------------------|---------|
| 2026-12-26 | `specs/README.md` | A three-line fix to two workflows needed a full spec, because `.github/workflows/` is a hard limit. The owner made an exception. | A lighter route for small workflow changes that the owner has already agreed | |
| 2026-12-30 | `deploy-core-infra.yml` | The core deployment for spec 0001 failed on two settings that the work did not touch (#601). Core had not deployed since May, and validation and the `what-if` both passed, so nobody knew. | A regular core deployment when nothing has changed, so that new Azure rules show up early | |
