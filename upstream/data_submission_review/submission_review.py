#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = [
#   "openpyxl==3.1.5",
# ]
# ///
"""Export source DataRun submissions as one editable review worksheet."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path
from typing import Any

from openpyxl import Workbook
from openpyxl.cell import WriteOnlyCell
from openpyxl.styles import Font, PatternFill
from openpyxl.utils import get_column_letter


UID_PATTERN = re.compile(r"^[A-Za-z0-9_-]+$")
EVENT_COLUMNS = [
    "event_id",
    "parent_event_id",
    "event_type",
    "event_ce_id",
    "_index",
]
NORMALIZED_COLUMNS = [
    "team_name",
    "user_first_name",
    "template_name",
    "template_code",
    "org_unit_governorate_name",
    "org_unit_district_name",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Create or later import a one-sheet submission review file."
    )
    subcommands = parser.add_subparsers(dest="command", required=True)
    export = subcommands.add_parser(
        "export",
        help="Export active submissions to one editable XLSX sheet.",
    )
    export.add_argument("--template-uid", required=True)
    export.add_argument("--activity-uid", default="")
    export.add_argument("--host", default="postgresql.lab")
    export.add_argument("--ssh-user", default="nmcp")
    export.add_argument("--database", default="datarun_meta")
    export.add_argument("--output", type=Path)
    return parser.parse_args()


def validate_identifier(name: str, value: str, *, allow_empty: bool = False) -> None:
    if allow_empty and value == "":
        return
    if not UID_PATTERN.fullmatch(value):
        raise ValueError(f"{name} contains unsupported characters: {value!r}")


def run_source_extract(sql_path: Path, args: argparse.Namespace) -> list[dict]:
    sql = sql_path.read_text(encoding="utf-8")
    remote = (
        "sudo -n -u postgres psql "
        f"-d {args.database} -X -qAt -v ON_ERROR_STOP=1 "
        f"-v template_uid={args.template_uid} "
        f"-v activity_uid={args.activity_uid}"
    )
    result = subprocess.run(
        [
            "ssh",
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=20",
            f"{args.ssh_user}@{args.host}",
            remote,
        ],
        input=sql,
        text=True,
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(
            "Remote source extract failed:\n" + result.stderr.strip()
        )

    records = []
    for line_number, line in enumerate(result.stdout.splitlines(), start=1):
        if not line.strip():
            continue
        try:
            records.append(json.loads(line))
        except json.JSONDecodeError as error:
            raise RuntimeError(
                f"Invalid JSON at extract line {line_number}: {line[:200]}"
            ) from error
    return records


def one_record(records: list[dict], record_type: str) -> dict:
    matches = [
        record for record in records if record["record_type"] == record_type
    ]
    if len(matches) != 1:
        raise RuntimeError(
            f"Expected one {record_type!r} record; received {len(matches)}"
        )
    return matches[0]


def build_option_aliases(options: list[dict]) -> dict[str, dict[str, set[str]]]:
    aliases: dict[str, dict[str, set[str]]] = {}
    for option in options:
        option_set = aliases.setdefault(option["option_set_id"], {})
        values = {option["code"], option["name"]}
        values.update(
            translation.get("value")
            for translation in option["translations"]
            if translation.get("property") == "name"
        )
        for value in values:
            if value is not None:
                option_set.setdefault(str(value), set()).add(option["code"])
    return aliases


def normalize_option(
    element: dict,
    value: Any,
    aliases: dict[str, dict[str, set[str]]],
) -> Any:
    if value is None:
        return None
    option_set = aliases.get(element["option_set_id"], {})

    def resolve(raw: Any) -> str:
        matches = option_set.get(str(raw), set())
        if len(matches) != 1:
            raise RuntimeError(
                "Option value does not resolve uniquely: "
                f"field={element['canonical_path']!r}, value={raw!r}, "
                f"matches={sorted(matches)}"
            )
        return next(iter(matches))

    if element["semantic_type"] == "MultiSelectOption":
        if not isinstance(value, list):
            raise RuntimeError(
                f"Expected a JSON array at {element['canonical_path']!r}"
            )
        return [resolve(item) for item in value]
    return resolve(value)


def normalized_path(path: tuple[Any, ...]) -> str:
    return ".".join(str(part) for part in path if not isinstance(part, int))


def build_rows(
    template: dict,
    elements: list[dict],
    options: list[dict],
    submission_records: list[dict],
) -> tuple[list[str], list[list[Any]], int, int]:
    canonical_elements = [
        element
        for element in elements
        if element["semantic_type"] != "Repeat"
    ]
    canonical_elements.sort(
        key=lambda element: (
            element["parent_repeat_id"] is not None,
            element["canonical_path"],
        )
    )
    canonical_columns = [element["safe_name"] for element in canonical_elements]
    if len(canonical_columns) != len(set(canonical_columns)):
        raise RuntimeError("Canonical safe names are not unique for the template")

    path_elements: dict[str, dict] = {}
    repeat_paths: dict[str, dict] = {}
    for element in elements:
        for json_path in element["json_data_paths"]:
            target = (
                repeat_paths
                if element["semantic_type"] == "Repeat"
                else path_elements
            )
            existing = target.get(json_path)
            if existing is not None and existing["id"] != element["id"]:
                raise RuntimeError(
                    f"JSON path {json_path!r} maps to multiple elements"
                )
            target[json_path] = element

    option_aliases = build_option_aliases(options)
    columns = (
        template["submission_columns"]
        + EVENT_COLUMNS
        + NORMALIZED_COLUMNS
        + canonical_columns
    )
    if len(columns) != len(set(columns)):
        duplicates = sorted(
            {column for column in columns if columns.count(column) > 1}
        )
        raise RuntimeError(f"Duplicate workbook columns: {duplicates}")

    output_records = []
    global_repeat_ids: set[str] = set()
    repeat_count = 0

    for record in submission_records:
        submission = record["submission"]
        submission_uid = submission["uid"]
        form_data = submission.get("form_data")
        if isinstance(form_data, str):
            form_data = json.loads(form_data)
        if not isinstance(form_data, dict):
            raise RuntimeError(
                f"Submission {submission_uid} form_data is not a JSON object"
            )

        source_rows: dict[str, dict] = {
            submission_uid: {
                "event_id": submission_uid,
                "parent_event_id": None,
                "event_type": "root",
                "event_ce_id": None,
                "_index": None,
                "sort_path": (),
            }
        }
        local_values: dict[str, dict[str, Any]] = {submission_uid: {}}

        def walk(node: Any, path: tuple[Any, ...], owner_event_id: str) -> None:
            nonlocal repeat_count
            path_name = normalized_path(path)
            element = path_elements.get(path_name)
            if element is not None:
                if element["semantic_type"] in ("Option", "MultiSelectOption"):
                    node = normalize_option(element, node, option_aliases)
                local_values[owner_event_id][element["safe_name"]] = node
                return

            next_owner = owner_event_id
            if (
                isinstance(node, dict)
                and "_id" in node
                and "_submissionUid" in node
            ):
                repeat_id = str(node["_id"])
                if repeat_id in global_repeat_ids:
                    raise RuntimeError(f"Duplicate repeat _id: {repeat_id}")
                global_repeat_ids.add(repeat_id)
                if str(node["_submissionUid"]) != submission_uid:
                    raise RuntimeError(
                        f"Repeat {repeat_id} has a different _submissionUid"
                    )
                repeat_element = repeat_paths.get(path_name)
                if repeat_element is None:
                    raise RuntimeError(
                        f"Repeat {repeat_id} path {path_name!r} "
                        "does not resolve to template metadata"
                    )
                parent_id = str(node.get("_parentId") or submission_uid)
                repeat_index = node.get("_index")
                if repeat_index is not None and not isinstance(repeat_index, int):
                    raise RuntimeError(
                        f"Repeat {repeat_id} has a non-integer _index"
                    )
                source_rows[repeat_id] = {
                    "event_id": repeat_id,
                    "parent_event_id": parent_id,
                    "event_type": "repeat",
                    "event_ce_id": repeat_element["id"],
                    "_index": repeat_index,
                    "sort_path": tuple(
                        part for part in path if isinstance(part, int)
                    ),
                }
                local_values[repeat_id] = {}
                next_owner = repeat_id
                repeat_count += 1

            if isinstance(node, dict):
                for key, child in node.items():
                    if not key.startswith("_"):
                        walk(child, path + (key,), next_owner)
            elif isinstance(node, list):
                for index, child in enumerate(node):
                    walk(child, path + (index,), next_owner)

        walk(form_data, (), submission_uid)

        for row in source_rows.values():
            parent_id = row["parent_event_id"]
            if parent_id is not None and parent_id not in source_rows:
                raise RuntimeError(
                    f"Row {row['event_id']} has unknown parent {parent_id}"
                )

        inherited_cache: dict[str, dict[str, Any]] = {}

        def inherited_values(event_id: str, stack: set[str]) -> dict[str, Any]:
            if event_id in inherited_cache:
                return inherited_cache[event_id]
            if event_id in stack:
                raise RuntimeError(f"Repeat parent cycle at {event_id}")
            row = source_rows[event_id]
            values: dict[str, Any] = {}
            if row["parent_event_id"] is not None:
                values.update(
                    inherited_values(
                        row["parent_event_id"],
                        stack | {event_id},
                    )
                )
            values.update(local_values[event_id])
            inherited_cache[event_id] = values
            return values

        ordered_rows = sorted(
            source_rows.values(),
            key=lambda row: (
                row["event_type"] != "root",
                row["sort_path"],
                row["event_id"],
            ),
        )
        for row in ordered_rows:
            values: dict[str, Any] = {
                column: submission.get(column)
                for column in template["submission_columns"]
            }
            values.update({column: row[column] for column in EVENT_COLUMNS})
            values.update(record["normalized"])
            values.update(inherited_values(row["event_id"], set()))
            output_records.append(
                (
                    submission.get("serial_number") or 0,
                    row["event_type"] != "root",
                    row["sort_path"],
                    row["event_id"],
                    [values.get(column) for column in columns],
                )
            )

    output_records.sort(key=lambda item: item[:4])
    return (
        columns,
        [item[4] for item in output_records],
        len(submission_records),
        repeat_count,
    )


def excel_value(value: Any) -> Any:
    if isinstance(value, (dict, list)):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    return value


def write_xlsx(path: Path, columns: list[str], rows: list[list[Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")

    workbook = Workbook(write_only=True)
    sheet = workbook.create_sheet("data_submission")
    sheet.freeze_panes = "A2"
    sheet.auto_filter.ref = f"A1:{get_column_letter(len(columns))}{len(rows) + 1}"

    header = []
    for column in columns:
        cell = WriteOnlyCell(sheet, value=column)
        cell.font = Font(bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor="1F4E78")
        header.append(cell)
    sheet.append(header)

    for row in rows:
        sheet.append([excel_value(value) for value in row])

    workbook.save(temporary)
    temporary.replace(path)


def export(args: argparse.Namespace) -> int:
    validate_identifier("template UID", args.template_uid)
    validate_identifier("activity UID", args.activity_uid, allow_empty=True)
    validate_identifier("database", args.database)

    folder = Path(__file__).resolve().parent
    records = run_source_extract(folder / "export_source.sql", args)
    template = one_record(records, "template")
    elements = [
        record for record in records if record["record_type"] == "element"
    ]
    options = [
        record for record in records if record["record_type"] == "option"
    ]
    submissions = [
        record for record in records if record["record_type"] == "submission"
    ]
    columns, rows, submission_count, repeat_count = build_rows(
        template,
        elements,
        options,
        submissions,
    )

    output = args.output
    if output is None:
        scope = args.activity_uid or "all_activities"
        output = Path.cwd() / (
            f"{template['code']}_{scope}_data_submission_review.xlsx"
        )
    output = output.resolve()
    write_xlsx(output, columns, rows)

    print(f"Workbook: {output}")
    print("Sheet: data_submission")
    print(f"Rows: {len(rows)}")
    print(f"Columns: {len(columns)}")
    print(f"Source: {submission_count} submissions + {repeat_count} repeats")
    return 0


def main() -> int:
    args = parse_args()
    if args.command == "export":
        return export(args)
    raise RuntimeError(f"Unsupported command: {args.command}")


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError) as error:
        print(f"error: {error}", file=sys.stderr)
        raise SystemExit(1)
