# Task 37: AMDD/Routine Boundary Reporting Projection

Date: 2026-07-12

Status: contract and implementation scripts prepared. Build/check not yet
materialized because SSH to `192.168.1.210` timed out on 2026-07-12 after the
required retry.

## Goal

Task37 creates the BI/reporting boundary above Task36:

```text
accepted routine inference
+ accepted AMDD campaign boundary
-> reporting projection
-> source trace drilldown
-> issue/action queue
```

The goal is an investigative surface for monitoring, tracking, management
review, and future corrective-action workflows. It is not a mutation of routine
or AMDD source surfaces.

## Contract

Accepted-for-build contract:

[../contracts/SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md](/home/hamza/datarun_analytics/scripts/supply/contracts/SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md)

## Planned Outputs

```text
supply_work.supply_amdd_routine_boundary_reporting_projection
supply_work.supply_amdd_routine_boundary_source_trace
supply_work.supply_amdd_routine_boundary_issue_queue
```

Implementation scripts:

```text
scripts/supply/66_build_supply_amdd_routine_boundary_reporting_projection.sql
scripts/supply/67_check_supply_amdd_routine_boundary_reporting_projection.sql
```

## Execution Status

Attempted to run
`66_build_supply_amdd_routine_boundary_reporting_projection.sql` against
`datarun_meta` on `192.168.1.210`.

Result: SSH timed out before connection returned. Retried once, then ran a
short `ConnectTimeout=10` probe; it also timed out. No build/check result is
accepted yet.

Next step when SSH returns:

```text
psql -d datarun_meta -v ON_ERROR_STOP=1 \
  -f scripts/supply/66_build_supply_amdd_routine_boundary_reporting_projection.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 \
  -f scripts/supply/67_check_supply_amdd_routine_boundary_reporting_projection.sql
```

## Corrective-Action Door

Future reconciliation templates should enter as normal DataRun observed
templates, then join back to this analytical surface by accepted grain and
conventions. This surface exposes stable analytical keys and natural grain
fields for that future overlay, but it is not itself upstream source authority.
