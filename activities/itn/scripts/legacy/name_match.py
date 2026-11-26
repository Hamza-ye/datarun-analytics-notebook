"""Roadmap A8, step L2: find the DataRun code of each past place the route does not hold under the past code, by name,
then check it against the route.

A past code that is not a targeted route locality may still name a place DataRun holds under another code (owner,
2026-11-26):
- an 11-digit or longer code: the same place may sit in DataRun under another code with the same name, in the same
  subdistrict;
- a shorter code is a subdistrict or district code, used for a place that was not on the team's list ("خارج خط السير");
  the place's name was typed in another column (`opvn`, else `region_caption`, sub-village, village).

For each kept household under such a code (inputs/itn_locality_crosswalk.csv, rows without a route code and without a
documented decision), the script takes the place's name:
- for a DataRun locality code, DataRun's own name for it;
- otherwise the name on its report, or on its row for the Mar 2024 teamhouses.

It looks for DataRun localities with that name in the same subdistrict, across the full `org_unit` list (codes are
unique across levels), and checks each against the route. Names are compared whole (`village-sub-village`) or by
sub-village, after the usual Arabic letter unification, with or without the article.

Outcomes:
- one same-name locality on the route: the place is on the route under that code;
- several: owner;
- same-name localities only off the route, or none: not targeted.

Writes <OUT_DIR>/name_matches.tsv on the drive, with names; some typed names are family names. Writes <MATCHES_CSV>
(inputs/itn_name_matches.csv) with codes and keys only, read by locality_crosswalk.py.

Usage: python name_match.py <LEGACY_ROOT> <CROSSWALK_CSV> <DECISIONS_CSV> <ROUTE_CSV> <EDITION> <OUT_DIR> <MATCHES_CSV>
"""
import csv
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

X = 'extracted/xlsx/'
REPORTS = {
    '2021-12': [X + 'ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت/تقرير القرى.tsv',
                X + 'ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز/تقرير القرى.tsv'],
    '2022-10': [X + 'ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022/تقرير القرى.tsv'],
    '2023-12': ['extracted/ITNSHajjaDec2023/mainhouse.tsv'],
}
TEAMHOUSES = X + 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/teamhouses.tsv'
ORG_UNITS = 'extracted/datarun_org_unit_2026-11-21/org_unit.tsv'
HISTORY = {'2021-12': 'dec2021', '2022-10': 'oct2022', '2023-12': 'dec2023', '2024-03': 'mar2024'}
OUTSIDE = 'خارج خط السير'


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def norm(text):
    text = re.sub('[ً-ْـ]', '', text or '')
    text = re.sub('[أإآ]', 'ا', text).replace('ى', 'ي').replace('ة', 'ه')
    text = re.sub(r'ا(?=\s|-|$)', 'ه', text)  # a word-final alef is written ه as often (التحيتا, التحيته)
    return re.sub(r'\s+', ' ', re.sub(r'[()_/.،,]', ' ', text)).strip()


def bare(text):
    return ' '.join(w[2:] if w.startswith('ال') and len(w) > 4 else w for w in norm(text).replace('-', ' ').split())


def keys(name):
    """Comparable forms of a place name: the whole name and its sub-village, with and without the article."""
    name = norm(name)
    if not name or name == norm(OUTSIDE):
        return set()
    parts = [p.strip() for p in name.split('-') if p.strip()]
    forms = {name.replace('-', ' '), bare(name)}
    if len(parts) > 1:
        forms |= {parts[-1], bare(parts[-1])}
    else:  # a typed "village sub-village" without the separator: try its last words as the sub-village
        words = name.split()
        for n in (1, 2):
            if len(words) > n:
                tail = ' '.join(words[-n:])
                forms |= {tail, bare(tail)}
    return {f for f in forms if len(f) >= 3}


def strength(past, other):
    """How strongly two place names say the same place: exact (the whole name), settlement (a village's own settlement
    named like the other's village or locality, as when DataRun files a place under another village), or sub-village
    only (common names such as النجد repeat across villages, so this alone is not enough)."""
    pv, _, pl = (bare(x) for x in norm(past).partition('-'))
    ov, _, ol = (bare(x) for x in norm(other).partition('-'))
    if bare(past) == bare(other) or (pl and (pv, pl) == (ov, ol)):
        return 'exact'
    if not pl:  # a typed name without the separator
        return 'exact' if bare(past) in (ol, ov) else 'sub-village only'
    if (pv == pl and pv in (ov, ol)) or (ov == ol and ov in (pv, pl)):
        return 'settlement'
    return 'sub-village only'


def first_name(r, fields):
    for f in fields:
        v = norm(r.get(f))
        if v and v != norm(OUTSIDE):
            return v
    return ''


