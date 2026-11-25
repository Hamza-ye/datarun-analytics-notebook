"""Dec 2024 replayed on its own configuration, to check the analytics against a finished campaign whose operation
room recorded its own outcomes. Run by `itn.py validate-dec2024`.

- Configuration: DataRun's synced Dec 2024 teams and assignments, the three phase activities merged into one replay
  activity (54_build_itn_dec2024_source.sql).
- Plan and outcomes: each village's targets and the operation room's recorded outcomes, from the Access extract
  `ITNSDEC2024/target_ppd_level.tsv` (reports, households, people, nets, last status, completed).
- List: the pre-loaded household lists of the DataRun v1 database. A household picked from the list carries the
  picked name in its reference (household_reference); an empty reference means the household was registered new.
- Uploads: the conformed household history (`history/dec2024`), every visit on its own assignment, team and workday,
  written as the phone would (53_load_itn_review_replay.sql), review removals included.
The same build SQL as live then runs into itn_dec2024, and the report sets our finished villages and quantities
against the operation room's, village by village. The phase 1 outcomes are complete; the file was saved early in
phase 2 and holds none for phase 3. Household names go only to the server's itn_dec2024 schemas.
"""
import csv
import hashlib
import sys
from collections import defaultdict
from datetime import date, datetime, time, timedelta

import itn
import itn_review

SRC, TGT = 'itn_dec2024_src', 'itn_dec2024'
REPLAY_ACTIVITY = 'Dec2024Rply'
DAY1 = {1: date(2024, 12, 4), 2: date(2024, 12, 16), 3: date(2025, 1, 8)}  # the phase activities' start dates
LEGACY = itn.DRIVE / 'itns-campaign-legacy-dbs'
YEMEN = timedelta(hours=3)


def number(text):
    try:
        return float(text) if text not in ('', None) else ''
    except ValueError:
        return ''


def extracts(extracted):
    """dec_plan rows (one per village and phase) and dec_list rows (one per pre-loaded household, unique uid)."""
    plan = []
    for r in itn_review.read_tsv(extracted / 'ITNSDEC2024' / 'target_ppd_level.tsv',
                                 ['uid', 'phase', 'population', 'itns', 'reports', 'houses', 'population_covered',
                                  'itns_distributed', 'laststatus', 'completed']):
        if r['uid'] and r['phase'] in ('1', '2', '3'):
            plan.append([r['uid'], r['phase']] + [number(r[c]) for c in ('population', 'itns', 'reports', 'houses',
                                                                          'population_covered', 'itns_distributed')]
                        + [r['laststatus'], r['completed']])
    mongo = extracted / 'datarun_v1_mongo'
    documents = {r['_id']: r['resourceId'] for r in itn_review.read_tsv(
        mongo / 'preloaded_household_lists__documents.tsv', ['_id', 'resourceId', 'deleted'])
        if r['deleted'] != 'True'}
    entries, seen = [], set()
    for r in itn_review.read_tsv(mongo / 'preloaded_household_lists__households.tsv',
                                 ['_parent_oid', 'uid', '_id', 'householdName']):
        uid, village = r['uid'] or r['_id'], documents.get(r['_parent_oid'])
        if village and uid and uid not in seen:
            seen.add(uid)
            entries.append([uid, village, r['householdName']])
    return plan, entries


def assignments():
    """The replay source's assignments: uid -> locality, team and phase."""
    out = {}
    for line in itn.psql(f"""SELECT s.uid, ou.uid, ou.code, t.uid, t.code, (s.properties_map::jsonb ->> 'phase'),
        coalesce(s.start_day::text, '99')
        FROM "{SRC}".assignment s JOIN "{SRC}".org_unit ou ON ou.id = s.org_unit_id
        JOIN "{SRC}".team t ON t.id = s.team_id WHERE ou.level = 5;""", 'public', SRC, tuples=True,
                         readonly=True).splitlines():
        uid, loc, code, team_uid, team_code, phase, day = line.split('\t')
        out[uid] = {'locality_uid': loc, 'locality_code': code, 'team_uid': team_uid, 'team_code': team_code,
                    'phase': int(phase), 'start_day': int(day)}
    return out


