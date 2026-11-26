"""ITN locality lineage, past side (roadmap D3; input to the historical insights pass, D4): each past campaign's plan,
execution and review per locality.

Writes one name-free input, inputs/itn_past_locality.csv, loaded by `itn.py load-inputs`; do not edit it by hand. It
has one row per past campaign, phase and locality: the campaign's plan, the households recorded, and those its review
kept. Plans are as the validations read them (itn005 to itn008, itn018), restricted the same way. Households come from
the conformed histories, kept unless `removed_by_review` = yes. The 2026 side, and how past households reach it, come
from the baseline of the 2026 lists (`itn_list_household`, roadmap A8), read by the lineage view.

Usage: python locality_lineage.py <LEGACY_ROOT> <OUT_CSV>
"""
import csv
import sys
from collections import defaultdict
from pathlib import Path

MONITORING_2021 = {'1': 'ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت',
                   '2': 'ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز'}
MONITORING_2022 = 'ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022'
HISTORY = {'2021-12': 'dec2021', '2022-10': 'oct2022', '2023-12': 'dec2023', '2024-03': 'mar2024', '2024-12': 'dec2024'}
COLUMNS = ['campaign', 'phase', 'locality_code', 'planned_households', 'planned_people', 'planned_nets',
           'recorded_households', 'recorded_people', 'recorded_nets', 'kept_households', 'kept_people', 'kept_nets',
           'from_list_households']


def number(text):
    try:
        return float(text)
    except (TypeError, ValueError):
        return 0.0


def text(value):
    return '' if value is None else str(value).strip()


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def plans(extracted):
    """(campaign, phase, locality) -> [planned households or None, people, nets]."""
    out = defaultdict(lambda: [None, 0.0, 0.0])

    def add(key, people, nets, houses=None):
        a = out[key]
        a[1] += number(people)
        a[2] += number(nets)
        if houses is not None:
            a[0] = (a[0] or 0.0) + number(houses)

    def facts(folder):  # the locality facts sheet, found by its columns (one is named after a reviewer)
        hits = []
        for p in sorted((extracted / 'xlsx' / folder).glob('*.tsv')):
            with open(p, encoding='utf-8') as f:
                if {'target type', '000-Code'} <= set(f.readline().rstrip('\n').split('\t')):
                    hits.append(p)
        assert len(hits) == 1, (folder, len(hits))
        return tsv(hits[0])

    for campaign, phase, folder in [('2021-12', '1', MONITORING_2021['1']), ('2021-12', '2', MONITORING_2021['2']),
                                    ('2022-10', '1', MONITORING_2022)]:
        for r in facts(folder):  # route localities only
            if text(r.get('target type')) == '1' and text(r.get('000-Code')):
                add((campaign, phase, text(r['000-Code'])), r.get('total Population planned'), r.get('LLINs (plnd)'),
                    r.get('Houses Planned'))
    for r in tsv(extracted / 'ITNSHajjaDec2023' / 'ITNTarget.tsv'):
        if text(r.get('exclude')) == '0' and text(r.get('code')):
            add(('2023-12', '', text(r['code'])), r.get('pop'), r.get('lins'))
    for r in tsv(extracted / 'ITNSMarch2024' / 'ITNTargetFinal.tsv'):
        if text(r.get('exclude')) == '0' and text(r.get('ppc')):
            add(('2024-03', text(r['phase']), text(r['ppc'])), r.get('population'), r.get('itns'))
    for r in tsv(extracted / 'ITNSDEC2024' / 'target_ppd_level.tsv'):
        if text(r.get('ppc')):
            add(('2024-12', text(r['phase']), text(r['ppc'])), r.get('population'), r.get('itns'))
    return out


def main(root, out):
    csv.field_size_limit(sys.maxsize)
    root = Path(root)
    plan = plans(root / 'extracted')
    counts = defaultdict(lambda: [0, 0.0, 0.0, 0, 0.0, 0.0, 0])
    lists = set()
    for campaign, folder in HISTORY.items():
        for r in tsv(root / 'history' / folder / 'households.tsv'):
            removed = text(r.get('removed_by_review'))
            assert removed in ('yes', 'no'), (campaign, removed)
            a = counts[(campaign, text(r.get('phase')), text(r.get('org_unit_code')))]
            people, nets = number(r.get('population')), number(r.get('nets'))
            a[0] += 1
            a[1] += people
            a[2] += nets
            if removed == 'no':
                a[3] += 1
                a[4] += people
                a[5] += nets
                a[6] += text(r.get('input_method')) == 'fromList'
            if text(r.get('input_method')):
                lists.add(campaign)
    rows = []
    for key in sorted(set(plan) | set(counts)):
        p, c = plan.get(key), counts.get(key, [0, 0.0, 0.0, 0, 0.0, 0.0, 0])
        rows.append(list(key) + ([('' if p[0] is None else round(p[0])), round(p[1]), round(p[2])] if p else ['', '', ''])
                    + [c[0], round(c[1]), round(c[2]), c[3], round(c[4]), round(c[5]), c[6] if key[0] in lists else ''])
    with open(out, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(COLUMNS)
        w.writerows(rows)
    print(f'{out}: {len(rows)} rows')
    by = defaultdict(lambda: [0, 0, 0])
    for r in rows:
        b = by[(r[0], r[1])]
        b[0] += r[4] != ''
        b[1] += r[6]
        b[2] += r[9]
    for (campaign, phase), b in sorted(by.items()):
        print(f'  {campaign} phase {phase or "-"}: {b[0]} planned localities, {b[1]} recorded, {b[2]} kept')


if __name__ == '__main__':
    main(*sys.argv[1:3])
