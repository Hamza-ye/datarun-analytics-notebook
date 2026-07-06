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

MALARIA_SOURCE_SQL="${SCRIPT_DIR}/07_build_malaria_period_source.sql"
MALARIA_SOURCE_CHECK_SQL="${SCRIPT_DIR}/08_check_malaria_period_source.sql"
SURVEILLANCE_FACT_REFRESH_SQL="${SCRIPT_DIR}/02_refresh_surveillance_canonical.sql"
SURVEILLANCE_FACT_CHECK_SQL="${SCRIPT_DIR}/03_check_surveillance_canonical.sql"
HF_ALERT_SIGNAL_SQL="${SCRIPT_DIR}/17_build_malaria_hf_period_alert_signal.sql"
HF_ALERT_SIGNAL_CHECK_SQL="${SCRIPT_DIR}/18_check_malaria_hf_period_alert_signal.sql"
DISTRICT_PERIOD_SQL="${SCRIPT_DIR}/09_build_malaria_district_period_fact.sql"
DISTRICT_PERIOD_CHECK_SQL="${SCRIPT_DIR}/10_check_malaria_district_period_fact.sql"
DISTRICT_YEAR_SQL="${SCRIPT_DIR}/11_build_malaria_district_year_fact.sql"
DISTRICT_YEAR_CHECK_SQL="${SCRIPT_DIR}/12_check_malaria_district_year_fact.sql"
EPI_STATUS_SQL="${SCRIPT_DIR}/13_build_malaria_epi_status.sql"
EPI_STATUS_CHECK_SQL="${SCRIPT_DIR}/14_check_malaria_epi_status.sql"
SCHEMA_SPLIT_CLEANUP_SQL="${SCRIPT_DIR}/15_cleanup_surveillance_schema_split.sql"
SCHEMA_SPLIT_CHECK_SQL="${SCRIPT_DIR}/16_check_surveillance_schema_split.sql"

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

run_remote_sql_file "1/14 build malaria period source from external pre/post" "$MALARIA_SOURCE_SQL"
run_remote_sql_file "2/14 validate malaria period source" "$MALARIA_SOURCE_CHECK_SQL"
run_remote_sql_file "3/14 refresh surveillance analytical facts" "$SURVEILLANCE_FACT_REFRESH_SQL"
run_remote_sql_file "4/14 validate surveillance analytical facts" "$SURVEILLANCE_FACT_CHECK_SQL"
run_remote_sql_file "5/14 build HF-period alert signal" "$HF_ALERT_SIGNAL_SQL"
run_remote_sql_file "6/14 validate HF-period alert signal" "$HF_ALERT_SIGNAL_CHECK_SQL"
run_remote_sql_file "7/14 build district-period analytical fact" "$DISTRICT_PERIOD_SQL"
run_remote_sql_file "8/14 validate district-period analytical fact" "$DISTRICT_PERIOD_CHECK_SQL"
run_remote_sql_file "9/14 build district-year analytical fact" "$DISTRICT_YEAR_SQL"
run_remote_sql_file "10/14 validate district-year analytical fact" "$DISTRICT_YEAR_CHECK_SQL"
run_remote_sql_file "11/14 build EPI status tables" "$EPI_STATUS_SQL"
run_remote_sql_file "12/14 validate EPI status tables" "$EPI_STATUS_CHECK_SQL"
run_remote_sql_file "13/14 clean BI-facing schema" "$SCHEMA_SPLIT_CLEANUP_SQL"
run_remote_sql_file "14/14 validate schema split" "$SCHEMA_SPLIT_CHECK_SQL"

log "Surveillance surface refresh completed successfully"
