#!/usr/bin/env bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repository_root="$(cd "${script_dir}/../../.." && pwd)"
ssh_target="${DENGUE_SSH_TARGET:-nmcp@postgresql.lab}"
database_name="${DENGUE_DATABASE_NAME:-datarun_meta}"

run_sql() {
    local sql_file="$1"

    echo "running ${sql_file#"$repository_root/"}"
    ssh -o BatchMode=yes -o ConnectTimeout=20 "$ssh_target" \
        "sudo -u postgres psql -d ${database_name} -v ON_ERROR_STOP=1" \
        < "$sql_file"
}

run_sql \
    "${repository_root}/upstream/16_refresh_ref_core_activity_template_semantics.sql"
run_sql "${script_dir}/01_load_dengue_target_plan.sql"
run_sql "${script_dir}/05_refresh_dengue_event_fact.sql"
run_sql "${script_dir}/02_check_dengue_target_plan.sql"
run_sql "${script_dir}/04_check_dengue_event_fact.sql"
