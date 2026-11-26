"""ITN locality lineage: each past campaign's plan, execution and review per locality, and each 2026 list traced to
the campaign and review level it was built from (roadmap D3; input to the historical insights pass, D4).

Writes two name-free inputs, loaded by `itn.py load-inputs`; do not edit them by hand:
  itn_past_locality.csv  one row per past campaign, phase and locality: the campaign's plan, the households recorded,
                         those its review kept, and how many of them reached a 2026 list
  itn_list_source.csv    one row per 2026 locality and list source: the households the source holds, those excluded
                         and repeated, and how the rest trace to the base campaign (kept or removed by its review)

How each step links (itn016):
- plan, execution, review: by locality code. Plans as in the validations (itn005 to itn008), restricted the same way;
  households from the conformed histories, kept unless `removed_by_review` = yes.
- 2026 list rows to the past: by household key (`house_uuid` = the history's `household_row_id` or `raw_item_id`).
  The Mar 2024 target sheet has no key: it goes through teamhouses by locality code and coupon. The Jan 2022 working
  copy links by its source row (`copy_2024_src_row`). The Amran and Hajjah file matches no extracted campaign.
- exclusions: the rule of the DataRun household extractor that loaded the lists (data-run-api
  scripts/reference/extract-households.py): a row is excluded when any column whose header contains "exclu" holds a
  number above zero, or text. A household key repeated on the same locality is loaded once.
- locality code: some planning codes were cut short on the way while `ucode` kept them, so a row takes the first of
  ppcc and ucode that is a 2026 route locality, else its ppcc. Only rows on a route locality can reach a DataRun list.

Usage: python locality_lineage.py <LEGACY_ROOT> <ROUTE_CODES> <OUT_DIR>
  <LEGACY_ROOT>  itns-campaign-legacy-dbs on the drive, holding extracted/, history/ and candidates_2026_names/
  <ROUTE_CODES>  one ITNS2026 locality code per line, exported read-only, for example
                 psql -d datarun_meta -Atc "select distinct locality_code from itn_work.itn_assignment_context"
Requires openpyxl for the candidate workbook, for example: uv run --with openpyxl python locality_lineage.py ...
"""
import csv
import re
import sys
from collections import Counter, defaultdict
from decimal import Decimal, InvalidOperation
from pathlib import Path

import openpyxl

PLANNING = {  # planning workbook folders under extracted/xlsx/
    'mar2024': 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024',
    'amran_hajjah': 'ملف التخطيط عمران حجة 2026',
    'hajjah_2023': 'ملف التخطيط لحجة 2026 بيانات 2023',
}
MONITORING_2021 = {'1': 'ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت',
                   '2': 'ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز'}
HISTORY = {'2021-12': 'dec2021', '2023-12': 'dec2023', '2024-03': 'mar2024', '2024-12': 'dec2024'}
CANDIDATES = 'candidates_2026_names/candidates_2026_names.xlsx'
# (source, base campaign, where the rows are, people column, nets column)
SOURCES = [
    ('plan_hajjah_2023', '2023-12', ('tsv', PLANNING['hajjah_2023'], 'على مستوى المنزل'), 'population', 'bednet'),
    ('plan_amran_hajjah', '', ('tsv', PLANNING['amran_hajjah'], 'على مستوى المنزل'), 'population', 'bednet'),
    ('plan_mar2024', '2024-03', ('tsv', PLANNING['mar2024'], 'منازل مستهدف حملة 2026'), 'Sum of population',
     'Sum of bednet'),
    ('cand_mar2024_teamhouses', '2024-03', ('xlsx', 'in_A_households_not_target'), 'population', 'bednet'),
    ('cand_hodeidah_2022', '2021-12', ('xlsx', 'hodeidah_2022_reviewed'), 'population', 'bednet'),
    ('cand_hajjah_2023_raw', '2023-12', ('xlsx', 'hajjah_dec2023_raw'), 'population', 'bednet'),
]
PAST_COLUMNS = ['campaign', 'phase', 'locality_code', 'planned_households', 'planned_people', 'planned_nets',
                'recorded_households', 'recorded_people', 'recorded_nets', 'kept_households', 'kept_people',
                'kept_nets', 'from_list_households', 'carried_households', 'planner_excluded_households',
                'carried_removed_households']
SOURCE_COLUMNS = ['locality_code', 'source', 'base_campaign', 'households', 'people', 'nets', 'excluded_households',
                  'excluded_people', 'excluded_nets', 'excluded_codes', 'duplicate_households',
                  'base_kept_households', 'base_removed_households']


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


def flagged(value):
    """The extractor's exclusion test for one cell."""
    value = text(value)
    if value in ('', '(blank)'):
        return False
    try:
        return Decimal(value) > 0
    except InvalidOperation:
        return True


