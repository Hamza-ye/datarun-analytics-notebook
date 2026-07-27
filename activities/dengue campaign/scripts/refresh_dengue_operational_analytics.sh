#!/usr/bin/env bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ssh_target="${DENGUE_SSH_TARGET:-nmcp@postgresql.lab}"
database_name="${DENGUE_DATABASE_NAME:-datarun_meta}"

run_sql() {
    local sql_file="$1"

    echo "running ${sql_file#"$script_dir/"}"
    ssh -o BatchMode=yes -o ConnectTimeout=20 "$ssh_target" \
        "sudo -u postgres psql -d ${database_name} -v ON_ERROR_STOP=1" \
        < "$sql_file"
}

run_sql "${script_dir}/05_refresh_dengue_event_fact.sql"
run_sql "${script_dir}/04_check_dengue_event_fact.sql"
