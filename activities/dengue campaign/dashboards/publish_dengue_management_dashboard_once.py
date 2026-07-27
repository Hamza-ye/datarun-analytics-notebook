"""Publish the fully validated dengue management dashboard once.

The default execution is a read-only preflight. Apply with:

DENGUE_MANAGEMENT_DASHBOARD_PUBLISH=1
"""

import os
from datetime import datetime

from superset.app import create_app


APPLY = os.environ.get("DENGUE_MANAGEMENT_DASHBOARD_PUBLISH") == "1"
DASHBOARD_ID = 202
DASHBOARD_TITLE = "غرفة عمليات مكافحة الضنك - الجوف 2026"
DASHBOARD_SLUG = "dengue-aljawf-2026-operations"
EXPECTED_CHART_IDS = set(range(782, 800))


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_ID} not found")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
        or {chart.id for chart in dashboard.slices}
        != EXPECTED_CHART_IDS
    ):
        raise SystemExit("Dengue dashboard boundary changed")
    if any(not chart.query_context for chart in dashboard.slices):
        raise SystemExit("A dengue chart lacks its validated query context")
    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Required owner admin does not exist")

    if dashboard.published:
        db.session.rollback()
        print(
            f"already_published|dashboard={dashboard.id}|"
            f"slug={dashboard.slug}|charts={len(dashboard.slices)}"
        )
        raise SystemExit(0)

    if not APPLY:
        db.session.rollback()
        print(
            f"preflight_ok|dashboard={dashboard.id}|"
            f"slug={dashboard.slug}|charts={len(dashboard.slices)}|"
            "published=false"
        )
        raise SystemExit(0)

    dashboard.published = True
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.commit()
    print(
        f"published|dashboard={dashboard.id}|slug={dashboard.slug}|"
        f"charts={len(dashboard.slices)}"
    )
