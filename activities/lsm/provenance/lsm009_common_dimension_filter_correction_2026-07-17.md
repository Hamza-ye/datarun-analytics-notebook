# LSM Common-Dimension Filter Correction Checkpoint

Date: 2026-07-17

## Scope

This checkpoint records the bounded correction of the live LSM Workday,
Operational Supervisor, and Team native-filter boundary. Metric calculations,
serving grains, charts, and dashboard layout were outside the change.

## Database Evidence

[`15_build_lsm_management_filter_composition.sql`](../scripts/15_build_lsm_management_filter_composition.sql) now exposes an explicit field
team only on `field_work` rows of the submission-status dashboard composition.
All 523 current field-work rows resolve that field-team label; supervisor and
larvicide reporting rows do not receive a false field-team identity.

The quality dashboard composition derives `workday_date` from the configured
activity start date and current metadata workday order. Current quality rows
reconcile as 539 on 2026-07-15, 24 on 2026-07-16, and 17 with no applicable
workday. [`16_check_lsm_management_filter_composition.sql`](../scripts/16_check_lsm_management_filter_composition.sql) passed remotely with
all six dashboard compositions preserving their base serving row counts.

## Superset Result

Dataset 185 gained the explicit field-team columns and dataset 190 gained the
derived workday date. Their existing IDs, metrics, owners, SQL, and primary
datetime columns remain unchanged.

Dashboard 194 retains its 24 charts and live layout. Only these native-filter
targets and their compatible chart/tab scopes changed:

- Workday: `workday_date` on datasets 185–190; entomology 191 is excluded.
- Operational Supervisor: the common current supervisor label on 185–191.
- Team: the field-team label on 185–189; quality and entomology are excluded.

Team continues to cascade from Operational Supervisor. Governorate and
District targets and their cascade were not changed. The targeted migration
verified that no chart definition or dashboard layout changed before commit.

The full dashboard desired-state script is now bootstrap-only by default and
refuses to overwrite an existing dashboard without an explicit override. Live
presentation changes must use bounded migrations or deliberate UI edits.