def replay(history, places):
    """Every Dec 2024 visit on its own assignment: replay_visit and replay_household rows, as itn_review.upload takes."""
    fields_v = itn_review.VISIT_FIELDS + ['assignment_uid', 'phase']
    first = {}  # (village code, phase) -> its first assignment, for visits that lost theirs (re-sent phase 2 rows)
    for uid, s in sorted(places.items(), key=lambda kv: (kv[1]['start_day'], kv[0])):
        first.setdefault((s['locality_code'], s['phase']), uid)
    fields_h = itn_review.HOUSEHOLD_FIELDS
    visits = {v['visit_key']: v for v in itn_review.read_tsv(history / 'visits.tsv', fields_v)}
    households = defaultdict(list)
    for r in itn_review.read_tsv(history / 'households.tsv', fields_h):
        households[r['visit_key']].append(r)
    visit_rows, household_rows, skipped, placed = [], [], 0, defaultdict(int)
    ordered = sorted(visits.values(), key=lambda v: (v['assignment_uid'], itn_review.whole(v['workday']) or 99,
                                                     v['entered_at'], v['visit_key']))
    attached = 0
    for v in ordered:
        hh = households.get(v['visit_key'], [])
        if v['assignment_uid'] not in places:  # owner, itn004: re-sent households without an assignment are real
            code = v['org_unit_code'] or next((r['org_unit_code'] for r in hh if r['org_unit_code']), '')
            phase = itn_review.whole(v['phase'])
            if (code, phase) in first:
                v['assignment_uid'] = first[(code, phase)]
                attached += 1
        s = places.get(v['assignment_uid'])
        status = v['visit_status'] or ('IN_PROGRESS' if hh else '')
        if s is None or not status:
            skipped += 1
            continue
        day = min(max(itn_review.whole(v['workday']) or 1, 1), 6)
        uid = 'D' + hashlib.md5(f'dec2024:{v["visit_key"]}'.encode()).hexdigest()[:10]
        n = placed[(v['assignment_uid'], day)]
        placed[(v['assignment_uid'], day)] += 1
        finished = datetime.combine(DAY1[s['phase']] + timedelta(days=day - 1), time(9)) \
            + timedelta(minutes=min(30 * n, 780)) - YEMEN
        percentage = itn_review.whole(v['completion_percentage'])
        visit_rows.append([uid, v['assignment_uid'], s['locality_uid'], s['locality_code'], s['team_uid'],
                           s['team_code'], s['phase'], day, finished, finished + timedelta(hours=1), status,
                           v['completion_status'], '' if percentage is None else percentage, v['notargeting_reason'],
                           v['notargeting_other'], v['merged_with'], v['other_team_num'], v['other_team_name'],
                           v['rescheduled_to_raw'], v['settlement'], 'dec2024', v['visit_key']])
        for idx, r in enumerate(sorted(hh, key=lambda r: (r['entered_at'], r['household_row_id']))):
            counts = [itn_review.whole(r[c]) for c in itn_review.COUNTS]
            household_rows.append([f'{uid}H{idx:04d}', uid, idx, s['locality_uid'], r['card_number'],
                                   r['household_name']] + ['' if c is None else c for c in counts]
                                  + ['dec2024', r['household_row_id'], r['removed_by_review'], r['removal_marks'],
                                     r['duplicate_flag'], r['duplicate_group'], r['household_reference']])
    print(f'replay: {len(visit_rows)} visits and {len(household_rows)} households; {attached} visits without an '
          f'assignment attached to their village\'s first assignment; {skipped} skipped (no assignment for the village '
          f'in its phase, or no status and no households)')
    return visit_rows, household_rows


# Dec 2024 phase 3 recorded the three 2026 stock forms in their 2026 shape (itn015): the root field and each repeat
# line field, by 2026 canonical path, from the export's column. Phases 1-2 used older shapes and are left out.
STOCK_FORMS = {'oHpNiSgUOT4': 'transactions', 'A3Ao5Dsxyac': 'dtsitnsledger', 'pBLU5LcKCVF': 'dataReview'}
STOCK_FIELDS = {
    'oHpNiSgUOT4': [('transactions.barcode', 'barcode', 'text'), ('transactions.transactiontype', 'transactiontype', 'text'),
                    ('transactions.uom', 'uom', 'text')],
    'A3Ao5Dsxyac': [('dtsitnsledger.transaction', 'transaction', 'code'), ('dtsitnsledger.from_to', 'from_to', 'text'),
                    ('dtsitnsledger.team', 'team', 'team'), ('dtsitnsledger.itns_wh_quantity', 'itns', 'number')],
    'pBLU5LcKCVF': [('dataReview.teamnumber', 'teamNumber', 'team'), ('dataReview.itns_dispensed', 'itns_dispensed', 'number'),
                    ('dataReview.itns_distributed', 'itns_distributed', 'number'),
                    ('dataReview.itns_remainingrecords', 'itns_remainingRecords', 'number'),
                    ('dataReview.itns_remainingactual', 'itns_remainingActual', 'number'),
                    ('dataReview.itns_differences', 'itns_differences', 'number'),
                    ('dataReview.instructionscompliance', 'instructionsCompliance', 'text'),
                    ('dataReview.recordscleanliness', 'recordsCleanliness', 'text')],
}
LEDGER_CODES = {'openingInventory': 'opening', 'closingInventory': 'closing', 'in': 'IN', 'out': 'OUT'}


