"""Conform the Dec 2024 household history (stage 5) to activities/itn/HOUSEHOLD_HISTORY_SCHEMA.md.

System of record: the three post-review files (itn004). Every review row is kept; rows the review
removed carry removed_by_review = yes. Raw values stay next to conformed ones; lineage and the links
to the raw Mongo item and the Access row come from relations/dec2024_review_to_raw_links.tsv.

Writes <OUT>/households.tsv (one row per review row with a household) and <OUT>/visits.tsv (one row
per submission, i.e. one locality visit), and prints basic counts.

Requires duckdb. Usage: python conform_dec2024.py <EXTRACTED_ROOT> <OUT_DIR>
"""
import os
import re
import sys

import duckdb

ROOT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")

def reviewer_delete_column(path):
    """The review file's one delete column besides `deleted`. It is named after a reviewer, so it is found by pattern."""
    with open(os.path.join(ROOT, path), encoding='utf-8') as f:
        header = f.readline().rstrip('\n').split('\t')
    hits = [c for c in header if c != 'deleted' and re.fullmatch(r'.+[._]deleted', c)]
    assert len(hits) == 1, (path, hits)
    return '"' + hits[0] + '"'


con.sql(r"""CREATE MACRO iso_ts(x) AS CASE
    WHEN x IS NULL OR x = '' THEN NULL
    WHEN regexp_full_match(x, '[0-9]{5}(\.[0-9]+)?')
        THEN strftime(TIMESTAMP '1899-12-30 00:00:00' + to_seconds(CAST(round(CAST(x AS DOUBLE) * 86400) AS BIGINT)), '%Y-%m-%d %H:%M:%S')
    ELSE x END""")
con.sql("CREATE MACRO norm_method(x) AS CASE lower(x) WHEN 'addnew' THEN 'addNew' WHEN 'fromlist' THEN 'fromList' ELSE x END")

# Per-phase column mapping onto common names (raw review columns).
PHASES = {
    '1': dict(path='xlsx/datarun_v1_review_data_phase1_final/data_phase1.tsv',
              team_code='teamCode', org_unit='orgUnitCode', ou_source="'review row'",
              workday='coalesce("formData.mainSection.workDay", workDay)',
              status_review='coalesce("formData.mainSection.status", status)', status_top='status',
              completion='"formData.completion_details.completionStatus"', completion_pct='"formData.completion_details.completionPercentage"',
              reason='"formData.status_cancelled_details.notargetingReasons"', reason_other='"formData.status_cancelled_details.otherReasonForNotargeting"',
              merged='"formData.status_merged_details.mergedWithOtherVillage"',
              other_team_num='"formData.status_reassigned_details.targetedByOtherTeamNum"', other_team_name='"formData.status_reassigned_details.targetedByOtherTeamName"',
              settlement='coalesce("formData.households_information.settlement", settlement)',
              reference='NULL',
              removal="CASE WHEN deleted = '1' THEN 'deleted' END",
              dup_flag='duplicate', dup_group='duplicate_code', dup_size='NULL',
              category="CASE WHEN \"Lost_and_found\" = '1' THEN 'recovered (Lost_and_found)' END",
              need_check='"need check"', lost_found='"Lost_and_found"', new_added='NULL', source_batch='NULL',
              wh_name='targetwh'),
    '2': dict(path='xlsx/datarun_v1_review_data_phase2_final/data_phase2.tsv',
              team_code='teamCode', org_unit='orgUnitCode', ou_source="'review row'",
              workday='coalesce("formData.mainSection.workDay", workDay)',
              status_review='coalesce("formData.mainSection.status", status)', status_top='status',
              completion='"formData.completion_details.completionStatus"', completion_pct='"formData.completion_details.completionPercentage"',
              reason='"formData.status_cancelled_details.notargetingReasons"', reason_other='"formData.status_cancelled_details.otherReasonForNotargeting"',
              merged='NULL',
              other_team_num='"formData.status_reassigned_details.targetedByOtherTeamNum"', other_team_name='"formData.status_reassigned_details.targetedByOtherTeamName"',
              settlement='settlement', reference='householdReference',
              removal=("concat_ws(';', CASE WHEN deleted = '1' THEN 'deleted' END, "
                       "CASE WHEN {rdc} = '1' THEN 'reviewer_subset_delete' END, "
                       "CASE WHEN suggested_removal = '1' THEN 'suggested_removal' END)"),
              dup_flag='DupFlag', dup_group='duplicate_criteria', dup_size='dup_criteria_count',
              category=("CASE WHEN coalesce(assignment, '') = '' THEN 're-sent 2025-02-21 (no assignment)' "
                        "WHEN data_source_id = 'new_sent_to_server' THEN 're-sent (new_sent_to_server)' END"),
              need_check='NULL', lost_found='NULL', new_added='newAdded', source_batch='NULL', wh_name='targetwh'),
    '3': dict(path='xlsx/datarun_v1_review_data_phase3_final/phase3_data.tsv',
              team_code='team_code', org_unit='NULL', ou_source="'assignment'",
              workday='workday', status_review='status', status_top='status',
              completion='completion_status', completion_pct='completionPercentage',
              reason='NULL', reason_other='NULL', merged='NULL', other_team_num='NULL', other_team_name='NULL',
              settlement='settelment_type', reference='householdReference',
              removal=("concat_ws(';', CASE WHEN deleted = '1' THEN 'deleted' END, "
                       "CASE WHEN {rdc} IS NOT NULL THEN 'reviewer_delete_flag' END)"),
              dup_flag='DupFlag', dup_group='duplicate_criteria', dup_size='"Count"',
              category="CASE WHEN source IN ('3', '4') THEN 'late upload (source ' || source || ')' END",
              need_check='NULL', lost_found='NULL', new_added='NULL', source_batch='source', wh_name='wh_name'),
}

