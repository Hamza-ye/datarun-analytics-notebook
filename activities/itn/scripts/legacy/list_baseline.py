"""Roadmap A8, step L3: the baseline of the 2026 household lists, every household each route locality should list, with
every exclusion kept as an attribute.

For each targeted locality of the route edition:
- **Base campaign:** the latest campaign the crosswalk maps to it (an earlier one when the latest did not cover it).
- **Locality per household:** a household in a planning file takes that file's locality when it is a route
  locality, since the planners' assignment is their finished work. The file's codes are tried in the order
  `ppcupdated`, `ppcc`, `ucode`. Otherwise the household takes its history code through the crosswalk. Both codes are
  kept, so step L4 can see every move.
- **Households:** all of the base campaign's reviewed-record rows that reach the locality:
  - by the crosswalk (same code, a documented decision, a name match);
  - or by a household-level decision: Mar 2024 teamhouses' `ppcupdated` for a split code, or the owner's re-codes of
    Hajjah planning rows.
- **What each household carries:**
  - its campaign row and keys;
  - its review flag;
  - the planners' marks (file and code);
  - empty columns for an exclusion we decide later;
  - its DataRun entry, when DataRun already lists it (from the as-built match, step L1).

Households the review removed stay in, flagged, and so do the planners' exclusions. `default_selection` = yes for a kept
household with no planner mark and no exclusion of ours: today's intended state, which the data-run-api agent loads.

Writes <OUT_DIR>/baseline_households.tsv on the drive. It holds household names, so it stays off the repository. Prints
coverage and how far the baseline reproduces DataRun's entries.

Usage: python list_baseline.py <LEGACY_ROOT> <ROUTE_CSV> <EDITION> <CROSSWALK_CSV> <DECISIONS_CSV> <OUT_DIR>
"""
import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path

CAMPAIGNS = {'2021-12': 'dec2021', '2022-10': 'oct2022', '2023-12': 'dec2023', '2024-03': 'mar2024'}
X = 'extracted/xlsx/'
TEAMHOUSES = X + 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/teamhouses.tsv'
TARGET = X + 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/منازل مستهدف حملة 2026.tsv'
HAJJAH_PLAN = X + 'ملف التخطيط لحجة 2026 بيانات 2023/على مستوى المنزل.tsv'
AMRAN_PLAN = X + 'ملف التخطيط عمران حجة 2026/على مستوى المنزل.tsv'
PLANNING = {'2023-12': HAJJAH_PLAN, '2022-10': AMRAN_PLAN, '2024-03': TEAMHOUSES}  # the planning copy of each base
PLAN_FILE = {'2023-12': 'plan_hajjah_2023', '2022-10': 'plan_amran_hajjah', '2024-03': 'teamhouses_mar2024'}
COLUMNS = ['route_version', 'route_phase', 'route_locality_code', 'base_campaign', 'history', 'history_row',
           'history_phase', 'past_code', 'planning_code', 'rule', 'household_key', 'visit_key', 'household_name', 'card_number',
           'population', 'nets', 'removed_by_review', 'planner_marks', 'our_exclusion', 'our_exclusion_reason',
           'datarun_uid', 'datarun_locality', 'default_selection']


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def text(v):
    return (v or '').strip()