def utc(text):
    """The export's ISO time (UTC, with Z) as a naive UTC timestamp, for COPY."""
    return datetime.fromisoformat(text.replace('Z', '+00:00')).replace(tzinfo=None) if text else None


def stock(extracted):
    """Phase 3's stock submissions and their values in long form: codes and quantities only (the export also holds
    logins and free text, which stay out). Returns (submission rows, value rows)."""
    csv.field_size_limit(sys.maxsize)
    folder = extracted / 'datarun_v1_mongo'
    subs, values = [], []
    for form, repeat in STOCK_FORMS.items():
        kept = {}
        with open(folder / f'{form}__submissions.tsv', encoding='utf-8') as f:
            for r in csv.DictReader(f, delimiter='\t'):
                if r.get('activity') or r.get('deleted', '').lower() == 'true':
                    continue  # phases 1-2 have an activity of their own
                created = utc(r.get('createdDate') or r.get('created_date'))
                finished = utc(r.get('finishedEntryTime') or r.get('finished_entry_time')) or created
                kept[r['_id']] = r['uid']
                subs.append([r['uid'], form, repeat, r['team'], r.get('orgUnit') or r.get('formData._orgUnit') or '',
                             r.get('assignment') or '', created, finished])
                workday = r.get('formData.mainSection.workday') or r.get('formData.mainSection.workDay') or ''
                if workday:
                    values.append([r['uid'], '', '', 'workday', workday, '', ''])
        with open(folder / f'{form}__repeat_items.tsv', encoding='utf-8') as f:
            for r in csv.DictReader(f, delimiter='\t'):
                uid = kept.get(r['_parent_oid'])
                if not uid:
                    continue
                for path, column, kind in STOCK_FIELDS[form]:
                    raw = (r.get(column) or '').strip()
                    if not raw:
                        continue
                    if kind == 'code':
                        raw = LEDGER_CODES.get(raw, raw)
                    number = raw if kind == 'number' else ''
                    ref = raw if kind == 'team' else ''
                    values.append([uid, r['_id'], r.get('_index') or '0', path, raw, number, ref])
    return subs, values


def load_stock(extracted, variables):
    """(Re)load phase 3's stock submissions into the replay source, leaving its households as they are."""
    subs, values = stock(extracted)
    print(f'stock replay: {len(subs)} submissions, {len(values)} values')
    itn.psql(f"""\\set ON_ERROR_STOP on
BEGIN;
-- a source built before the stock replay lacks the stock forms' definitions
INSERT INTO "{SRC}".canonical_element SELECT * FROM public.canonical_element
WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF')
  AND id NOT IN (SELECT id FROM "{SRC}".canonical_element);
INSERT INTO "{SRC}".data_template_version SELECT * FROM public.data_template_version
WHERE template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac', 'pBLU5LcKCVF')
  AND uid NOT IN (SELECT uid FROM "{SRC}".data_template_version);
DROP TABLE IF EXISTS "{SRC}".replay_stock_submission, "{SRC}".replay_stock_value;
CREATE TABLE "{SRC}".replay_stock_submission (uid text PRIMARY KEY, template_uid text, repeat_path text, team_uid text,
    org_unit_uid text, assignment_uid text, created_utc timestamp, finished_utc timestamp);
COPY "{SRC}".replay_stock_submission FROM STDIN WITH (FORMAT csv);
{itn.csv_block(subs)}\\.
CREATE TABLE "{SRC}".replay_stock_value (submission_uid text, line_id text, idx text, path text, value_text text,
    value_number text, ref_uid text);
COPY "{SRC}".replay_stock_value FROM STDIN WITH (FORMAT csv, FORCE_NOT_NULL (line_id, idx, value_number, ref_uid));
{itn.csv_block(values)}\\.
COMMIT;
""", 'public', SRC)
    itn.run_file('55_load_itn_stock_replay.sql', SRC, SRC, variables=variables)


