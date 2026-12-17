# Surveillance Alerts Dashboard V2 Cache Performance

Date: 2026-07-07

Scope: production Superset dataset `164`
(`surveillance_malaria_hf_period_dashboard_v2`) and dashboard `186`
(`Surveillance Alerts Dashboard V2`).

## Decision

Dataset `164` now reads from:

```sql
SELECT * FROM surveillance.malaria_hf_period_dashboard_v2_cache
```

The cache is built by:

- [`19_build_malaria_hf_period_dashboard_v2_cache.sql`](../scripts/19_build_malaria_hf_period_dashboard_v2_cache.sql)
- [`20_check_malaria_hf_period_dashboard_v2_cache.sql`](../scripts/20_check_malaria_hf_period_dashboard_v2_cache.sql)
- [`refresh_surveillance_surfaces.sh`](../refresh_surveillance_surfaces.sh)

This is a presentation/performance surface only. The accepted analytical inputs
remain `surveillance.malaria_hf_period_fact` and
`surveillance.malaria_hf_period_alert_signal`.

## Validation

Live database validation after build:

| check | result |
| --- | --- |
| cache rows | `589750` |
| HF-period fact rows | `589750` |
| duplicate cache grain rows | `0` |
| cache rows without alert signal | `0` |
| `dashboard_default_included` column | absent |
| reported-burden rows | `304931` |
| denominator-metric rows | `188561` |
| latest-current-week rows | `2220` |

Superset metadata validation:

| item | result |
| --- | --- |
| dataset `164` SQL | `SELECT * FROM surveillance.malaria_hf_period_dashboard_v2_cache` |
| dataset columns | `48` |
| dataset metrics | `21` at cache migration; later `24` after action-triage metrics were added |
| checked dashboard chart IDs | `496`, `497`, `498`, `499`, `500`, `502`, `503`, `504`, `505`, `506`, `525` |
| stale `dashboard_default_included` references | none found |

## Timing Profile

Representative direct SQL timings after switching to the cache:

| dashboard query shape | old virtual join timing | cache timing |
| --- | ---: | ---: |
| latest-week incidence KPI | `~6.67s` | `3.432ms` |
| latest-week governorate table | `~6.69s` | `2.824ms` |
| latest-week district table | `~6.59s` | `3.016ms` |
| incidence + weighted threshold trend | `~3.31s` | `400.182ms` |
| QA status table | `~3.20s` | `217.292ms` |

These timings measure PostgreSQL execution time for representative chart SQL,
not browser rendering or Superset network overhead. They show the prior
bottleneck was the Superset virtual dataset join/latest-week calculation.

## Operating Rule

After upstream source data, dimensions, denominator tables, facts, or alert
signals change, run the normal refresh wrapper:

```bash
activities/surveillance/refresh_surveillance_surfaces.sh
```

Do not recreate the previous heavy virtual join in Superset. If Dashboard V2
needs more fields, add them deliberately to the cache build/check pair and then
refresh Superset dataset metadata.
