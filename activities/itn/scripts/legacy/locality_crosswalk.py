"""Roadmap A8, step L2: map each past campaign's locality codes onto the route's localities (inputs/itn_locality_crosswalk.csv)
and give every targeted route locality a status.

A past code reaches a route locality by one rule, in this order:
  same code    the code is a targeted locality of the route;
  decision     a locality-level row of inputs/itn_code_decisions.csv (documented re-codes, reviewable there);
  unresolved   otherwise, placed by DataRun's org units: a DataRun village the route left out of a subdistrict it
               covers, a village whose whole subdistrict is off the route, or a code DataRun does not hold, inside the
               route's districts. Codes outside the route's districts are only counted.
Household-level decisions (a code split by sub-village, the owner's re-codes) are applied to households in step L3; here
they only give their target localities a status.

Writes one row per past campaign and code with kept households, inside the route's districts: campaign, past_code,
kept_households, route_code (empty when unresolved), rule. Prints each targeted route locality's status by phase:
the latest campaign that reaches it, or no past record. Counts only; no names.

Usage: python locality_crosswalk.py <LEGACY_ROOT> <ROUTE_CSV> <DECISIONS_CSV> <EDITION> <OUT_CSV>
"""
import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path

CAMPAIGNS = {'2021-12': 'dec2021', '2022-10': 'oct2022', '2023-12': 'dec2023', '2024-03': 'mar2024', '2024-12': 'dec2024'}
ORG_UNITS = 'extracted/datarun_org_unit_2026-11-21/org_unit.tsv'


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def main(root, route_csv, decisions_csv, edition, out):
    csv.field_size_limit(sys.maxsize)
    root = Path(root)
    route = {}  # targeted code -> (phase, nets)
    for r in csv.DictReader(open(route_csv, encoding='utf-8')):
        if r['route_version'] == edition and r['exclude'] == '0':
            phase, nets = route.get(r['locality_code'], (r['phase'], 0))
            route[r['locality_code']] = (phase, nets + int(r['nets'] or 0))
    level5_parent = {r['org_unit_code']: r['parent_code'] for r in tsv(root / ORG_UNITS) if r['org_unit_level'] == '5'}
    route_subdistricts = {level5_parent.get(c) for c in route} - {None}
    route_districts = {c[:4] for c in route}
    decisions = list(csv.DictReader(open(decisions_csv, encoding='utf-8')))
    by_locality = {(d['campaign'], d['past_code']): d for d in decisions if d['scope'] == 'locality'}

    kept = Counter()  # (campaign, code) -> kept households
    for campaign, folder in CAMPAIGNS.items():
        for r in tsv(root / 'history' / folder / 'households.tsv'):
            if (r.get('removed_by_review') or '') == 'no':
                kept[(campaign, (r.get('org_unit_code') or '').strip())] += 1

    rows, outside = [], Counter()
    reached = defaultdict(set)  # route code -> campaigns reaching it
    for (campaign, code), n in sorted(kept.items()):
        decision = by_locality.get((campaign, code))
        if code in route:
            target, rule = code, 'same code'
        elif decision:
            target, rule = decision['route_code'], 'decision: ' + decision['rule']
        elif code[:4] not in route_districts:
            outside[campaign] += n
            continue
        elif code in level5_parent:
            target = ''
            rule = ('unresolved: DataRun village off the route, in a route subdistrict'
                    if level5_parent[code] in route_subdistricts else 'unresolved: DataRun village in a subdistrict off the route')
        else:
            target, rule = '', 'unresolved: code DataRun does not hold, in a route district'
        if target:
            reached[target].add(campaign)
        rows.append([campaign, code, n, target, rule])
    for d in decisions:
        if d['scope'] == 'household' and d['route_code'] in route:
            reached[d['route_code']].add(d['campaign'])
    with open(out, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['campaign', 'past_code', 'kept_households', 'route_code', 'rule'])
        w.writerows(rows)
    print(f'{out}: {len(rows)} past codes in the route districts; kept households outside them by campaign: {dict(outside)}')
    by_rule = Counter()
    for campaign, code, n, target, rule in rows:
        by_rule[(rule.split(':')[0] if not rule.startswith('unresolved') else rule, campaign)] += n
    print('kept households by rule and campaign:')
    for (rule, campaign), n in sorted(by_rule.items()):
        print(f'  {rule} | {campaign}: {n}')
    status = Counter()
    for code, (phase, nets) in route.items():
        latest = max(reached[code]) if reached[code] else None
        status[(phase, latest or ('no past record, plans nets' if nets > 0 else 'no past record, plans no nets'))] += 1
    print(f'targeted route localities (edition {edition}) by phase and status:')
    for (phase, s), n in sorted(status.items()):
        print(f'  phase {phase} | {s}: {n}')


if __name__ == '__main__':
    main(*sys.argv[1:6])
