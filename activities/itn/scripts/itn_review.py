"""Review data for the ITN dashboard (roadmap B7), built by `itn.py review-data` into the itn_review target: phase 1 on
its fourth day (days 1-3 reported, today partly), so the dashboard can be reviewed before real uploads exist.

By default the data comes from past campaigns (roadmap guardrail "Test and review data"). Each 2026 locality replays
its latest past campaign in the conformed household histories on the external drive (`--history`), mapped onto the
2026 route and plan:
- the locality's 2026 team reports it, starting on its 2026 planned day; later past visits keep their spacing in days,
  so a village that took three days then takes three days now;
- statuses, completion and reasons are as conformed. Households keep their names, cards and counts, including the
  rows the past review removed, so the flags can be set against the reviewers' decisions;
- a household takes the 2026 list entry with its name in its locality, as a team picks from the list, or becomes a
  new entry (53_load_itn_review_replay.sql); its own name stands for the picked name, which these campaigns lack.
The histories' clocks disagree on time zones, so visits get daytime hours in their past order; uploads arrive an hour
later. A visit with households but no status counts as IN_PROGRESS. Localities without a past record show no report.

`--complete` keeps every replayed upload, not only those received by now. `--generated` builds hash-generated uploads
instead (52_load_itn_rehearsal_volume.sql), for when the drive is absent. Household names go only to the review source
schema on the server; nothing with names is written locally.
"""
import csv
import hashlib
import sys
from collections import Counter, defaultdict
from datetime import datetime, time, timedelta, timezone

import itn

SRC, TGT = itn.TARGETS['review']
HISTORY = itn.DRIVE / 'itns-campaign-legacy-dbs' / 'history'
CAMPAIGNS = ['dec2024', 'mar2024', 'dec2023', 'dec2021']  # newest first: each locality replays its latest
YEMEN = timedelta(hours=3)
BUILD = itn.BUILD_STEPS[itn.BUILD_STEPS.index('load-inputs') + 1:]
SETTLEMENT = {'residents': 'resident', 'idpscamp': 'camp'}  # past campaigns' codes -> the 2026 form's
VISIT_FIELDS = ['visit_key', 'org_unit_code', 'workday', 'visit_status', 'completion_status', 'completion_percentage',
                'notargeting_reason', 'notargeting_other', 'merged_with', 'other_team_num', 'other_team_name',
                'rescheduled_to_raw', 'settlement', 'entered_at']
HOUSEHOLD_FIELDS = ['visit_key', 'household_row_id', 'org_unit_code', 'workday', 'card_number', 'household_name',
                    'household_reference',
                    'population', 'male', 'female', 'pregnant', 'children_male', 'children_female', 'displaced', 'nets',
                    'removed_by_review', 'removal_marks', 'duplicate_flag', 'duplicate_group', 'entered_at']
COUNTS = ['population', 'male', 'female', 'pregnant', 'children_male', 'children_female', 'displaced', 'nets']


def read_tsv(path, fields):
    """Rows of a history file (tab-separated, unquoted) as dicts of the named fields; a field the file lacks is ''."""
    csv.field_size_limit(sys.maxsize)
    with open(path, newline='', encoding='utf-8') as f:
        reader = csv.reader(f, delimiter='\t', quoting=csv.QUOTE_NONE)
        header = next(reader)
        index = [(name, header.index(name) if name in header else None) for name in fields]
        for row in reader:
            yield {name: (row[i].strip() if i is not None and i < len(row) else '') for name, i in index}


def whole(text):
    try:
        return int(float(text))
    except (TypeError, ValueError):
        return None


