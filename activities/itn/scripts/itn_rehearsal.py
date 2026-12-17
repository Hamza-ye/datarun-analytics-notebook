"""Rehearsal data and checks for the ITN analytics (roadmap A5), run by `itn.py rehearsal`.

Steps:
1. Recreate itn_rehearsal_src (50_build_itn_rehearsal_source.sql): views over the real ITNS2026 configuration plus
   empty observation tables.
2. Generate contract-shaped submissions from ../inputs/rehearsal_cases.csv on real phase-1 localities: data_submission
   rows with their payload, root and detail events, tall_canonical values, held uploads, helper assignments and new
   list entries. Add the 13 staging fixtures (../fixtures/staging_2026-11-19).
3. Load everything with COPY, build itn_rehearsal with the same SQL files as the live build, and compare every case's
   expected answers. Fixture expectations are computed here, independently, from the fixture files.

The rehearsal calendar below is fictional and lives only in itn_rehearsal.itn_parameter and the go-live rules in
itn_rehearsal_src. The dashboard's review data is built separately, by itn_review.py.
"""
import csv
import io
import json
import sys
from collections import Counter, defaultdict
from datetime import date, datetime, timedelta

import itn

RSRC, RTGT = itn.TARGETS['rehearsal']
TEMPLATE = 'Tcf3Ks9ZRpB'
# Rehearsal calendar, relative to today: phase 1 in the past so lateness can be tested, phases 2 and 3 ahead.
# Phase 1 has a date per day, phase 3 a phase_start row, and phase 2 none: one phase-2 district gets its first day
# from its own go-live rule (go_live_rules below).
TODAY = date.today()
DAY1 = {1: TODAY - timedelta(days=8), 2: TODAY + timedelta(days=6), 3: TODAY + timedelta(days=20)}
FIXTURES = itn.HERE.parent / 'fixtures' / 'staging_2026-11-19'
YEMEN = timedelta(hours=3)
ROOT = {'status': 'status', 'workday': 'workday', 'completion': 'completionstatus',
        'percentage': 'completionpercentage', 'reason': 'notargetingreasons',
        'reason_other': 'otherreasonfornotargeting', 'rescheduled_to': 'rescheduledto',
        'merged_with': 'mergedwithothervillage', 'other_team': 'targetedbyotherteamnum',
        'other_team_name': 'targetedbyotherteamname', 'settlement': 'settlement'}
NUMERIC_ROOT = {'completionpercentage'}
BUILD = itn.BUILD_STEPS[itn.BUILD_STEPS.index('load-inputs') + 1:]  # the live build after its inputs
COVERAGE = {'DONE': 'done', 'IN_PROGRESS': 'in progress', 'RESCHEDULED': 'rescheduled', 'MERGED': 'closed elsewhere',
            'REASSIGNED': 'closed elsewhere', 'CANCELLED': 'not targeted'}


def kv(text):
    """'a=1;b=x' -> {'a': '1', 'b': 'x'}; a bare word becomes {'word': 'yes'}."""
    out = {}
    for part in (text or '').split(';'):
        part = part.strip()
        if part:
            k, _, v = part.partition('=')
            out[k.strip()] = v.strip() if _ else 'yes'
    return out


def ts(dt):
    return dt.strftime('%Y-%m-%d %H:%M:%S')


def lookups(fixture_org_units):
    org_list = ', '.join(f"'{u}'" for u in sorted(fixture_org_units) if u.isalnum()) or "''"
    sql = f"""
SELECT 'activity', id FROM public.activity WHERE uid = :'activity_uid';
SELECT 'path', canonical_path, id FROM public.canonical_element WHERE template_uid = '{TEMPLATE}';
SELECT 'json', canonical_path, json_data_paths::jsonb ->> 0 FROM public.canonical_element WHERE template_uid = '{TEMPLATE}';
SELECT 'version', version_number::text, uid FROM public.data_template_version WHERE template_uid = '{TEMPLATE}';
WITH c AS (SELECT * FROM itn_work.itn_assignment_context WHERE phase = 1),
     loc AS (SELECT locality_uid, count(*) AS n FROM c GROUP BY 1)
SELECT 'ctx', c.locality_uid, c.locality_code, c.assignment_uid, c.team_uid, c.team_code,
       coalesce(c.planned_day::text, ''), coalesce(c.expected_end_day::text, ''), c.has_plan::text,
       c.listed_households::text, ou.id, t.id, loc.n::text, coalesce(c.supervisor_team, '')
FROM c JOIN loc USING (locality_uid)
JOIN public.org_unit ou ON ou.uid = c.locality_uid
JOIN public.team t ON t.uid = c.team_uid
ORDER BY c.locality_code, c.planned_day, c.assignment_uid;
SELECT 'entry', ou.uid, re.uid
FROM (SELECT org_unit_id, uid, row_number() OVER (PARTITION BY org_unit_id ORDER BY uid) AS rn
      FROM public.reference_entry WHERE first_registered_activity_id IS NULL) re
JOIN public.org_unit ou ON ou.id = re.org_unit_id
WHERE re.rn <= 8 AND ou.uid IN (SELECT locality_uid FROM itn_work.itn_assignment_context WHERE phase = 1)
ORDER BY ou.uid, re.uid;
SELECT 'orgunit', uid, id FROM public.org_unit WHERE uid IN ({org_list});
"""
    info = {'path': {}, 'json': {}, 'version': {}, 'ctx': defaultdict(list), 'entry': defaultdict(list), 'orgunit': {}}
    for line in itn.psql(sql, 'public', 'itn_work', tuples=True, readonly=True).splitlines():
        f = line.split('\t')
        if f[0] == 'activity':
            info['activity_id'] = f[1]
        elif f[0] in ('path', 'json', 'version', 'orgunit'):
            info[f[0]][f[1]] = f[2]
        elif f[0] == 'ctx':
            keys = ('locality_uid', 'locality_code', 'assignment_uid', 'team_uid', 'team_code', 'planned_day',
                    'expected_end_day', 'has_plan', 'listed', 'org_unit_id', 'team_id', 'n', 'supervisor_team')
            r = dict(zip(keys, f[1:]))
            info['ctx'][r['locality_uid']].append(r)
        elif f[0] == 'entry':
            info['entry'][f[1]].append(f[2])
    return info