for _p in PHASES.values():
    if '{rdc}' in _p['removal']:
        _p['removal'] = _p['removal'].replace('{rdc}', reviewer_delete_column(_p['path']))

con.sql(f"CREATE TABLE asg AS SELECT assignment_uid, org_unit_uid, org_unit_code, team_code FROM {t('datarun_config_dec2024/assignment.tsv')}")
con.sql(f"CREATE TABLE links AS SELECT * FROM {t('relations/dec2024_review_to_raw_links.tsv')}")
con.sql(f"CREATE TABLE oulinks AS SELECT review_src_file, review_src_row, org_unit_matches_assignment FROM {t('relations/review_rows_links.tsv')}")
con.sql(f"""CREATE TABLE raw_subs AS SELECT _id AS oid,
    coalesce("formData.mainSection.locationStatus.distributionStatus", "formData.mainSection.locationStatus.status", "formData.mainSection.status") AS raw_status,
    coalesce("formData.mainSection.locationStatus.workDay", "formData.mainSection.workDay") AS raw_workday,
    coalesce("formData.mainSection.locationStatus.rescheduledTo", "formData.status_rescheduled_details.rescheduledTo") AS raw_rescheduled_to
    FROM {t('datarun_v1_mongo/Tcf3Ks9ZRpB__submissions.tsv')}""")
# Some review rows carry no submission id; their linked raw item's parent submission supplies it.
con.sql(f"CREATE TABLE items AS SELECT _id AS item_id, _parent_oid FROM {t('datarun_v1_mongo/Tcf3Ks9ZRpB__repeat_items.tsv')}")

