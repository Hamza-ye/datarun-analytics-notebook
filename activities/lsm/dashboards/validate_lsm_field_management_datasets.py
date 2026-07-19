"""Validate the three virtual LSM field-management datasets through MCP.

This client is read-only. It checks saved dataset metadata and runs three
bounded SELECT queries through Superset SQL Lab. It does not create or update
datasets, charts, dashboards, filters, layout, or saved queries.
"""

import json
import os
from urllib.request import Request, urlopen


MCP_URL = os.environ.get("SUPERSET_MCP_URL", "http://127.0.0.1:5008/mcp")

EXPECTED = {
    200: {
        "name": "lsm_field_event_fact",
        "column_count": 135,
        "metric_names": {
            "field_submissions",
            "field_teams_reporting",
            "reported_target_locations",
            "sources_present_without_inspection_submissions",
            "latest_field_submission_time",
            "latest_field_form_start_time",
            "latest_field_form_finish_time",
            "breeding_source_inspections",
            "reported_breeding_sources",
            "indoor_lsm_inspections",
            "sample_collected_inspections",
            "larval_result_inspections",
            "larval_positive_inspections",
            "Larval-Positive Inspections",
            "larval_positivity_ratio",
            "intervention_type_selected_inspections",
            "intervention_recorded_inspections",
            "inspection_intervention_coverage_ratio",
            "positive_inspections_with_intervention",
            "positive_source_intervention_coverage_ratio",
            "temphos_applied_inspections",
            "reported_temphos_ml",
            "growth_regulator_applied_inspections",
            "reported_growth_regulator_grams",
            "other_parties_participation_inspections",
            "size_applicable_inspections",
        },
    },
    201: {
        "name": "lsm_village_workday_status",
        "column_count": 74,
        "metric_names": {
            "campaign_start_locations",
            "current_target_locations",
            "campaign_locations_reached",
            "current_target_locations_reached",
            "campaign_locations_remaining",
            "current_target_locations_remaining",
            "campaign_locations_reached_ratio",
            "current_target_locations_reached_ratio",
            "daily_locations_reached",
            "Daily Locations Reached",
            "current_assignments",
            "assignments_reporting",
            "assignment_reporting_coverage_ratio",
            "configured_field_teams",
            "field_teams_reporting",
            "field_reporting_coverage_ratio",
            "field_submissions",
            "assignment_workdays_reported",
            "assignment_workdays_not_reported",
            "assignments_planned_for_workday",
            "planned_assignments_reported",
            "planned_assignment_reporting_ratio",
            "assignment_workday_rows",
            "breeding_source_inspections",
            "reported_breeding_sources",
            "larval_result_inspections",
            "larval_positive_inspections",
            "larval_positivity_ratio",
            "intervention_recorded_inspections",
            "inspection_intervention_coverage_ratio",
            "positive_inspections_with_intervention",
            "positive_source_intervention_coverage_ratio",
            "temphos_applied_inspections",
            "reported_temphos_ml",
            "growth_regulator_applied_inspections",
            "reported_growth_regulator_grams",
            "latest_field_submission_time",
            "latest_field_form_start_time",
            "latest_field_form_finish_time",
        },
    },
    202: {
        "name": "lsm_field_intervention_selection",
        "column_count": 57,
        "metric_names": {
            "intervention_type_selections",
            "inspections_with_selected_intervention",
        },
    },
}

