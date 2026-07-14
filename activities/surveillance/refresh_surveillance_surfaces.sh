#!/usr/bin/env bash

set -euo pipefail

SSH_HOST=${SSH_HOST:-"nmcp@192.168.1.210"}
DB_NAME=${DB_NAME:-"datarun_meta"}
REMOTE_PSQL_USER=${REMOTE_PSQL_USER:-"postgres"}
SSH_OPTS=${SSH_OPTS:-"-o StrictHostKeyChecking=no"}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR=${LOG_DIR:-"/tmp/datarun_analytics_refresh_logs"}
START_TS=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="${LOG_DIR}/refresh_surveillance_surfaces_${START_TS}.log"

MALARIA_SOURCE_SQL="${SCRIPT_DIR}/scripts/07_build_malaria_period_source.sql"
MALARIA_SOURCE_CHECK_SQL="${SCRIPT_DIR}/scripts/08_check_malaria_period_source.sql"
SURVEILLANCE_FACT_REFRESH_SQL="${SCRIPT_DIR}/scripts/02_refresh_surveillance_canonical.sql"
SURVEILLANCE_FACT_CHECK_SQL="${SCRIPT_DIR}/scripts/03_check_surveillance_canonical.sql"
HF_ALERT_SIGNAL_SQL="${SCRIPT_DIR}/scripts/17_build_malaria_hf_period_alert_signal.sql"
HF_ALERT_SIGNAL_CHECK_SQL="${SCRIPT_DIR}/scripts/18_check_malaria_hf_period_alert_signal.sql"
DASHBOARD_CACHE_SQL="${SCRIPT_DIR}/scripts/19_build_malaria_hf_period_dashboard_v2_cache.sql"
DASHBOARD_CACHE_CHECK_SQL="${SCRIPT_DIR}/scripts/20_check_malaria_hf_period_dashboard_v2_cache.sql"
SCHEMA_SPLIT_CLEANUP_SQL="${SCRIPT_DIR}/scripts/15_cleanup_surveillance_schema_split.sql"
SCHEMA_SPLIT_CHECK_SQL="${SCRIPT_DIR}/scripts/16_check_surveillance_schema_split.sql"

timestamp() {
  date '+%Y-%m-%d %H:%M:%S'
}

log() {
  echo "[$(timestamp)] $1" | tee -a "$LOG_FILE"
}

run_remote_sql_file() {
  local step_name="$1"
  local script_file="$2"

  if [[ ! -f "$script_file" ]]; then
    log "[FAIL] Step '${step_name}' - SQL file missing: ${script_file}"
    return 1
  fi

  local start_epoch
  start_epoch=$(date +%s)
  log "[START] ${step_name}"
  log "[INFO] Script: ${script_file}"

  ssh ${SSH_OPTS} "${SSH_HOST}" \
    "sudo -u ${REMOTE_PSQL_USER} psql -d ${DB_NAME} -v ON_ERROR_STOP=1" \
    <"${script_file}" >>"${LOG_FILE}" 2>&1

  local rc=$?
  local end_epoch
  end_epoch=$(date +%s)
  local duration=$((end_epoch - start_epoch))

  if [[ $rc -ne 0 ]]; then
    log "[FAIL] ${step_name} failed after ${duration}s (exit ${rc})"
    return $rc
  fi

  log "[DONE] ${step_name} completed in ${duration}s"
}

mkdir -p "$LOG_DIR"
: >"$LOG_FILE"

log "Starting surveillance surface refresh"
log "Host=${SSH_HOST}, DB=${DB_NAME}, User=${REMOTE_PSQL_USER}"
log "Log file: ${LOG_FILE}"

run_remote_sql_file "1/10 build malaria period source from external pre/post" "$MALARIA_SOURCE_SQL"
run_remote_sql_file "2/10 validate malaria period source" "$MALARIA_SOURCE_CHECK_SQL"
run_remote_sql_file "3/10 refresh surveillance HF analytical facts and denominator QA" "$SURVEILLANCE_FACT_REFRESH_SQL"
run_remote_sql_file "4/10 validate surveillance HF analytical facts and denominator QA" "$SURVEILLANCE_FACT_CHECK_SQL"
run_remote_sql_file "5/10 build HF-period alert signal" "$HF_ALERT_SIGNAL_SQL"
run_remote_sql_file "6/10 validate HF-period alert signal" "$HF_ALERT_SIGNAL_CHECK_SQL"
run_remote_sql_file "7/10 build Dashboard V2 presentation cache" "$DASHBOARD_CACHE_SQL"
run_remote_sql_file "8/10 validate Dashboard V2 presentation cache" "$DASHBOARD_CACHE_CHECK_SQL"
log "[SKIP] District-period, district-year, and district EPI hard tables are paused/demoted; use HF-level surfaces plus BI virtual aggregation."
run_remote_sql_file "9/10 clean BI-facing schema and demote paused surfaces" "$SCHEMA_SPLIT_CLEANUP_SQL"
run_remote_sql_file "10/10 validate schema split" "$SCHEMA_SPLIT_CHECK_SQL"

log "Surveillance surface refresh completed successfully"
