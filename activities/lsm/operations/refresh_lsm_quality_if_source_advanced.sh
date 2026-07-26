#!/usr/bin/env bash
set -euo pipefail

database_name="${PGDATABASE:-datarun_meta}"
sql_directory="${LSM_SQL_DIRECTORY:-/usr/local/share/datarun-analytics/activities/lsm/scripts}"
state_directory="${STATE_DIRECTORY:-/var/lib/datarun-analytics-lsm}"
settle_seconds="${LSM_REFRESH_SETTLE_SECONDS:-600}"
signature_file="${state_directory}/last_source_signature"

mkdir -p "$state_directory"

if ! source_state="$(
    psql -XAtq -v ON_ERROR_STOP=1 -F '|' \
        -d "$database_name" \
        -f "${sql_directory}/12_lsm_operational_source_signature.sql"
)"; then
    printf 'status=source_signature_failed\n' >&2
    exit 1
fi

IFS='|' read -r source_signature latest_extracted_epoch <<<"$source_state"
if [[ ! "$source_signature" =~ ^[0-9a-f]{32}$ ]]; then
    printf 'status=source_signature_invalid\n' >&2
    exit 1
fi

last_source_signature=""
if [[ -r "$signature_file" ]]; then
    last_source_signature="$(<"$signature_file")"
fi

if [[ "$source_signature" == "$last_source_signature" ]]; then
    printf 'status=unchanged\n'
    exit 0
fi

if [[ "$latest_extracted_epoch" =~ ^[0-9]+$ ]]; then
    current_epoch="$(date +%s)"
    source_age_seconds="$((current_epoch - latest_extracted_epoch))"
    if (( source_age_seconds < settle_seconds )); then
        printf 'status=settling|source_age_seconds=%s|settle_seconds=%s\n' \
            "$source_age_seconds" "$settle_seconds"
        exit 0
    fi
fi

psql -X -v ON_ERROR_STOP=1 \
    -d "$database_name" \
    -f "${sql_directory}/11_refresh_lsm_serving_projections.sql"

psql -X -v ON_ERROR_STOP=1 \
    -d "$database_name" \
    -f "${sql_directory}/23_check_lsm_field_event_fact.sql"

psql -X -v ON_ERROR_STOP=1 \
    -d "$database_name" \
    -f "${sql_directory}/34_check_lsm_supervision_event_fact.sql"

psql -X -v ON_ERROR_STOP=1 \
    -d "$database_name" \
    -f "${sql_directory}/27_check_lsm_field_intervention_selection.sql"

psql -X -v ON_ERROR_STOP=1 \
    -d "$database_name" \
    -f "${sql_directory}/25_check_lsm_village_workday_status.sql"

temporary_signature_file="$(mktemp "${state_directory}/.last_source_signature.XXXXXX")"
printf '%s\n' "$source_signature" >"$temporary_signature_file"
chmod 0600 "$temporary_signature_file"
mv -f "$temporary_signature_file" "$signature_file"

printf 'status=refreshed\n'