def shares():
    """Each 2026 locality code with its first plan-carrying share: assignment, team, phase and planned day."""
    out = {}
    for line in itn.psql("""
SELECT DISTINCT ON (c.locality_code) c.locality_code, c.assignment_uid, c.locality_uid, c.team_uid, c.team_code,
       c.phase, c.planned_day
FROM itn_work.itn_assignment_context c
WHERE c.has_plan AND c.planned_day IS NOT NULL
ORDER BY c.locality_code, c.planned_day, c.assignment_uid;""", 'public', 'itn_work', tuples=True, readonly=True).splitlines():
        code, asg, loc, team_uid, team_code, phase, day = line.split('\t')
        out[code] = {'assignment_uid': asg, 'locality_uid': loc, 'team_uid': team_uid, 'team_code': team_code,
                     'phase': int(phase), 'planned_day': int(day)}
    return out


def past_records(history, codes):
    """Per 2026 locality code: (campaign, its household rows, that campaign's visits by key, the keys of visits whose
    own locality is the code), taking the latest campaign that has household rows for the code."""
    taken = {}
    for campaign in CAMPAIGNS:
        found = defaultdict(list)
        for r in read_tsv(history / campaign / 'households.tsv', HOUSEHOLD_FIELDS):
            if r['org_unit_code'] in codes and r['org_unit_code'] not in taken:
                found[r['org_unit_code']].append(r)
        if not found:
            continue
        keys = {r['visit_key'] for rows in found.values() for r in rows}
        visits = {v['visit_key']: v for v in read_tsv(history / campaign / 'visits.tsv', VISIT_FIELDS)
                  if v['visit_key'] in keys or v['org_unit_code'] in found}
        by_code = defaultdict(set)  # visits with no households of their own still count for their locality
        for key, v in visits.items():
            by_code[v['org_unit_code']].add(key)
        for code, rows in found.items():
            taken[code] = (campaign, rows, visits, by_code[code])
        print(f'{campaign}: {len(found)} localities, {sum(len(r) for r in found.values())} household rows')
    return taken


def replay(records, places, day1, as_of):
    """Past visits and households mapped onto the 2026 route; returns the rows of replay_visit and replay_household."""
    visit_rows, household_rows = [], []
    for code, (campaign, rows, visits, own_keys) in sorted(records.items()):
        s = places[code]
        by_key = defaultdict(list)
        for r in rows:
            by_key[r['visit_key']].append(r)
        past = []
        for key in set(by_key) | own_keys:
            v, hh = visits.get(key, {}), by_key.get(key, [])
            status = v.get('visit_status') or ('IN_PROGRESS' if hh else '')
            if not status:
                continue
            workday = whole(v.get('workday')) or min((whole(r['workday']) for r in hh if whole(r['workday'])),
                                                     default=None)
            entered = v.get('entered_at') or min((r['entered_at'] for r in hh if r['entered_at']), default='')
            past.append((workday if workday is not None else 99, entered, key, v, hh, status))
        if not past:
            continue
        past.sort(key=lambda p: p[:3])
        first = past[0][0] if past[0][0] != 99 else 1
        placed = Counter()  # visits already placed on each 2026 workday of this locality
        for workday, _, key, v, hh, status in past:
            day = min(s['planned_day'] + max((workday if workday != 99 else first) - first, 0), 6)
            uid = 'L' + hashlib.md5(f'{campaign}:{key}:{code}'.encode()).hexdigest()[:10]
            local = datetime.combine(day1[s['phase']] + timedelta(days=day - 1), time(9)) \
                + timedelta(minutes=min(30 * placed[day], 780) + int(uid[1:3], 16) % 20)
            placed[day] += 1
            finished = local - YEMEN
            created = finished + timedelta(hours=1)
            if as_of and created > as_of:
                continue
            percentage = whole(v.get('completion_percentage'))
            visit_rows.append([uid, s['assignment_uid'], s['locality_uid'], code, s['team_uid'], s['team_code'],
                               s['phase'], day, finished, created, status, v.get('completion_status', ''),
                               '' if percentage is None else percentage, v.get('notargeting_reason', ''),
                               v.get('notargeting_other', ''), v.get('merged_with', ''), v.get('other_team_num', ''),
                               v.get('other_team_name', ''), v.get('rescheduled_to_raw', ''),
                               SETTLEMENT.get(v.get('settlement', ''), v.get('settlement', '')),
                               campaign, key])
            for idx, r in enumerate(sorted(hh, key=lambda r: (r['entered_at'], r['household_row_id']))):
                counts = [whole(r[c]) for c in COUNTS]
                household_rows.append([f'{uid}H{idx:04d}', uid, idx, s['locality_uid'], r['card_number'],
                                       r['household_name']] + ['' if n is None else n for n in counts]
                                      + [campaign, r['household_row_id'], r['removed_by_review'], r['removal_marks'],
                                         r['duplicate_flag'], r['duplicate_group'], r['household_name']])
    return visit_rows, household_rows