def plans(extracted):
    """(campaign, phase, locality) -> [planned households or None, people, nets], restricted as in the validations."""
    out = defaultdict(lambda: [None, 0.0, 0.0])

    def add(key, people, nets, houses=None):
        a = out[key]
        a[1] += number(people)
        a[2] += number(nets)
        if houses is not None:
            a[0] = (a[0] or 0.0) + number(houses)

    def header(path):
        with open(path, encoding='utf-8') as f:
            return set(f.readline().rstrip('\n').split('\t'))

    for phase, folder in MONITORING_2021.items():  # the facts sheet, found by its columns; route localities only
        hits = [p for p in sorted((extracted / 'xlsx' / folder).glob('*.tsv')) if {'target type', '000-Code'} <= header(p)]
        assert len(hits) == 1, (folder, len(hits))
        for r in tsv(hits[0]):
            if text(r.get('target type')) == '1' and text(r.get('000-Code')):
                add(('2021-12', phase, text(r['000-Code'])), r.get('total Population planned'), r.get('LLINs (plnd)'),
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


def histories(root):
    """The conformed households: per (campaign, phase, locality) counts, and per campaign the household keys."""
    counts = defaultdict(lambda: [0, 0.0, 0.0, 0, 0.0, 0.0, 0])
    households, keys = [], defaultdict(dict)  # households[i] = (campaign, phase, locality, kept); keys[campaign][key] = [i]
    lists = set()
    for campaign, folder in HISTORY.items():
        for r in tsv(root / 'history' / folder / 'households.tsv'):
            removed = text(r.get('removed_by_review'))
            assert removed in ('yes', 'no'), (campaign, removed)
            kept = removed == 'no'
            key = (campaign, text(r.get('phase')), text(r.get('org_unit_code')))
            people, nets = number(r.get('population')), number(r.get('nets'))
            a = counts[key]
            a[0] += 1
            a[1] += people
            a[2] += nets
            if kept:
                a[3] += 1
                a[4] += people
                a[5] += nets
                if text(r.get('input_method')) == 'fromList':
                    a[6] += 1
            if text(r.get('input_method')):
                lists.add(campaign)
            i = len(households)
            households.append(key + (kept,))
            links = ([text(r.get('copy_2024_src_row'))] if campaign == '2021-12'
                     else [text(r.get('household_row_id')).lower(), text(r.get('raw_item_id')).lower()])
            for k in {k for k in links if k}:
                keys[campaign].setdefault(k, []).append(i)
    return counts, households, keys, lists


def source_rows(root, where):
    """The rows of one list source as dicts, from the extracted planning sheet or the candidate workbook."""
    if where[0] == 'tsv':
        yield from tsv(root / 'extracted' / 'xlsx' / where[1] / f'{where[2]}.tsv')
        return
    sheet = openpyxl.load_workbook(root / CANDIDATES, read_only=True)[where[1]]
    rows = sheet.iter_rows(values_only=True)
    head = [text(h) for h in next(rows)]
    for values in rows:
        yield {h: text(v) for h, v in zip(head, values) if h != 'hname'}  # names are not read


def main(root, route_codes, out_dir):
    csv.field_size_limit(sys.maxsize)
    root, out_dir = Path(root), Path(out_dir)
    route = {line.strip() for line in open(route_codes, encoding='utf-8') if line.strip()}
    plan = plans(root / 'extracted')
    counts, households, keys, lists = histories(root)
    teamhouses = defaultdict(list)  # the Mar 2024 target sheet reaches its households through teamhouses
    for r in tsv(root / 'extracted' / 'xlsx' / PLANNING['mar2024'] / 'teamhouses.tsv'):
        teamhouses[(text(r.get('ppcc')), text(r.get('couponid')))].append(
            (text(r.get('house_uuid')).lower(), text(r.get('ucode')), number(r.get('population')), number(r.get('bednet'))))
    carried, carried_removed, excluded_by_planners = set(), set(), set()  # history household indexes
    source_out, summary = [], []
    for source, base, where, people_col, nets_col in SOURCES:
        acc = defaultdict(lambda: [0, 0.0, 0.0, 0, 0.0, 0.0, Counter(), 0, 0, 0])
        groups = {}  # (household key, locality) -> history households linked from any of its rows; loaded once
        n = Counter()
        for row, r in enumerate(source_rows(root, where)):
            ppcc, ucode, key = text(r.get('ppcc')), text(r.get('ucode')), text(r.get('house_uuid')).lower()
            if source == 'plan_mar2024':  # a coupon repeated on a locality is settled by equal people and nets
                found = teamhouses.get((ppcc, text(r.get('couponid'))), [])
                if len(found) > 1:
                    found = [f for f in found if (f[2], f[3]) == (number(r.get(people_col)), number(r.get(nets_col)))]
                    n['teamhouses link settled by people and nets' if len(found) == 1 else 'teamhouses link ambiguous'] += 1
                key, ucode = found[0][:2] if len(found) == 1 else ('', '')
            code = ppcc if ppcc in route else (ucode if ucode in route else ppcc)
            n['code from ucode'] += code != ppcc
            if not code:
                n['no code'] += 1
                continue
            link = text(r.get('_src_row')) if source == 'cand_hodeidah_2022' else key
            linked = keys[base].get(link, []) if base and link else []
            excl = sorted(f'{re.sub(r"[^a-z0-9_].*$", "", c.lower())}={text(v)}' for c, v in r.items()
                          if 'exclu' in c.lower() and flagged(v))
            a = acc[code]
            people, nets = number(r.get(people_col)), number(r.get(nets_col))
            a[0] += 1
            a[1] += people
            a[2] += nets
            if excl:
                a[3] += 1
                a[4] += people
                a[5] += nets
                a[6]['+'.join(excl)] += 1
                excluded_by_planners.update(linked)
                n['excluded and removed by the review'] += any(not households[i][3] for i in linked)
                n['excluded, base not found'] += not linked
                continue
            group = (key or f'row {row}', code)
            a[7] += group in groups
            groups.setdefault(group, set()).update(linked)
        for (_, code), linked in groups.items():  # a household the review kept in any copy counts as kept
            kept = {i for i in linked if households[i][3]}
            acc[code][8] += bool(kept)
            acc[code][9] += bool(linked) and not kept
            if code not in route:  # only a route locality has a DataRun list to carry it
                continue
            if kept:
                carried.update(kept)
            else:
                carried_removed.update(linked)
        for code, a in sorted(acc.items()):
            source_out.append([code, source, base, a[0], round(a[1]), round(a[2]), a[3], round(a[4]), round(a[5]),
                               ' '.join(f'{k}:{c}' for k, c in sorted(a[6].items())), a[7], a[8], a[9]])
        t = [sum(a[i] for a in acc.values()) for i in (0, 3, 7, 8, 9)]
        summary.append(f'{source} (base {base or "not found"}): {t[0]} households on {len(acc)} localities, '
                       f'{t[1]} excluded, {t[2]} repeated; of the {t[0] - t[1] - t[2]} loaded, {t[3]} kept and {t[4]} '
                       f'removed by the base review, {t[0] - t[1] - t[2] - t[3] - t[4]} not found; {dict(n)}')
    past = defaultdict(lambda: [0, 0, 0])  # kept and on a 2026 list; kept but only excluded; removed yet on a list
    for i in carried:
        past[households[i][:3]][0] += 1
    for i in {i for i in excluded_by_planners - carried if households[i][3]}:
        past[households[i][:3]][1] += 1
    for i in carried_removed:
        past[households[i][:3]][2] += 1
    linked_campaigns = {base for _, base, *_ in SOURCES if base}
    past_out = []
    for key in sorted(set(plan) | set(counts)):
        p, c = plan.get(key), counts.get(key, [0, 0.0, 0.0, 0, 0.0, 0.0, 0])
        k = past.get(key, [0, 0, 0])
        past_out.append(list(key) + (
            [('' if p[0] is None else round(p[0])), round(p[1]), round(p[2])] if p else ['', '', '']) + [
            c[0], round(c[1]), round(c[2]), c[3], round(c[4]), round(c[5]), c[6] if key[0] in lists else ''] + (
            k if key[0] in linked_campaigns else ['', '', '']))
    for name, columns, rows in (('itn_past_locality.csv', PAST_COLUMNS, past_out),
                                ('itn_list_source.csv', SOURCE_COLUMNS, source_out)):
        with open(out_dir / name, 'w', encoding='utf-8', newline='') as f:
            w = csv.writer(f, lineterminator='\n')
            w.writerow(columns)
            w.writerows(rows)
        print(f'{out_dir / name}: {len(rows)} rows')
    print('\n'.join(summary))
    by_campaign = defaultdict(lambda: [0] * 8)
    for r in past_out:
        b = by_campaign[(r[0], r[1])]
        for j, col in enumerate((6, 9, 13, 14, 15)):
            b[j] += r[col] or 0
        b[5] += r[4] != ''
        b[6] += r[6] > 0
        b[7] += r[9] > 0
    for (campaign, phase), b in sorted(by_campaign.items()):
        print(f'{campaign} phase {phase or "-"}: {b[5]} planned localities, {b[6]} with households ({b[7]} kept); '
              f'{b[0]} recorded, {b[1]} kept; {b[2]} carried to 2026 lists, {b[3]} excluded by planners, '
              f'{b[4]} removed ones carried')


if __name__ == '__main__':
    main(*sys.argv[1:4])
