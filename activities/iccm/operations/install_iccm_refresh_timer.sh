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
operations_directory="${repository_root}/activities/iccm/operations"
scripts_directory="${repository_root}/activities/iccm/scripts"

install -d -m 0755 \
    /usr/local/libexec/datarun-analytics \
    /usr/local/share/datarun-analytics/activities/iccm/scripts

install -m 0755 \
    "${operations_directory}/refresh_iccm_if_source_advanced.sh" \
    /usr/local/libexec/datarun-analytics/refresh_iccm_if_source_advanced.sh

install -m 0644 \
    "${scripts_directory}/27_build_iccm_chv_scope_input.sql" \
    "${scripts_directory}/28_check_iccm_chv_scope_input.sql" \
    "${scripts_directory}/29_build_iccm_tfc_chv_authority_input.sql" \
    "${scripts_directory}/30_check_iccm_tfc_chv_authority_input.sql" \
    "${scripts_directory}/33_build_iccm_chv_admin_district_input.sql" \
    "${scripts_directory}/34_check_iccm_chv_admin_district_input.sql" \
    "${scripts_directory}/39_build_iccm_observed_participation.sql" \
    "${scripts_directory}/40_check_iccm_observed_participation.sql" \
    "${scripts_directory}/41_build_iccm_observed_participation_context.sql" \
    "${scripts_directory}/42_check_iccm_observed_participation_context.sql" \
    "${scripts_directory}/45_build_iccm_service_metric_period.sql" \
    "${scripts_directory}/46_check_iccm_service_metric_period.sql" \
    "${scripts_directory}/47_build_iccm_tfc_monthly_support_metric_period.sql" \
    "${scripts_directory}/48_check_iccm_tfc_monthly_support_metric_period.sql" \
    "${scripts_directory}/49_build_iccm_chv_tfc_monthly_service_comparison.sql" \
    "${scripts_directory}/50_check_iccm_chv_tfc_monthly_service_comparison.sql" \
    "${scripts_directory}/51_build_iccm_scope_quality_summary.sql" \
    "${scripts_directory}/52_check_iccm_scope_quality_summary.sql" \
    "${scripts_directory}/53_iccm_observation_source_signature.sql" \
    "${scripts_directory}/54_refresh_iccm_event_source_surfaces.sql" \
    "${scripts_directory}/55_refresh_iccm_reference_inputs.sql" \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/

install -m 0644 \
    "${operations_directory}/systemd/datarun-iccm-refresh.service" \
    "${operations_directory}/systemd/datarun-iccm-refresh.timer" \
    /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now datarun-iccm-refresh.timer

printf 'installed_timer=datarun-iccm-refresh.timer\n'
printf 'manual_check=systemctl start datarun-iccm-refresh.service\n'
