#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    printf 'run this installer as root\n' >&2
    exit 1
fi

repository_root="$(
    cd "$(dirname "${BASH_SOURCE[0]}")/../../.."
    pwd
)"
operations_directory="${repository_root}/activities/lsm/operations"
scripts_directory="${repository_root}/activities/lsm/scripts"

install -d -m 0755 \
    /usr/local/libexec/datarun-analytics \
    /usr/local/share/datarun-analytics/activities/lsm/scripts

install -m 0755 \
    "${operations_directory}/refresh_lsm_quality_if_source_advanced.sh" \
    /usr/local/libexec/datarun-analytics/refresh_lsm_quality_if_source_advanced.sh
install -m 0644 \
    "${scripts_directory}/11_refresh_lsm_serving_projections.sql" \
    "${scripts_directory}/12_lsm_operational_source_signature.sql" \
    "${scripts_directory}/23_check_lsm_field_event_fact.sql" \
    "${scripts_directory}/25_check_lsm_village_workday_status.sql" \
    "${scripts_directory}/27_check_lsm_field_intervention_selection.sql" \
    "${scripts_directory}/34_check_lsm_supervision_event_fact.sql" \
    /usr/local/share/datarun-analytics/activities/lsm/scripts/
install -m 0644 \
    "${operations_directory}/systemd/datarun-lsm-quality-refresh.service" \
    "${operations_directory}/systemd/datarun-lsm-quality-refresh.timer" \
    /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now datarun-lsm-quality-refresh.timer

printf 'installed_timer=datarun-lsm-quality-refresh.timer\n'
printf 'manual_check=systemctl start datarun-lsm-quality-refresh.service\n'
