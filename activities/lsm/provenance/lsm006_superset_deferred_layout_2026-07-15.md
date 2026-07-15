# LSM 2026 Superset Deferred Layout

Date: 2026-07-15

Status: native deferred tabs deployed and metadata acceptance passed; browser
evidence routed to exact serving-projection stabilization

## Saved Layout

Unpublished dashboard `194`, `LSM July 2026 - Daily Operations`, now contains
one native Superset `TABS` component with eight ordered tabs:

1. Freshness And Readiness;
2. Daily Observed Operations;
3. Field Progress And Pace;
4. Supervision And Direct-Field Reconciliation;
5. Larvicide Reporting — reported quantities, not inventory balance;
6. Entomology;
7. Team And Supervisor Progress For Feedback; and
8. Data Quality And Lineage.

All 24 existing charts appear exactly once under their owning tab. The same
chart IDs, chart types, datasets, measures, dimensions, and descriptions were
retained. All 18 native filters retain their compatible chart scope and now
also carry the matching tab scope. The dashboard grid contains no markdown,
manual, note, instruction, banner, or placeholder component.

## Target Acceptance

The tracked metadata-only validator passed ownership, dataset metadata,
reusable metrics, chart identity/type/dataset, exact tab order, per-tab chart
membership, filter chart/tab scope, and unpublished status. Live dataset counts
remained deliberately disabled, so validation did not add a datasource query
fan-out.

After deployment PostgreSQL remained active/running with a successful service
result and approximately 636 MiB current memory. No PostgreSQL or Superset
resource, timeout, cache, async-query, or secret setting changed.

The source-date filter mapping and Q02 overwrite-save are external registry
handoffs only. The first browser run proved inactive-tab deferral but exposed
slow individual calculation views and native-filter option queries. The next
checkpoint owns the resulting exact six-surface materialization and repeat
browser acceptance.
