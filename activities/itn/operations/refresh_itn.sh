#!/usr/bin/env bash
# Runs one ITN analytics refresh and prints its outcome. Installed on postgresql.lab by install_itn_refresh_timer.sh
# and run by datarun-itn-refresh.timer as postgres over the local socket. The procedure itself skips overlapping
# runs, waits while a sync settles and does nothing when no source row is newer (see 60_build_itn_refresh.sql).
set -euo pipefail

database_name="${PGDATABASE:-datarun_meta}"

psql -X -q -v ON_ERROR_STOP=1 -d "$database_name" -c 'CALL itn_work.itn_refresh()'

outcome="$(psql -XAtq -v ON_ERROR_STOP=1 -d "$database_name" -c \
    "SELECT outcome || coalesce('|' || message, '') FROM itn_work.itn_refresh_log ORDER BY run_id DESC LIMIT 1")"
printf 'status=%s\n' "$outcome"

if [[ "$outcome" == failed* ]]; then
    exit 1
fi
