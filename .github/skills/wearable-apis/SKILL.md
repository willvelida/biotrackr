---
name: wearable-apis
description: Device and API facts for the wearables behind Biotrackr, which are Garmin, Withings and the retired Fitbit API. Use when work depends on what a device or its API provides, such as choosing an endpoint, mapping or converting a field, handling keys and tokens, setting a sync window, moving from Fitbit to Garmin, or working out why a reading is missing, zero, late or different between devices, even if the user names only the metric and not the device. Do not use it for changes that stay inside Biotrackr, such as page layout, Cosmos queries, renaming a field or running tests.
---

# Wearable APIs

These notes hold what an agent cannot learn from the code. They were checked on 26 December 2026. Providers change their APIs, so check the linked page before you rely on a limit or a path in new code.

## Which file to read

| Question is about | Read |
|---|---|
| Garmin endpoints, keys, tokens or limits | `references/garmin.md` |
| Withings weight, body composition, blood pressure or tokens | `references/withings.md` |
| Replacing Fitbit, comparing old and new values, or what has no match | `references/fitbit-to-garmin.md` |

## Where each kind of data comes from

| Data | Today | Planned |
|---|---|---|
| Activity | Garmin. Days up to 2026-11-02 are from Fitbit | Garmin |
| Sleep, food | Fitbit Web API, which has been retired | Garmin |
| Weight, body composition, blood pressure | Withings | Withings |

The owner decides if this changes. Garmin also returns weight, so do not read it into Vitals without asking, or one weigh-in could be stored twice.

## Steps

1. Read the reference file for the provider, then the code that calls it now and that service's `AGENTS.md`, if it has one. These notes cover the provider. The `AGENTS.md` covers what Biotrackr does with it.
2. Compare meaning, unit, type and time zone, not only the name.
3. Decide what happens when the value is missing. Not worn, not synced and not supported are different from zero, so prefer null.
4. If a field is not in the reference file, check the provider's documentation. If you cannot, say it is unconfirmed. Do not guess a path or a field name.
5. Changing a stored field or document shape is a Hard limit, so it needs a spec.
6. When you explain or design one of these, always include the fact beside it, because the design breaks without it:
   * **Signing in to Garmin:** the owner has to create a new key by hand before the old one expires. Exchanging the key again does not renew the key.
   * **Finding late Withings readings:** `lastupdate` is sent instead of `startdate` and `enddate`, never together with them. Whichever fix you suggest, say that saving a day in Vitals adds to what is already saved, so fetching only part of a day is safe.

## Gotchas

* The published Garmin responses are examples with made-up values, and at least one is not valid JSON. The types and field names in the specification are right for the two activity endpoints, which were checked against real answers. Check the others in the same way, and print only names and types.
* A day can change after it ends, because a watch or scale may sync hours or days later. The activity job reads the last seven days again on each run. The sleep and food jobs read yesterday once.
* `DateTime.Now` in the jobs is the container's time, which is UTC unless it is set otherwise. Device days follow the owner's time zone.
* A failed ingestion job can still show as succeeded in Azure. Check the logs before deciding that a device has no data.
* Never put a real response in a test, spec or issue. Keep its shape and replace every value and ID.
