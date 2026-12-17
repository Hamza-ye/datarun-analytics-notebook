# LSM Target-Location Map Acceptance

Date: 2026-07-19

## Accepted boundary

This slice added a reusable organization-unit point companion and three LSM
map assets. Coordinates identify the campaign target village/location. They do
not identify the physical position of an individual breeding source or
intervention.

```text
dims.m_villages_locations
  + ref_core.platform_org_unit
  -> ref_core.platform_org_unit_point

lsm_work.lsm_field_event_fact
  + ref_core.platform_org_unit_point
  -> Superset virtual dataset 205

lsm_work.lsm_field_intervention_selection
  + ref_core.platform_org_unit_point
  -> Superset virtual dataset 206
```

No physical LSM map table, dashboard attachment, native filter, dashboard
layout, or existing chart was added or changed.

## Data acceptance

- `ref_core.platform_org_unit_point`: 107,642 unique organization-unit points.
- Current production inspection events: 5,839.
- Mapped production inspection events: 5,838 across 2,565 target locations.
- Current complete size-band inspection events: 4,952.
- Mapped complete size-band inspection events: 4,951.
- Current intervention selections: 5,382; all 5,382 map.
- LSM target-coordinate coverage remains 8,968 of 8,971 unique target
  locations.

The single currently unmapped observed location is excluded from map rendering
only. It remains present in the exact LSM field fact and all non-map analytics.

## Superset acceptance

| asset | ID | grain/presentation | saved query rows |
| --- | ---: | --- | ---: |
| `lsm_field_observation_location_map` | 205 | one mapped production inspection | n/a |
| `lsm_intervention_location_map` | 206 | one mapped inspection/intervention selection | n/a |
| `LM01 · Intervention Types By Target Location` | 727 | categorical Deck.gl Scatter | 3,393 |
| `LM02 · Submitted Breeding-Source Size Bands By Target Location` | 728 | categorical Deck.gl Scatter | 3,298 |
| `LM03 · Breeding-Source-Type Concentration Across Target Locations` | 729 | flat Deck.gl Hex | 3,351 |

All three saved query contexts execute. The charts are owned, unattached, and
configured as cross-filter receivers rather than emitters. Existing dashboard
fingerprints remained unchanged during the dry run, save, and post-save check.

The size map uses the submitted length band for color and retains submitted
width and depth as tooltip/filter dimensions. It does not derive area, volume,
or a large-source category. The concentration map uses distinct inspection
count as its weight and is intended to be explored with Breeding Source Type
filtering.

## Base map

The configured Yemen tile endpoint returned an expired-certificate failure
during acceptance. The three draft charts therefore use Superset's built-in
OpenStreetMap tile URL. External DNS from the automation environment was
temporarily unavailable after the switch, so browser tile rendering remains
the only visual-review item; query and saved-chart acceptance are complete.

## Replay and validation

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- \
  env LSM_SUPERSET_DATABASE_ID=1 python -" \
  < activities/lsm/dashboards/install_lsm_geospatial_datasets.py

ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < activities/lsm/dashboards/create_lsm_geospatial_charts_once.py
```

The chart creator validates existing accepted charts on replay and does not
change dashboards. The one-time base-map repair is retained separately in
[`repair_lsm_geospatial_base_map_once.py`](../dashboards/repair_lsm_geospatial_base_map_once.py).
