"""Replace the expired Yemen tile endpoint on the three draft LSM maps.

The script changes only ``mapbox_style`` in chart params and saved form data
for LM01–LM03. It refuses attached charts and leaves all dashboards unchanged.
The default execution is a transactional dry run. Apply exactly once with:

LSM_GEOSPATIAL_BASE_MAP_REPAIR_APPLY=1
"""

import hashlib
import json
import os
from datetime import datetime

from superset.app import create_app


APPLY = os.environ.get("LSM_GEOSPATIAL_BASE_MAP_REPAIR_APPLY") == "1"

OLD_TILE_URL = (
    "tile://https://tiles.nmcpye.org/styles/"
    "yemen_vector/512/{z}/{x}/{y}.png"
)
NEW_TILE_URL = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"

CHARTS = {
    727: "LM01 · Intervention Types By Target Location",
    728: "LM02 · Submitted Breeding-Source Size Bands By Target Location",
    729: (
        "LM03 · Breeding-Source-Type Concentration Across Target Locations"
    ),
}


def digest(value):
    if isinstance(value, str):
        encoded = value.encode()
    else:
        encoded = json.dumps(
            value, default=str, sort_keys=True
        ).encode()
    return hashlib.sha256(encoded).hexdigest()


def dashboard_state(dashboards):
    return {
        dashboard.id: digest(
            {
                "title": dashboard.dashboard_title,
                "published": dashboard.published,
                "position_json": dashboard.position_json,
                "json_metadata": dashboard.json_metadata,
                "chart_ids": sorted(
                    chart.id for chart in dashboard.slices
                ),
            }
        )
        for dashboard in dashboards
    }


app = create_app()

with app.app_context():
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dashboards = db.session.query(Dashboard).order_by(Dashboard.id).all()
    before = dashboard_state(dashboards)
    charts = {
        chart.id: chart
        for chart in db.session.query(Slice)
        .filter(Slice.id.in_(CHARTS))
        .order_by(Slice.id)
        .all()
    }
    if set(charts) != set(CHARTS):
        raise SystemExit(
            f"Expected chart IDs {sorted(CHARTS)}, found {sorted(charts)}"
        )

    observed_styles = {}
    for chart_id, expected_title in CHARTS.items():
        chart = charts[chart_id]
        if chart.slice_name != expected_title:
            raise SystemExit(
                f"Chart {chart_id} title changed: {chart.slice_name!r}"
            )
        if chart.dashboards:
            raise SystemExit(f"Chart {chart_id} is attached; refusing repair")
        if not chart.query_context:
            raise SystemExit(f"Chart {chart_id} has no saved query context")
        params = json.loads(chart.params)
        context = json.loads(chart.query_context)
        style = params.get("mapbox_style")
        context_style = context.get("form_data", {}).get("mapbox_style")
        if style != context_style:
            raise SystemExit(
                f"Chart {chart_id} saved base-map values disagree"
            )
        if style not in {OLD_TILE_URL, NEW_TILE_URL}:
            raise SystemExit(
                f"Chart {chart_id} has unexpected base map {style!r}"
            )
        observed_styles[chart_id] = style
        if style == OLD_TILE_URL:
            params["mapbox_style"] = NEW_TILE_URL
            context["form_data"]["mapbox_style"] = NEW_TILE_URL
            chart.params = json.dumps(
                params, ensure_ascii=False, sort_keys=True
            )
            chart.query_context = json.dumps(
                context, ensure_ascii=False, sort_keys=True
            )
            chart.changed_on = datetime.utcnow()

    after = dashboard_state(dashboards)
    if after != before:
        raise SystemExit("A dashboard changed during base-map repair")

    if not APPLY:
        db.session.rollback()
        print(
            "dry_run_ok|"
            f"styles={json.dumps(observed_styles, sort_keys=True)}|"
            f"replacement={NEW_TILE_URL}|dashboards_unchanged=true"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        "repaired|charts=727,728,729|"
        f"mapbox_style={NEW_TILE_URL}|dashboards_unchanged=true"
    )
