#!/usr/bin/env bash

set -euo pipefail

SSH_HOST=${SSH_HOST:-"nmcp@192.168.1.210"}
DB_NAME=${DB_NAME:-"datarun_meta"}
REMOTE_PSQL_USER=${REMOTE_PSQL_USER:-"postgres"}
SSH_OPTS=${SSH_OPTS:-"-o StrictHostKeyChecking=no"}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR=${LOG_DIR:-"/tmp/datarun_analytics_refresh_logs"}
START_TS=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="${LOG_DIR}/refresh_malaria_superset_surface_${START_TS}.log"
POST_PRE_SQL="${SCRIPT_DIR}/merge_malaria_post_pre_2023.sql"
BUILD_SURFACE_SQL="${SCRIPT_DIR}/build_malaria_analytics_fact_surface.sql"
CREATE_VIEWS_SQL="${SCRIPT_DIR}/create_superset_views.sql"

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
    log "[FAIL] Step '$step_name' - SQL file missing: $script_file"
    return 1
  fi

  local start_epoch
  start_epoch=$(date +%s)
  log "[START] $step_name"
  log "[INFO] Script: $script_file"

  cat "$script_file" |
    ssh ${SSH_OPTS} "${SSH_HOST}" \
      "sudo -u ${REMOTE_PSQL_USER} psql -d ${DB_NAME} -v ON_ERROR_STOP=1" \
      >>"$LOG_FILE" 2>&1

  local rc=$?
  local end_epoch
  end_epoch=$(date +%s)
  local duration=$((end_epoch - start_epoch))

  if [[ $rc -ne 0 ]]; then
    log "[FAIL] $step_name failed after ${duration}s (exit ${rc})"
    return $rc
  fi

  log "[DONE] $step_name completed in ${duration}s"
}

run_remote_sql_one_liner() {
  local label="$1"
  local sql="$2"

  local start_epoch
  start_epoch=$(date +%s)
  log "[CHECK] $label"

  local output
  output=$(cat <<SQL | ssh ${SSH_OPTS} "${SSH_HOST}" "sudo -u ${REMOTE_PSQL_USER} psql -d ${DB_NAME} -tA -F',' -v ON_ERROR_STOP=1"
${sql}
SQL
)
  local rc=$?
  local end_epoch
  end_epoch=$(date +%s)
  local duration=$((end_epoch - start_epoch))

  if [[ $rc -ne 0 ]]; then
    log "[FAIL] Check '$label' failed after ${duration}s"
    return $rc
  fi

  log "[CHECK-RESULT] $label -> ${output}"
  log "[CHECK] $label completed in ${duration}s"
}

mkdir -p "$LOG_DIR"
: > "$LOG_FILE"

log "Starting refresh pipeline"
log "Host=${SSH_HOST}, DB=${DB_NAME}, User=${REMOTE_PSQL_USER}"
log "Log file: ${LOG_FILE}"

run_remote_sql_file "1/3 merge pre/post malaria cases" "$POST_PRE_SQL"
run_remote_sql_file "2/3 rebuild analytics fact surface" "$BUILD_SURFACE_SQL"
run_remote_sql_file "3/3 create BI-safe superset views" "$CREATE_VIEWS_SQL"

run_remote_sql_one_liner "mv_malaria_post_pre_2023_wide row count" "SELECT count(*)::text FROM analytics.mv_malaria_post_pre_2023_wide;"
run_remote_sql_one_liner "mv_malaria_case_facts_enriched row count" "SELECT count(*)::text FROM analytics.mv_malaria_case_facts_enriched;"
run_remote_sql_one_liner "mv_hf_facility_surface row count" "SELECT count(*)::text FROM analytics.mv_hf_facility_surface;"
run_remote_sql_one_liner "vw_malaria_case_facts_bi row count" "SELECT count(*)::text FROM analytics.vw_malaria_case_facts_bi;"
run_remote_sql_one_liner "vw_malaria_facility_surface_bi row count" "SELECT count(*)::text FROM analytics.vw_malaria_facility_surface_bi;"

log "Refresh pipeline completed successfully"