class Generator:
    def __init__(self, info):
        self.info = info
        self.rows = defaultdict(list)
        self.tall_id = 900_000_000_000
        self.card = 50_000
        self.declared = []
        self.expect = []
        self.helpers = {}
        self.cursor = defaultdict(int)  # next unused list entry per locality
        locs = info['ctx']
        single = [v[0] for v in locs.values()
                  if v[0]['n'] == '1' and v[0]['has_plan'] == 'true' and v[0]['planned_day'].isdigit()]
        self.pool = {
            'basic': [r for r in single if int(r['listed']) >= 8 and int(r['planned_day']) <= 3
                      and r['expected_end_day'] == r['planned_day']],
            'multiday': [r for r in single if int(r['listed']) >= 8 and int(r['planned_day']) <= 4
                         and r['expected_end_day'].isdigit() and int(r['expected_end_day']) > int(r['planned_day'])],
            'nolist': [r for r in single if int(r['listed']) == 0 and int(r['planned_day']) <= 3],
        }
        self.named = {'split': '180121030100', 'noplan': '18152210904'}
        self.taken = set()

    def take(self, kind):
        if kind.startswith('same_team:'):  # another locality of the team planned on a named earlier case
            ref = self.info['ctx'][self.case_loc[kind.split(':', 1)[1]]][0]
            for v in self.info['ctx'].values():
                r = v[0]
                if (r['team_uid'] == ref['team_uid'] and r['n'] == '1' and r['has_plan'] == 'true'
                        and r['locality_uid'] not in self.taken and int(r['listed']) >= 2
                        and r['planned_day'].isdigit() and int(r['planned_day']) >= int(ref['planned_day'])):
                    self.taken.add(r['locality_uid'])
                    return r['locality_uid']
            sys.exit(f'rehearsal: no other locality of team {ref["team_code"]}')
        if kind in self.named:
            code = self.named[kind]
            uid = next(u for u, v in self.info['ctx'].items() if v[0]['locality_code'] == code)
            return uid
        for r in self.pool[kind]:
            if r['locality_uid'] not in self.taken:
                self.taken.add(r['locality_uid'])
                return r['locality_uid']
        sys.exit(f'rehearsal: no unused {kind} locality left')

    def entries(self, loc_uid, mode, n, sub_uid):
        if mode == 'repeat':
            first = self.info['entry'][loc_uid][0]
            return [first] * n
        if mode == 'listed':
            start = self.cursor[loc_uid]
            pick = self.info['entry'][loc_uid][start:start + n]
            if len(pick) < n:
                sys.exit(f'rehearsal: locality {loc_uid} has too few list entries for its cases')
            self.cursor[loc_uid] += n
            return pick
        if mode == 'new':
            org_id = self.info['ctx'][loc_uid][0]['org_unit_id']
            out = []
            for i in range(n):
                uid = f'{sub_uid}E{i}'
                self.rows['reference_entry_extra'].append({
                    'id': uid, 'uid': uid, 'org_unit_id': org_id, 'display_name': f'منزل تجريبي {sub_uid} {i}',
                    'first_registered_activity_id': self.info['activity_id'], 'created_date': ts(datetime(2026, 11, 28)),
                    'created_by': 'rehearsal'})
                out.append(uid)
            return out
        if mode == 'new_same_name':  # a new entry that copies the name of an entry on the locality's list
            listed = self.info['entry'][loc_uid][self.cursor[loc_uid]]
            self.cursor[loc_uid] += 1
            out = []
            for i in range(n):
                uid = f'{sub_uid}E{i}'
                self.rows['assignment_extra_sql'].append(
                    f"INSERT INTO \"{RSRC}\".reference_entry_extra (id, uid, org_unit_id, display_name, "
                    f"first_registered_activity_id, created_date, created_by) SELECT '{uid}', '{uid}', org_unit_id, "
                    f"display_name, '{self.info['activity_id']}', '2026-11-28', 'rehearsal' FROM public.reference_entry "
                    f"WHERE uid = '{listed}';\n")
                out.append(uid)
            return out
        if mode in ('family', 'nonsense'):  # synthetic names: a father and son, or a nonsense name
            names = (['سالم ناجي قاسم الاختبار', 'فارس سالم ناجي الاختبار', 'نادر فارس سالم الاختبار'] if mode == 'family'
                     else ['ااا 123'])
            org_id = self.info['ctx'][loc_uid][0]['org_unit_id']
            out = []
            for i in range(n):
                uid = f'{sub_uid}E{i}'
                self.rows['reference_entry_extra'].append({
                    'id': uid, 'uid': uid, 'org_unit_id': org_id, 'display_name': names[i % len(names)],
                    # in a family, the elders are on the list and the youngest is registered new beside them
                    'first_registered_activity_id': None if mode == 'family' and i % len(names) < 2
                    else self.info['activity_id'], 'created_date': ts(datetime(2026, 11, 28)),
                    'created_by': 'rehearsal'})
                out.append(uid)
            return out
        if mode == 'unknown':
            return [f'{sub_uid}X{i}' for i in range(n)]
        if mode == 'other_locality':
            other = self.take('basic')
            return self.info['entry'][other][:n]
        return [None] * n

    def helper_assignment(self, group, loc_uid):
        """A helper team gets an assignment on the locality without plan values, as operations would add it."""
        if group in self.helpers:
            return self.helpers[group]
        share = self.info['ctx'][loc_uid][0]
        other = next(r for r in self.pool['basic']  # cover is another team's work, here under another supervisor
                     if r['locality_uid'] not in self.taken and r['team_uid'] != share['team_uid']
                     and r['supervisor_team'] != share['supervisor_team'])
        self.taken.add(other['locality_uid'])
        uid = f'RA{len(self.helpers):03d}{group[:4]}'
        self.rows['assignment_extra_sql'].append(
            f"INSERT INTO \"{RSRC}\".assignment_extra SELECT * FROM public.assignment WHERE uid = '{share['assignment_uid']}';\n"
            f"UPDATE \"{RSRC}\".assignment_extra SET uid = '{uid}', id = '{uid}', team_id = '{other['team_id']}', "
            f"properties_map = NULL, created_date = '2026-11-29 08:00:00' WHERE uid = '{share['assignment_uid']}';\n")
        self.helpers[group] = (uid, other)
        return self.helpers[group]

    def add_tall(self, sub, instance, path, value, repeat=None, index=None, parent=None):
        ce = self.info['path'][path]
        self.tall_id += 1
        num = value if isinstance(value, (int, float)) else None
        self.rows['tall_canonical'].append({
            'tall_id': self.tall_id, 'submission_uid': sub['uid'], 'submission_id': sub['uid'], 'instance_key': instance,
            'canonical_element_id': ce, 'template_uid': TEMPLATE, 'template_version_uid': sub['template_version_uid'],
            'activity_uid': itn.ACTIVITY_UID, 'org_unit_uid': sub['org_unit_uid'], 'team_uid': sub['team_uid'],
            'assignment_uid': sub['assignment_uid'], 'element_path': path if repeat is None else
            f'households_information.householdnames[{index}].{path.split(".", 1)[1]}',
            'repeat_index': index, 'repeat_instance_id': repeat, 'parent_instance_id': parent,
            'value_text': None if value is None else str(value), 'value_number': num, 'created_at': sub['created_date']})

    def case(self, idx, c):
        group = c.get('group') or c['case']
        if not hasattr(self, 'group_loc'):
            self.group_loc = {}
        loc_uid = self.group_loc[group] if group in self.group_loc else self.group_loc.setdefault(group, self.take(c['locality']))
        if not hasattr(self, 'case_loc'):
            self.case_loc = {}
        self.case_loc[c['case']] = loc_uid
        shares = self.info['ctx'][loc_uid]
        first = shares[0]
        if c['team'] == 'share2':
            visitor, asg = shares[1], shares[1]['assignment_uid']
        elif c['team'] == 'helper':
            asg, visitor = self.helper_assignment(group, loc_uid)
        else:
            visitor, asg = first, first['assignment_uid']
        planned = int(first['planned_day']) if c['team'] != 'share2' else int(shares[1]['planned_day'])
        wd = (c.get('workday') or 'planned').strip()
        workday = planned + int(wd.split('+')[1]) if wd.startswith('planned+') else planned if wd == 'planned' else int(wd)
        fin = (c.get('finished') or '').strip()
        if fin.startswith('day0'):
            local = datetime.combine(DAY1[1] - timedelta(days=1), datetime.strptime(fin.split()[1], '%H:%M').time())
        else:
            hhmm = datetime.strptime(fin or '12:00', '%H:%M').time()
            local = datetime.combine(DAY1[1] + timedelta(days=workday - 1), hhmm)
        finished = local - YEMEN
        late = float(c.get('late_hours') or 0.5)
        received = finished + timedelta(hours=late)
        extras, details = kv(c.get('extras')), kv(c.get('details'))
        held = float(extras['held']) if 'held' in extras else None
        created = received + timedelta(hours=held) if held else received
        version = c.get('version') or '32'
        uid = f'RH{idx:05d}'
        sub = {'uid': uid, 'id': uid, 'template_uid': TEMPLATE, 'template_version_uid': self.info['version'].get(version),
               'template_version_no': version, 'activity_uid': itn.ACTIVITY_UID, 'assignment_uid': asg,
               'team_uid': visitor['team_uid'], 'team_code': visitor['team_code'], 'org_unit_uid': loc_uid,
               'org_unit_code': first['locality_code'], 'start_entry_time': ts(finished - timedelta(minutes=10)),
               'finished_entry_time': ts(finished), 'created_date': ts(created), 'last_modified_date': ts(created),
               'deleted': 'false', 'submission_version': 1, 'serial_number': 900_000 + idx,
               'lock_version': 1 if 'edited' in extras else 0}
        # An edit that clears a value leaves it in tall_canonical and takes it out of the document, which then omits
        # the key, or holds null or an empty text: extras cleared (household fields), cleared_root, emptied (one row).
        cleared = set(filter(None, extras.get('cleared', '').split('|')))
        cleared_root = set(filter(None, extras.get('cleared_root', '').split('|')))
        document = {}
        root_id = f'{uid}R'
        events = [{'event_id': root_id, 'submission_uid': uid, 'submission_id': uid, 'parent_event_id': None,
                   'template_uid': TEMPLATE, 'activity_uid': itn.ACTIVITY_UID, 'org_unit_uid': loc_uid,
                   'team_uid': visitor['team_uid'], 'assignment_uid': asg, 'event_type': 'root',
                   'created_at': ts(created)}]
        root_values = {'status': c.get('status') or None, 'workday': str(workday), 'settlement': 'resident'}
        for k in ('completion', 'percentage', 'reason', 'reason_other', 'rescheduled_to', 'merged_with',
                  'other_team', 'other_team_name'):
            if k in details:
                root_values[k] = details[k]
        for k, v in root_values.items():
            if v is not None:
                path = ROOT[k]
                self.add_tall(sub, root_id, path, float(v) if path in NUMERIC_ROOT else v)
                *sections, key = self.info['json'][path].split('.')
                place = document
                for section in sections:
                    place = place.setdefault(section, {})
                place[key] = None if k in cleared_root else v
        n, removed = int(c.get('households') or 0), int(c.get('removed') or 0)
        entries = self.entries(loc_uid, c.get('entries') or 'none', n + removed, uid) if n + removed else []
        people = int(details.get('people', 5))
        values = {'population': people, 'malepopulation': people // 2, 'femalepopulation': people - people // 2,
                  'childrenmalecount': int(details.get('children_male', 1 if people >= 3 else 0)),
                  'childrenfemalecount': int(details.get('children_female', 1 if people >= 4 else 0)),
                  'pregnantwomen': int(details.get('pregnant', 0)), 'displacedresidentscount': 0,
                  'itns': int(details.get('nets', 2 if people == 3 else max(1, people // 2)))}  # the planners' rule
        payload = []
        for i in range(n + removed):
            hid = f'{uid}H{i:03d}'
            self.card += 1
            card = '777777' if details.get('card') == 'same' else str(self.card)
            events.append({'event_id': hid, 'submission_uid': uid, 'submission_id': uid, 'parent_event_id': root_id,
                           'template_uid': TEMPLATE, 'activity_uid': itn.ACTIVITY_UID, 'org_unit_uid': loc_uid,
                           'team_uid': visitor['team_uid'], 'assignment_uid': asg, 'event_type': 'repeat',
                           'created_at': ts(created)})
            for k, v in values.items():
                self.add_tall(sub, hid, f'householdnames.{k}', v, repeat=hid, index=i, parent=root_id)
            self.add_tall(sub, hid, 'householdnames.householdheadserialnumber', int(card), repeat=hid, index=i,
                          parent=root_id)
            if entries[i]:
                self.add_tall(sub, hid, 'householdnames.householdreference', entries[i], repeat=hid, index=i,
                              parent=root_id)
            if i < n:  # the removed rows exist in events and tall values but not in the current payload
                item = {**values, 'householdreference': entries[i], 'householdheadserialnumber': card}
                gone = set(item) if 'emptied' in extras and i == 0 else cleared
                for n_gone, k in enumerate(sorted(gone)):
                    if (i + n_gone) % 3 == 0:
                        del item[k]
                    else:
                        item[k] = None if (i + n_gone) % 3 == 1 else ''
                payload.append({'_id': hid, '_index': i, '_parentId': root_id, '_submissionUid': uid, **item})
        document.setdefault('households_information', {})['householdnames'] = payload
        sub['form_data'] = json.dumps(document, ensure_ascii=False)
        self.rows['data_submission'].append(sub)
        self.rows['events'].extend(events)
        if held:
            self.rows['held_submission'].append({
                'id': 900_000 + idx, 'uid': uid, 'state': 'RELEASED', 'reason': 'BEFORE_GO_LIVE',
                'activity_uid': itn.ACTIVITY_UID, 'form_uid': TEMPLATE, 'team_uid': visitor['team_uid'],
                'assignment_uid': asg, 'received_at': ts(received) + '+00', 'started_at': ts(finished) + '+00'})
        if 'declared_test' in extras:
            self.declared.append(uid)
        expect = kv(c.get('expect'))  # 'listed-N': the village's list size less N, known only once a village is taken
        for k, w in expect.items():
            if w.startswith('listed-'):
                expect[k] = str(int(first['listed']) - int(w.split('-', 1)[1]))
        self.expect.append({'case': c['case'], 'uid': uid, 'expect': expect, 'locality': loc_uid,
                            'planned_team': first['team_code'], 'visitor': visitor['team_code']})

    def fixtures(self):
        subs = json.load(open(FIXTURES / 'data_submission.json', encoding='utf-8'))
        for s in subs:
            row = {}
            for k, v in s.items():
                row[k] = json.dumps(v, ensure_ascii=False) if isinstance(v, (dict, list)) else \
                    ('true' if v is True else 'false' if v is False else v)
            self.rows['data_submission'].append(row)
        for table in ('events', 'tall_canonical'):
            with open(FIXTURES / f'{table}.csv', newline='', encoding='utf-8') as f:
                self.rows[table].extend({k: (v if v != '' else None) for k, v in r.items()} for r in csv.DictReader(f))
        with open(FIXTURES / 'reference_entry.csv', newline='', encoding='utf-8') as f:
            for r in csv.DictReader(f):
                self.rows['reference_entry_extra'].append({
                    'id': r['uid'], 'uid': r['uid'], 'org_unit_id': self.info['orgunit'].get(r['org_unit_uid']),
                    'first_registered_activity_id': self.info['activity_id'], 'created_by': r['created_by'],
                    'created_date': r['created_date'], 'last_modified_date': r['last_modified_date']})
        return subs


def fixture_expectations(subs, status_ce):
    """Expected visit states and household rows of the fixtures, read straight from the fixture files."""
    with open(FIXTURES / 'tall_canonical.csv', newline='', encoding='utf-8') as f:
        tall = list(csv.DictReader(f))
    with open(FIXTURES / 'events.csv', newline='', encoding='utf-8') as f:
        events = list(csv.DictReader(f))
    status = {t['submission_uid']: t['value_text'] for t in tall if t['canonical_element_id'] == status_ce}
    coverage = Counter(COVERAGE.get((status.get(s['uid']) or '').upper(), 'unmapped') for s in subs)
    in_payload = set()
    for s in subs:
        fd = s['form_data'] if isinstance(s['form_data'], dict) else json.loads(s['form_data'] or '{}')
        for r in (fd.get('households_information') or {}).get('householdnames') or []:
            in_payload.add((s['uid'], r.get('_id')))
    households = sum(1 for e in events if e['parent_event_id'] and (e['submission_uid'], e['event_id']) in in_payload)
    return coverage, households


def source_columns():
    """Columns of each rehearsal source table now: the synced tables change shape (a sync recreated public.events
    without its ledger columns on 2026-11-25), and the fixtures keep the shape they were captured with."""
    cols = defaultdict(set)
    for line in itn.psql(f"""SELECT table_name, column_name FROM information_schema.columns
        WHERE table_schema = '{RSRC}';""", 'public', RSRC, tuples=True, readonly=True).splitlines():
        table, column = line.split('\t')
        cols[table].add(column)
    return cols


def copy_script(rows, existing=None):
    parts = ['\\set ON_ERROR_STOP on\nBEGIN;\n']
    parts += rows.pop('assignment_extra_sql', [])
    for table, data in rows.items():
        if not data:
            continue
        cols = list(dict.fromkeys(k for r in data for k in r))
        if existing is not None and existing.get(table):
            gone = [c for c in cols if c not in existing[table]]
            if gone:
                print(f'{table}: the source no longer has {", ".join(gone)}; left out')
            cols = [c for c in cols if c in existing[table]]
        buf = io.StringIO()
        w = csv.writer(buf, lineterminator='\n')
        for r in data:
            w.writerow(['' if r.get(c) is None else r.get(c) for c in cols])
        parts.append(f'COPY "{RSRC}".{table} ({", ".join(cols)}) FROM STDIN WITH (FORMAT csv);\n{buf.getvalue()}\\.\n')
    parts.append('COMMIT;\n')
    return ''.join(parts)


def rehearse(volume=False):
    cases = [r for _, r in itn.read_csv('rehearsal_cases.csv')]
    print(f'== rehearsal: {len(cases)} cases and the staging fixtures')
    itn.run_file('50_build_itn_rehearsal_source.sql', 'public', RSRC)
    with open(FIXTURES / 'reference_entry.csv', newline='', encoding='utf-8') as f:
        fixture_orgs = {r['org_unit_uid'] for r in csv.DictReader(f)}
    gen = Generator(lookups(fixture_orgs))
    for idx, c in enumerate(cases):
        gen.case(idx, c)
    subs = gen.fixtures()
    rows = gen.rows
    print(f"loading {len(rows['data_submission'])} submissions, {len(rows['events'])} events, "
          f"{len(rows['tall_canonical'])} values")
    itn.psql(copy_script(rows, source_columns()), 'public', RSRC)
    rules_sql, rules = go_live_rules(gen, fixture_orgs)
    itn.psql('BEGIN;\n' + rules_sql + 'COMMIT;\n', 'public', RSRC)
    if volume:
        itn.run_file('52_load_itn_rehearsal_volume.sql', 'public', RSRC)
    itn.run_file('51_index_itn_rehearsal_source.sql', 'public', RSRC)  # indexes and statistics, as public has

    itn.run_file('10_build_itn_work_inputs.sql', RSRC, RTGT)
    itn.load_inputs(RSRC, RTGT)
    cal = ''.join(f"INSERT INTO \"{RTGT}\".itn_parameter (parameter, phase, day, scope, value, note) VALUES "
                  f"('distribution_date', 1, {d}, '', '{DAY1[1] + timedelta(days=d - 1)}', 'rehearsal calendar') "
                  f"ON CONFLICT DO NOTHING;\n" for d in range(1, 7))
    cal += (f"INSERT INTO \"{RTGT}\".itn_parameter (parameter, phase, day, scope, value, note) VALUES "
            f"('phase_start', 3, 0, '', '{DAY1[3]}', 'rehearsal calendar') ON CONFLICT DO NOTHING;\n")
    cal += ''.join(f"INSERT INTO \"{RTGT}\".itn_parameter (parameter, phase, day, scope, value, note) VALUES "
                   f"('declared_test', 0, 0, '{u}', '1', 'rehearsal case') ON CONFLICT DO NOTHING;\n"
                   for u in gen.declared)
    itn.psql('BEGIN;\n' + cal + 'COMMIT;\n', RSRC, RTGT)  # one commit: the server's WAL syncs are slow
    for f in BUILD:
        itn.run_file(f, RSRC, RTGT)
    ok = compare(gen, subs)
    ok = calendar_tests(rules) and ok
    return refresh_tests() and ok


def go_live_rules(gen, fixture_orgs):
    """The rehearsal's go-live rules, as SQL, and the places they test (see calendar_tests)."""
    excluded = set(gen.taken) | set(gen.case_loc.values()) | set(fixture_orgs)
    in_list = ', '.join(f"'{u}'" for u in sorted(excluded) if u.isalnum())
    picks = {}
    for line in itn.psql(f"""
SELECT 'subdistrict', x.subdistrict_code, sd.uid
FROM (SELECT subdistrict_code FROM itn_work.itn_assignment_context
      WHERE phase = 1 AND has_plan AND planned_day IS NOT NULL
      GROUP BY 1 HAVING bool_and(locality_uid NOT IN ({in_list})) AND count(*) >= 5
      ORDER BY count(*) DESC, 1 LIMIT 1) x
JOIN public.org_unit sd ON sd.code = x.subdistrict_code AND sd.level = 4;
SELECT 'district', x.district_code, d.uid
FROM (SELECT district_code FROM itn_work.itn_assignment_context WHERE phase = 2
      GROUP BY 1 HAVING bool_and(locality_uid NOT IN ({in_list})) ORDER BY 1 LIMIT 1) x
JOIN public.org_unit d ON d.code = x.district_code AND d.level = 3;
""", 'public', 'itn_work', tuples=True, readonly=True).splitlines():
        kind, code, uid = line.split('\t')
        picks[kind] = (code, uid)
    closed, other_form = gen.case_loc['uploads-not-open'], gen.case_loc['done-full']
    later = TODAY + timedelta(days=3)
    rules = [  # uid, note, form, Yemen date opening at 00:00, org unit
        ('RhGoLiveAll', 'campaign opens on phase 1 day 1', None, DAY1[1], None),
        ('RhGoLiveLoc', 'a rule for the form keeps one locality closed', TEMPLATE, later, closed),
        ('RhGoLiveLo2', 'an every-form rule at the same level, already open', None, DAY1[1], closed),
        ('RhGoLiveOth', 'a rule for another form, ignored', 'oHpNiSgUOT4', later, other_form),
        ('RhGoLiveSub', 'a subdistrict opens two days late', None, DAY1[1] + timedelta(days=2), picks['subdistrict'][1]),
        ('RhGoLiveDis', 'a phase-2 district dated by its own rule', None, DAY1[2], picks['district'][1]),
    ]
    def literal(value):
        return f"'{value}'" if value else 'NULL'

    sql = ''.join(
        f"INSERT INTO \"{RSRC}\".go_live_rule (id, uid, note, form_uid, live_from, activity_uid, org_unit_uid) "
        f"VALUES ({990_000_000_000 + i}, '{uid}', 'rehearsal: {note}', {literal(form)}, '{day} 00:00+03', "
        f"'{itn.ACTIVITY_UID}', {literal(ou)});\n"
        for i, (uid, note, form, day, ou) in enumerate(rules, start=1))
    return sql, {'closed': closed, 'other_form': other_form, 'later': later,
                 'subdistrict': picks['subdistrict'][0], 'district': picks['district'][0]}


def calendar_tests(rules):
    """Calendar sources and go-live rules: each group of plan shares gets the dates and the upload state it should."""
    print('\n== calendar and go-live tests (itn_rehearsal)')
    expected_date = {  # first distribution day of each group's shares; None: the share has no dates
        'closed by a rule for the form': rules['later'], 'rule for another form ignored': DAY1[1],
        'subdistrict opens two days late': DAY1[1] + timedelta(days=2), 'phase 1': DAY1[1],
        'phase-2 district dated by its rule': DAY1[2], 'phase 2': None, 'phase 3': DAY1[3]}
    closed_groups = {'closed by a rule for the form', 'phase-2 district dated by its rule'}
    cases = ' '.join(f"WHEN '{g}' THEN date '{d}' + planned_day - 1" for g, d in expected_date.items() if d)
    sql = f"""
SELECT 'cal', phase, day, distribution_date, date_source FROM "{RTGT}".itn_distribution_day;
WITH c AS (
    SELECT c.*, CASE WHEN c.locality_uid = '{rules['closed']}' THEN 'closed by a rule for the form'
                     WHEN c.locality_uid = '{rules['other_form']}' THEN 'rule for another form ignored'
                     WHEN c.subdistrict_code = '{rules['subdistrict']}' THEN 'subdistrict opens two days late'
                     WHEN c.district_code = '{rules['district']}' THEN 'phase-2 district dated by its rule'
                     ELSE 'phase ' || c.phase END AS grp
    FROM "{RTGT}".itn_assignment_context c
    WHERE c.has_plan AND c.planned_day IS NOT NULL
)
SELECT 'grp', grp, count(*),
       count(*) FILTER (WHERE start_date IS NOT DISTINCT FROM CASE grp {cases} END),
       count(*) FILTER (WHERE uploads_open)
FROM c GROUP BY grp;
SELECT 'chk', failing FROM "{RTGT}".itn_fact_check WHERE check_name LIKE 'counted visits where the go-live rule%';
"""
    failures, calendar, groups = [], {}, set()
    for line in itn.psql(sql, RSRC, RTGT, tuples=True, readonly=True).splitlines():
        f = line.split('\t')
        if f[0] == 'cal':
            calendar[(int(f[1]), int(f[2]))] = (f[3], f[4])
        elif f[0] == 'grp':
            name, n, dated, opened = f[1], int(f[2]), int(f[3]), int(f[4])
            groups.add(name)
            print(f'{name}: {n} shares, {dated} dated as expected, {opened} open')
            if dated != n:
                failures.append(f'{name}: {n - dated} of {n} shares have unexpected dates')
            if opened != (0 if name in closed_groups else n):
                failures.append(f'{name}: {opened} of {n} shares open for uploads')
        elif f[0] == 'chk' and f[1] != '1':
            failures.append(f'the check on counted visits in closed areas should count 1, not {f[1]}')
    want = {(1, d): (str(DAY1[1] + timedelta(days=d - 1)), 'itn_parameter') for d in range(1, 7)}
    want.update({(3, d): (str(DAY1[3] + timedelta(days=d - 1)), 'phase_start') for d in range(1, 7)})
    if calendar != want:
        failures.append(f'calendar: expected {sorted(want.items())}, got {sorted(calendar.items())}')
    if groups != set(expected_date):
        failures.append(f'groups: expected {sorted(expected_date)}, got {sorted(groups)}')
    for msg in failures:
        print(f'FAIL {msg}')
    print('Calendar and go-live tests passed.' if not failures else f'{len(failures)} calendar test(s) failed.')
    return not failures



def compare(gen, subs):
    sql = f"""
SELECT 'v', submission_uid, coverage_state, before_start::text, different_day::text, coalesce(late_hours::text, ''),
       coalesce(clock_warning::text, ''), version_mapped::text, released_from_hold::text, coalesce(planned_team_code, ''),
       coalesce(team_code, ''), coalesce(rescheduled_to::text, '')
FROM "{RTGT}".itn_visit_fact;
SELECT 's', v.submission_uid, row_to_json(p)::text
FROM "{RTGT}".itn_visit_fact v JOIN "{RTGT}".itn_locality_progress p ON p.share_key = v.share_assignment_uid;
SELECT 'h', submission_uid, list_status, count(*)::text,
       count(*) FILTER (WHERE entry_locality_uid IS NOT NULL AND entry_locality_uid <> locality_uid)::text
FROM "{RTGT}".itn_household_fact GROUP BY 1, 2, 3;
SELECT 'e', locality_uid, count(*) FILTER (WHERE without_record)::text,
       count(*) FILTER (WHERE similar_new_row_id IS NOT NULL)::text, count(*) FILTER (WHERE served)::text
FROM "{RTGT}".itn_list_entry GROUP BY 2;
SELECT 'p', h.submission_uid, count(DISTINCT p.side)::text
FROM "{RTGT}".itn_household_pair p
JOIN "{RTGT}".itn_household_fact h ON h.household_row_id IN (p.household_row_id_a, p.household_row_id_b)
GROUP BY 1, 2;
"""
    visits, households, shares, flags, pair_sides, entries = {}, defaultdict(dict), {}, defaultdict(dict), {}, {}
    cols = itn.psql(f"""SELECT string_agg(attname, ',' ORDER BY attnum) FROM pg_attribute
        WHERE attrelid = '"{RTGT}".itn_household_fact'::regclass AND attname LIKE 'flag\\_%' AND attnum > 0
          AND NOT attisdropped;""", RSRC, RTGT, tuples=True, readonly=True).strip().split(',')
    values = ', '.join(f"('{c}', h.{c})" for c in cols if c)
    for line in itn.psql(f"""SELECT h.submission_uid, x.flag, count(*) FROM "{RTGT}".itn_household_fact h
        CROSS JOIN LATERAL (VALUES {values}) AS x(flag, raised) WHERE x.raised GROUP BY 1, 2;""",
                         RSRC, RTGT, tuples=True, readonly=True).splitlines():
        uid, flag, n = line.split('\t')
        flags[uid][flag] = int(n)
    for line in itn.psql(sql, RSRC, RTGT, tuples=True, readonly=True).splitlines():
        f = line.split('\t')
        if f[0] == 's':
            shares[f[1]] = json.loads(f[2])
        elif f[0] == 'p':
            pair_sides[f[1]] = int(f[2])
        elif f[0] == 'e':
            entries[f[1]] = dict(zip(('without_record', 'similar_new', 'served'), map(int, f[2:])))
        elif f[0] == 'v':
            visits[f[1]] = dict(zip(('coverage', 'before_start', 'different_day', 'late_hours', 'clock_warning',
                                     'version_mapped', 'released', 'planned_team', 'team', 'rescheduled_to'), f[2:]))
        else:
            households[f[1]][f[2]] = (int(f[3]), int(f[4]))
    yes = {'yes': 'true', 'no': 'false'}
    failures = []
    for e in gen.expect:
        v = visits.get(e['uid'])
        if v is None:
            failures.append(f"{e['case']}: no visit row")
            continue
        h = households.get(e['uid'], {})
        for key, want in e['expect'].items():
            if key in ('coverage', 'rescheduled_to'):
                got = v[key]
            elif key in ('before_start', 'different_day', 'clock_warning', 'version_mapped', 'released'):
                got, want = v[key], yes.get(want, want)
            elif key == 'late_hours':
                got, want = float(v[key] or 'nan'), float(want)
            elif key == 'households':
                got, want = sum(n for n, _ in h.values()), int(want)
            elif key == 'list':
                got = {k: n for k, (n, _) in h.items()}
                want = {p.split(':')[0]: int(p.split(':')[1]) for p in want.split('|')}  # e.g. new:2|unknown entry:1
            elif key == 'entry_elsewhere':
                got, want = sum(x for _, x in h.values()), int(want)
            elif key.startswith('share_'):
                col = 'coverage_state' if key == 'share_coverage' else key[len('share_'):]
                raw = shares.get(e['uid'], {}).get(col)
                got = str(raw).lower() if isinstance(raw, bool) else str(int(raw)) if isinstance(raw, (int, float)) \
                    else raw
                want = yes.get(want, want)
            elif key.startswith('flag_'):
                got, want = flags.get(e['uid'], {}).get(key, 0), int(want)
            elif key.startswith('entries_'):  # the village's listed households
                got, want = entries.get(e['locality'], {}).get(key[len('entries_'):], 0), int(want)
            elif key == 'pair_sides':  # follow-up sides of the pairs its households are in
                got, want = pair_sides.get(e['uid'], 0), int(want)
            elif key == 'planned_team':
                got, want = v['planned_team'], {'visitor': e['visitor'], 'planned': e['planned_team']}[want]
            else:
                failures.append(f"{e['case']}: unknown expectation {key}")
                continue
            if got != want:
                failures.append(f"{e['case']}: {key} expected {want!r}, got {got!r}")
    coverage, fixture_households = fixture_expectations(subs, gen.info['path']['status'])
    got_cov = Counter(visits[s['uid']]['coverage'] for s in subs if s['uid'] in visits)
    got_hh = sum(n for s in subs for n, _ in households.get(s['uid'], {}).values())
    if got_cov != coverage:
        failures.append(f'fixtures: coverage expected {dict(coverage)}, got {dict(got_cov)}')
    if got_hh != fixture_households:
        failures.append(f'fixtures: household rows expected {fixture_households}, got {got_hh}')
    if sum(1 for s in subs if visits.get(s['uid'], {}).get('before_start') == 'true') != len(subs):
        failures.append('fixtures: every fixture predates the rehearsal day 1, so all should be before_start')
    checked = sum(len(e['expect']) for e in gen.expect)
    print(f'\n== rehearsal expectations: {len(gen.expect)} cases ({checked} expectations) and 13 fixtures')
    for msg in failures:
        print(f'FAIL {msg}')
    print('All expectations met.' if not failures else f'{len(failures)} expectation(s) failed.')
    return not failures


def refresh_tests():
    """A6 on the rehearsal: forced refresh, no change, an overlapping run, and an integrity failure."""
    import subprocess
    import time
    print('\n== refresh tests (itn_rehearsal)')
    failures = []
    first = itn.refresh(RSRC, RTGT, force=True)
    print(first)
    if ': succeeded' not in first:
        failures.append(f'forced refresh did not succeed: {first}')
    again = itn.refresh(RSRC, RTGT)
    print(again)
    if ': no_change' not in again:
        failures.append(f'a second run without new rows should be no_change: {again}')
    # Hold the lock from another session, then refresh: the refresh must skip.
    holder = subprocess.Popen(['ssh', '-o', 'BatchMode=yes', 'nmcp@postgresql.lab',
                               'sudo -u postgres psql -X -q -d datarun_meta'],
                              stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
    holder.stdin.write(f"SELECT pg_advisory_lock(hashtextextended('{RTGT}:refresh', 0)); SELECT pg_sleep(25);\n")
    holder.stdin.flush()
    time.sleep(8)
    skipped = itn.refresh(RSRC, RTGT, force=True)
    print(skipped)
    holder.stdin.close()
    holder.wait()
    if ': skipped' not in skipped:
        failures.append(f'an overlapping run should be skipped: {skipped}')
    # Break the source (drop one household's values), then refresh: integrity must fail and keep the old rows.
    before = itn.psql(f'SELECT count(*) FROM "{RTGT}".itn_household_fact;', RSRC, RTGT, tuples=True).strip()
    itn.psql(f"""DELETE FROM "{RSRC}".tall_canonical WHERE instance_key =
                 (SELECT min(household_row_id) FROM "{RTGT}".itn_household_fact);""", RSRC, RTGT)
    broken = itn.refresh(RSRC, RTGT, force=True)
    print(broken)
    after = itn.psql(f'SELECT count(*) FROM "{RTGT}".itn_household_fact;', RSRC, RTGT, tuples=True).strip()
    if ': failed' not in broken or before != after:
        failures.append(f'a broken source should fail and keep {before} household rows: {broken}; now {after}')
    for msg in failures:
        print(f'FAIL {msg}')
    print('Refresh tests passed.' if not failures else f'{len(failures)} refresh test(s) failed.')
    return not failures
