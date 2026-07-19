# LSM Field Context And Assignment/Workday Acceptance

Date: 2026-07-19

Status: remote Step 21 accepted

## Result

The corrected field-management path is live on remote `datarun_meta`:

```text
canonical submissions, events, and tall values
-> lsm_work.lsm_field_event_fact
-> lsm_work.lsm_field_intervention_selection
-> lsm_work.lsm_village_workday_status
-> virtual Superset datasets 200–202
```

No additional database fact or presentation view was created.

## Database Acceptance

The dynamic target-list refresh completed separately from the field-data
refresh in 16.7 seconds. Current eligibility reconciled to 9,113 assignment
memberships over 8,971 distinct target organization-unit UIDs; the fixed
Campaign Start list remains 8,971 assignments and locations.

The field fact accepted:

- 10,288 events across 5,583 submissions with events;
- exact root/inspection role conservation;
- the mandatory source-presence answer repeated from each root onto its child
  inspections;
- 172 currently observed production roots reporting sources without an
  inspection, represented by the one analytics-useful flag;
- Arabic breeding-source labels from option metadata; and
- no canonical-value JSON duplicate or generic audit columns.

One newly synced submission without its event/tall rows remained normal
Airbyte eventual consistency and was not fabricated into the fact.

The assignment/Workday surface accepted 54,678 rows:

```text
9,113 current eligible assignments x 6 configured Workdays
```

All 19 checks passed. Assignment reporting, target-level distinct reach,
repeated submissions, target membership, planned versus selected Workday,
units, and ratio inputs conserved their declared sources.

The intervention bridge accepted 4,324 inspection/selected-option rows with
zero duplicate keys or unresolved options. All field, target, intervention,
three-source, and chart-rebase checks passed.

## Superset Acceptance

Datasets 200–202 retain their IDs and are now virtual:

| ID | dataset | SQL | columns | metrics |
| ---: | --- | --- | ---: | ---: |
| 200 | `lsm_field_event_fact` | `SELECT * FROM lsm_work.lsm_field_event_fact` | 135 | 26 |
| 201 | `lsm_village_workday_status` | `SELECT * FROM lsm_work.lsm_village_workday_status` | 74 | 39 |
| 202 | `lsm_field_intervention_selection` | `SELECT * FROM lsm_work.lsm_field_intervention_selection` | 57 | 2 |

All columns and saved metrics have descriptions. Location measures count
distinct target UID, responsibility measures name and count their own entity,
ratios are ratios of sums, and product units remain separate. The vague
built-in `Count` metric is absent.

All 47 saved queries over these datasets executed sequentially after the
conversion, including the user's charts 714–719 and the two new summaries.
Individual query times were approximately 43–928 ms. No pre-existing chart
needed a schema-repair mutation.

Chart 719, `USER03 · Target List reporting status`, remains technically
executable but is not a valid all-Workday status pie: a target can occupy more
than one assignment/Workday status, so its slices are not mutually exclusive
without one selected Workday or another explicit as-of rule. It was left
unchanged for the user's presentation decision.

Two unattached summaries were created:

| ID | title | accepted grain |
| ---: | --- | --- |
| 720 | `TL01 · Target Location Summary` | one row per target UID |
| 721 | `AR01 · Assignment Responsibility Summary` | one row per assignment UID |

The final grouping check returned 8,971 rows for 8,971 target UIDs and 9,113
rows for 9,113 assignment UIDs. Both saved queries and bounded CSV export
requests passed. Neither chart was added to a dashboard.

Dashboard layout, metadata, filters, ownership, publication state, and chart
membership remained unchanged. Final fingerprints were:

```text
194  7c4fab6d8b44b23b03f3b3766228e72a53c8472e021e3c96d50eb0bc9bd9c33f
195  a4a8faf51bb6b85fe5b1030615f531dcd012d0a859bf714fa945d10e89f5681a
197  490ecb9cd3f7cf87fc4eb9cc22982e50c4f308d5e1e522ace4b903f5d852ba74
```

These fingerprints cover dashboard-owned state and chart membership. The user
continued to own chart selection and presentation changes.

## Operational Handoff

The standalone
[assignment/Workday usage guide](../LSM_VILLAGE_WORKDAY_STATUS_USAGE_GUIDE.md)
explains safe grouping and metric use. The target-list refresh remains a
separate configuration-time operation. The campaign data refresh remains the
manual repository-owned sequence in the
[operations guide](../operations/README.md).

Replay and validation:

- [dataset installer](../dashboards/install_lsm_field_management_datasets.py);
- [metadata validator](../dashboards/validate_lsm_field_management_metadata.py);
- [sequential chart-query validator](../dashboards/validate_lsm_field_management_chart_queries.py);
- [drill-chart creator](../dashboards/create_lsm_field_management_drill_charts_once.py); and
- [Superset asset inspector](../dashboards/inspect_lsm_field_management_superset_assets.py).