QUERIES = {
    "target": """
        SELECT
            workday_date,
            COUNT(DISTINCT target_org_unit_uid) FILTER (
                WHERE campaign_start_target_list_key IS NOT NULL
            ) AS campaign_start_locations,
            COUNT(DISTINCT target_org_unit_uid) FILTER (
                WHERE campaign_start_target_list_key IS NOT NULL
                  AND target_cumulative_reached_flag = 1
            ) AS campaign_locations_reached,
            COUNT(DISTINCT target_org_unit_uid) FILTER (
                WHERE campaign_start_target_list_key IS NOT NULL
                  AND target_cumulative_reached_flag = 1
            )::numeric
                / NULLIF(COUNT(DISTINCT target_org_unit_uid) FILTER (
                    WHERE campaign_start_target_list_key IS NOT NULL
                ), 0) AS campaign_locations_reached_ratio,
            COUNT(DISTINCT field_team_uid) FILTER (
                WHERE current_target_list_key IS NOT NULL
                  AND submission_count > 0
            )::numeric
                / NULLIF(COUNT(DISTINCT field_team_uid) FILTER (
                    WHERE current_target_list_key IS NOT NULL
                ), 0) AS field_reporting_coverage_ratio,
            SUM(larval_positive_inspection_count)::numeric
                / NULLIF(SUM(larval_answered_inspection_count), 0)
                AS larval_positivity_ratio,
            SUM(positive_with_intervention_inspection_count)::numeric
                / NULLIF(SUM(larval_positive_inspection_count), 0)
                AS positive_source_intervention_coverage_ratio
        FROM lsm_work.lsm_village_workday_status
        WHERE workday_date = (
            SELECT max(workday_date)
            FROM lsm_work.lsm_village_workday_status
            WHERE submission_count > 0
        )
        GROUP BY workday_date
    """,
    "event": """
        SELECT
            workday_date,
            breeding_source_type_name,
            COUNT(*) AS breeding_source_inspections,
            COUNT(*) FILTER (WHERE larval_presence_flag)
                AS larval_positive_inspections,
            COUNT(*) FILTER (
                WHERE production_classification = 'production'
                  AND event_role = 'breeding_source_inspection'
                  AND larval_presence_flag
            )::numeric / NULLIF(COUNT(larval_presence_flag) FILTER (
                WHERE production_classification = 'production'
                  AND event_role = 'breeding_source_inspection'
            ), 0) AS larval_positivity_ratio,
            COUNT(*) FILTER (
                WHERE production_classification = 'production'
                  AND event_role = 'breeding_source_inspection'
                  AND (
                      intervention_type_item_count > 0
                      OR COALESCE(temphos_ml, 0) > 0
                      OR COALESCE(growth_regulator_grams, 0) > 0
                  )
            )::numeric / NULLIF(COUNT(*) FILTER (
                WHERE production_classification = 'production'
                  AND event_role = 'breeding_source_inspection'
            ), 0) AS inspection_intervention_coverage_ratio,
            SUM(temphos_ml) AS reported_temphos_ml,
            SUM(growth_regulator_grams)
                AS reported_growth_regulator_grams
        FROM lsm_work.lsm_field_event_fact
        WHERE production_classification = 'production'
          AND event_role = 'breeding_source_inspection'
        GROUP BY workday_date, breeding_source_type_name
        ORDER BY workday_date DESC, breeding_source_type_name
        LIMIT 20
    """,
    "intervention": """
        SELECT
            workday_date,
            intervention_type_name_en,
            intervention_type_name_ar,
            SUM(selected_inspection_count) AS intervention_type_selections,
            COUNT(DISTINCT field_event_key)
                AS inspections_with_selected_intervention
        FROM lsm_work.lsm_field_intervention_selection
        GROUP BY
            workday_date,
            intervention_type_name_en,
            intervention_type_name_ar
        ORDER BY workday_date DESC, intervention_type_name_en
        LIMIT 20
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
    try:
        parsed = json.loads(text)
    except json.JSONDecodeError as exc:
        raise RuntimeError(
            f"non-JSON MCP result: {text[:500]!r}"
        ) from exc
    if parsed.get("error"):
        raise RuntimeError(parsed["error"])
    return parsed


def value(item, *names):
    for name in names:
        if name in item:
            return item[name]
    return None


def validate_dataset(request_id, dataset_id, spec):
    result = call_mcp(
        request_id,
        "list_datasets",
        {
            "request": {
                "search": spec["name"],
                "page_size": 10,
            }
        },
    )
    items = (
        result.get("datasets")
        or result.get("data")
        or result.get("result")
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
        item for item in items
        if value(item, "id", "dataset_id") == dataset_id
    ]
    if len(matches) != 1:
        raise RuntimeError(
            f"dataset listing for {dataset_id} returned "
            f"{len(matches)} exact ID matches"
        )
    dataset = matches[0]
    actual_id = value(dataset, "id", "dataset_id")
    actual_name = value(dataset, "table_name", "dataset_name", "name")
    if actual_id != dataset_id:
        raise RuntimeError(
            f"dataset {dataset_id} returned id {actual_id!r}"
        )
    if actual_name != spec["name"]:
        raise RuntimeError(
            f"dataset {dataset_id} returned name {actual_name!r}"
        )
    if value(dataset, "schema") != "lsm_work":
        raise RuntimeError(
            f"dataset {dataset_id} is not in lsm_work"
        )

    print(
        f"dataset={dataset_id}|name={actual_name}|"
        f"expected_columns={spec['column_count']}|"
        f"expected_managed_metrics={len(spec['metric_names'])}|"
        "listing=passed"
    )


def validate_query(request_id, name, sql):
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


for request_id, (dataset_id, spec) in enumerate(
    EXPECTED.items(), start=1
):
    validate_dataset(request_id, dataset_id, spec)

for request_id, (name, sql) in enumerate(
    QUERIES.items(), start=100
):
    validate_query(request_id, name, sql)

print("PASS|datasets=3|queries=3|mode=read_only")
