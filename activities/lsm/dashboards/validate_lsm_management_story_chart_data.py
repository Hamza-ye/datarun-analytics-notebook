"""Query the bounded LSM management-story charts sequentially through MCP.

Run this client on ``k8s-api.lab`` while its repository-owned Superset MCP
port-forward is available. It never opens or queries the whole dashboard and
does not mutate Superset assets. The compact output is suitable for comparing
chart execution with the checked SQL acceptance results.

The target charts have persisted native Superset query contexts. This check
therefore exercises their saved temporal, mixed-axis, heatmap, unit-filter, and
raw-table queries rather than MCP's generic aggregate fallback.
"""

import json
import os
import sys
from urllib.request import Request, urlopen


MCP_URL = os.environ.get("SUPERSET_MCP_URL", "http://127.0.0.1:5008/mcp")
SELECTED_CHART_IDS = {
    int(value)
    for value in os.environ.get("LSM_CHART_IDS", "").split(",")
    if value.strip()
}
CHART_DATA_LIMIT = int(os.environ.get("LSM_CHART_DATA_LIMIT", "10"))
if CHART_DATA_LIMIT < 1 or CHART_DATA_LIMIT > 50:
    raise SystemExit("LSM_CHART_DATA_LIMIT must be between 1 and 50")

CHARTS = {
    611: "Reporting Teams By Form And Workday",
    617: "Field Workload And Reported Outputs",
    621: "Supervisor Report And Field Team Progress",
    623: "Team Progress For Management Feedback",
    628: "Entomology Visits And Observations",
    635: "Campaign Locations Reached (%)",
    636: "Campaign Locations Reached",
    637: "Latest Workday Locations Reached",
    638: "Field Team Reporting Coverage",
    639: "Teams Covered By Supervisor Reports",
    640: "Hours Since Latest Progress Report",
    641: "Daily Locations Reached And Campaign Progress",
    642: "Locations Reached By Team And Workday",
    643: "Breeding Sources Inspected",
    644: "Positivity By Breeding Source",
    645: "Positive Sources With Intervention (%)",
    646: "Positive Sources By Supervisor And Type",
    647: "Intervention Types By Workday",
    648: "Field-Applied Temphos (mL)",
    649: "Field-Applied Growth Regulator (g)",
    661: "Larval Positivity Counts By Breeding Source",
    662: "Intervention Counts By Breeding Source",
    663: "Product-Applied Inspections By Workday",
    664: "Campaign Start Locations",
    665: "Campaign Locations Remaining",
    666: "Latest Operational Report Time",
    667: "Supervisor-Reported Breeding-Source Management",
    668: "Community Support Reported By Supervisor",
    669: "Tires Collected By Supervisor",
    670: "Breeding Sources By Length And Width",
    677: "Target Reporting Status By Workday",
    678: "Planned And Actual Workdays",
    679: "Target Reporting And Field Results",
}

ACCEPTED_EMPTY_CHARTS = {}


def call_mcp(request_id, tool_name, arguments):
    payload = {
        "jsonrpc": "2.0",
        "id": request_id,
        "method": "tools/call",
        "params": {
            "name": "call_tool",
            "arguments": {"name": tool_name, "arguments": arguments},
        },
    }
    request = Request(
        MCP_URL,
        data=json.dumps(payload).encode(),
        headers={
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
        },
    )
    with urlopen(request, timeout=120) as response:
        messages = []
        for raw_line in response:
            line = raw_line.decode().strip()
            if line.startswith("data: "):
                messages.append(json.loads(line[6:]))
    matching = [message for message in messages if message.get("id") == request_id]
    if len(matching) != 1:
        raise RuntimeError(
            f"request {request_id} returned {len(matching)} terminal messages"
        )
    terminal = matching[0]
    if "error" in terminal:
        raise RuntimeError(json.dumps(terminal["error"], sort_keys=True))
    content = terminal["result"].get("content", [])
    text_items = [item["text"] for item in content if item.get("type") == "text"]
    if len(text_items) != 1:
        raise RuntimeError(f"request {request_id} returned unexpected content")
    try:
        parsed = json.loads(text_items[0])
    except json.JSONDecodeError as exc:
        raise RuntimeError(
            f"non-JSON MCP result: {text_items[0][:500]!r}"
        ) from exc
    if parsed.get("error"):
        raise RuntimeError(parsed["error"])
    return parsed


failures = []
selected_charts = {
    chart_id: title
    for chart_id, title in CHARTS.items()
    if not SELECTED_CHART_IDS or chart_id in SELECTED_CHART_IDS
}
if SELECTED_CHART_IDS - set(selected_charts):
    raise SystemExit(
        f"Unknown requested chart IDs: {sorted(SELECTED_CHART_IDS-set(selected_charts))}"
    )

for request_id, (chart_id, expected_title) in enumerate(
    selected_charts.items(), start=1
):
    try:
        result = call_mcp(
            request_id,
            "get_chart_data",
            {
                "request": {
                    "identifier": chart_id,
                    "format": "json",
                    "limit": CHART_DATA_LIMIT,
                    "use_cache": False,
                }
            },
        )
        if result.get("chart_id") != chart_id:
            raise RuntimeError(f"wrong chart id {result.get('chart_id')}")
        if result.get("chart_name") != expected_title:
            raise RuntimeError(f"wrong chart title {result.get('chart_name')!r}")
        data = result.get("data") or []
        performance = result.get("performance") or {}
        summary = {
            "chart_id": chart_id,
            "title": expected_title,
            "type": result.get("chart_type"),
            "rows": result.get("row_count"),
            "columns": [column.get("name") for column in result.get("columns", [])],
            "query_duration_ms": performance.get("query_duration_ms"),
        }
        summary["sample"] = data[:2]
        print(json.dumps(summary, sort_keys=True))
    except Exception as exc:  # noqa: BLE001 - preserve per-chart continuation
        if chart_id in ACCEPTED_EMPTY_CHARTS and "No data available" in str(exc):
            print(
                json.dumps(
                    {
                        "chart_id": chart_id,
                        "title": expected_title,
                        "rows": 0,
                        "accepted_empty": ACCEPTED_EMPTY_CHARTS[chart_id],
                    },
                    sort_keys=True,
                )
            )
            continue
        failures.append((chart_id, str(exc)))
        print(
            json.dumps(
                {"chart_id": chart_id, "error": str(exc)}, sort_keys=True
            ),
            file=sys.stderr,
        )

if failures:
    raise SystemExit(f"{len(failures)} chart-data checks failed: {failures}")

print(f"PASS|charts={len(selected_charts)}|mode=sequential")