def validate_dec2024(history=None, extracted=None, from_build=False, stock_only=False):
    """from_build: keep the loaded source and rebuild only the analytics, after a failure past the upload.
    stock_only: keep the loaded households, reload the stock submissions, then rebuild the analytics."""
    history = history or (LEGACY / 'history' / 'dec2024')
    extracted = extracted or (LEGACY / 'extracted')
    variables = {'activity_uid': REPLAY_ACTIVITY}
    if stock_only:
        load_stock(extracted, variables)
    elif not from_build:
        load_source(history, extracted, variables)
    build(variables)
    report()


def load_source(history, extracted, variables):
    plan, entries = extracts(extracted)
    print(f'== validate-dec2024: {len(plan)} village targets, {len(entries)} pre-loaded households')
    itn.psql(f"""\\set ON_ERROR_STOP on
BEGIN;
DROP SCHEMA IF EXISTS "{SRC}" CASCADE;
CREATE SCHEMA "{SRC}";
COMMENT ON SCHEMA "{SRC}" IS 'Dec 2024 replayed on its own DataRun configuration, to validate the ITN analytics. '
  'Rebuilt by itn.py validate-dec2024.';
CREATE TABLE "{SRC}".dec_plan (org_unit_uid text, phase smallint, population numeric, itns numeric, reports numeric,
    houses numeric, population_covered numeric, itns_distributed numeric, laststatus text, completed text);
COPY "{SRC}".dec_plan FROM STDIN WITH (FORMAT csv);
{itn.csv_block(plan)}\\.
CREATE TABLE "{SRC}".dec_list (entry_uid text, org_unit_uid text, display_name text);
COPY "{SRC}".dec_list FROM STDIN WITH (FORMAT csv);
{itn.csv_block(entries)}\\.
COMMIT;
""", 'public', SRC)
    itn.run_file('54_build_itn_dec2024_source.sql', 'public', SRC, variables=variables)
    visit_rows, household_rows = replay(history, assignments())
    itn_review.upload(visit_rows, household_rows, schema=SRC)
    itn.run_file('10_build_itn_work_inputs.sql', SRC, TGT, variables=variables)
    itn.psql(f'TRUNCATE "{TGT}".itn_refresh_log;', SRC, TGT)
    itn.run_file('53_load_itn_review_replay.sql', SRC, SRC, variables={**variables, 'fn': TGT})
    load_stock(extracted, variables)

def build(variables):
    itn.psql(f"""\\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '30min';
CREATE INDEX IF NOT EXISTS dec_tall_submission ON "{SRC}".tall_canonical (submission_uid);
CREATE INDEX IF NOT EXISTS dec_tall_instance ON "{SRC}".tall_canonical (instance_key);
CREATE INDEX IF NOT EXISTS dec_tall_element ON "{SRC}".tall_canonical (canonical_element_id);
CREATE INDEX IF NOT EXISTS dec_events_event ON "{SRC}".events (event_id);
CREATE INDEX IF NOT EXISTS dec_events_submission ON "{SRC}".events (submission_uid);
CREATE INDEX IF NOT EXISTS dec_list_uid ON "{SRC}".reference_entry_list (uid);
CREATE INDEX IF NOT EXISTS dec_extra_uid ON "{SRC}".reference_entry_extra (uid);
ANALYZE "{SRC}".data_submission, "{SRC}".events, "{SRC}".tall_canonical, "{SRC}".assignment,
        "{SRC}".reference_entry_list, "{SRC}".reference_entry_extra;
COMMIT;
""", 'public', SRC)

    itn.run_file('10_build_itn_work_inputs.sql', SRC, TGT, variables=variables)
    itn.psql(f'TRUNCATE "{TGT}".itn_refresh_log;', SRC, TGT)
    itn.psql(f"""BEGIN;
DELETE FROM "{TGT}".itn_parameter;
INSERT INTO "{TGT}".itn_parameter (parameter, phase, day, scope, value, note)
SELECT parameter, phase, day, scope, value, note FROM itn_work.itn_parameter
WHERE parameter NOT IN ('past_pace_people', 'distribution_date', 'phase_start', 'declared_test');
""" + ''.join(f"INSERT INTO \"{TGT}\".itn_parameter (parameter, phase, day, scope, value, note) VALUES "
              f"('phase_start', {p}, 0, '', '{d}', 'Dec 2024 phase activity start');\n" for p, d in DAY1.items())
             + 'COMMIT;\n', SRC, TGT)
    errors = []  # the column texts come from the file itself, which may be ahead of the live surface
    descriptions = itn.column_descriptions(errors)
    if errors:
        raise SystemExit('\n'.join(errors))
    itn.psql('\\set ON_ERROR_STOP on\nBEGIN;\n' + itn.description_sql(descriptions) + 'COMMIT;\n', SRC, TGT, tuples=True)
    for f in itn_review.BUILD:
        if f != '13_check_itn_inputs.sql':  # Dec 2024 districts have no past pace; the input check expects one
            itn.run_file(f, SRC, TGT, variables=variables)
    print(itn.refresh(SRC, TGT, force=True))


