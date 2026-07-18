# LSM Campaign Performance Dashboard

Date: 2026-07-18

Status: remote Step 20 accepted; user review and publication pending

## Result

Superset dashboard 197,
`LSM July 2026 - Campaign Performance`, is available at:

```text
https://analytics.nmcpye.org/superset/dashboard/lsm-july-2026-campaign-performance/
```

It is unpublished and owned by `admin` and `adel`. It contains three deferred
tabs:

1. `Campaign Brief`;
2. `Responsibility`; and
3. `Risk And Action`.

The five horizontal native filters are Workday, Operational Supervisor, Team,
Governorate, and District. Team cascades from Operational Supervisor; District
cascades from Governorate. All filters target their conformed columns on the
three physical datasets.

## Live Asset Boundary

The dashboard uses only:

| dataset ID | physical source |
| ---: | --- |
| 200 | `lsm_work.lsm_field_event_fact` |
| 201 | `lsm_work.lsm_village_workday_status` |
| 202 | `lsm_work.lsm_field_intervention_selection` |

It created isolated charts 696–711 with stable stored names prefixed by their
codes CP01–CP06, RS01–RS06, and RA01–RA04. The dashboard layout retains the
clean management-facing titles.

No SQL table, view, virtual dataset, calculated ratio, or duplicate metric
source was introduced. Simple calculations remain curated Superset dataset
metrics. No chart uses supervisor-form evidence.

## Acceptance

The repository validator passed:

- one unpublished dashboard with both owners;
- sixteen persisted native query contexts;
- exact chart types, sources, metrics, axes, formats, and fixed filters;
- three deferred tabs and no Markdown or custom CSS;
- one full-width, server-paginated target table with 100-row pages and a
  download limit covering all 53,826 target/workday rows;
- the exact five-filter order, mappings, independent cascades, and global
  compatible scopes;
- receive-only behavior for native Bubble and Heatmap charts;
- explicit mL and gram separation for field-applied products; and
- no new chart attached to dashboard 194.

All saved queries then executed sequentially through Superset's installed
chart-data command. Each chart completed successfully. The cached acceptance
pass took approximately 15–70 ms per chart; the uncached rollback profile took
approximately 160–660 ms per chart, including the target table's page and
row-count queries.

The protected dashboard fingerprint at final acceptance was:

```text
06b3a764298a563949229a102b4fe2249556896b79a9a1957fc7e6cb6d6f2f73
```

This digest covers dashboard 194's layout, metadata, and chart inventory. The
one-time creator also compared its complete dashboard/chart state before and
after composition and found it unchanged.

## Creation Note

The composed draft was persisted during the rollback query-validation pass
because Superset's chart-data command committed the shared application
session. The resulting dashboard and charts were exactly the intended
one-time assets and passed the full read-only validator, so they were retained
rather than deleted and recreated.

The creator was immediately corrected: it performs metadata composition only,
and saved-query execution now exists exclusively in the separate read-only
validator. The creator refuses dashboard 197 and every stable chart title, so
it cannot replay over later user polishing.

## Review Boundary

No named manual chart handoff remains: automation preserved every specified
presentation. Browser visual review may adjust chart height, spacing, legend
placement, or other presentation metadata without changing metric meaning.

Publication remains a user action after review. Repository automation must not
publish or replay this dashboard.

## Replay And Validation

- [implementation specification](../dashboards/LSM_2026_CAMPAIGN_PERFORMANCE_DASHBOARD_SPEC.md);
- [bounded source/query profile](../scripts/32_profile_lsm_campaign_performance_dashboard.sql);
- [one-time creator](../dashboards/create_lsm_campaign_performance_dashboard_once.py); and
- [read-only live validator](../dashboards/validate_lsm_campaign_performance_dashboard.py).
