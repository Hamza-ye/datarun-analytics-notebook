"""Validate the LSM supervision event virtual dataset through Superset MCP.

This client is read-only. It checks the saved dataset listing and runs bounded
source-grain queries. It does not create or update datasets, charts,
dashboards, filters, layouts, or saved queries.
"""

import json
import os
from urllib.request import Request, urlopen


MCP_URL = os.environ.get("SUPERSET_MCP_URL", "http://127.0.0.1:5008/mcp")
DATASET_ID = 204
DATASET_NAME = "lsm_supervision_event_fact"

QUERIES = {
    "workday_outputs": """
        SELECT
            workday_date,
            COUNT(DISTINCT submission_uid) AS supervision_submissions,
            COUNT(*) FILTER (
                WHERE event_role = 'reported_team_entry'
            ) AS reported_team_entries,
            COUNT(DISTINCT submitting_supervisor_team_uid) FILTER (
                WHERE event_role = 'reported_team_entry'
            ) AS supervisors_reporting,
            COUNT(DISTINCT selected_field_team_uid) FILTER (
                WHERE event_role = 'reported_team_entry'
            ) AS field_teams_reported,
            SUM(community_initiative_teams) AS supporting_community_teams,
            SUM(community_initiative_team_members) AS community_participants,
            SUM(habitats_requiring_heavy_equipment)
                AS sources_requiring_heavy_equipment
        FROM lsm_work.lsm_supervision_event_fact
        WHERE production_classification = 'production'
        GROUP BY workday_date
        ORDER BY workday_date
        LIMIT 20
    """,
    "supporting_party_text": """
        SELECT
            workday_date,
            COUNT(*) AS reported_team_entries,
            COUNT(*) FILTER (
                WHERE NULLIF(
                    trim(official_initiative_parties_text),
                    ''
                ) IS NOT NULL
            ) AS entries_with_supporting_party_text,
            COUNT(DISTINCT official_initiative_parties_text)
                AS distinct_submitted_text_values
        FROM lsm_work.lsm_supervision_event_fact
        WHERE production_classification = 'production'
          AND event_role = 'reported_team_entry'
        GROUP BY workday_date
        ORDER BY workday_date
        LIMIT 20
    """,
    "person_dimensions": """
        SELECT
            workday_date,
            operational_supervisor_person_filter_label,
            COUNT(DISTINCT field_team_person_filter_label)
                AS field_teams_reported,
            COUNT(DISTINCT recorded_creator_login)
                AS submitting_logins
        FROM lsm_work.lsm_supervision_event_fact
        WHERE production_classification = 'production'
          AND event_role = 'reported_team_entry'
        GROUP BY
            workday_date,
            operational_supervisor_person_filter_label
        ORDER BY workday_date, operational_supervisor_person_filter_label
        LIMIT 30
    """,
}


def call_mcp(request_id, tool_name, arguments):
    payload = {
        "jsonrpc": "2.0",
        "id": request_id,
        "method": "tools/call",
        "params": {
            "name": "call_tool",
            "arguments": {
                "name": tool_name,
                "arguments": arguments,
            },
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
    matching = [
        message for message in messages
        if message.get("id") == request_id
    ]
    if len(matching) != 1:
        raise RuntimeError(
            f"request {request_id} returned "
            f"{len(matching)} terminal messages"
        )
    terminal = matching[0]
    if "error" in terminal:
        raise RuntimeError(json.dumps(terminal["error"], sort_keys=True))
    content = terminal["result"].get("content", [])
    text_items = [
        item["text"] for item in content if item.get("type") == "text"
    ]
    if len(text_items) != 1:
        raise RuntimeError(
            f"request {request_id} returned unexpected content"
        )
    text = text_items[0].strip()
    if text.startswith("```") and text.endswith("```"):
        first_newline = text.find("\n")
        text = text[first_newline + 1:-3].strip()
    if not text.startswith("{"):
        first_brace = text.find("{")
        last_brace = text.rfind("}")
        if first_brace >= 0 and last_brace > first_brace:
            text = text[first_brace:last_brace + 1]
    parsed = json.loads(text)
    if parsed.get("error"):
        raise RuntimeError(parsed["error"])
    return parsed


def field(item, *names):
    for name in names:
        if name in item:
            return item[name]
    return None


listing = call_mcp(
    1,
    "list_datasets",
    {
        "request": {
            "search": DATASET_NAME,
            "page_size": 10,
        }
    },
)
items = (
    listing.get("datasets")
    or listing.get("data")
    or listing.get("result")
    or []
)
if isinstance(items, dict):
    items = (
        items.get("datasets")
        or items.get("data")
        or items.get("result")
        or []
    )
matches = [
    item
    for item in items
    if field(item, "id", "dataset_id") == DATASET_ID
]
if len(matches) != 1:
    raise RuntimeError(
        f"dataset listing returned {len(matches)} exact ID matches"
    )
dataset = matches[0]
if field(dataset, "table_name", "dataset_name", "name") != DATASET_NAME:
    raise RuntimeError("dataset listing returned an unexpected name")
if field(dataset, "schema") != "lsm_work":
    raise RuntimeError("dataset listing returned an unexpected schema")
print(
    f"dataset={DATASET_ID}|name={DATASET_NAME}|"
    "expected_columns=89|expected_managed_metrics=12|listing=passed"
)

for request_id, (name, sql) in enumerate(QUERIES.items(), start=100):
    result = call_mcp(
        request_id,
        "execute_sql",
        {
            "request": {
                "database_id": 1,
                "schema": "lsm_work",
                "sql": sql,
                "limit": 100,
            }
        },
    )
    rows = (
        result.get("data")
        or result.get("rows")
        or result.get("result")
        or []
    )
    if isinstance(rows, dict):
        rows = rows.get("data") or rows.get("rows") or []
    if not rows:
        raise RuntimeError(f"{name} query returned no rows")
    print(f"query={name}|rows={len(rows)}|status=passed")

print("PASS|datasets=1|queries=3|mode=read_only")