def report():
    print(itn.psql(f"""
\\echo 'Phase by phase: villages the operation room marked completed, and ours finished; quantities'
WITH kept AS (  -- our quantities without the rows the later review removed
    SELECT h.locality_uid, sum(h.nets) AS nets, count(*) AS households, sum(h.population) AS people
    FROM "{TGT}".itn_household_fact h JOIN "{SRC}".replay_household r ON r.hid = h.household_row_id
    WHERE NOT h.before_start AND coalesce(r.removed_by_review, '') <> 'yes'
    GROUP BY 1
), ours AS (
    SELECT locality_uid, phase, bool_and(finished) AS finished, sum(nets_given) AS nets, sum(households) AS households,
           sum(people_reached) AS people
    FROM "{TGT}".itn_locality_progress GROUP BY 1, 2
)
SELECT r.phase, count(*) AS villages,
       count(*) FILTER (WHERE r.completed = '1') AS room_completed, count(*) FILTER (WHERE o.finished) AS ours_finished,
       count(*) FILTER (WHERE r.completed = '1' AND o.finished) AS both,
       count(*) FILTER (WHERE r.completed = '1' AND NOT coalesce(o.finished, false)) AS room_only,
       count(*) FILTER (WHERE coalesce(r.completed, '0') <> '1' AND o.finished) AS ours_only,
       round(sum(r.itns_distributed)) AS room_nets, round(sum(o.nets)) AS our_nets, round(sum(k.nets)) AS our_nets_kept,
       round(sum(r.houses)) AS room_households, sum(o.households) AS our_households,
       round(sum(r.population_covered)) AS room_people, round(sum(o.people)) AS our_people,
       count(*) FILTER (WHERE r.itns_distributed IS NOT NULL AND abs(coalesce(o.nets, 0) - r.itns_distributed) <= 1)
           AS villages_nets_within_1,
       count(*) FILTER (WHERE r.itns_distributed IS NOT NULL) AS villages_with_room_nets
FROM "{SRC}".dec_plan r
LEFT JOIN ours o ON o.locality_uid = r.org_unit_uid AND o.phase = r.phase
LEFT JOIN kept k ON k.locality_uid = r.org_unit_uid
GROUP BY 1 ORDER BY 1;
\\echo 'Households by phase: from the list or new; flags on the rows the Dec 2024 review removed and on the others'
SELECT h.phase, count(*) AS households, count(*) FILTER (WHERE h.list_status = 'listed') AS listed,
       count(*) FILTER (WHERE h.list_status = 'new') AS new,
       count(*) FILTER (WHERE r.removed_by_review = 'yes') AS removed_by_review,
       count(*) FILTER (WHERE r.removed_by_review = 'yes' AND (h.flag_entry_repeated OR h.flag_card_tier2
           OR h.flag_name_tier3 OR h.flag_new_name_listed OR h.flag_family_split OR h.flag_nonsense_name)) AS removed_flagged,
       count(*) FILTER (WHERE coalesce(r.removed_by_review, '') <> 'yes' AND (h.flag_entry_repeated OR h.flag_card_tier2
           OR h.flag_name_tier3 OR h.flag_new_name_listed OR h.flag_family_split OR h.flag_nonsense_name)) AS kept_flagged
FROM "{TGT}".itn_household_fact h JOIN "{SRC}".replay_household r ON r.hid = h.household_row_id
GROUP BY 1 ORDER BY 1;
\\echo 'Phase 1: the operation room''s last status against our current state'
SELECT coalesce(r.laststatus, '(none)') AS room_last_status, coalesce(o.state, '(no share)') AS our_state, count(*)
FROM "{SRC}".dec_plan r
LEFT JOIN (SELECT locality_uid, phase, string_agg(DISTINCT coverage_state, ' + ' ORDER BY coverage_state) AS state
           FROM "{TGT}".itn_locality_progress GROUP BY 1, 2) o ON o.locality_uid = r.org_unit_uid AND o.phase = r.phase
WHERE r.phase = 1 GROUP BY 1, 2 ORDER BY 3 DESC LIMIT 14;
""", SRC, TGT, readonly=True))
