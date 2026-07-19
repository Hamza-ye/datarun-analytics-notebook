# LSM Geospatial Screening Companion Acceptance

Date: 2026-07-20

## Accepted boundary

This slice updated only Superset calculated metadata on virtual dataset `205`
and created two unattached charts:

| chart | ID | presentation |
| --- | ---: | --- |
| `LM04 · Potential Large-Source Screening Guide And Counts` | 734 | four-row bilingual aggregate table |
| `LM05 · Potential Large-Source Inspection Share` | 735 | inspection-only donut |

It did not change the dataset's virtual SQL, a physical database surface, an
existing chart, or a dashboard.

## Bilingual scalar metadata

Dataset `205` retains the English
`large_source_screening_category` and adds:

```text
large_source_screening_category_ar
large_source_screening_rule_en
large_source_screening_rule_ar
```

Scalar calculated columns were used instead of JSON so Superset can group,
filter, display, and export the values directly. English and Arabic categories
are groupable/filterable. The explanation columns are groupable for the table
and are not exposed as redundant filters.

## Accepted values

| English category | Arabic category | mapped inspections | distinct mapped locations |
| --- | --- | ---: | ---: |
| `Multiple large dimensions` | `أكثر من بُعد كبير` | 41 | 39 |
| `Large footprint` | `طول أو عرض كبير` | 195 | 157 |
| `Deep source` | `مصدر عميق` | 162 | 73 |
| `No large dimension` | `لا توجد أبعاد كبيرة` | 4,553 | 2,206 |

The mutually exclusive inspection counts conserve all 4,951 mapped
size-applicable inspections. Distinct target-location counts are intentionally
not summed because one location can contain inspections from more than one
category.

The map population contains 195 mapped `Large footprint` inspections at 157
locations. The complete non-map field fact previously contained one additional
inspection whose target lacked coordinates; the companion counts therefore
match LM02 rather than the non-map total.

## Presentation and interaction

LM04 shows both languages, both concise rules, inspection counts, and distinct
target-location counts. Totals are disabled to avoid an invalid sum of
overlapping location counts.

LM05 groups only the mutually exclusive English category and uses mapped
size-applicable inspection count. Labels show category, count, and percentage.
The donut does not use location counts.

Both charts:

- are compatible native-filter recipients once attached and included in scope;
- emit the scalar screening category as a safe cross-filter; and
- remain draft/unattached for reviewed placement.

The saved category filter reduced each companion to one row. LM02 and LM03
also executed with the same `No large dimension` category and Workday `1`
filters, returning 731 and 519 query rows respectively. Workday, Workday Date,
Governorate, District, Operational Supervisor, Team, Target Location, and
Breeding Source Type remain checked filterable dimensions. Every dashboard
fingerprint remained unchanged.

## Superset chart contract

The implementation follows the installed Superset 6.1 chart definitions:

- the Table aggregate query groups scalar dimensions and uses stored metrics
  without pagination or totals;
- the Pie query uses one group and one metric plus Superset's contribution
  post-processing;
- donut shape, outer labels, count/percentage labels, and categorical
  cross-filtering use supported controls.

Primary references:

- [Superset 6.1 Table query builder](https://github.com/apache/superset/blob/6.1.0/superset-frontend/plugins/plugin-chart-table/src/buildQuery.ts)
- [Superset 6.1 Pie controls](https://github.com/apache/superset/blob/6.1.0/superset-frontend/plugins/plugin-chart-echarts/src/Pie/controlPanel.tsx)
- [Superset 6.1 Pie query builder](https://github.com/apache/superset/blob/6.1.0/superset-frontend/plugins/plugin-chart-echarts/src/Pie/buildQuery.ts)

## Replay

Install only dataset `205` calculated metadata:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- \
  env LSM_SUPERSET_DATABASE_ID=1 LSM_GEOSPATIAL_FIELD_ONLY=1 python -" \
  < activities/lsm/dashboards/install_lsm_geospatial_datasets.py
```

The chart creator defaults to a dry run. Create the companions once with:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- \
  env LSM_GEOSPATIAL_SCREENING_COMPANIONS_APPLY=1 python -" \
  < activities/lsm/dashboards/create_lsm_geospatial_screening_companions_once.py
```

Replay the creator without the apply variable to validate the saved charts,
filter paths, attachment state, and dashboard isolation.
