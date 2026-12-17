# LSM Management Filter Composition Checkpoint

Date: 2026-07-16

## Scope

This checkpoint records the bounded canonical-version, shared-filter, current
team-identity, remote deployment, and Superset acceptance work added after the
first campaign-day serving build.

## Evidence

[`13_profile_lsm_metric_field_compatibility.sql`](../scripts/13_profile_lsm_metric_field_compatibility.sql) passed remotely across every
observed version used by active LSM submissions, including field-work version
37. Required selectors had no ambiguity, semantic change, unexpected event
placement, source-to-observed conservation loss, or unavailable required field.
Supervision and larvicide workday are expected platform-emitted canonical root
values outside the template-version JSON.

[`14_profile_lsm_filter_and_team_identity_composition.sql`](../scripts/14_profile_lsm_filter_and_team_identity_composition.sql) found:

- one consistent workday/date mapping;
- no District-to-Governorate or Field-Team-to-Supervisor conflict;
- no current serving team without an occupant, first name, or login;
- common zero/one/many occupancy, requiring one ordered rollup per team rather
  than a raw one-to-many join; and
- legitimate supervisor-level larvicide snapshots without a field team.

## Landed Composition

[`15_build_lsm_management_filter_composition.sql`](../scripts/15_build_lsm_management_filter_composition.sql) materializes the small current
team-identity dimension once and exposes thin management views over the six
checked metric projections. The views retain stable team keys, add ordered
delimiter-joined first names, logins, and app-user UIDs, and use a person-first
filter label with team-code disambiguation. They do not change metric formulas,
keys, grains, or row counts.

[`16_check_lsm_management_filter_composition.sql`](../scripts/16_check_lsm_management_filter_composition.sql) passed remotely. Applicable
identity coverage was complete and every management view retained its base
row count. Materializing the identity rollup reduced the bounded seven-dataset
Superset live-count acceptance from roughly two minutes to about twenty seconds
including Superset application startup.

## Superset Result

Existing dataset IDs 185–191, chart IDs 610–633, and dashboard ID 194 were
updated in place. Dataset grains, metrics, chart types, and eight-tab layout are
unchanged. Management tables now expose occupant first names; logins remain in
the datasets.

The native filter panel is intentionally limited to:

1. Workday;
2. Governorate;
3. District;
4. Operational Supervisor; and
5. Team.

District cascades from Governorate. Team cascades from Operational Supervisor
and maps to the role-appropriate reporting, field, or submitting team column in
each compatible dataset. The enhanced metadata validator passed the exact five
filters, target matrix, cascades, all-chart cross-filter coverage, owners,
dataset metadata, chart identities/types, and absence of dashboard markdown.

## Manual Refresh And Progress Snapshot

The timer remains parked. The manual repository refresh completed all six
metric projections and the supporting identity dimension sequentially.
[`17_report_lsm_campaign_progress.sql`](../scripts/17_report_lsm_campaign_progress.sql) then reported:

- Day 1 field work: 1,381 submissions, 79 of 87 reporting teams, 1,253 daily
  targets, and 13.97% cumulative snapshot progress;
- Day 2 field work at the checkpoint: 484 submissions, 38 of 87 reporting
  teams, 450 daily targets, and 18.98% cumulative snapshot progress;
- Day 1 supervision coverage: 73 of 87 managed teams;
- Day 2 supervision coverage at the checkpoint: 10 of 87 managed teams; and
- no Day 2 larvicide movement submission yet at the checkpoint.

These are operational selected-workday results at the checkpoint, not final
day totals or performance grades. Late submissions remain visible on the next
manual refresh.