def upload(visit_rows, household_rows, schema=None):
    schema = schema or SRC
    itn.psql(f"""\\set ON_ERROR_STOP on
BEGIN;
CREATE TABLE "{schema}".replay_visit (uid text PRIMARY KEY, assignment_uid text, locality_uid text, locality_code text,
    team_uid text, team_code text, phase smallint, workday smallint, finished_utc timestamp, created_utc timestamp,
    status text, completion text, percentage numeric, reason text, reason_other text, merged_with text, other_team text,
    other_team_name text, rescheduled_to text, settlement text, campaign text, past_visit_key text);
COPY "{schema}".replay_visit FROM STDIN WITH (FORMAT csv);
{itn.csv_block(visit_rows)}\\.
CREATE TABLE "{schema}".replay_household (hid text PRIMARY KEY, submission_uid text, idx int, locality_uid text,
    card text, household_name text, population numeric, male numeric, female numeric, pregnant numeric,
    children_male numeric, children_female numeric, displaced numeric, nets numeric, campaign text, past_row_id text,
    removed_by_review text, removal_marks text, duplicate_flag text, duplicate_group text, list_name text);
COPY "{schema}".replay_household FROM STDIN WITH (FORMAT csv);
{itn.csv_block(household_rows)}\\.
COMMIT;
""", 'public', schema)


# The Mar 2024 warehouse movements (itn015): one row per supervisor, warehouse, workday, movement type and team, with
# its nets in totalitns. Each type becomes a 2026 ledger line (transaction, from_to).
MOVEMENTS = (itn.DRIVE / 'itns-campaign-legacy-dbs' / 'extracted' / 'nmcpsysdb_2024-07-30'
             / 'review.r_itns_kobo_region_wh_movement_staging_review_all.tsv')
LEDGER_TYPES = {'initialbalance': ('opening', ''), 'deliveredtoteams': ('OUT', 'team'), 'returnfromteams': ('IN', 'team'),
                'fromanotherregion': ('IN', 'other'), 'fromtehamaregion': ('IN', 'other'),
                'toanotherregion': ('OUT', 'other'), 'closingbalance': ('closing', '')}
ORDINAL = {'1st': 1, '2nd': 2, '3rd': 3, '4th': 4, '5th': 5, '6th': 6}


def team_labels():
    """Each 2026 field team's supervisor team uid, warehouse org unit uid and phase, from the input interface."""
    out = {}
    for line in itn.psql(f"""SELECT c.team_uid, coalesce(min(st.uid), ''), coalesce(min(ou.uid), ''), min(c.phase)
FROM itn_work.itn_assignment_context c
LEFT JOIN public.team st ON st.code = c.supervisor_team
     AND st.activity_id = (SELECT id FROM public.activity WHERE uid = '{itn.ACTIVITY_UID}')
LEFT JOIN public.org_unit ou ON ou.code = c.warehouse AND ou.level = 4
GROUP BY c.team_uid;""", 'public', SRC, tuples=True, readonly=True).splitlines():
        team, supervisor, warehouse, phase = line.split('\t')
        out[team] = (supervisor, warehouse, int(phase))
    return out


