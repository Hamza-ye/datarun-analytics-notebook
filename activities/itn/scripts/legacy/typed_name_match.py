"""Roadmap A8, step L2: match the households under short codes to route localities by the place name the team typed.

A code under 11 digits is a subdistrict or district code: households in a place that was not on the team's list were
submitted against it, the place name typed by hand (owner, 2026-11-26). For each kept household under such a code
(inputs/itn_locality_crosswalk.csv, rule "to match"), this script takes the typed name from its report (`opvn`, else
`region_caption`, sub-village or village, skipping "خارج خط السير") or, for the Mar 2024 teamhouses, from its own row.
It compares that name with the route localities beneath the code's subdistrict or district (route edition 7's
village, sub-village and PPD names, and DataRun's locality name), after the usual Arabic letter unification.

A typed place matches when its name equals exactly one candidate's name; several equal candidates, or only partial
overlaps, go to review; no overlap means the place is not targeted. Writes <OUT>/typed_name_matches.tsv on the drive,
one row per campaign, code, report and typed name, with the candidates. It holds place names, some of them family
names, so it stays off the repository; decisions taken from it are recorded by report key in
inputs/itn_code_decisions.csv.

Usage: python typed_name_match.py <LEGACY_ROOT> <CROSSWALK_CSV> <OUT_DIR>
"""
import csv
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

X = 'extracted/xlsx/'
REPORTS = {  # campaign: report extracts (key `_uuid`, code `vcode`)
    '2021-12': [X + 'ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت/تقرير القرى.tsv',
                X + 'ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز/تقرير القرى.tsv'],
    '2022-10': [X + 'ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022/تقرير القرى.tsv'],
    '2023-12': ['extracted/ITNSHajjaDec2023/mainhouse.tsv'],
}
TEAMHOUSES = X + 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/teamhouses.tsv'
ROUTE = X + 'خط السير للثلاث المراحل 2026 اخير 7/Sheet3.tsv'
ORG_UNITS = 'extracted/datarun_org_unit_2026-11-21/org_unit.tsv'
HISTORY = {'2021-12': 'dec2021', '2022-10': 'oct2022', '2023-12': 'dec2023', '2024-03': 'mar2024'}
OUTSIDE = 'خارج خط السير'


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def norm(text):
    text = re.sub('[ً-ْـ]', '', text or '')
    text = re.sub('[أإآ]', 'ا', text).replace('ى', 'ي').replace('ة', 'ه')
    text = re.sub(r'[()\-_/.،,]', ' ', text)
    return re.sub(r'\s+', ' ', text).strip()


def bare(text):  # without the article on each word, for comparison
    return ' '.join(w[2:] if w.startswith('ال') and len(w) > 4 else w for w in norm(text).split())


def typed_of(r, fields):
    for f in fields:
        v = norm(r.get(f))
        if v and v != norm(OUTSIDE):
            return v
    return ''


def main(root, crosswalk, out_dir):
    csv.field_size_limit(sys.maxsize)
    root, out_dir = Path(root), Path(out_dir)
    to_match = {(r['campaign'], r['past_code']) for r in csv.DictReader(open(crosswalk, encoding='utf-8'))
                if r['rule'].startswith('to match')}
    units = list(tsv(root / ORG_UNITS))
    upper = {r['org_unit_code'] for r in units if r['org_unit_level'] in ('3', '4')}
    unit_name = {r['org_unit_code']: r['org_unit_name'] for r in units if r['org_unit_level'] == '5'}
    names = defaultdict(set)  # targeted route locality -> its names
    for r in tsv(root / ROUTE):
        if (r.get('exclude') or '').strip() == '0':
            code = (r.get('PPC') or '').strip()
            names[code].update(n for n in (norm(r.get('VILL_DA')), norm(r.get('SUBVILL_DA')), norm(r.get('PPD')),
                                           norm(unit_name.get(code))) if n)

    typed = {}  # (campaign, report key) -> typed name
    for campaign, paths in REPORTS.items():
        for path in paths:
            for r in tsv(root / path):
                if (campaign, (r.get('vcode') or '').strip()) in to_match:
                    typed[(campaign, (r.get('_uuid') or '').strip())] = typed_of(r, ('opvn', 'region_caption', 'subvillage', 'village'))
    house_typed = {}
    for r in tsv(root / TEAMHOUSES):
        if ('2024-03', (r.get('ppcc') or '').strip()) in to_match:
            house_typed[(r.get('house_uuid') or '').strip().lower()] = typed_of(r, ('subvillage_da', 'village_da'))

    groups = Counter()  # (campaign, code, report key, typed name) -> kept households
    for campaign, folder in HISTORY.items():
        for r in tsv(root / 'history' / folder / 'households.tsv'):
            code = (r.get('org_unit_code') or '').strip()
            if (r.get('removed_by_review') or '') != 'no' or (campaign, code) not in to_match:
                continue
            visit = (r.get('visit_key') or '').strip()
            name = (house_typed.get((r.get('household_row_id') or '').strip().lower(), '') if campaign == '2024-03'
                    else typed.get((campaign, visit), ''))
            groups[(campaign, code, visit, name)] += 1

    rows, verdicts = [], Counter()
    for (campaign, code, visit, name), n in sorted(groups.items()):
        prefix = max((code[:k] for k in range(4, len(code) + 1) if code[:k] in upper), key=len, default=code[:4])
        candidates = [c for c in names if c.startswith(prefix)]
        exact = [c for c in candidates if name and (name in names[c] or bare(name) in {bare(x) for x in names[c]})]
        partial = [c for c in candidates if name and c not in exact and any(
            min(len(bare(name)), len(bare(x))) >= 4 and (bare(name) in bare(x) or bare(x) in bare(name)) for x in names[c])]
        verdict = ('match' if len(exact) == 1 else 'several equal names' if exact else
                   'partial names only' if partial else 'no typed name' if not name else 'no match: not targeted')
        verdicts[verdict] += n
        found = exact or partial
        rows.append([campaign, code, visit, name, n, prefix, len(candidates), verdict,
                     ' | '.join(f'{c}: {" / ".join(sorted(names[c]))}' for c in found[:5])])
    out_dir.mkdir(parents=True, exist_ok=True)
    with open(out_dir / 'typed_name_matches.tsv', 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', lineterminator='\n')
        w.writerow(['campaign', 'past_code', 'report_key', 'typed_name', 'kept_households', 'searched_under',
                    'route_localities_there', 'verdict', 'candidates'])
        w.writerows(rows)
    print(f'{out_dir / "typed_name_matches.tsv"}: {len(rows)} typed places under {len(to_match)} codes')
    for v, n in verdicts.most_common():
        print(f'  {v}: {n} kept households, {sum(1 for r in rows if r[7] == v)} typed places')


if __name__ == '__main__':
    main(*sys.argv[1:4])
