# Malaria Superset Inventory

Date: 2026-07-05
Status: inventory evidence, no Superset assets created or changed.

This note records the non-destructive Superset MCP inventory performed after
the accepted BI dashboard implementation brief was created.

Related implementation handoff:

- [malaria_bi_dashboard_implementation_brief_2026-07-05.md](malaria_bi_dashboard_implementation_brief_2026-07-05.md)

## MCP Access

The documented local MCP path was restored and checked:

- remote `superset-mcp` deployment: rolled out successfully.
- remote Kubernetes port-forward: started for `svc/superset-mcp` on port 5008.
- local SSH tunnel: started for `127.0.0.1:5008`.
- MCP health check: healthy.
- MCP service version: `6.1.0`.

## Database Inventory

`list_databases` returned:

| Superset database ID | database name | backend | SQL Lab |
| --- | --- | --- | --- |
| `1` | `datarun_meta` | `postgresql` | exposed |
| `2` | `datarun (METE HIVE)` | `iomete` | exposed |

Use database ID `1` for the surveillance virtual datasets in the dashboard
brief.

## Dataset Inventory

Search for the planned dataset prefix `surveillance_malaria` returned no
existing datasets.

Search for `malaria` returned 13 existing datasets, all outside the accepted
surveillance dashboard boundary. They are legacy, CHV/ICCM, stock, pivot, or
older analytics surfaces and should be treated as reference or migration inputs
only unless separately reviewed.

Observed examples include:

- `(911) AMD - Malaria Stock Status Across OUs`
- `mv_chv_malaria_data`
- `chv_malaria_data`
- `(101) MU- Indoor Ent. Surveillance`
- `(103 v2) MU- Outdoor LSM`
- `(401) MU- HF Supervision Physcian`
- `(402) MU- HF Supervision Laboratory`

Verdict: the planned four `surveillance_malaria_*` datasets can be created
without colliding with existing dataset names.

## Dashboard And Chart Inventory

Search for dashboards with `surveillance` returned:

| dashboard ID | title | standing |
| --- | --- | --- |
| `62` | `MU-interventions -outdoor Ent surveillance` | different-scope legacy/reference asset |
| `8` | `Surveillance (eIDEWS Synced Data)` | legacy/reference asset until separately inspected |

Search for dashboards with `malaria` returned an MCP internal error:

```text
err_1783212644
```

Search for charts with `malaria` returned 16 legacy/reference charts, including
confirmed malaria case charts, RDT/testing charts, ICCM malaria charts, and a
malaria stock status chart.

Search for charts with `surveillance` returned 10 charts, mostly entomological
surveillance charts and tables.

Verdict: build the urgent routine malaria dashboard as a new clean dashboard
from the accepted datasets, rather than mutating existing legacy dashboards
first. Existing assets may be inspected later as migration evidence, not design
authority.

## Superseded Next Superset-Safe Action

This action list is superseded. On 2026-07-07, the district hard-table
Superset datasets were removed and should not be recreated unless district
aggregation is reaccepted. The current Superset migration should use only the
active HF-level surveillance surfaces and the V2 presentation dataset.

Original action list:

- `surveillance_malaria_district_period_fact`
- `surveillance_malaria_hf_period_fact`
- `surveillance_malaria_district_year_fact`
- `surveillance_malaria_hf_year_fact`

No charts or dashboards should be saved until these datasets are created,
inspected, and their main time columns and metric definitions are verified.