def main(root, route_csv, edition, crosswalk_csv, decisions_csv, out_dir):
    csv.field_size_limit(sys.maxsize)
    root, out_dir = Path(root), Path(out_dir)
    route = {}
    for r in csv.DictReader(open(route_csv, encoding='utf-8')):
        if r['route_version'] == edition and r['exclude'] == '0':
            route.setdefault(r['locality_code'], r['phase'])
    to_route = {}  # (campaign, past code) -> (route code, rule)
    for r in csv.DictReader(open(crosswalk_csv, encoding='utf-8')):
        if r['route_code'] in route:
            to_route[(r['campaign'], r['past_code'])] = (r['route_code'], r['rule'])
    # household-level decisions: the source row's code column decides the household's route locality
    decisions = [d for d in csv.DictReader(open(decisions_csv, encoding='utf-8')) if d['scope'] == 'household']
    household_target = {}  # (campaign, lower-case household key) -> (route code, rule)
    split = {(d['past_code'], d['route_code']) for d in decisions if d['code_in'] == 'teamhouses_mar2024'}
    for r in tsv(root / TEAMHOUSES):
        key = (text(r.get('ppcc')), text(r.get('ppcupdated')))
        if key in split:
            household_target[('2024-03', text(r.get('house_uuid')).lower())] = (key[1], 'decision: teamhouses ppcupdated')
    recode = {d['past_code']: d['route_code'] for d in decisions if d['code_in'] == 'plan_hajjah_2023'}
    for r in tsv(root / HAJJAH_PLAN):
        if text(r.get('ppcc')) in recode:
            household_target[('2023-12', text(r.get('house_uuid')).lower())] = (recode[text(r.get('ppcc'))],
                                                                                'decision: owner re-code')
    # the 2026 target sheet's own exclusion marks reach Mar 2024 households through teamhouses (locality, coupon)
    coupon = defaultdict(list)
    for r in tsv(root / TEAMHOUSES):
        coupon[(text(r.get('ppcc')), text(r.get('couponid')))].append(text(r.get('house_uuid')).lower())
    target_excluded = set()
    for r in tsv(root / TARGET):
        found = coupon.get((text(r.get('ppcc')), text(r.get('couponid'))), [])
        if text(r.get('exclude')) == '1' and len(found) == 1:
            target_excluded.add(found[0])
    planning_code = {}  # (campaign, lower-case household key) -> the planning file's route locality
    for campaign, path in PLANNING.items():
        for r in tsv(root / path):
            code = next((c for c in (text(r.get('ppcupdated')), text(r.get('ppcc')), text(r.get('ucode'))) if c in route), '')
            if code:
                planning_code[(campaign, text(r.get('house_uuid')).lower())] = code
    # DataRun entries by the history row they trace to (step L1)
    entry = {(text(r['history_campaign']), text(r['history_row'])): (r['uid'], r['locality_code'])
             for r in tsv(root / 'lists_2026' / 'as_built_entries.tsv') if text(r['history_row'])}

    # base campaign per route locality: the latest that reaches it
    reach = defaultdict(set)
    for (campaign, _), (code, _) in to_route.items():
        reach[code].add(campaign)
    for (campaign, _), (code, _) in household_target.items():
        reach[code].add(campaign)
    for (campaign, _), code in planning_code.items():
        reach[code].add(campaign)
    base = {code: max(c) for code, c in reach.items()}

    rows, skipped = [], Counter()
    for campaign, folder in CAMPAIGNS.items():
        for n, r in enumerate(tsv(root / 'history' / folder / 'households.tsv'), start=1):
            code, key = text(r.get('org_unit_code')), text(r.get('household_row_id'))
            planned = planning_code.get((campaign, key.lower()), '')
            target = (household_target.get((campaign, key.lower()))
                      or ((planned, 'planning file locality') if planned else None) or to_route.get((campaign, code)))
            if not target:
                continue
            route_code, rule = target
            if base.get(route_code) != campaign:
                skipped[('earlier campaign than the base', campaign)] += 1
                continue
            marks = []
            exclude = text(r.get('planning_exclude'))
            if exclude and exclude != '0':
                marks.append(f'{PLAN_FILE.get(campaign, "planning file")} {exclude if "=" in exclude else "exclude=" + exclude}')
            if campaign == '2024-03' and key.lower() in target_excluded:
                marks.append('target sheet exclude=1')
            uid, at = entry.get((folder, str(n)), ('', ''))
            kept = text(r.get('removed_by_review')) == 'no'
            rows.append([edition, route[route_code], route_code, campaign, folder, n, text(r.get('phase')), code, planned, rule,
                         key, text(r.get('visit_key')), text(r.get('household_name')), text(r.get('card_number')),
                         text(r.get('population')), text(r.get('nets')), text(r.get('removed_by_review')),
                         '; '.join(marks), '', '', uid, at, 'yes' if kept and not marks else 'no'])  # noqa: E501
    out_dir.mkdir(parents=True, exist_ok=True)
    with open(out_dir / 'baseline_households.tsv', 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', lineterminator='\n')
        w.writerow(COLUMNS)
        w.writerows(rows)

    covered = {r[2] for r in rows}
    REMOVED, MARKS, UID, AT, SEL = 16, 17, 20, 21, 22
    print(f'{out_dir / "baseline_households.tsv"}: {len(rows)} households on {len(covered)} of {len(route)} route localities')
    by = Counter((r[1], r[3]) for r in rows)
    for (phase, campaign), n in sorted(by.items()):
        sel = sum(1 for r in rows if r[1] == phase and r[3] == campaign and r[SEL] == 'yes')
        print(f'  phase {phase} | base {campaign}: {n} households, {sel} in the default selection')
    print('  flags: removed by the review', sum(1 for r in rows if r[REMOVED] == 'yes'),
          '| planner marks', sum(1 for r in rows if r[MARKS]), '| skipped rows of an earlier campaign', sum(skipped.values()),
          '| planning file locality differs from the history code', sum(1 for r in rows if r[8] and r[8] != r[7]))
    on_dr = [r for r in rows if r[UID]]
    print(f'DataRun: {len(on_dr)} baseline households have an entry; on the same locality {sum(1 for r in on_dr if r[AT] == r[2])}; '
          f'of the default selection, {sum(1 for r in rows if r[SEL] == "yes" and r[UID])} listed and '
          f'{sum(1 for r in rows if r[SEL] == "yes" and not r[UID])} not listed; '
          f'entries outside the default selection {sum(1 for r in on_dr if r[SEL] == "no")}')
    in_baseline = {(r[4], str(r[5])) for r in rows}
    print(f'DataRun entries traced to a history row: {len(entry)}; in the baseline {sum(1 for k in entry if k in in_baseline)}')


if __name__ == '__main__':
    main(*sys.argv[1:7])
