# Spec: Weight goal

## Goal

The Vitals page shows how far the latest weight is from a goal.

## Why

The page shows the weight, but not whether it is heading the right way.

## Acceptance checks

| ID | What must be true | How it is proven |
|---|---|---|
| AC1 | The page shows the difference between the latest weight and the goal, in kilograms | bUnit test with made-up values |
| AC2 | The page shows nothing extra when there is no goal | bUnit test |

## Not included

Goals for anything other than weight.

## Services affected

`src/Biotrackr.UI/`, and wherever the goal is kept

## Hard limits reached

Depends on the open question

## Risks

None known

## Open questions

* Where is the goal kept? In App Configuration, it takes a settings change to update it, and only the UI is affected. In Cosmos DB, it can be edited on the page, but that needs a new document type, an API route and an API Management update. Suggested: App Configuration.
