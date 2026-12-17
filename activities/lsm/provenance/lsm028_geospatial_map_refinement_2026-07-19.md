# LSM Geospatial Map Refinement Acceptance

Date: 2026-07-19

## Accepted boundary

This slice refined only Superset virtual dataset `205` metadata and draft
charts `728` and `729`. It did not change:

- the virtual SQL or any physical database surface;
- map chart `727`;
- a dashboard, native filter, layout, publication state, or attachment; or
- target-location coordinate semantics.

Coordinates continue to locate the campaign target village/location, not an
individual breeding source or intervention.

## Potential large-source review

Dataset `205` now owns the calculated, filterable
`large_source_screening_category`. It classifies one size-applicable
inspection from the submitted categorical bands:

| category | rule | mapped inspections |
| --- | --- | ---: |
| `Multiple large dimensions` | at least two of length greater than 10 m, width greater than 10 m, and depth greater than 2 m | 41 |
| `Large footprint` | highest length or width band after the first class | 195 |
| `Deep source` | highest depth band after the first two classes | 162 |
| `No large dimension` | none of those highest bands | 4,553 |

The four classes are mutually exclusive and conserve all 4,951 mapped
size-applicable inspections. Exact submitted length, width, and depth bands
remain in the chart tooltip.

The category is an operational review screen. It is not an exact area or
volume and does not confirm that a wheel loader or other heavy equipment is
required. Supervisor-reported heavy-equipment needs remain separate
team/Workday evidence without a target coordinate.

Chart `728` is now:

```text
LM02 · Potential Large-Source Review By Target Location
```

It remains a categorical Deck.gl Scatter map. Its saved query returns 3,298
coordinate/category/tooltip groups.

## Breeding-source concentration

Chart `729` remains a flat Deck.gl Hex map. Its cell radius is 5,000 metres,
which provides an operational concentration view at campaign scale. The
Breeding Source Type column was removed from the aggregated-cell tooltip,
eliminating the high-cardinality warning. It remains a filter dimension for
selecting one or a small group of source types.

The saved query returns 2,556 coordinate groups. The chart remains
non-extruded and does not substitute bubbles for the concentration cells.

## Acceptance

The guarded dry run, remote save, post-save replay, and complete map-creator
replay passed:

- all four screening categories were populated and conserved;
- chart `728` returned 3,298 saved-query rows;
- chart `729` returned 2,556 saved-query rows;
- unchanged chart `727` returned 3,393 saved-query rows;
- all three charts remained draft/unattached and receive-only; and
- every existing dashboard fingerprint remained unchanged.

The 5-km Hex radius follows Deck.gl's metre-based `HexagonLayer.radius`
contract. The review-screen wording follows the LSM contract's requirement
not to turn submitted categorical dimensions into an unsupported equipment
decision.

## Replay

Install only the field-map calculated metadata:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- \
  env LSM_SUPERSET_DATABASE_ID=1 LSM_GEOSPATIAL_FIELD_ONLY=1 python -" \
  < activities/lsm/dashboards/install_lsm_geospatial_datasets.py
```

The one-time guarded chart update defaults to a dry run. Set the explicit
apply variable only for the accepted old chart state:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- \
  env LSM_GEOSPATIAL_MAP_REFINEMENT_APPLY=1 python -" \
  < activities/lsm/dashboards/refine_lsm_geospatial_maps_once.py
```

After application, run the same script without the apply variable and replay
[`create_lsm_geospatial_charts_once.py`](../dashboards/create_lsm_geospatial_charts_once.py) to validate the saved final state.
