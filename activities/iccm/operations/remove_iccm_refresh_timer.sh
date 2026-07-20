#!/usr/bin/env bash
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    printf 'run this remover as root\n' >&2
    exit 1
fi

systemctl disable --now datarun-iccm-refresh.timer >/dev/null 2>&1 || true
systemctl stop datarun-iccm-refresh.service >/dev/null 2>&1 || true

rm -f \
    /etc/systemd/system/datarun-iccm-refresh.service \
    /etc/systemd/system/datarun-iccm-refresh.timer \
    /usr/local/libexec/datarun-analytics/refresh_iccm_if_source_advanced.sh

rm -f \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/27_build_iccm_chv_scope_input.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/28_check_iccm_chv_scope_input.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/29_build_iccm_tfc_chv_authority_input.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/30_check_iccm_tfc_chv_authority_input.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/33_build_iccm_chv_admin_district_input.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/34_check_iccm_chv_admin_district_input.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/39_build_iccm_observed_participation.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/40_check_iccm_observed_participation.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/41_build_iccm_observed_participation_context.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/42_check_iccm_observed_participation_context.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/45_build_iccm_service_metric_period.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/46_check_iccm_service_metric_period.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/47_build_iccm_tfc_monthly_support_metric_period.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/48_check_iccm_tfc_monthly_support_metric_period.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/49_build_iccm_chv_tfc_monthly_service_comparison.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/50_check_iccm_chv_tfc_monthly_service_comparison.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/51_build_iccm_scope_quality_summary.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/52_check_iccm_scope_quality_summary.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/53_iccm_observation_source_signature.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/54_refresh_iccm_event_source_surfaces.sql \
    /usr/local/share/datarun-analytics/activities/iccm/scripts/55_refresh_iccm_reference_inputs.sql

rmdir --ignore-fail-on-non-empty \
    /usr/local/share/datarun-analytics/activities/iccm/scripts \
    /usr/local/share/datarun-analytics/activities/iccm \
    /usr/local/share/datarun-analytics/activities \
    /usr/local/share/datarun-analytics \
    /usr/local/libexec/datarun-analytics >/dev/null 2>&1 || true

if [[ "${ICCM_REMOVE_STATE:-0}" == "1" ]]; then
    rm -rf /var/lib/datarun-analytics-iccm
fi

systemctl daemon-reload
systemctl reset-failed datarun-iccm-refresh.service >/dev/null 2>&1 || true
systemctl reset-failed datarun-iccm-refresh.timer >/dev/null 2>&1 || true

printf 'removed_timer=datarun-iccm-refresh.timer\n'
printf 'state_removed=%s\n' "${ICCM_REMOVE_STATE:-0}"
