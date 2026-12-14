#!/usr/bin/env bash
# Rebuilds analytics relations that a source sync dropped, for every activity that lists its surface.
#
# When DataRun adds or removes a column, Airbyte can recreate the source table with DROP ... CASCADE, which drops
# every view and materialized view built on it. An activity's refresh cannot repair that: it only refreshes what
# exists. Each surfaces list names the relations an activity serves, in build order, with the tracked SQL file that
# builds each. This script runs the file of each missing relation, and only those, then the checks of the activities
# it repaired. A relation dropped by a cascade takes its dependents with it, so building the missing ones in list
# order always finds their inputs in place.
#
#   repair_surfaces.sh --check     report what is missing; change nothing (exit 1 if anything is)
#   repair_surfaces.sh             rebuild what is missing, then check
#
# Runs on the analytics server as postgres, or from a workstation with PSQL set, for example:
#   PSQL='ssh nmcp@postgresql.lab sudo -u postgres psql -X -d datarun_meta' upstream/operations/repair_surfaces.sh --check
# ITN keeps its own repair inside activities/itn/operations/refresh_itn.sh, because it also forces its refresh.
set -uo pipefail

root="${SURFACES_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
PSQL="${PSQL:-psql -X -d ${PGDATABASE:-datarun_meta}}"
check_only=false
[[ "${1:-}" == "--check" ]] && check_only=true

run_sql() { $PSQL -q -v ON_ERROR_STOP=1; }  # SQL arrives on stdin, so the same call works over ssh

exec 9>"${TMPDIR:-/tmp}/datarun_repair_surfaces.lock"
flock -n 9 || { echo 'status=already_running'; exit 0; }

existing="$(echo "SELECT n.nspname || '.' || c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                  WHERE c.relkind IN ('r', 'v', 'm', 'p');" | $PSQL -At -q -v ON_ERROR_STOP=1)" \
    || { echo 'status=cannot_read_catalog' >&2; exit 2; }

failed=0 missing_total=0
# The shared reference layer comes first: activities build on it.
for list in "$root"/upstream/operations/surfaces.tsv "$root"/activities/*/operations/surfaces.tsv; do
    [[ -r "$list" ]] || continue
    scripts="$(dirname "$list")/../scripts"
    [[ "$list" == "$root/upstream/"* ]] && scripts="$root/upstream"
    missing=() files=() checks=()
    while IFS=$'\t' read -r name file; do
        [[ -z "$name" || "$name" == \#* ]] && continue
        if [[ "$name" == check ]]; then checks+=("$file"); continue; fi
        grep -qxF "$name" <<<"$existing" && continue
        missing+=("$name")
        [[ " ${files[*]-} " == *" $file "* ]] || files+=("$file")
    done < "$list"
    label="${list#"$root/"}"; label="${label%/operations/surfaces.tsv}"
    if (( ${#missing[@]} == 0 )); then echo "ok      | $label"; continue; fi
    missing_total=$((missing_total + ${#missing[@]}))
    echo "missing | $label | ${missing[*]}"
    $check_only && continue
    outcome=repaired
    for file in "${files[@]}" "${checks[@]}"; do
        if ! run_sql < "$scripts/$file" >"${TMPDIR:-/tmp}/repair_surfaces.out" 2>&1; then
            echo "failed  | $label | $file: $(grep -m1 ERROR "${TMPDIR:-/tmp}/repair_surfaces.out" | cut -c1-300)" >&2
            outcome=failed; failed=1; break
        fi
        echo "ran     | $label | $file"
    done
    echo "$outcome | $label"
done
$check_only && exit $(( missing_total > 0 ))
exit $failed