parts = []
for ph, m in PHASES.items():
    con.sql(f"""CREATE TABLE rows_{ph} AS SELECT
        '2024-12' AS campaign, '{ph}' AS phase, 'datarun_v1' AS source_system, 'reviewed' AS record_stage,
        coalesce(r."_id.$oid", it._parent_oid) AS visit_key,
        CASE WHEN r."_id.$oid" IS NOT NULL THEN 'review' WHEN it._parent_oid IS NOT NULL THEN 'raw item parent' END AS visit_key_source,
        r.uid AS submission_uid, r._id AS household_row_id,
        r.assignment AS assignment_uid, a.team_code AS assignment_team_code, r.team AS team_uid, r.{m['team_code']} AS team_code_raw,
        r.whid AS warehouse_id, r.{m['wh_name']} AS warehouse_name,
        coalesce({m['org_unit']}, a.org_unit_code) AS org_unit_code,
        CASE WHEN {m['org_unit']} IS NOT NULL THEN {m['ou_source']} WHEN a.org_unit_code IS NOT NULL THEN 'assignment' END AS org_unit_code_source,
        coalesce({m['workday']}, s.raw_workday) AS workday,
        CASE WHEN {m['workday']} IS NOT NULL THEN 'review' WHEN s.raw_workday IS NOT NULL THEN 'raw' END AS workday_source,
        {m['status_review']} AS status_review, {m['status_top']} AS status_top_raw, s.raw_status, s.raw_rescheduled_to,
        {m['completion']} AS completion_status, {m['completion_pct']} AS completion_percentage,
        {m['reason']} AS notargeting_reason, {m['reason_other']} AS notargeting_other, {m['merged']} AS merged_with,
        {m['other_team_num']} AS other_team_num, {m['other_team_name']} AS other_team_name, {m['settlement']} AS settlement,
        r.householdHeadSerialNumber AS card_number, r.householdName AS household_name, {m['reference']} AS household_reference,
        norm_method(r.inputmethod) AS input_method, r.inputmethod AS input_method_raw,
        r.population, r.malePopulation AS male, r.femalePopulation AS female, r.pregnantWomen AS pregnant,
        r.childrenMaleCount AS children_male, r.childrenFemaleCount AS children_female, r.displacedResidentsCount AS displaced, r.itns AS nets,
        nullif({m['removal']}, '') AS removal_marks,
        {m['dup_flag']} AS duplicate_flag, {m['dup_group']} AS duplicate_group, {m['dup_size']} AS duplicate_group_size,
        {m['category']} AS review_category, {m['need_check']} AS need_check, {m['lost_found']} AS lost_and_found,
        {m['new_added']} AS new_added, {m['source_batch']} AS source_batch,
        iso_ts(r."startEntryTime.$date") AS entered_at, iso_ts(r."finishedEntryTime.$date") AS entry_finished_at,
        iso_ts(r."createdDate.$date") AS created_at, iso_ts(r."lastModifiedDate.$date") AS modified_at,
        l.link_rule AS raw_link_rule, l.mongo_item_id AS raw_item_id, l.mongo_src_row AS raw_src_row, l.access_src_row,
        o.org_unit_matches_assignment,
        r._src_file, r._src_object, r._src_row
      FROM {t(m['path'])} r
      LEFT JOIN asg a ON a.assignment_uid = r.assignment
      LEFT JOIN links l ON l.review_src_file = r._src_file AND l.review_src_row = r._src_row
      LEFT JOIN items it ON it.item_id = l.mongo_item_id
      LEFT JOIN raw_subs s ON s.oid = coalesce(r."_id.$oid", it._parent_oid)
      LEFT JOIN oulinks o ON o.review_src_file = r._src_file AND o.review_src_row = r._src_row""")
    parts.append(f'rows_{ph}')
con.sql('CREATE TABLE allrows AS ' + ' UNION ALL BY NAME '.join(f'SELECT * FROM {p}' for p in parts))
con.sql("""CREATE TABLE hh AS SELECT *, CASE WHEN removal_marks IS NOT NULL THEN 'yes' ELSE 'no' END AS removed_by_review
           FROM allrows WHERE household_row_id IS NOT NULL""")

HH_COLUMNS = ['campaign', 'phase', 'source_system', 'record_stage', 'visit_key', 'visit_key_source', 'submission_uid', 'household_row_id',
              'raw_item_id', 'raw_link_rule', 'org_unit_code', 'org_unit_code_source', 'org_unit_matches_assignment',
              'assignment_uid', 'assignment_team_code', 'team_uid', 'team_code_raw', 'warehouse_id', 'warehouse_name', 'workday', 'workday_source',
              'card_number', 'household_name', 'household_reference', 'input_method', 'input_method_raw',
              'population', 'male', 'female', 'pregnant', 'children_male', 'children_female', 'displaced', 'nets',
              'removed_by_review', 'removal_marks', 'duplicate_flag', 'duplicate_group', 'duplicate_group_size',
              'review_category', 'need_check', 'lost_and_found', 'new_added', 'source_batch',
              'entered_at', 'entry_finished_at', 'created_at', 'modified_at', 'raw_src_row', 'access_src_row',
              '_src_file', '_src_object', '_src_row']
con.sql(f"COPY (SELECT {', '.join(HH_COLUMNS)} FROM hh ORDER BY phase, _src_row::INT) TO '{os.path.join(OUT, 'households.tsv')}' (DELIMITER '\t', HEADER)")

# A visit's value for a field: the most frequent non-empty value among its rows; ties go to the value seen first
# (lowest _src_row). Fields that are not voted on take the first row's non-empty value. Both are deterministic.
MODE_FIELDS = ['warehouse_id', 'warehouse_name', 'org_unit_code', 'org_unit_code_source', 'workday', 'status_review',
               'completion_status', 'completion_percentage', 'notargeting_reason', 'notargeting_other', 'merged_with',
               'other_team_num', 'other_team_name', 'settlement']
con.sql("CREATE TABLE ar AS SELECT *, _src_row::INT AS rn FROM allrows")
for f in MODE_FIELDS:
    con.sql(f"""CREATE TABLE m_{f} AS SELECT phase, visit_key, arg_max(v, n * 1000000000 - fr) AS {f} FROM (
                  SELECT phase, visit_key, {f} AS v, count(*) AS n, min(rn) AS fr FROM ar WHERE {f} IS NOT NULL GROUP BY ALL) GROUP BY ALL""")
