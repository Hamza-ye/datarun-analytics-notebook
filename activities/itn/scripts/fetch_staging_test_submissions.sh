#!/usr/bin/env bash
# Fetch ITNS2026 distribution-form submissions made with staging test accounts
# (created_by LIKE 'staging-%') from the DataRun staging database, read-only.
#
# Staging is re-cloned from production at every rehearsal, so fetch a test round
# before the next rehearsal. The test-account filter keeps cloned production
# submissions (real households) out of the repository; household names are not
# exported.
#
# Usage: activities/itn/scripts/fetch_staging_test_submissions.sh [output_dir]
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$here/../fixtures/staging_$(date -u +%F)}"
mkdir -p "$out"

activity_uid='xuWrotiHywD' # ITNS2026
template_uid='Tcf3Ks9ZRpB' # distribution form

scope="SELECT uid FROM public.data_submission
       WHERE activity_uid = '$activity_uid' AND template_uid = '$template_uid'
         AND created_by LIKE 'staging-%'"

query() {
    printf '%s\n' "SET default_transaction_read_only = on;" "$1" |
        ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@product-staging-db.lab \
            "sudo -u postgres psql -d datarun_staging -v ON_ERROR_STOP=1 -X -q -t -A -P pager=off"
}

pretty_json() {
    python3 -m json.tool --indent 2 --no-ensure-ascii
}

query "SELECT COALESCE(json_agg(t ORDER BY t.created_date, t.start_entry_time), '[]')
       FROM (SELECT * FROM public.data_submission WHERE uid IN ($scope)) t;" |
    pretty_json >"$out/data_submission.json"

query "SELECT COALESCE(json_agg(json_build_object(
           'uid', v.uid, 'template_uid', v.template_uid, 'version_number', v.version_number,
           'created_date', v.created_date, 'fields', v.fields, 'sections', v.sections)
           ORDER BY v.version_number), '[]')
       FROM public.data_template_version v
       WHERE v.template_uid = '$template_uid'
         AND v.version_number IN (
             SELECT template_version_no FROM public.data_submission WHERE uid IN ($scope));" |
    pretty_json >"$out/data_template_version.json"

query "COPY (SELECT * FROM analytics.tall_canonical WHERE submission_uid IN ($scope)
             ORDER BY submission_uid, element_path, tall_id)
       TO STDOUT WITH (FORMAT csv, HEADER);" >"$out/tall_canonical.csv"

query "COPY (SELECT * FROM analytics.events WHERE submission_uid IN ($scope)
             ORDER BY submission_uid, event_id)
       TO STDOUT WITH (FORMAT csv, HEADER);" >"$out/events.csv"

query "COPY (SELECT * FROM analytics.submission_keys WHERE submission_uid IN ($scope)
             ORDER BY submission_uid)
       TO STDOUT WITH (FORMAT csv, HEADER);" >"$out/submission_keys.csv"

# Referenced household list entries, without display_name.
query "COPY (
           SELECT re.uid, ou.uid AS org_unit_uid, ou.code AS org_unit_code,
                  act.uid AS first_registered_activity_uid,
                  re.created_by, re.created_date, re.last_modified_date
           FROM public.reference_entry re
           LEFT JOIN public.org_unit ou ON ou.id = re.org_unit_id
           LEFT JOIN public.activity act ON act.id = re.first_registered_activity_id
           WHERE re.uid IN (
               SELECT hh ->> 'householdreference'
               FROM public.data_submission ds
               CROSS JOIN LATERAL jsonb_array_elements(
                   COALESCE(ds.form_data #> '{households_information,householdnames}', '[]'::jsonb)) hh
               WHERE ds.uid IN ($scope))
           ORDER BY re.created_date, re.uid)
       TO STDOUT WITH (FORMAT csv, HEADER);" >"$out/reference_entry.csv"

echo "Fetched into $out:"
wc -l "$out"/*.csv
python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))), "submissions")' "$out/data_submission.json"