def ledger_assignments():
    """Each 2026 supervisor team's ledger assignments (A3Ao5Dsxyac): [(warehouse org unit uid, assignment uid)]. Two or
    three supervisors can share a warehouse, each with an assignment of their own: one pile each."""
    out = defaultdict(list)
    for line in itn.psql(f"""SELECT t.uid, ou.uid, s.uid FROM public.assignment s
JOIN public.team t ON t.id = s.team_id JOIN public.org_unit ou ON ou.id = s.org_unit_id
JOIN public.activity ac ON ac.id = s.activity_id
WHERE ac.uid = '{itn.ACTIVITY_UID}' AND s.forms LIKE '%A3Ao5Dsxyac%'
  AND NOT coalesce(s.deleted, false) AND s.deleted_at IS NULL ORDER BY 1, 2;""",
                         'public', SRC, tuples=True, readonly=True).splitlines():
        supervisor, warehouse, assignment = line.split('\t')
        out[supervisor].append((warehouse, assignment))
    return out


def mar2024_ledger(history, records, places, day1, as_of):
    """The Mar 2024 warehouse movements as 2026 ledger submissions (A3Ao5Dsxyac) on the review copy. A past team maps to
    the 2026 team its replayed localities fall on most, whatever the review time; a past warehouse and supervisor map to
    the warehouse and supervisor of the 2026 teams their past teams became. Returns (submission rows, value rows)."""
    past = {v['visit_key']: v for v in read_tsv(history / 'mar2024' / 'visits.tsv',
                                                ['visit_key', 'phase', 'team_code_raw', 'warehouse_id'])}
    labels = team_labels()
    team_votes, warehouse_votes = defaultdict(Counter), defaultdict(Counter)
    for code, (campaign, rows, _, own_keys) in records.items():  # every locality the replay gives Mar 2024
        if campaign != 'mar2024':
            continue
        team = places[code]['team_uid']
        for key in {r['visit_key'] for r in rows} | own_keys:
            v = past.get(key)
            if not v:
                continue
            team_votes[(v['phase'], v['team_code_raw'])][team] += 1
            if labels.get(team, ('', ''))[1]:
                warehouse_votes[(v['phase'], v['warehouse_id'])][labels[team][1]] += 1
    team_map = {k: c.most_common(1)[0][0] for k, c in team_votes.items()}
    warehouse_map = {k: c.most_common(1)[0][0] for k, c in warehouse_votes.items()}
    csv.field_size_limit(sys.maxsize)
    with open(MOVEMENTS, encoding='utf-8') as f:
        moves = [r for r in csv.DictReader(f, delimiter='\t')
                 if r['deleted'].lower() not in ('t', 'true', '1') and r['movementtype'] in LEDGER_TYPES]
    supervisor_votes = defaultdict(Counter)
    for r in moves:
        team = team_map.get((r['phase'], r['team_id']))
        if team and labels.get(team, ('',))[0]:
            supervisor_votes[(r['phase'], r['dtsidmov'])][labels[team][0]] += 1
    supervisor_map = {k: c.most_common(1)[0][0] for k, c in supervisor_votes.items()}
    phase_of = {labels[t][0]: labels[t][2] for t in labels if labels[t][0]}  # a 2026 supervisor's phase
    piles = ledger_assignments()
    subs, values, skipped, seen = [], [], Counter(), set()
    for i, r in enumerate(moves):
        transaction, from_to = LEDGER_TYPES[r['movementtype']]
        workday = ORDINAL.get(r['workdayim'])
        quantity = whole(r.get('totalitns'))
        supervisor = supervisor_map.get((r['phase'], r['dtsidmov']))
        # the pile is the 2026 supervisor's own ledger assignment: the one at the mapped warehouse, else its first
        own = piles.get(supervisor, [])
        pile = next((p for p in own if p[0] == warehouse_map.get((r['phase'], r['whidimov']))), own[0] if own else None)
        warehouse, assignment = pile if pile else ('', '')
        team = team_map.get((r['phase'], r['team_id'])) if from_to == 'team' else ''
        if workday is None or quantity is None:
            skipped['no workday or quantity'] += 1
            continue
        if not supervisor or not warehouse or (from_to == 'team' and not team):
            skipped['no 2026 counterpart'] += 1
            continue
        phase = phase_of.get(supervisor)
        created = datetime.combine(day1[phase] + timedelta(days=workday - 1), time(17)) - YEMEN
        if as_of and created > as_of:
            skipped['after the review time'] += 1
            continue
        uid = 'RL' + hashlib.sha1(f'{supervisor}|{warehouse}|{workday}'.encode()).hexdigest()[:9]
        if uid not in seen:
            seen.add(uid)
            subs.append([uid, 'A3Ao5Dsxyac', 'dtsitnsledger', supervisor, warehouse, assignment, created, created])
            values.append([uid, '', '', 'workday', str(workday), '', ''])
        line = f'{uid}L{i:05d}'
        values += [[uid, line, str(i), 'dtsitnsledger.transaction', transaction, '', ''],
                   [uid, line, str(i), 'dtsitnsledger.itns_wh_quantity', str(quantity), str(quantity), '']]
        if from_to:
            values.append([uid, line, str(i), 'dtsitnsledger.from_to', from_to, '', ''])
        if team:
            values.append([uid, line, str(i), 'dtsitnsledger.team', team, '', team])
    print(f'mar2024 ledger: {len(moves)} movements, {len(subs)} ledger submissions; '
          f'{len(team_map)} past teams and {len(supervisor_map)} past supervisors mapped (each to its 2026 ledger '
          f'assignment); '
          f'left out: {dict(skipped)}')
    return subs, values


