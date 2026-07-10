# Task 34: AMDD Stocktake Snapshot Policy Profile

Date: 2026-07-10

Status: pending database run. The profile script is prepared, but the database
connection timed out before it could complete.

## Purpose

Task34 must decide the AMDD stocktake snapshot policy before reconciliation or
balance comparison uses selected stocktake rows.

The policy must be evidence-first. Do not route this as a free user preference
before profiling the data, and do not copy the routine monthly selection rule
by default.

Prepared profile script:

```text
scripts/supply/58_profile_supply_amdd_stocktake_snapshot_policy.sql
```

The script is read-only in the work-schema sense: it consumes only
`supply_work.supply_amdd_inventory_accountability_handoff`, creates
session-local temp tables, and contains no persistent table writes or drops.

## What The Profile Must Answer

The profile is designed to answer:

- how many AMDD stocktake rows are target-holder snapshots vs store-point
  snapshots;
- whether `source_business_date_text` is parseable and usable for ordering;
- whether stocktake rows aggregate cleanly at submission + holder + product +
  base-unit grain;
- how often a holder/product has competing stocktake submissions;
- whether source-date, submission-last-modified, and submission-created
  ordering choose the same submission;
- whether target-holder and store-point snapshots need different policies;
- how warning-ready stocktake rows and no-detail stocktake submissions remain
  visible.

## Decision Boundary

Do not accept a stocktake selection policy until the profile runs.

The likely clean policy, if the profile supports it, is:

```text
one selected stocktake snapshot per
stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key
using source business date first, then platform last-modified/event time as
tie-breaker, with non-selected rows retained as source evidence.
```

This is only a hypothesis until the profile output confirms source-date
quality and competing-submission behavior.

## User Decision Points

Only route a decision to Hamza if the profile shows that the data cannot choose
cleanly. Examples:

- competing submissions for the same holder/product select differently by
  source date vs platform modified date;
- store-point and target-holder stocktakes clearly behave differently;
- source business date is missing or unparseable for enough rows that a
  platform timestamp policy would become a domain/accountability choice;
- an official AMDD closeout date/window is required to identify the accountable
  snapshot.

No AMDD/routine reconciliation should start before this policy is accepted.