con.sql("""CREATE TABLE vbase AS SELECT
    campaign, phase, source_system, record_stage, visit_key,
    arg_min(submission_uid, rn) FILTER (WHERE submission_uid IS NOT NULL) AS submission_uid,
    arg_min(assignment_uid, rn) FILTER (WHERE assignment_uid IS NOT NULL) AS assignment_uid,
    arg_min(assignment_team_code, rn) FILTER (WHERE assignment_team_code IS NOT NULL) AS assignment_team_code,
    count(DISTINCT org_unit_code) AS org_unit_codes, count(DISTINCT status_review) AS visit_status_values,
    arg_min(status_top_raw, rn) FILTER (WHERE status_top_raw IS NOT NULL) AS status_top_raw,
    arg_min(raw_status, rn) FILTER (WHERE raw_status IS NOT NULL) AS visit_status_raw,
    arg_min(raw_rescheduled_to, rn) FILTER (WHERE raw_rescheduled_to IS NOT NULL) AS rescheduled_to_raw,
    count(household_row_id) AS household_rows,
    count(household_row_id) FILTER (WHERE removal_marks IS NULL) AS household_rows_kept,
    sum(TRY_CAST(nets AS INT)) FILTER (WHERE household_row_id IS NOT NULL AND removal_marks IS NULL) AS nets_kept,
    sum(TRY_CAST(population AS INT)) FILTER (WHERE household_row_id IS NOT NULL AND removal_marks IS NULL) AS population_kept,
    min(entered_at) AS entered_at, max(modified_at) AS modified_at,
    CASE WHEN bool_or(raw_status IS NOT NULL OR raw_link_rule IN ('id', 'submission+card', 'submission+name+counts')) THEN 'yes' ELSE 'no' END AS in_raw_export,
    arg_min(_src_file, rn) AS _src_file, arg_min(_src_object, rn) AS _src_object, min(rn) AS _src_row
    FROM ar GROUP BY campaign, phase, source_system, record_stage, visit_key""")
# rows without any submission id share one visit row (visit_key empty); the joins are null-safe for it
joins = ' '.join(f'LEFT JOIN m_{f} ON m_{f}.phase = b.phase AND m_{f}.visit_key IS NOT DISTINCT FROM b.visit_key' for f in MODE_FIELDS)
con.sql(f"""CREATE TABLE visits AS SELECT
    b.campaign, b.phase, b.source_system, b.record_stage, b.visit_key, submission_uid, assignment_uid, assignment_team_code,
    warehouse_id, warehouse_name, org_unit_code, org_unit_codes, org_unit_code_source, workday,
    status_review AS visit_status, visit_status_values, status_top_raw, visit_status_raw,
    completion_status, completion_percentage, notargeting_reason, notargeting_other, merged_with,
    other_team_num, other_team_name, rescheduled_to_raw, settlement,
    household_rows, household_rows_kept, nets_kept, population_kept, entered_at, modified_at, in_raw_export,
    _src_file, _src_object, _src_row
    FROM vbase b {joins}""")
con.sql(f"COPY (SELECT * FROM visits ORDER BY phase, _src_row) TO '{os.path.join(OUT, 'visits.tsv')}' (DELIMITER '\t', HEADER)")

print('households by phase: rows, kept, removed, kept nets, kept people')
for r in con.sql("""SELECT phase, count(*), count(*) FILTER (WHERE removed_by_review = 'no'), count(*) FILTER (WHERE removed_by_review = 'yes'),
                    sum(TRY_CAST(nets AS INT)) FILTER (WHERE removed_by_review = 'no'), sum(TRY_CAST(population AS INT)) FILTER (WHERE removed_by_review = 'no')
                    FROM hh GROUP BY 1 ORDER BY 1""").fetchall():
    print('  ', r)
print('visits by phase and status')
for r in con.sql("SELECT phase, visit_status, count(*), sum(household_rows_kept) FROM visits GROUP BY ALL ORDER BY 1, 3 DESC").fetchall():
    print('  ', r)
print('visit status review vs raw (top)')
for r in con.sql("SELECT phase, visit_status, visit_status_raw, count(*) FROM visits GROUP BY ALL ORDER BY 1, 4 DESC").fetchall():
    print('  ', r)
print('checks: visits with >1 org unit code / >1 status value; households with no org unit code / no workday')
print('  ', con.sql("SELECT count(*) FILTER (WHERE org_unit_codes > 1), count(*) FILTER (WHERE visit_status_values > 1) FROM visits").fetchall(),
      con.sql("SELECT count(*) FILTER (WHERE org_unit_code IS NULL), count(*) FILTER (WHERE workday IS NULL) FROM hh").fetchall())
