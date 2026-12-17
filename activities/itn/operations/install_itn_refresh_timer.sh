#!/usr/bin/env bash
# Installs the ITN refresh timer on postgresql.lab from a repository checkout. Run only on the owner's go:
#   sudo activities/itn/operations/install_itn_refresh_timer.sh
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    printf 'run this installer as root\n' >&2
    exit 1
fi

operations_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
scripts_directory="$(cd "${operations_directory}/../scripts" && pwd)"

install -d -m 0755 /usr/local/libexec/datarun-analytics /usr/local/share/datarun-analytics/activities/itn/scripts
install -m 0755 "${operations_directory}/refresh_itn.sh" /usr/local/libexec/datarun-analytics/refresh_itn.sh
# The layer refresh_itn.sh rebuilds when a recreated source table dropped it; redeploy whenever these files change.
install -m 0644 \
    "${scripts_directory}/15_build_itn_submission.sql" \
    "${scripts_directory}/20_build_itn_assignment_context.sql" \
    "${scripts_directory}/30_build_itn_visit_fact.sql" \
    "${scripts_directory}/31_build_itn_household_fact.sql" \
    "${scripts_directory}/32_build_itn_fact_check.sql" \
    "${scripts_directory}/35_build_itn_household_pair.sql" \
    "${scripts_directory}/37_build_itn_stock_movement_fact.sql" \
    "${scripts_directory}/38_build_itn_stock_day.sql" \
    "${scripts_directory}/40_build_itn_locality_progress.sql" \
    "${scripts_directory}/42_build_itn_team_progress.sql" \
    "${scripts_directory}/44_build_itn_list_entry.sql" \
    "${scripts_directory}/57_build_itn_stock_pile.sql" \
    "${scripts_directory}/46_build_itn_locality_lineage.sql" \
    "${scripts_directory}/48_build_itn_column_descriptions.sql" \
    /usr/local/share/datarun-analytics/activities/itn/scripts/
install -m 0644 \
    "${operations_directory}/systemd/datarun-itn-refresh.service" \
    "${operations_directory}/systemd/datarun-itn-refresh.timer" \
    /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now datarun-itn-refresh.timer

printf 'installed_timer=datarun-itn-refresh.timer\n'
printf 'manual_check=systemctl start datarun-itn-refresh.service\n'