def upload_stock(subs, values, schema=None):
    """Stage replayed stock submissions and their values in long form for 55_load_itn_stock_replay.sql."""
    schema = schema or SRC
    itn.psql(f"""\\set ON_ERROR_STOP on
BEGIN;
DROP TABLE IF EXISTS "{schema}".replay_stock_submission, "{schema}".replay_stock_value;
CREATE TABLE "{schema}".replay_stock_submission (uid text PRIMARY KEY, template_uid text, repeat_path text,
    team_uid text, org_unit_uid text, assignment_uid text, created_utc timestamp, finished_utc timestamp);
COPY "{schema}".replay_stock_submission FROM STDIN WITH (FORMAT csv);
{itn.csv_block(subs)}\\.
CREATE TABLE "{schema}".replay_stock_value (submission_uid text, line_id text, idx text, path text, value_text text,
    value_number text, ref_uid text);
COPY "{schema}".replay_stock_value FROM STDIN WITH (FORMAT csv, FORCE_NOT_NULL (line_id, idx, value_number, ref_uid));
{itn.csv_block(values)}\\.
COMMIT;
""", 'public', schema)


def review_data(source='legacy', complete=False, history=None):
    """Rebuild itn_review_src and itn_review from past campaigns (or generated uploads), then summarise."""
    now = datetime.now(timezone.utc).replace(microsecond=0, tzinfo=None)
    today = (now + YEMEN).date()
    day1 = {1: today - timedelta(days=3), 2: today + timedelta(days=11), 3: today + timedelta(days=25)}
    as_of = None if complete else now
    print(f'== review data ({source}): phase 1 day 1 = {day1[1]}, '
          f'{"every upload" if complete else f"uploads until {now:%Y-%m-%d %H:%M} UTC"}')
    itn.run_file('50_build_itn_rehearsal_source.sql', 'public', SRC)
    itn.psql(f"INSERT INTO \"{SRC}\".go_live_rule (id, uid, note, form_uid, live_from, activity_uid, org_unit_uid) "
             f"VALUES (990000000001, 'RvGoLiveAll', 'review: campaign opens on phase 1 day 1', NULL, "
             f"'{day1[1]} 00:00+03', '{itn.ACTIVITY_UID}', NULL);\n", 'public', SRC)
    itn.run_file('10_build_itn_work_inputs.sql', SRC, TGT)  # also creates itn_normalise_name, which the replay uses
    itn.psql(f'TRUNCATE "{TGT}".itn_refresh_log;', SRC, TGT)  # a new dataset: earlier runs no longer describe it
    if source == 'legacy':
        folder = history or HISTORY
        if not (folder / 'mar2024' / 'households.tsv').exists():
            sys.exit(f'review-data: no household histories in {folder}; mount the drive, pass --history, '
                     f'or use --generated')
        places = shares()
        records = past_records(folder, set(places))
        visit_rows, household_rows = replay(records, places, day1, as_of)
        print(f'uploading {len(visit_rows)} visits and {len(household_rows)} households')
        upload(visit_rows, household_rows)
        itn.run_file('53_load_itn_review_replay.sql', 'public', SRC, variables={'fn': TGT})
        if MOVEMENTS.exists():  # the warehouse ledger, from Mar 2024's movements (itn015)
            upload_stock(*mar2024_ledger(folder, records, places, day1, as_of))
            itn.run_file('55_load_itn_stock_replay.sql', SRC, SRC)
    else:
        itn.run_file('52_load_itn_rehearsal_volume.sql', 'public', SRC, variables={
            'day1_p1': day1[1], 'day1_p2': day1[2], 'day1_p3': day1[3],
            'as_of': 'infinity' if complete else f'{now:%Y-%m-%d %H:%M:%S}', 'variety': 'true'})
    itn.run_file('51_index_itn_rehearsal_source.sql', 'public', SRC)
    itn.load_inputs(SRC, TGT)
    cal = ''.join(f"INSERT INTO \"{TGT}\".itn_parameter (parameter, phase, day, scope, value, note) VALUES "
                  f"('phase_start', {p}, 0, '', '{d}', 'review calendar') ON CONFLICT DO NOTHING;\n"
                  for p, d in day1.items())
    itn.psql('BEGIN;\n' + cal + 'COMMIT;\n', SRC, TGT)
    for f in BUILD:
        itn.run_file(f, SRC, TGT)
    print(itn.refresh(SRC, TGT, force=True))
    summary(source)


