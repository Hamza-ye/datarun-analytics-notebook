"""Link the Dec 2024 post-review rows to their DataRun assignment and to the Access DataRun v1 rows.

Reads the extracted TSVs under ROOT and writes ROOT/relations/review_rows_links.tsv
with one row per review row (phases 1-3). It records links only; nothing is
judged or corrected.

- assignment_*: the row's DataRun assignment (datarun_config_dec2024) and its org unit
- row_org_unit: the review row's org unit code (phases 1-2) or name (phase 3)
- org_unit_matches_assignment: yes / no / blank when the row has no value or no assignment;
  phase 3 has no code column, so its locality name is compared with separators (_ - spaces) removed
- access_*: the Access SubmissionTeamHouseData row with the same row id (review `_id` = Access `id`),
  and the org unit uid of its village submission (ParentUniqueUid -> SubmissionTeamVillage.Village)

Usage: python relate_review_rows.py [ROOT]
"""
import csv
import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else \
    '/media/hamza/69BF-4A2F/windows-d-files/recovered/nmcp-files-snt-and-db/itns-campaign-legacy-dbs/extracted'
csv.field_size_limit(1 << 30)
SEP = re.compile(r'[_\s\-]+')


def rows(path):
    with open(os.path.join(ROOT, path), encoding='utf-8', newline='') as f:
        yield from csv.DictReader(f, delimiter='\t', quoting=csv.QUOTE_NONE)


org = {r['org_unit_uid']: r for r in rows('datarun_config_dec2024/org_unit.tsv')}
asg = {r['assignment_uid']: r for r in rows('datarun_config_dec2024/assignment.tsv')}
village_ou = {r['UniqueUid']: r['Village'] for r in rows('ITNSDEC2024/SubmissionTeamVillage.tsv')}
access = {r['id']: (r['_src_row'], village_ou.get(r['ParentUniqueUid'], ''))
          for r in rows('ITNSDEC2024/SubmissionTeamHouseData.tsv')}

REVIEW = [
    ('xlsx/datarun_v1_review_data_phase1_final/data_phase1.tsv', 'orgUnitCode', 'code'),
    ('xlsx/datarun_v1_review_data_phase2_final/data_phase2.tsv', 'orgUnitCode', 'code'),
    ('xlsx/datarun_v1_review_data_phase3_final/phase3_data.tsv', 'orgUnitName', 'name'),
]
OUT_COLUMNS = ['review_src_file', 'review_src_object', 'review_src_row', 'row_id', 'submission_oid', 'assignment_uid',
               'assignment_activity', 'assignment_org_unit_uid', 'assignment_org_unit_code', 'assignment_org_unit_name',
               'row_org_unit', 'row_org_unit_kind', 'org_unit_matches_assignment',
               'access_object', 'access_src_row', 'access_village_org_unit_uid', 'access_village_matches_assignment']
os.makedirs(os.path.join(ROOT, 'relations'), exist_ok=True)
out_path = os.path.join(ROOT, 'relations', 'review_rows_links.tsv')
counts = {}
with open(out_path, 'w', encoding='utf-8', newline='') as out:
    out.write('\t'.join(OUT_COLUMNS) + '\n')
    for path, ou_col, kind in REVIEW:
        c = counts.setdefault(path.split('/')[1], {'rows': 0, 'assignment_found': 0, 'ou_same': 0, 'ou_diff': 0,
                                                   'access_linked': 0, 'diff_access_linked': 0,
                                                   'diff_access_village_is_assignment_ou': 0})
        for r in rows(path):
            c['rows'] += 1
            a = asg.get(r.get('assignment') or '')
            ou = org.get(a['org_unit_uid']) if a else None
            value = (r.get(ou_col) or '').strip()
            expected = (ou['org_unit_code'] if kind == 'code' else ou['org_unit_name']) if ou else ''
            same = value == expected if kind == 'code' else SEP.sub('', value) == SEP.sub('', expected)
            match = '' if not (value and ou) else ('yes' if same else 'no')
            hit = access.get(r.get('_id') or '')
            village_match = '' if not (hit and a and hit[1]) else ('yes' if hit[1] == a['org_unit_uid'] else 'no')
            if a:
                c['assignment_found'] += 1
            c['ou_same'] += match == 'yes'
            c['ou_diff'] += match == 'no'
            c['access_linked'] += bool(hit)
            c['diff_access_linked'] += bool(hit) and match == 'no'
            c['diff_access_village_is_assignment_ou'] += match == 'no' and village_match == 'yes'
            out.write('\t'.join([
                r['_src_file'], r['_src_object'], r['_src_row'], r.get('_id') or '', r.get('_id.$oid') or '',
                r.get('assignment') or '', a['activity_code'] if a else '', a['org_unit_uid'] if a else '',
                ou['org_unit_code'] if ou else '', ou['org_unit_name'] if ou else '', value, kind, match,
                'ITNSDEC2024/SubmissionTeamHouseData' if hit else '', hit[0] if hit else '', hit[1] if hit else '',
                village_match]) + '\n')
for k, v in counts.items():
    print(k, v)
