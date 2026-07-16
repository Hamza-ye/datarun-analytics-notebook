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

CHARTS = {
    621: "Supervisor And Direct Progress Comparison",
    635: "Campaign Snapshot Target Progress",
    636: "Snapshot Targets Reached",
    637: "Latest Workday Targets Worked",
    638: "Field Team Reporting Coverage",
    639: "Teams Covered By Supervisor Reports",
    640: "Hours Since Latest Progress Report",
    641: "Daily Output And Cumulative Progress",
    642: "Team Workday Output Heatmap",
    643: "Breeding Sources Inspected",
    644: "Positivity By Breeding Source",
    645: "Positive Source Response Coverage",
    646: "Positive Sources By Supervisor And Type",
    647: "Intervention Categories By Workday",
    648: "Field-Applied Temphos (mL)",
    649: "Field-Applied Growth Regulator (g)",
    650: "Reported Supply Movements - Grams",
    651: "Reported Supply Movements - mL",
}

ACCEPTED_EMPTY_CHARTS = {
    651: "No reported supply-movement rows currently normalize to millilitres",
}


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
    parsed = json.loads(text_items[0])
    if parsed.get("error"):
        raise RuntimeError(parsed["error"])
    return parsed


failures = []
for request_id, (chart_id, expected_title) in enumerate(CHARTS.items(), start=1):
    try:
        result = call_mcp(
            request_id,
            "get_chart_data",
            {
                "request": {
                    "identifier": chart_id,
                    "format": "json",
                    "limit": 50,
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

print(f"PASS|charts={len(CHARTS)}|mode=sequential")