def summary(source):
    print(itn.psql(f"""SELECT phase, coverage_state, count(*) AS shares, sum(late_start::int) AS late_start,
       sum(overrunning::int) AS overrunning, sum(left_behind::int) AS left_behind, sum(nets_given) AS nets_given,
       sum(planned_nets) FILTER (WHERE finished) AS planned_nets_finished, sum(nets_given) FILTER (WHERE finished) AS nets_finished
FROM "{TGT}".itn_locality_progress GROUP BY 1, 2 ORDER BY 1, 3 DESC;""", SRC, TGT, readonly=True))
    if source != 'legacy':
        return
    flags = itn.psql(f"""SELECT string_agg(attname, ',' ORDER BY attnum) FROM pg_attribute
        WHERE attrelid = '"{TGT}".itn_household_fact'::regclass AND attname LIKE 'flag\\_%' AND attnum > 0
          AND NOT attisdropped;""", SRC, TGT, tuples=True, readonly=True).strip().split(',')
    any_flag = ' OR '.join(f'h.{f}' for f in flags)
    per_flag = ', '.join(f"count(*) FILTER (WHERE h.{f}) AS {f.replace('flag_', '')}" for f in flags)
    print('Flags against the past review (rows the reviewers removed, and the others):')
    print(itn.psql(f"""SELECT r.removed_by_review, count(*) AS household_rows,
       count(*) FILTER (WHERE {any_flag}) AS any_flag, {per_flag}
FROM "{TGT}".itn_household_fact h JOIN "{SRC}".replay_household r ON r.hid = h.household_row_id
GROUP BY 1 ORDER BY 1;""", SRC, TGT, readonly=True, unaligned=True))
    print(itn.psql(f"""SELECT list_status, count(*) FROM "{TGT}".itn_household_fact GROUP BY 1 ORDER BY 2 DESC;""",
                   SRC, TGT, readonly=True))