def main(root, crosswalk, decisions_csv, route_csv, edition, out_dir, matches_csv):
    csv.field_size_limit(sys.maxsize)
    root, out_dir = Path(root), Path(out_dir)
    decided = {(d['campaign'], d['past_code']) for d in csv.DictReader(open(decisions_csv, encoding='utf-8'))}
    route = {r['locality_code'] for r in csv.DictReader(open(route_csv, encoding='utf-8'))
             if r['route_version'] == edition and r['exclude'] == '0'}
    # every crosswalk code that is not a route locality and has no documented decision (independent of earlier matches)
    todo = {(r['campaign'], r['past_code']) for r in csv.DictReader(open(crosswalk, encoding='utf-8'))
            if r['past_code'] not in route and (r['campaign'], r['past_code']) not in decided}
    units = list(tsv(root / ORG_UNITS))
    level = {u['org_unit_code']: u['org_unit_level'] for u in units}
    locality = {u['org_unit_code']: (u['org_unit_name'], u['parent_code']) for u in units if u['org_unit_level'] == '5'}
    by_area = defaultdict(lambda: defaultdict(set))  # subdistrict, and district, -> name form -> locality codes
    for code, (name, parent) in locality.items():
        for k in keys(name):
            by_area[parent][k].add(code)
            by_area[code[:4]][k].add(code)

    def subdistrict_of(code):
        if code in locality:
            return locality[code][1]
        return max((code[:n] for n in range(4, len(code) + 1) if level.get(code[:n]) in ('3', '4')), key=len, default='')

    report_name = {}
    for campaign, paths in REPORTS.items():
        for path in paths:
            for r in tsv(root / path):
                if (campaign, (r.get('vcode') or '').strip()) in todo:
                    report_name[(campaign, (r.get('_uuid') or '').strip())] = first_name(
                        r, ('opvn', 'region_caption', 'subvillage', 'village'))
    house_name = {}
    for r in tsv(root / TEAMHOUSES):
        if ('2024-03', (r.get('ppcc') or '').strip()) in todo:
            v, s = first_name(r, ('village_da',)), first_name(r, ('subvillage_da',))
            house_name[(r.get('house_uuid') or '').strip().lower()] = '-'.join(x for x in (v, s) if x)

    groups = Counter()  # (campaign, code, report key, name) -> kept households
    for campaign, folder in HISTORY.items():
        for r in tsv(root / 'history' / folder / 'households.tsv'):
            code = (r.get('org_unit_code') or '').strip()
            if (r.get('removed_by_review') or '') != 'no' or (campaign, code) not in todo:
                continue
            visit = (r.get('visit_key') or '').strip()
            if code in locality:
                name, visit = locality[code][0], ''  # DataRun's own name for the code; the whole code moves together
            elif campaign == '2024-03':
                name = house_name.get((r.get('household_row_id') or '').strip().lower(), '')
            else:
                name = report_name.get((campaign, visit), '')
            groups[(campaign, code, visit, name)] += 1

    out, coded, verdicts = [], [], Counter()
    for (campaign, code, visit, name), n in sorted(groups.items()):
        sub = subdistrict_of(code)
        found = set()
        for k in keys(name):
            found |= by_area.get(sub, {}).get(k, set())
        found.discard(code)
        grade = {c: strength(name, locality[c][0]) for c in found}
        exact = sorted(c for c in found if c in route and grade[c] == 'exact')
        settle = sorted(c for c in found if c in route and grade[c] == 'settlement')
        if len(exact) == 1:
            verdict, target = 'same name on the route', exact[0]
        elif exact:
            verdict, target = 'several same-name route localities: owner', ''
        elif settle:
            verdict, target = 'possible match, a village filed under another: owner', ''
        elif any(c in route for c in found):
            verdict, target = 'not targeted: only a shared sub-village name on the route', ''
        elif found:
            verdict, target = 'not targeted: same name only off the route', ''
        elif not name:
            verdict, target = 'not targeted: no name to match', ''
        else:
            verdict, target = 'not targeted: no same-name locality in the subdistrict', ''
        verdicts[verdict] += n
        out.append([campaign, code, visit, name, n, sub, verdict, target,
                    ' | '.join(f'{c} {"(route)" if c in route else ""} [{grade[c]}]: {locality[c][0]}' for c in sorted(found)[:6])])
        coded.append([campaign, code, visit, n, target, verdict])
    out_dir.mkdir(parents=True, exist_ok=True)
    with open(out_dir / 'name_matches.tsv', 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', lineterminator='\n')
        w.writerow(['campaign', 'past_code', 'report_key', 'place_name', 'kept_households', 'subdistrict', 'verdict',
                    'route_code', 'same_name_datarun_localities'])
        w.writerows(out)
    with open(matches_csv, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['campaign', 'past_code', 'report_key', 'kept_households', 'route_code', 'verdict'])
        w.writerows(coded)
    print(f'{len(out)} past places under {len(todo)} codes; kept households by outcome:')
    for v, n in verdicts.most_common():
        print(f'  {v}: {n} ({sum(1 for r in out if r[6] == v)} places)')


if __name__ == '__main__':
    main(*sys.argv[1:8])
