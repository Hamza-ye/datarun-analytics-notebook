#!/usr/bin/env python3
"""ITN analytics command: build the itn_work surface, load the tracked inputs, run the checks.

Everything runs against datarun_meta as postgres through psql over ssh, the repository's usual path:
    ssh nmcp@postgresql.lab "sudo -u postgres psql -X -d datarun_meta -v ON_ERROR_STOP=1 ..."
With ITN_PSQL_LOCAL=1, psql runs on this machine as the current user instead: the report link service does so on the
server, as the read-only itn_reader (../operations/README.md).
The SQL files beside this script define the database objects and their checks; this script runs them in order
and loads the plain-file inputs in ../inputs (see ../inputs/README.md). No database password is used.

Targets: live (src=public, tgt=itn_work), rehearsal (src=itn_rehearsal_src, tgt=itn_rehearsal) and review
(src=itn_review_src, tgt=itn_review: generated mid-phase data for reviewing the dashboard).

Usage:
    python3 activities/itn/scripts/itn.py build [--target live|rehearsal|review]
    python3 activities/itn/scripts/itn.py load-inputs [--target live|rehearsal|review] [--dry-run]
    python3 activities/itn/scripts/itn.py check [--target live|rehearsal|review]
    python3 activities/itn/scripts/itn.py describe [--target live|rehearsal|review]
    python3 activities/itn/scripts/itn.py officer-list
    python3 activities/itn/scripts/itn.py list-health [--phase 0|1|2|3] [--out DIR]
    python3 activities/itn/scripts/itn.py rehearsal [--volume]
    python3 activities/itn/scripts/itn.py review-data [--complete] [--generated] [--history DIR]
    python3 activities/itn/scripts/itn.py validate-dec2024 [--history DIR] [--extracted DIR] [--from-build | --stock]
    python3 activities/itn/scripts/itn.py calibrate-duplicates [--no-write]
    python3 activities/itn/scripts/itn.py briefing [--target live|review] [--phase 1|2|3] [--out DIR]
    python3 activities/itn/scripts/itn.py workbook (--officer CODE | --overview) [--target live|review] [--out DIR]
    python3 activities/itn/scripts/itn.py refresh [--target live|rehearsal|review] [--force]
    python3 activities/itn/scripts/itn.py links [--target live|review] [--bind ADDRESS] [--port N]
    python3 activities/itn/scripts/itn.py load-baseline [--file PATH]

Requires only the Python standard library, plus openpyxl for list-health, workbook and links, and python-pptx for
briefing and links.
"""
import argparse
import csv
import io
import os
import re
import shlex
import subprocess
import sys
from collections import defaultdict
from datetime import date
from pathlib import Path

HERE = Path(__file__).resolve().parent
INPUTS = HERE.parent / 'inputs'  # --inputs overrides it, for testing files elsewhere
HOSTS = ['postgresql.lab', '192.168.1.210']
LOCAL = os.environ.get('ITN_PSQL_LOCAL') == '1'  # psql on this machine as the current user, not over ssh
ACTIVITY_UID = 'xuWrotiHywD'
TARGETS = {'live': ('public', 'itn_work'), 'rehearsal': ('itn_rehearsal_src', 'itn_rehearsal'),
           'review': ('itn_review_src', 'itn_review')}
# The officer file: one row per supervisor (or team without one); only officer_code and code are read, the other
# columns are labels for whoever fills it in (officer-list rewrites them).
OFFICER_COLUMNS = ['officer_code', 'code', 'phase', 'supervisor', 'governorate', 'districts', 'teams', 'warehouses',
                   'note']

# Build order. 'load-inputs' is the input loader below; every other entry is an SQL file in this folder.
BUILD_STEPS = [
    '10_build_itn_work_inputs.sql',
    'load-inputs',
    '13_check_itn_inputs.sql',
    '15_build_itn_submission.sql',
    '20_build_itn_assignment_context.sql',
    '21_check_itn_assignment_context.sql',
    '30_build_itn_visit_fact.sql',
    '31_build_itn_household_fact.sql',
    '32_build_itn_fact_check.sql',
    '33_check_itn_facts.sql',
    '35_build_itn_household_pair.sql',
    '36_check_itn_household_pair.sql',
    '37_build_itn_stock_movement_fact.sql',
    '38_build_itn_stock_day.sql',
    '39_check_itn_stock.sql',
    '40_build_itn_locality_progress.sql',
    '41_check_itn_locality_progress.sql',
    '42_build_itn_team_progress.sql',
    '43_check_itn_team_progress.sql',
    '44_build_itn_list_entry.sql',
    '45_check_itn_list_entry.sql',
    '57_build_itn_stock_pile.sql',
    '58_check_itn_stock_pile.sql',
    '46_build_itn_locality_lineage.sql',
    '47_check_itn_locality_lineage.sql',
    '48_build_itn_column_descriptions.sql',
    '49_check_itn_column_descriptions.sql',
    '60_build_itn_refresh.sql',
]
CHECKS = [s for s in BUILD_STEPS if '_check_' in s]
BRIEFING_LABELS = {'live': 'live', 'review': 'review data: past campaigns replayed', 'rehearsal': 'rehearsal'}
DESCRIBE_STEP = '48_build_itn_column_descriptions.sql'  # rerun after every input load: texts cite thresholds
DESCRIPTION_COLUMNS = ['column', 'relation', 'label_en', 'label_ar', 'description_en', 'description_ar']
PLACEHOLDER = re.compile(r'\{[^{}]*\}')

