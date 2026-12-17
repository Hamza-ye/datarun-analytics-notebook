#!/usr/bin/env bash
# Runs one ITN analytics refresh and prints its outcome. Installed on postgresql.lab by install_itn_refresh_timer.sh
# and run by datarun-itn-refresh.timer as postgres over the local socket. The procedure itself skips overlapping
# runs, waits while a sync settles and does nothing when no source row is newer (see 60_build_itn_refresh.sql).
#
# A sync can recreate a source table with DROP ... CASCADE, which drops every view built on it (on 2026-11-25 a
# recreated public.events dropped the facts and both progress views). So the wrapper first checks that every ITN
# relation exists. If any is missing, it rebuilds that layer from the SQL deployed beside it, logs a "rebuilt" row and
# forces a refresh. Redeploy (rerun the installer) whenever those SQL files change.
set -euo pipefail

database_name="${PGDATABASE:-datarun_meta}"
sql_directory="${ITN_SQL_DIRECTORY:-/usr/local/share/datarun-analytics/activities/itn/scripts}"
rebuild_files=(
    15_build_itn_submission.sql
    20_build_itn_assignment_context.sql
    30_build_itn_visit_fact.sql
    31_build_itn_household_fact.sql
    32_build_itn_fact_check.sql
    35_build_itn_household_pair.sql
    37_build_itn_stock_movement_fact.sql
    38_build_itn_stock_day.sql
    40_build_itn_locality_progress.sql
    42_build_itn_team_progress.sql
    44_build_itn_list_entry.sql
    57_build_itn_stock_pile.sql
    46_build_itn_locality_lineage.sql
    48_build_itn_column_descriptions.sql
)

missing="$(psql -XAtq -v ON_ERROR_STOP=1 -d "$database_name" -c \
    "SELECT coalesce(string_agg(r, ', '), '') FROM unnest(ARRAY['itn_submission', 'itn_submission_row', 'itn_submission_value',
            'itn_assignment_context', 'itn_distribution_day',
            'itn_visit_fact', 'itn_household_fact', 'itn_fact_check', 'itn_locality_progress', 'itn_team_progress',
            'itn_household_fact_v', 'itn_locality_progress_v', 'itn_team_progress_v', 'itn_household_pair',
            'itn_household_pair_v', 'itn_stock_movement_fact', 'itn_stock_team_day',
            'itn_stock_warehouse_day', 'itn_stock_transfer', 'itn_locality_lineage', 'itn_list_entry',
            'itn_list_entry_v', 'itn_visit_fact_v', 'itn_stock_pile',
            'itn_stock_pile_v']) AS r
     WHERE to_regclass('itn_work.' || r) IS NULL")"

if [[ -n "$missing" ]]; then
    for file in "${rebuild_files[@]}"; do
        psql -X -q -v ON_ERROR_STOP=1 -v src=public -v tgt=itn_work -v activity_uid=xuWrotiHywD \
            -d "$database_name" -f "${sql_directory}/${file}" >/dev/null
    done
    psql -X -q -v ON_ERROR_STOP=1 -v missing="$missing" -d "$database_name" <<'SQL'
INSERT INTO itn_work.itn_refresh_log (outcome, finished_at, message)
VALUES ('rebuilt', clock_timestamp(), 'rebuilt after a source table was recreated; missing: ' || :'missing');
SQL
    psql -X -q -v ON_ERROR_STOP=1 -d "$database_name" -c 'CALL itn_work.itn_refresh(force => true)'
else
    psql -X -q -v ON_ERROR_STOP=1 -d "$database_name" -c 'CALL itn_work.itn_refresh()'
fi

outcome="$(psql -XAtq -v ON_ERROR_STOP=1 -d "$database_name" -c \
    "SELECT outcome || coalesce('|' || message, '') FROM itn_work.itn_refresh_log ORDER BY run_id DESC LIMIT 1")"
printf 'status=%s%s\n' "$outcome" "${missing:+|rebuilt: $missing}"

if [[ "$outcome" == failed* ]]; then
    exit 1
fi
