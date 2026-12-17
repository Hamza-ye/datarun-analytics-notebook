# Surveillance Naming Convention

Status: accepted for new work; compatibility-deferred for legacy names.

This contract defines naming rules for surveillance SQL, BI-facing surfaces, QA
surfaces, and documentation. Names are part of the contract: they should tell
future work which layer owns a surface and what a column means.

## Reserved Terms

Follow the upstream naming rule in
[`upstream/REFERENCE_LIST_LAYERING_CONTRACT.md`](../../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md):

- Use `canonical` only for platform canonical-projection lineage or a
  source-faithful normalized row shape.
- Do not use `canonical` to mean settled business truth, accepted BI surface,
  or preferred interpretation.
- Prefer `source-normalized`, `analytical fact`, `surface`, `audit`, `QA`,
  `bridge`, and `metric` when those words describe the layer more precisely.

Current legacy compatibility exceptions:

- [`02_refresh_surveillance_canonical.sql`](../scripts/02_refresh_surveillance_canonical.sql)
- [`03_check_surveillance_canonical.sql`](../scripts/03_check_surveillance_canonical.sql)
- [`refresh_surveillance_canonical.sh`](../refresh_surveillance_canonical.sh)
- [`CANONICAL_LAYER_GUIDE.md`](../CANONICAL_LAYER_GUIDE.md)

These names are compatibility-retained. New docs and operational use should
prefer:

- [`refresh_surveillance_surfaces.sh`](../refresh_surveillance_surfaces.sh)
- [`SURVEILLANCE_LAYER_GUIDE.md`](../SURVEILLANCE_LAYER_GUIDE.md)

Rename the remaining compatibility exceptions only in a dedicated compatibility
migration that updates SQL comments, docs, scripts, Superset references, and
downstream jobs together.

## Dimension Column Convention

For BI-facing and analytical surfaces in `surveillance`, use these stable
dimension names whenever the semantics are the same:

| dimension | preferred column | notes |
| --- | --- | --- |
| governorate display label | `governorate_name` | Use NMCP mapped labels for mapped districts. |
| district display label | `district_name` | Use NMCP mapped labels for mapped districts. |
| district code used by surveillance facts | `district_code` | Use the NMCP district code where mapped; unresolved rows use explicit unresolved codes/status. |
| health facility code used by surveillance facts | `hf_code` | Synthetic unresolved HF keys are allowed only with status fields. |
| health facility display label | `hf_name` | Use dimension label where mapped, source label only for unresolved synthetic HF. |
| period grain type | `period_type` | `M` for monthly source rows, `W` for weekly source rows. |
| calendar year | `year` | Integer year. |
| generic period number | `period_number` | Preferred for alert/status surfaces where both month and week semantics may appear. |
| inherited source period field | `week` | Retained in period facts for compatibility; stores month number for monthly rows and week number for weekly rows. |

Legacy compatibility:

- `gov_name` remains on some HF-level surfaces for existing consumers.
- New BI datasets should use `governorate_name`.
- While both columns exist, checks must enforce `gov_name = governorate_name`.

## Source And Audit Column Convention

Raw source fields belong in `surveillance_audit` QA surfaces, not default BI
filters.

Use explicit source prefixes for source-specific codes and labels:

| source meaning | preferred audit column |
| --- | --- |
| post source district code | `source_dis_code` |
| post source district name | `source_dis_name` |
| post source governorate code | `source_gov_code` |
| post source governorate name | `source_gov_name` |
| post source HF code | `source_hf_code` |
| post source HF name | `source_hf_name` |

Internal bridge columns may retain source-specific spellings such as `dis_code`
or `gov_name_post` when they mirror a source table, but public QA summaries
should expose the `source_*` aliases.

## Resolution Status Columns

Use explicit status fields instead of overloading labels:

| status column | allowed values |
| --- | --- |
| `district_mapping_status` | `mapped`, `unresolved_district_code`, `blank_source_district_code` |
| `hf_mapping_status` | `mapped`, `unresolved_hf_code`, `blank_source_hf_code` |
| `district_source_name_status` | `source_name_matches_mapping`, `source_name_variant`, `NULL` |

For unresolved district rows:

- Keep additive case counts.
- Use neutral BI labels:
  - `district_name = 'Unresolved source district'`
  - `governorate_name = 'Unresolved source governorate'`
- Put raw post names and codes only in QA/audit surfaces.
- Mark district-rate and district-EPI denominator logic as not eligible through
  quality/status fields.

## Compatibility Rule

Do not rename a live BI-facing column or script unless the same pass updates:

- build SQL,
- check SQL,
- docs and contracts,
- refresh scripts,
- Superset datasets/charts or compatibility aliases,
- provenance/decision notes for why the rename is safe.

For low-risk improvements, prefer adding a checked compatibility alias first,
then retire the old name in a later migration.