THRESHOLDS = {'plan_ratio_low', 'plan_ratio_high', 'plan_ratio_wide_low', 'plan_ratio_wide_high',
              'people_per_net_low', 'people_per_net_high', 'people_per_net_strong_low', 'people_per_net_strong_high',
              'household_size_large', 'under5_share_high', 'pregnant_share_high', 'female_check_min_people',
              'identical_min_people', 'identical_group_min', 'village_check_min_households', 'name_reuse_min_rows',
              'team_behind_points', 'plan_extreme_low', 'plan_extreme_high',
              # the duplicate-pair score's weights and thresholds, written by calibrate-duplicates (itn014)
              'dup_w_name_exact',
              'dup_w_name_one_edit',
              'dup_w_name_two_edits',
              'dup_w_name_different',
              'dup_w_card_equal',
              'dup_w_card_different',
              'dup_w_card_missing',
              'dup_w_people_equal',
              'dup_w_people_different',
              'dup_w_nets_equal',
              'dup_w_nets_different',
              'dup_w_team_same',
              'dup_w_team_different',
              'dup_w_day_same',
              'dup_w_day_different',
              'dup_w_visit_same',
              'dup_w_visit_different',
              'dup_w_entry_same',
              'dup_w_entry_different',
              'dup_score_likely',
              'dup_score_possible'}
NUMBER = re.compile(r'^-?\d+(\.\d+)?$')


class InputError(Exception):
    pass


