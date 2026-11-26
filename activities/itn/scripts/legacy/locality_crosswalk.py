"""Roadmap A8, step L2: map each past campaign's locality codes onto the route's localities (inputs/itn_locality_crosswalk.csv)
and give every targeted route locality a status.

A past code reaches a route locality by one rule, in this order (owner, 2026-11-26):
  same code     the code is a targeted locality of the route;
  decision      a row of inputs/itn_code_decisions.csv (documented re-codes, or an empty route code for a place found
                not targeted, such as a typed name that matches no route locality; reviewable there);
  not targeted  a code of 11 digits or more is a locality code, so off the route it is a place the route does not target,
                whether or not DataRun holds the code;
  to match      a shorter code is a subdistrict or district code, used for a place that was not on the team's list; its
                households are matched by the place name the team typed (L2), and a match becomes a decision. The rule
                notes how many route localities DataRun holds beneath the code, as a hint.
Codes outside the route's districts are only counted.
Household-level decisions (a code split by sub-village, the owner's re-codes) are applied to households in step L3; here
they only give their target localities a status.

Writes one row per past campaign and code with kept households, inside the route's districts: campaign, past_code,
kept_households, route_code (empty when unresolved), rule. Prints each targeted route locality's status by phase:
the latest campaign that reaches it, or no past record. Counts only; no names.

Name matches (name_match.py, inputs/itn_name_matches.csv) then settle the codes left: a place found under a route
locality's code goes there, a place found only off the route or not at all is not targeted, and several same-name route
localities go to the owner. Run the crosswalk, then name_match.py, then the crosswalk again with the matches.

Usage: python locality_crosswalk.py <LEGACY_ROOT> <ROUTE_CSV> <DECISIONS_CSV> <EDITION> <OUT_CSV> [<NAME_MATCHES_CSV>]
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


def main(root, route_csv, decisions_csv, edition, out, matches_csv=None):
    csv.field_size_limit(sys.maxsize)
    root = Path(root)
    route = {}  # targeted code -> (phase, nets)
    for r in csv.DictReader(open(route_csv, encoding='utf-8')):
        if r['route_version'] == edition and r['exclude'] == '0':
            phase, nets = route.get(r['locality_code'], (r['phase'], 0))
            route[r['locality_code']] = (phase, nets + int(r['nets'] or 0))
    level5_parent = {r['org_unit_code']: r['parent_code'] for r in tsv(root / ORG_UNITS) if r['org_unit_level'] == '5'}
    level = {r['org_unit_code']: r['org_unit_level'] for r in tsv(root / ORG_UNITS)}

    beneath = defaultdict(list)  # short-code prefix -> DataRun localities whose code starts with it (a hint for matching)
    for c in level5_parent:
        for n in range(4, 11):
            beneath[c[:n]].append(c)

    route_subdistricts = {level5_parent.get(c) for c in route} - {None}
    route_districts = {c[:4] for c in route}
    decisions = list(csv.DictReader(open(decisions_csv, encoding='utf-8')))
    by_locality = {(d['campaign'], d['past_code']): d for d in decisions if d['scope'] == 'locality'}
    by_household = defaultdict(list)  # household-level decisions, applied in L3; the code's row says so
    for d in decisions:
        if d['scope'] == 'household':
            by_household[(d['campaign'], d['past_code'])].append(d['route_code'])

    matched = defaultdict(list)  # (campaign, code) -> (route code, verdict) per place
    if matches_csv and Path(matches_csv).exists():
        for m in csv.DictReader(open(matches_csv, encoding='utf-8')):
            matched[(m['campaign'], m['past_code'])].append((m['route_code'], m['verdict']))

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
        elif decision:  # an empty route code records a decision that the place is not targeted
            target = decision['route_code']
            rule = ('decision: ' if target else 'not targeted (decision): ') + decision['rule']
        elif by_household.get((campaign, code)):
            target, rule = '', 'decision: household level, applied in L3 (to ' + ' '.join(by_household[(campaign, code)]) + ')'
        elif code[:4] not in route_districts:
            outside[campaign] += n
            continue
        elif len(code) >= 11:
            target = ''
            rule = ('not targeted: DataRun locality off the route, in a route subdistrict'
                    if level5_parent.get(code) in route_subdistricts else
                    'not targeted: DataRun locality in a subdistrict off the route' if code in level5_parent else
                    'not targeted: locality code off the route, not in DataRun')
        else:
            under = sum(1 for c in beneath.get(code, []) if c in route)
            target, rule = '', f'to match by typed name: {level.get(code) and "DataRun level " + level[code] or "short"} code, {under} route localities beneath'
        found = matched.get((campaign, code))
        if found and not target and not decision:
            targets = {t for t, _ in found}
            if any('owner' in v for _, v in found):
                rule = 'to match (owner): ' + next(v for _, v in found if 'owner' in v).replace(': owner', '')
            elif targets != {''} and len(targets) == 1:
                target, rule = targets.pop(), 'name match: the same name on the route'
            elif targets == {''}:
                rule = 'not targeted (name match): ' + Counter(v for _, v in found).most_common(1)[0][0].replace('not targeted: ', '')
            else:
                rule = 'name match by report: applied in L3'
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
        by_rule[(rule.split(':')[0] if rule.startswith(('same', 'decision', 'name match')) else rule, campaign)] += n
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
    main(*sys.argv[1:7])