def psql(sql, src, tgt, tuples=False, readonly=False, unaligned=False, variables=None):
    """Run SQL text through psql on the analytics server; return stdout, or exit with psql's error."""
    args = ['-X', '-q', '-d', 'datarun_meta', '-v', 'ON_ERROR_STOP=1',
            '-v', f'src={src}', '-v', f'tgt={tgt}', '-v', f'activity_uid={ACTIVITY_UID}']
    for name, value in (variables or {}).items():
        args += ['-v', f'{name}={value}']
    if tuples:
        args += ['-A', '-t', '-F', '\t']
    elif unaligned:
        args += ['-A', '-F', '\t']
    if readonly:
        sql = 'SET default_transaction_read_only = on;\n' + sql
    if LOCAL:
        result = subprocess.run(['psql'] + args, input=sql, capture_output=True, text=True)
        if result.returncode != 0:
            sys.stderr.write(result.stdout + result.stderr)
            sys.exit(f'psql failed (exit {result.returncode})')
        return result.stdout
    remote = 'sudo -u postgres psql ' + ' '.join(shlex.quote(a) for a in args)
    result = None
    # Large uploads (rehearsal and review rows) are mostly text: compress them, since the link, not the server, is slow.
    ssh = ['ssh', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10'] + (['-C'] if len(sql) > 1_000_000 else [])
    for host in HOSTS:
        result = subprocess.run(ssh + [f'nmcp@{host}', remote], input=sql, capture_output=True, text=True)
        if result.returncode == 255 and 'resolve' in result.stderr.lower():
            continue  # host name not resolved: try the address
        break
    if result.returncode != 0:
        sys.stderr.write(result.stdout + result.stderr)
        sys.exit(f'psql failed (exit {result.returncode})')
    return result.stdout


def run_file(name, src, tgt, variables=None):
    print(f'== {name}')
    out = psql((HERE / name).read_text(encoding='utf-8'), src, tgt, variables=variables)
    if out.strip():
        print(out.rstrip())


def read_csv(name):
    path = INPUTS / name
    with open(path, newline='', encoding='utf-8-sig') as f:  # utf-8-sig accepts the BOM Excel writes
        rows = list(csv.DictReader(f))
    # Skip rows left empty by spreadsheet editing; keep the spreadsheet row number for messages.
    return [(i, {k: (v or '').strip() for k, v in r.items() if k}) for i, r in enumerate(rows, start=2)
            if any((v or '').strip() for v in r.values())]


def lookups(src, tgt):
    """Codes the inputs may refer to, read from the source schema."""
    sql = r"""
SELECT 'team', t.code, t.uid FROM :"src".team t JOIN :"src".activity a ON a.id = t.activity_id
 WHERE a.uid = :'activity_uid' AND NOT coalesce(t.disabled, false);
SELECT 'managed', m.code, s.uid FROM :"src".team_managed_teams l
  JOIN :"src".team m ON m.id = l.team_id JOIN :"src".team s ON s.id = l.managed_team_id
  JOIN :"src".activity a ON a.id = m.activity_id
 WHERE a.uid = :'activity_uid' AND NOT coalesce(m.disabled, false) AND NOT coalesce(s.disabled, false);
SELECT 'warehouse', ou.code, t.uid FROM :"src".assignment s
  JOIN :"src".team t ON t.id = s.team_id JOIN :"src".activity a ON a.id = s.activity_id
  JOIN :"src".org_unit ou ON ou.id = s.org_unit_id
 WHERE a.uid = :'activity_uid' AND ou.level = 4 AND s.forms LIKE '%oHpNiSgUOT4%'
   AND NOT coalesce(s.deleted, false) AND s.deleted_at IS NULL;
SELECT DISTINCT 'district', d.code, d.name FROM :"src".assignment s
  JOIN :"src".activity a ON a.id = s.activity_id
  JOIN :"src".org_unit l ON l.id = s.org_unit_id AND l.level = 5
  JOIN :"src".org_unit sd ON sd.id = l.parent_id JOIN :"src".org_unit d ON d.id = sd.parent_id
 WHERE a.uid = :'activity_uid' AND NOT coalesce(s.deleted, false) AND s.deleted_at IS NULL;
SELECT 'submission', ds.uid, '' FROM :"src".data_submission ds WHERE ds.activity_uid = :'activity_uid';
"""
    found = defaultdict(lambda: defaultdict(set))
    for line in psql(sql, src, tgt, tuples=True, readonly=True).splitlines():
        kind, code, value = (line.split('\t') + ['', ''])[:3]
        found[kind][code].add(value)
    return found


def build_inputs(src, tgt):
    """Validate the input files; return (parameter rows, officer rows, description rows, warnings). Raise InputError
    on any error."""
    found = lookups(src, tgt)
    errors, warnings, params, officers = [], [], {}, []

    def add(file, row, key, value, note):
        if key in params:
            errors.append(f'{file} row {row}: {key} is given twice')
        params[key] = (value, note)

    for row, r in read_csv('itn_parameter.csv'):
        name, phase, day, value = r.get('parameter', ''), r.get('phase', ''), r.get('day', ''), r.get('value', '')
        where = f'itn_parameter.csv row {row}'
        if phase not in ('', '1', '2', '3') or day not in ('', '1', '2', '3', '4', '5', '6'):
            errors.append(f'{where}: phase must be empty or 1-3, day empty or 1-6')
            continue
        if name in THRESHOLDS:
            if phase or day or not NUMBER.match(value):
                errors.append(f'{where}: {name} needs a number and no phase or day')
                continue
        elif name in ('distribution_date', 'phase_start'):
            try:
                date.fromisoformat(value)
            except ValueError:
                errors.append(f'{where}: {name} needs a date as YYYY-MM-DD, not {value!r}')
                continue
            if name == 'distribution_date' and not (phase and day):
                errors.append(f'{where}: distribution_date needs a phase and a day')
                continue
            if name == 'phase_start' and (not phase or day):
                errors.append(f'{where}: phase_start needs a phase and no day')
                continue
        else:
            errors.append(f'{where}: unknown parameter {name!r}')
            continue
        add('itn_parameter.csv', row, (name, int(phase or 0), int(day or 0), ''), value, r.get('note') or None)
    missing = THRESHOLDS - {k[0] for k in params}
    if missing:
        errors.append(f'itn_parameter.csv: thresholds missing: {", ".join(sorted(missing))}')

    districts = found['district']
    for row, r in read_csv('itn_district_pace.csv'):
        code, pace = r.get('district', ''), r.get('pace_people', '')
        if code not in districts:
            errors.append(f'itn_district_pace.csv row {row}: {code!r} is not a district of an ITNS2026 village')
            continue
        if not NUMBER.match(pace) or float(pace) <= 0:
            errors.append(f'itn_district_pace.csv row {row}: pace_people must be a positive number')
            continue
        note = f"{r.get('pace_source', '')}; {r.get('household_team_days', '0')} household and " \
               f"{r.get('village_team_days', '0')} village-report team-days"
        add('itn_district_pace.csv', row, ('past_pace_people', 0, 0, code), pace, note)
    without_pace = set(districts) - {k[3] for k in params if k[0] == 'past_pace_people'}
    if without_pace:
        errors.append(f'itn_district_pace.csv: no pace for districts {", ".join(sorted(without_pace))}')

    for row, r in read_csv('itn_declared_tests.csv'):
        uid = r.get('submission_uid', '')
        if not uid:
            errors.append(f'itn_declared_tests.csv row {row}: submission_uid is empty')
            continue
        if uid not in found['submission']:
            warnings.append(f'itn_declared_tests.csv row {row}: {uid} is not (yet) an ITNS2026 submission')
        add('itn_declared_tests.csv', row, ('declared_test', 0, 0, uid), '1', r.get('note') or None)

    team_officer, team_code = {}, {uid: code for code, uids in found['team'].items() for uid in uids}
    waiting = 0  # rows without an officer yet: their teams keep the supervisor code as officer
    for row, r in read_csv('itn_officer_team.csv'):
        officer, code = r.get('officer_code', ''), r.get('code', '')
        where = f'itn_officer_team.csv row {row}'
        if not officer:
            waiting += 1
            continue
        if not code:
            errors.append(f'{where}: officer {officer!r} needs a code (supervisor, team or warehouse)')
            continue
        # A supervisor code stands for the teams it manages (supervisor teams are teams too, so check it first).
        teams = found['managed'].get(code) or found['team'].get(code) or found['warehouse'].get(code)
        if not teams:
            errors.append(f'{where}: {code!r} is not a team, supervisor or warehouse code of ITNS2026')
            continue
        clashes = defaultdict(list)  # (other officer, its row) -> team codes already under that officer
        for team_uid in teams:
            previous = team_officer.get(team_uid)
            if previous and previous[0] != officer:
                clashes[(previous[0], previous[2])].append(team_code.get(team_uid, team_uid))
            team_officer[team_uid] = (officer, code, row)
        for (other, other_row), codes in clashes.items():
            errors.append(f'{where}: teams {", ".join(sorted(codes, key=lambda c: (len(c), c)))} of {code} are already '
                          f'under officer {other} (row {other_row})')
    officers = [(uid, o, c) for uid, (o, c, _) in sorted(team_officer.items())]
    if waiting:
        warnings.append(f'itn_officer_team.csv: {waiting} rows have no officer yet; their teams keep the supervisor '
                        f'code as officer')

    descriptions = column_descriptions(errors)
    lineage = lineage_inputs(errors)
    if errors:
        raise InputError('\n'.join(errors))
    rows = [(k[0], k[1], k[2], k[3], v, n) for k, (v, n) in sorted(params.items())]
    return rows, officers, descriptions, lineage, warnings


# The past side of the locality lineage (roadmap D3), generated by scripts/legacy/locality_lineage.py: per file, its
# table, columns (the leading ones form the key), the text columns and the counts that may be empty.
LINEAGE_INPUTS = {
    'itn_past_locality.csv': ('itn_past_locality', 3, [
        'campaign', 'phase', 'locality_code', 'planned_households', 'planned_people', 'planned_nets',
        'recorded_households', 'recorded_people', 'recorded_nets', 'kept_households', 'kept_people', 'kept_nets',
        'from_list_households'],
        {'campaign', 'phase', 'locality_code'},
        {'planned_households', 'planned_people', 'planned_nets', 'from_list_households'}),
}


def lineage_inputs(errors):
    """Rows of the lineage files, per table (empty when a file is absent); problems go to errors."""
    out = {}
    for file, (table, keys, columns, texts, optional) in LINEAGE_INPUTS.items():
        out[table], seen = [], set()
        if not (INPUTS / file).exists():
            continue
        found = read_csv(file)
        if found and list(found[0][1]) != columns:
            errors.append(f'{file}: the header must be {",".join(columns)}; regenerate it')
            continue
        for row, r in found:
            where, key = f'{file} row {row}', tuple(r[c] for c in columns[:keys])
            bad = [c for c in columns if c not in texts and not re.fullmatch(r'\d+' if c not in optional else r'\d*', r[c])]
            if bad or not re.fullmatch(r'\d*', r['locality_code']) or not key[0]:
                errors.append(f'{where}: needs its key and whole numbers ({", ".join(bad) or "locality_code"})')
                continue
            if key in seen:
                errors.append(f'{where}: {" ".join(key)} is given twice')
                continue
            seen.add(key)
            out[table].append([r[c] for c in columns])
    return out


def lineage_sql(tables):
    """SQL that replaces each lineage table with the given rows, inside the caller's transaction."""
    sql = []
    for file, (table, _, columns, texts, _) in LINEAGE_INPUTS.items():
        names = ', '.join(columns)
        sql.append(f"""CREATE TEMP TABLE stage_{table} ON COMMIT DROP AS SELECT {names} FROM :"tgt".{table} WITH NO DATA;
COPY stage_{table} FROM STDIN WITH (FORMAT csv, FORCE_NOT_NULL ({', '.join(c for c in columns if c in texts)}));
{csv_block(tables[table])}\\.
DELETE FROM :"tgt".{table};
INSERT INTO :"tgt".{table} ({names}) SELECT {names} FROM stage_{table};
SELECT format('{table}: %s rows', (SELECT count(*) FROM stage_{table}));
""")
    return ''.join(sql)


def column_descriptions(errors):
    """Rows of itn_column_descriptions.csv in DESCRIPTION_COLUMNS order; problems are appended to errors. Whether
    every output column is described is checked in the database, against the built relations (step 49)."""
    file, seen, out = 'itn_column_descriptions.csv', set(), []
    rows = read_csv(file)
    if rows and set(DESCRIPTION_COLUMNS) - set(rows[0][1]):
        errors.append(f'{file}: the header must be {",".join(DESCRIPTION_COLUMNS)}')
        return out
    for row, r in rows:
        where, key = f'{file} row {row}', (r['column'], r['relation'])
        if not re.fullmatch(r'[a-z_][a-z0-9_]*', r['column']) or not re.fullmatch(r'(itn_[a-z0-9_]+)?', r['relation']):
            errors.append(f'{where}: column must be a column name, and relation empty or an itn_ relation name')
            continue
        if key in seen:
            errors.append(f'{where}: {r["column"]} {r["relation"] or "(every relation)"} is given twice')
            continue
        seen.add(key)
        if not all(r[c] for c in DESCRIPTION_COLUMNS[2:]):
            errors.append(f'{where}: {r["column"]} needs both labels and both descriptions')
            continue
        if any(ch in r[c] for c in DESCRIPTION_COLUMNS[2:] for ch in '\t\r\n'):
            errors.append(f'{where}: {r["column"]}: each label and description is one line, without tabs')
            continue
        for text in (r['description_en'], r['description_ar']):
            for p in PLACEHOLDER.findall(text):
                name = re.fullmatch(r'\{([a-z0-9_]+)(:%)?\}', p)
                if not name or name.group(1) not in THRESHOLDS:
                    errors.append(f'{where}: {p} is not a threshold of itn_parameter.csv (write {{name}} or {{name:%}})')
        out.append([r[c] for c in DESCRIPTION_COLUMNS])
    return out


BASELINE_COLUMNS = ['route_version', 'route_phase', 'route_locality_code', 'base_campaign', 'history', 'history_row',
                    'history_phase', 'past_code', 'planning_code', 'rule', 'household_key', 'visit_key', 'household_name',
                    'card_number', 'population', 'nets', 'removed_by_review', 'planner_marks', 'our_exclusion',
                    'our_exclusion_reason', 'datarun_uid', 'datarun_locality', 'default_selection']


def load_baseline(src, tgt, path):
    """Replace itn_list_household with the baseline file (scripts/legacy/list_baseline.py, roadmap A8 L3), in one
    transaction. The file holds household names and stays on the drive; only its rows travel, to the analytics server."""
    with open(path, encoding='utf-8', newline='') as f:
        reader = csv.reader(f, delimiter='\t')
        header = next(reader)
        if header != BASELINE_COLUMNS:
            sys.exit(f'{path}: the header must be {",".join(BASELINE_COLUMNS)}; rebuild it with list_baseline.py')
        rows = list(reader)
    names = ', '.join(BASELINE_COLUMNS)
    count = lambda c: f"CASE WHEN {c} ~ '^\\d+(\\.\\d+)?$' THEN round({c}::numeric)::int END"
    print(psql(f"""\\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '30min';  -- the time goes into streaming 70 MB over the link, not into the database
CREATE TEMP TABLE stage_baseline ({', '.join(c + ' text' for c in BASELINE_COLUMNS)}) ON COMMIT DROP;
COPY stage_baseline FROM STDIN WITH (FORMAT csv);
{csv_block(rows)}\\.
DELETE FROM :"tgt".itn_list_household;
INSERT INTO :"tgt".itn_list_household ({names})
SELECT route_version, nullif(route_phase, '')::smallint, route_locality_code, base_campaign, history, history_row::int,
       nullif(history_phase, ''), nullif(past_code, ''), nullif(planning_code, ''), nullif(rule, ''), nullif(household_key, ''),
       nullif(visit_key, ''), nullif(household_name, ''), nullif(card_number, ''), {count('population')}, {count('nets')},
       removed_by_review = 'yes', nullif(planner_marks, ''), nullif(our_exclusion, ''), nullif(our_exclusion_reason, ''),
       nullif(datarun_uid, ''), nullif(datarun_locality, ''), default_selection = 'yes'
FROM stage_baseline;
ANALYZE :"tgt".itn_list_household;
SELECT format('itn_list_household: %s households on %s localities; %s in the default selection; %s with a DataRun entry',
              count(*), count(DISTINCT route_locality_code), count(*) FILTER (WHERE default_selection),
              count(datarun_uid)) FROM :"tgt".itn_list_household;
COMMIT;
""", src, tgt, tuples=True).rstrip())


def csv_block(rows):
    buf = io.StringIO()
    csv.writer(buf, lineterminator='\n').writerows(rows)
    return buf.getvalue()


def description_sql(descriptions):
    """SQL that replaces the target's itn_column_description with the given rows, inside the caller's transaction."""
    return f"""CREATE TEMP TABLE stage_description (column_name text, relation text, label_en text, label_ar text,
                                     description_en text, description_ar text) ON COMMIT DROP;
COPY stage_description FROM STDIN WITH (FORMAT csv, FORCE_NOT_NULL (relation));
{csv_block(descriptions)}\\.
WITH changed AS (
    INSERT INTO :"tgt".itn_column_description AS d (column_name, relation, label_en, label_ar, description_en, description_ar)
    SELECT column_name, relation, label_en, label_ar, description_en, description_ar FROM stage_description
    ON CONFLICT (column_name, relation) DO UPDATE SET label_en = excluded.label_en, label_ar = excluded.label_ar,
        description_en = excluded.description_en, description_ar = excluded.description_ar, loaded_at = now()
    WHERE (d.label_en, d.label_ar, d.description_en, d.description_ar)
          IS DISTINCT FROM (excluded.label_en, excluded.label_ar, excluded.description_en, excluded.description_ar)
    RETURNING (xmax = 0) AS inserted),
removed AS (
    DELETE FROM :"tgt".itn_column_description d WHERE NOT EXISTS (
        SELECT 1 FROM stage_description s WHERE (s.column_name, s.relation) = (d.column_name, d.relation))
    RETURNING 1)
SELECT format('itn_column_description: %s added, %s changed, %s removed',
              (SELECT count(*) FILTER (WHERE inserted) FROM changed), (SELECT count(*) FILTER (WHERE NOT inserted) FROM changed),
              (SELECT count(*) FROM removed));
"""


def describe(src, tgt):
    """Load only the column descriptions and publish them (step 48). Safe on every target: parameters, including a
    review or rehearsal build's own calendar, are left as they are."""
    print('== describe')
    errors = []
    descriptions = column_descriptions(errors)
    if errors:
        sys.exit('Descriptions refused, nothing was written:\n' + '\n'.join(errors))
    print(psql("\\set ON_ERROR_STOP on\nBEGIN;\n" + description_sql(descriptions) + "COMMIT;\n", src, tgt,
               tuples=True).rstrip())
    run_file(DESCRIBE_STEP, src, tgt)


def load_inputs(src, tgt, dry_run=False):
    print('== load-inputs')
    try:
        params, officers, descriptions, lineage, warnings = build_inputs(src, tgt)
    except InputError as e:
        sys.exit(f'Inputs refused, nothing was written:\n{e}')
    for w in warnings:
        print(f'warning: {w}')
    print(f'{len(params)} parameter rows, {len(officers)} officer-team rows, {len(descriptions)} column descriptions and '
          f'{" and ".join(f"{len(rows)} {table} rows" for table, rows in lineage.items())} are valid.')
    if dry_run:
        return
    sql = f"""\\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '5min';
CREATE TEMP TABLE stage_parameter (parameter text, phase smallint, day smallint, scope text, value text, note text)
    ON COMMIT DROP;
CREATE TEMP TABLE stage_officer (team_uid text, officer_code text, source_code text) ON COMMIT DROP;
COPY stage_parameter FROM STDIN WITH (FORMAT csv, FORCE_NOT_NULL (scope));
{csv_block(params)}\\.
COPY stage_officer FROM STDIN WITH (FORMAT csv);
{csv_block(officers)}\\.
WITH changed AS (
    INSERT INTO :"tgt".itn_parameter AS p (parameter, phase, day, scope, value, note)
    SELECT parameter, phase, day, scope, value, note FROM stage_parameter
    ON CONFLICT (parameter, phase, day, scope) DO UPDATE SET value = excluded.value, note = excluded.note, loaded_at = now()
    WHERE (p.value, p.note) IS DISTINCT FROM (excluded.value, excluded.note)
    RETURNING (xmax = 0) AS inserted),
removed AS (
    DELETE FROM :"tgt".itn_parameter p WHERE NOT EXISTS (
        SELECT 1 FROM stage_parameter s WHERE (s.parameter, s.phase, s.day, s.scope) = (p.parameter, p.phase, p.day, p.scope))
    RETURNING 1)
SELECT format('itn_parameter: %s added, %s changed, %s removed',
              (SELECT count(*) FILTER (WHERE inserted) FROM changed), (SELECT count(*) FILTER (WHERE NOT inserted) FROM changed),
              (SELECT count(*) FROM removed));
WITH changed AS (
    INSERT INTO :"tgt".itn_officer_team AS o (team_uid, officer_code, source_code)
    SELECT team_uid, officer_code, source_code FROM stage_officer
    ON CONFLICT (team_uid) DO UPDATE SET officer_code = excluded.officer_code, source_code = excluded.source_code, loaded_at = now()
    WHERE (o.officer_code, o.source_code) IS DISTINCT FROM (excluded.officer_code, excluded.source_code)
    RETURNING (xmax = 0) AS inserted),
removed AS (
    DELETE FROM :"tgt".itn_officer_team o WHERE NOT EXISTS (SELECT 1 FROM stage_officer s WHERE s.team_uid = o.team_uid)
    RETURNING 1)
SELECT format('itn_officer_team: %s added, %s changed, %s removed',
              (SELECT count(*) FILTER (WHERE inserted) FROM changed), (SELECT count(*) FILTER (WHERE NOT inserted) FROM changed),
              (SELECT count(*) FROM removed));
{description_sql(descriptions)}{lineage_sql(lineage)}COMMIT;
"""
    print(psql(sql, src, tgt, tuples=True).rstrip())


DRIVE = Path('/media/hamza/69BF-4A2F/windows-d-files/recovered/nmcp-files-snt-and-db')
# Only these columns become numbers in Excel; codes stay text so they keep every digit.
NUMERIC_COLUMNS = {'phase', 'level', 'planned_people', 'planned_nets', 'listed_households', 'entries',
                   'planned_people_per_listed_household', 'repeated_name_groups', 'entries_in_repeated_groups'}


def officer_list(src, tgt):
    """Rewrite inputs/itn_officer_team.csv with one row per current supervisor (and per team without one), keeping
    every officer code and note already filled in, so the operation room only types officer codes next to them."""
    sql = r"""
SELECT coalesce(c.supervisor_team, c.team_code),
       coalesce(c.supervisor_name, 'no supervisor: ' || c.team_name),
       coalesce(min(c.phase)::text, ''),
       coalesce(string_agg(DISTINCT c.governorate, ' / '), ''),
       coalesce(string_agg(DISTINCT c.district, ' / '), ''),
       count(DISTINCT c.team_code)::text,
       coalesce(string_agg(DISTINCT c.warehouse, ' / '), '')
FROM :"tgt".itn_assignment_context c
GROUP BY 1, 2
ORDER BY 3, 4, 5, length(coalesce(c.supervisor_team, c.team_code)), 1;
"""
    current = [line.split('\t') for line in psql(sql, src, tgt, tuples=True, readonly=True).splitlines() if line]
    path = INPUTS / 'itn_officer_team.csv'
    filled = {r['code']: r for _, r in read_csv('itn_officer_team.csv') if r.get('officer_code') or r.get('note')}
    rows = []
    for code, label, phase, governorate, districts, teams, warehouses in current:
        old = filled.pop(code, {})
        rows.append({'officer_code': old.get('officer_code', ''), 'code': code, 'phase': phase, 'supervisor': label,
                     'governorate': governorate, 'districts': districts, 'teams': teams, 'warehouses': warehouses,
                     'note': old.get('note', '')})
    kept = [r for r in filled.values() if r.get('officer_code')]  # team or warehouse codes entered by hand
    for r in kept:
        rows.append({k: r.get(k, '') for k in OFFICER_COLUMNS})
    with open(path, 'w', newline='', encoding='utf-8-sig') as f:  # the BOM lets Excel show Arabic labels
        writer = csv.DictWriter(f, fieldnames=OFFICER_COLUMNS, lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    print(f'{path}: {len(current)} supervisor and unsupervised-team rows, '
          f'{sum(1 for r in rows if r["officer_code"])} with an officer; {len(kept)} hand-entered rows kept.')


def sections(text):
    """Split psql unaligned output into {section: (header, rows)} at the '@@name' marker lines."""
    out, name, lines = {}, None, []
    for line in text.splitlines() + ['@@end']:
        if line.startswith('@@'):
            if name:
                out[name] = (lines[0].split('\t') if lines else [], [l.split('\t') for l in lines[1:]])
            name, lines = line[2:].strip(), []
        elif name is not None and line != '':
            lines.append(line)
    return out


def list_health(src, tgt, phase, out_dir):
    try:
        from openpyxl import Workbook
        from openpyxl.styles import Font, PatternFill
    except ImportError:
        sys.exit('list-health needs openpyxl: python3 -m pip install --user openpyxl')
    print('== list-health')
    text = psql((HERE / '01_profile_itn_household_list_health.sql').read_text(encoding='utf-8'), src, tgt,
                unaligned=True, variables={'phase': phase})
    data = sections(text)
    loc_head, loc_rows = data['localities']
    col = {c: i for i, c in enumerate(loc_head)}
    num = lambda v: float(v) if v not in ('', None) else 0.0
    summary = defaultdict(lambda: [0, 0, 0, 0.0, 0.0, 0.0])
    for r in loc_rows:
        for key in (r[col['phase']], 'all'):
            s = summary[key]
            s[0] += 1
            s[1] += r[col['no_list']] != 'yes'
            s[2] += r[col['no_list']] == 'yes'
            s[3] += num(r[col['listed_households']])
            s[4] += num(r[col['repeated_name_groups']])
            s[5] += num(r[col['entries_in_repeated_groups']])
    outside = data['outside_2026_units'][1]
    outside_entries = sum(int(r[-1]) for r in outside)

    wb = Workbook()
    ws = wb.active
    ws.title = 'Summary'
    as_of = data['as_of'][1][0][0] if data['as_of'][1] else ''
    ws.append(['ITN household list health', f'phase {phase}' if phase else 'all phases'])
    ws.append(['Run on', date.today().isoformat(), 'List synced at (UTC)', as_of])
    ws.append([])
    ws.append(['Phase', 'Localities', 'With a list', 'Without a list', 'Listed entries', 'Repeated-name groups',
               'Entries in repeated groups'])
    for key in sorted(k for k in summary if k != 'all') + ['all']:
        s = summary[key]
        ws.append([key, s[0], s[1], s[2], int(s[3]), int(s[4]), int(s[5])])
    ws.append([])
    ws.append(['Listed entries on units that are not 2026 assignments', outside_entries, f'{len(outside)} units'])
    ws.append([])
    for note in ('Listed: list entries that existed before the campaign (no first activity).',
                 'Repeated names: two or more entries in one locality with the same normalised name.',
                 'Without a list is expected for villages new to campaigns that recorded names.',
                 'This file carries household names: keep it outside the repository.'):
        ws.append([note])
    for cell in ws[1] + ws[4]:
        cell.font = Font(bold=True)

    sheets = [('Localities', 'localities', True), ('Repeated names', 'repeated_names', True),
              ('Outside 2026 units', 'outside_2026_units', True)]
    amber = PatternFill('solid', fgColor='FFE9B3')
    for title, key, rtl in sheets:
        head, rows = data[key]
        sh = wb.create_sheet(title)
        sh.sheet_view.rightToLeft = rtl
        sh.append(head)
        for r in rows:
            sh.append([float(v) if h in NUMERIC_COLUMNS and NUMBER.match(v) else v for h, v in zip(head, r)])
        for cell in sh[1]:
            cell.font = Font(bold=True)
        sh.freeze_panes = 'A2'
        sh.auto_filter.ref = sh.dimensions
        for i, h in enumerate(head, start=1):
            width = max([len(h)] + [len(str(r[i - 1])) for r in rows[:500] if len(r) >= i]) + 2
            sh.column_dimensions[sh.cell(1, i).column_letter].width = min(width, 60)
        if key == 'localities' and 'no_list' in head:
            c = head.index('no_list') + 1
            for row in sh.iter_rows(min_row=2):
                if row[c - 1].value == 'yes':
                    for cell in row:
                        cell.fill = amber

    if out_dir is None:
        out_dir = (DRIVE / 'itns-2026-outputs' / 'list_health') if DRIVE.exists() else \
            (Path.home() / 'itn_outputs' / 'list_health')
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f'itn_list_health_{"phase" + str(phase) if phase else "all"}_{date.today().isoformat()}.xlsx'
    wb.save(path)
    print(f'Wrote {path}')
    for key in sorted(k for k in summary if k != 'all') + ['all']:
        s = summary[key]
        print(f'phase {key}: {s[0]} localities, {s[1]} with a list, {s[2]} without, {int(s[3])} entries, '
              f'{int(s[4])} repeated-name groups holding {int(s[5])} entries')
    print(f'outside 2026 units: {outside_entries} entries on {len(outside)} units')


def refresh(src, tgt, force=False):
    """Run the refresh procedure once; return its log row."""
    psql(f'CALL "{tgt}".itn_refresh(force => {str(force).lower()});', src, tgt)
    return psql(f"""SELECT format('run %s: %s in %s s; newest submission %s; %s', run_id, outcome,
       round(extract(epoch FROM finished_at - started_at)::numeric, 1), coalesce(newest_source_at::text, 'none'),
       coalesce(message, check_results::text, '')) FROM "{tgt}".itn_refresh_log ORDER BY run_id DESC LIMIT 1;""",
                src, tgt, tuples=True).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest='command', required=True)
    p = sub.add_parser('rehearsal', help='build itn_rehearsal from synthetic cases and fixtures, and check them')
    p.add_argument('--volume', action='store_true', help='also generate a full campaign of visits (slow)')
    p = sub.add_parser('review-data', help='build itn_review: past campaigns replayed on the 2026 route, phase 1 on '
                                           'its fourth day, for reviewing the dashboard')
    p.add_argument('--complete', action='store_true', help='keep every replayed upload, not only those received by now')
    p.add_argument('--generated', action='store_true', help='hash-generated uploads instead of past campaigns')
    p.add_argument('--history', type=Path, help='folder of the conformed household histories (default: the drive)')
    p = sub.add_parser('validate-dec2024', help='replay Dec 2024 on its own configuration and compare with the '
                                                'operation room\'s recorded outcomes')
    p.add_argument('--history', type=Path, help='folder of the conformed Dec 2024 history (default: the drive)')
    p.add_argument('--extracted', type=Path, help='folder of the legacy extracts (default: the drive)')
    p.add_argument('--from-build', action='store_true', help='keep the loaded source; rebuild the analytics only')
    p.add_argument('--stock', action='store_true', help='keep the loaded households; reload the stock submissions, then rebuild')
    p = sub.add_parser('calibrate-duplicates', help='fit the duplicate-pair score on the reviewed past campaigns and '
                                                    'write its weights to inputs/itn_parameter.csv')
    p.add_argument('--no-write', action='store_true', help='report only; leave the parameter file as it is')
    p = sub.add_parser('officer-list', help='rewrite inputs/itn_officer_team.csv from the current supervisors')
    p.add_argument('--inputs', type=Path, help='folder of input files (default: activities/itn/inputs)')
    p = sub.add_parser('list-health')
    p.add_argument('--phase', type=int, choices=(0, 1, 2, 3), default=0, help='0 = every phase')
    p.add_argument('--out', type=Path, help='output folder (default: the external drive, else ~/itn_outputs)')
    p.add_argument('--target', choices=TARGETS, default='live')
    p = sub.add_parser('workbook', help='write a live Excel workbook: one officer\'s, or the overview')
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument('--officer', help='officer code (a supervisor code works until officers are set)')
    group.add_argument('--overview', action='store_true', help='every district and supervisor')
    p.add_argument('--target', choices=('live', 'review'), default='live',
                   help='review: pre-filled from itn_review, for a look; Excel refreshes only live workbooks')
    p.add_argument('--out', type=Path, help='output folder (default: the external drive, else ~/itn_outputs)')
    p = sub.add_parser('briefing', help='write the daily briefing deck (Arabic and English) for one phase')
    p.add_argument('--target', choices=TARGETS, default='live')
    p.add_argument('--phase', type=int, choices=(1, 2, 3), help='default: the latest phase with counted visits')
    p.add_argument('--out', type=Path, help='output folder (default: the external drive, else ~/itn_outputs)')
    p = sub.add_parser('links', help='serve report links: the deck and workbooks without household names, built '
                                     'once per refresh (itn_links.py)')
    p.add_argument('--target', choices=('live', 'review'), default='live')
    p.add_argument('--bind', default='127.0.0.1', help='address to listen on (default: this machine only)')
    p.add_argument('--port', type=int, default=8090)
    p = sub.add_parser('refresh', help='run itn_refresh() once and show its log row')
    p.add_argument('--target', choices=TARGETS, default='live')
    p.add_argument('--force', action='store_true', help='refresh even without newer source rows or while a sync settles')
    p = sub.add_parser('load-baseline', help='load the A8 baseline of the 2026 household lists from the drive (live)')
    p.add_argument('--file', type=Path, help='baseline file (default: the drive, lists_2026/baseline_households.tsv)')
    p = sub.add_parser('describe', help='publish inputs/itn_column_descriptions.csv only (column texts), on any target')
    p.add_argument('--target', choices=TARGETS, default='live')
    for name in ('build', 'load-inputs', 'check'):
        p = sub.add_parser(name)
        p.add_argument('--target', choices=TARGETS, default='live')
        if name in ('build', 'load-inputs'):
            p.add_argument('--inputs', type=Path, help='folder of input files (default: activities/itn/inputs)')
        if name == 'load-inputs':
            p.add_argument('--dry-run', action='store_true', help='validate the files only')
    args = parser.parse_args()
    if args.command == 'rehearsal':
        import itn_rehearsal
        itn_rehearsal.itn = sys.modules[__name__]  # share this run's settings with the helper module
        sys.exit(0 if itn_rehearsal.rehearse(args.volume) else 1)
    if args.command == 'calibrate-duplicates':
        import itn_calibration
        itn_calibration.itn = sys.modules[__name__]
        itn_calibration.calibrate(write=not args.no_write)
        return
    if args.command == 'validate-dec2024':
        import itn_validation
        itn_validation.itn = sys.modules[__name__]
        itn_validation.validate_dec2024(args.history, args.extracted, args.from_build, args.stock)
        return
    if args.command == 'review-data':
        import itn_review
        itn_review.itn = sys.modules[__name__]
        itn_review.review_data('generated' if args.generated else 'legacy', args.complete, args.history)
        return
    src, tgt = TARGETS[getattr(args, 'target', 'live')]
    if args.command in ('build', 'load-inputs') and args.target != 'live' and not getattr(args, 'dry_run', False):
        sys.exit(f'{args.command} --target {args.target} would replace the calendar that build sets for itself. '
                 f'Rebuild it with itn.py {"review-data" if args.target == "review" else "rehearsal"}, or publish '
                 f'changed column texts with itn.py describe --target {args.target}.')
    global INPUTS
    if getattr(args, 'inputs', None):
        INPUTS = args.inputs.resolve()
    if args.command == 'officer-list':
        officer_list(src, tgt)
    elif args.command == 'workbook':
        import itn_workbook
        itn_workbook.itn = sys.modules[__name__]
        itn_workbook.workbook(args.officer, tgt, args.out)
    elif args.command == 'links':
        import itn_links
        itn_links.itn = itn_links.itn_workbook.itn = itn_links.itn_briefing.itn = sys.modules[__name__]
        itn_links.serve(src, tgt, BRIEFING_LABELS[args.target], args.bind, args.port)
    elif args.command == 'briefing':
        import itn_briefing
        itn_briefing.itn = sys.modules[__name__]
        itn_briefing.briefing(src, tgt, args.phase, args.out, BRIEFING_LABELS[args.target])
    elif args.command == 'refresh':
        print(refresh(src, tgt, args.force))
    elif args.command == 'describe':
        describe(src, tgt)
    elif args.command == 'load-baseline':
        load_baseline(src, tgt, args.file or DRIVE / 'itns-campaign-legacy-dbs' / 'lists_2026' / 'baseline_households.tsv')
    elif args.command == 'list-health':
        list_health(src, tgt, args.phase, args.out)
    elif args.command == 'load-inputs':
        load_inputs(src, tgt, args.dry_run)
        if not args.dry_run:  # new labels reach the facts only through a refresh (contract, input refresh)
            run_file(DESCRIBE_STEP, src, tgt)
            print(refresh(src, tgt, force=True))
    elif args.command == 'check':
        for name in CHECKS:
            run_file(name, src, tgt)
    else:
        for step in BUILD_STEPS:
            load_inputs(src, tgt) if step == 'load-inputs' else run_file(step, src, tgt)
        print(f'Build of {tgt} finished.')


if __name__ == '__main__':
    main()
